---
feature: parameter-mutation
status: experimental
keywords: [mutation, parameter, let, mutates, call, E2013, E3900]
category: semantics
---

# Parameter Mutation

## Documentation

A function writes the data of a parameter only through a `mutates` parameter, or `mutates self` for a receiver,
and the caller names a `var`, or a field or element of one, at that position. A plain parameter is read-only:
writing it is `E2013`. A `let`, whether a local, a field, a parameter or a constant such as a literal array, handed
to a `mutates` position is `E2013` at the call. A name never stands for the same value as another, so a `var`
made from a borrowed parameter or a field of one (`var target = block`) is `E3900`: it is made from `clone()`,
and then writing it leaves the parameter alone. The receiver-writing methods called directly on a `let`
binding are in `immutable-method-call.md`.

Whether a parameter is written is stated by the callee's signature, not found by analysing its body, so a callee
that passes a `mutates` parameter on to another `mutates` parameter, directly, through a recursive or mutually recursive
call or through a `mutates self` method, has declared it itself, and a call that carries a `var` there needs no
other rule.

### A method writing its receiver

A receiver-writing method, whether the receiver is a container or a user type, is declared `mutates self`, and
is called on a `var`: `var acc = Accumulator.create(0)` followed by `acc.add(10)` runs whether `add` writes
`self.total`, writes the bare `total`, or pushes onto a container held in a field. A callee that does nothing but
call a receiver-writing method on its `mutates` parameter writes that parameter, and says so in its signature.

`self.total = self.total + value` and `total = total + value` are the same write in two spellings, and give the
same answer (`self-keyword.md`'s `self-with-params`, which runs at 42).

### A call through a function VALUE

A function type spells its `mutates` positions (`function(mutates IntArray)`), so `let f = grow` followed by
`f(a)` writes the `var` array `a` and a `let` there is `E2013`. A function that forwards a parameter to such a
value declares the position itself, so `apply(xs, f)` whose body is `f(xs)` takes `xs` as `mutates`.
A function value that keeps its argument takes it `consumes`, and the caller does not use the value after the
call (`pass-by-reference.md` pins the runs).

## Tests

<!-- test: let-array-to-mutating-param-ok -->
A `var` array may be passed to a `mutates` parameter the callee pushes onto, and the caller observes the push.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function grow(mutates dest IntArray)
	dest.push(9)
end 'grow'

function main() returns ExitCode
	var a = IntArray.create(0)
	grow(a)
	return try (try a.get(0) otherwise -1) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

<!-- test: var-array-to-mutating-param-ok -->
A `var` array may be passed to the same parameter, and the caller observes the push.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function grow(mutates dest IntArray)
	dest.push(9)
end 'grow'

function main() returns ExitCode
	var a = IntArray.create(0)
	grow(a)
	return try (try a.get(0) otherwise -1) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

<!-- test: read-only-param-let-array-ok -->
A parameter the callee only READS takes a `let` argument.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function total(d IntArray) returns Integer
	return d.count()
end 'total'

function main() returns ExitCode
	let a = IntArray.create(0)
	return try total(a) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: transitive-let-array-ok -->
The mutation is two calls away: `outer` writes nothing itself, but hands its `mutates` parameter to `inner`, which
pushes onto it, and the push reaches the caller's `var`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function inner(mutates d IntArray)
	d.push(7)
end 'inner'

function outer(mutates d IntArray)
	inner(d)
end 'outer'

function main() returns ExitCode
	var a = IntArray.create(0)
	outer(a)
	return try (try a.get(0) otherwise -1) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: let-to-field-writing-callee-ok -->
A callee writing a FIELD of its `mutates` parameter writes the caller's record.

```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

function bump(mutates b Box)
	b.n = 99
end 'bump'

function main() returns ExitCode
	var a = Box.create()
	bump(a)
	return try a.n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
99
```

<!-- test: transitive-let-field-write-ok -->
The field write is two calls away: `relay` writes nothing itself and hands its `mutates` parameter to `poke`, which
writes a field of it, and the write reaches the caller's record.

```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

function poke(mutates b Box)
	b.n = 99
end 'poke'

function relay(mutates b Box)
	poke(b)
end 'relay'

function main() returns ExitCode
	var a = Box.create()
	relay(a)
	return try a.n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
99
```

<!-- test: async-transitive-let-array-ok -->
The same mutation, one `async` further away: `outer` writes `d` whether the write runs before the await or after it.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function inner(mutates d IntArray) returns Integer
	Scheduler.yield()
	d.push(7)
	return d.count() as Integer
end 'inner'

function outer(mutates d IntArray) returns Integer
	let pending = async inner(d)
	return await pending
end 'outer'

function main() returns ExitCode
	var a = IntArray.create(0)
	return try outer(a) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: recursive-let-array-ok -->
A self-recursive callee passes its `mutates` parameter on to itself, and the write reaches the caller's `var`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function rec(mutates d IntArray, n Integer)
	if n <= 0 'base'
		d.push(5)
		return
	end 'base'
	rec(d, n: n - 1)
end 'rec'

function main() returns ExitCode
	var a = IntArray.create(0)
	rec(a, n: 3)
	return try (try a.get(0) otherwise -1) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: mutually-recursive-let-array-ok -->
`ping` and `pong` call each other; the write is inside `ping`'s base case.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function ping(mutates d IntArray, n Integer)
	if n <= 0 'base'
		d.push(4)
		return
	end 'base'
	pong(d, n: n - 1)
end 'ping'

function pong(mutates d IntArray, n Integer)
	ping(d, n: n)
end 'pong'

function main() returns ExitCode
	var a = IntArray.create(0)
	ping(a, n: 3)
	return try (try a.get(0) otherwise -1) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: mutually-recursive-var-array-ok -->
The same mutually recursive graph, called once more with a `var` argument, compiles and runs.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function ping(mutates d IntArray, n Integer)
	if n <= 0 'base'
		d.push(4)
		return
	end 'base'
	pong(d, n: n - 1)
end 'ping'

function pong(mutates d IntArray, n Integer)
	ping(d, n: n)
end 'pong'

function main() returns ExitCode
	var a = IntArray.create(0)
	ping(a, n: 3)
	return try (try a.get(0) otherwise -1) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: labelled-arg-to-mutating-param-ok -->
The `mutates` parameter is filled by a LABELLED argument, so the call must read the slotted position and
not the source order.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function grow(n Integer, mutates dest IntArray)
	dest.push(n)
end 'grow'

function main() returns ExitCode
	var a = IntArray.create(0)
	grow(1, dest: a)
	return try a.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: let-arg-at-unmutated-position-ok -->
Only a `mutates` position needs a `var`: `src` is read, so a `let` fills it while the `var` fills `dest`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function copyInto(src IntArray, mutates dest IntArray)
	dest.push(src.count() as Integer)
end 'copyInto'

function main() returns ExitCode
	let a = IntArray.create(0)
	var b = IntArray.create(0)
	copyInto(a, dest: b)
	return try b.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: let-arg-at-mutated-position-ok -->
The same two parameters with the roles swapped: now the `var` lands on the written one, and `b` is read.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function copyInto(mutates dest IntArray, src IntArray)
	dest.push(src.count() as Integer)
end 'copyInto'

function main() returns ExitCode
	var a = IntArray.create(0)
	let b = IntArray.create(0)
	copyInto(a, src: b)
	return try b.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: temporary-arg-to-mutating-param-ok -->
A `var` array handed to a `mutates` parameter is written freely, and the callee's result is used.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function grow(mutates d IntArray) returns Integer
	d.push(9)
	return d.count()
end 'grow'

function main() returns ExitCode
	var array = IntArray.create(0)
	return try grow(array) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: let-string-to-appending-param-error -->
A `let` cannot be passed to a `mutates` parameter, which would write the caller's binding; bind the value to
a `var`.

```maxon
typealias Integer = int(i64.min to i64.max)

function grow(mutates s String) returns Integer
	s = "{s}XY"
	return s.byteLength()
end 'grow'

function main() returns ExitCode
	let t = "ab"
	return try grow(t) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2013: specs/parameter-mutation/let-string-to-appending-param-error.maxon:11:18: 't' cannot be changed because 't' is a let; declare it with 'var'
```

<!-- test: var-string-to-appending-param-ok -->
A `var` String may be handed to the same helper.

```maxon
typealias Integer = int(i64.min to i64.max)

function grow(mutates s String) returns Integer
	s = "{s}XY"
	return s.byteLength()
end 'grow'

function main() returns ExitCode
	var t = "ab"
	return try grow(t) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: let-set-to-mutating-param-ok -->
A `Set` parameter obeys the same rule as an `Array`: `add`'s `s` is written through `s.insert(1)`, which writes the
RECEIVER, and the `var` Set handed to it takes the insert.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntSet = Set with Integer

function add(mutates s IntSet)
	s.insert(1)
end 'add'

function main() returns ExitCode
	var s = IntSet.create()
	add(s)
	return try s.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: var-set-to-mutating-param-ok -->
The same call with a second `var` Set writes it, and the caller observes the insert.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntSet = Set with Integer

function add(mutates s IntSet)
	s.insert(1)
end 'add'

function main() returns ExitCode
	var s = IntSet.create()
	add(s)
	return try s.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: let-to-callee-calling-a-self-writing-method-ok -->
The receiver-writing rule survives a frame: `bump` writes `self.n`, and `tick` does nothing but call it on
its `mutates` parameter, so `tick` writes `c`. The caller's `var` takes both bumps.

```maxon
typealias Tally = int(0 to 1000)

type Counter
	export var n as Tally

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function bump(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'bump'
end 'Counter'

function tick(mutates c Counter)
	c.bump()
end 'tick'

function main() returns ExitCode
	var c = Counter.create()
	tick(c)
	tick(c)
	return try c.n as ExitCode otherwise panic("c.n is not an exit code")
end 'main'
```
```exitcode
2
```

<!-- test: var-to-callee-calling-a-self-writing-method-ok -->
The same two calls, and the caller observes both bumps.

```maxon
typealias Tally = int(0 to 1000)

type Counter
	export var n as Tally

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function bump(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'bump'
end 'Counter'

function tick(mutates c Counter)
	c.bump()
end 'tick'

function main() returns ExitCode
	var c = Counter.create()
	tick(c)
	tick(c)
	return try c.n as ExitCode otherwise panic("c.n is not an exit code")
end 'main'
```
```exitcode
2
```

<!-- test: let-to-self-writing-method-on-a-field-ok -->
The receiver door one record down: `bump` writes its own `self`, and here its `self` is `h.inner`. The call
writes the record inside the `var` holder.

```maxon
typealias Tally = int(0 to 1000)

type Counter
	export var n as Tally

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function bump(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'bump'
end 'Counter'

type Holder
	export var inner as Counter

	static function create() returns Self
		return Self{inner: Counter.create()}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.inner.bump()
	return try h.inner.n as ExitCode otherwise panic("h.inner.n is not an exit code")
end 'main'
```
```exitcode
1
```

<!-- test: var-to-self-writing-method-on-a-field-ok -->
The same call on a second `var` holder writes the record inside it.

```maxon
typealias Tally = int(0 to 1000)

type Counter
	export var n as Tally

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function bump(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'bump'
end 'Counter'

type Holder
	export var inner as Counter

	static function create() returns Self
		return Self{inner: Counter.create()}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.inner.bump()
	return try h.inner.n as ExitCode otherwise panic("h.inner.n is not an exit code")
end 'main'
```
```exitcode
1
```

<!-- test: let-to-callee-calling-a-self-writing-method-on-a-field-ok -->
The same door one frame down: `nudge` writes nothing itself and only calls a self-writing method on a record
inside what it was handed, so it writes `t`, and the caller's `var` takes both bumps.

```maxon
typealias Tally = int(0 to 1000)

type Counter
	export var n as Tally

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function bump(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'bump'
end 'Counter'

type Holder
	export var inner as Counter

	static function create() returns Self
		return Self{inner: Counter.create()}
	end 'create'
end 'Holder'

function nudge(mutates t Holder)
	t.inner.bump()
end 'nudge'

function main() returns ExitCode
	var h = Holder.create()
	nudge(h)
	nudge(h)
	return try h.inner.n as ExitCode otherwise panic("h.inner.n is not an exit code")
end 'main'
```
```exitcode
2
```

<!-- test: var-to-callee-calling-a-self-writing-method-on-a-field-ok -->
The same two calls with a second `var` holder, and the caller observes both bumps.

```maxon
typealias Tally = int(0 to 1000)

type Counter
	export var n as Tally

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function bump(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'bump'
end 'Counter'

type Holder
	export var inner as Counter

	static function create() returns Self
		return Self{inner: Counter.create()}
	end 'create'
end 'Holder'

function nudge(mutates t Holder)
	t.inner.bump()
end 'nudge'

function main() returns ExitCode
	var h = Holder.create()
	nudge(h)
	nudge(h)
	return try h.inner.n as ExitCode otherwise panic("h.inner.n is not an exit code")
end 'main'
```
```exitcode
2
```

<!-- test: let-global-string-to-appending-param-error -->
A top-level `let` is a constant wherever it is read, so it cannot be handed to a `mutates` parameter.

```maxon
typealias Integer = int(i64.min to i64.max)

let GREETING = "hi"

function grow(mutates s String) returns Integer
	s = "{s}XY"
	return s.byteLength()
end 'grow'

function main() returns ExitCode
	return try grow(GREETING) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2013: specs/parameter-mutation/let-global-string-to-appending-param-error.maxon:12:18: 'GREETING' is a module-level let, so the 'mutates' parameter 's' cannot change it; bind a copy to a `var` and change that
```

<!-- test: let-global-array-to-reading-param-ok -->
A top-level `let` at a parameter the callee only reads stays legal: the refusal is per `mutates` position, so a
global argument is not refused for being a global.

```maxon
typealias Integer = int(i64.min to i64.max)

function size(s String) returns Integer
	return s.byteLength()
end 'size'

let GREETING = "hi"

function main() returns ExitCode
	return try size(GREETING) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: let-alias-of-parameter-to-mutating-param-ok -->
A `var` made from a clone of a parameter is a copy of its own, so the callee's push lands in the copy.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function grow(mutates d IntArray)
	d.push(3)
end 'grow'

function caller(p IntArray) returns Integer
	var a = p.clone()
	grow(a)
	return a.count()
end 'caller'

function main() returns ExitCode
	let v = IntArray.create(0)
	return try caller(v) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: var-alias-of-parameter-to-mutating-param-ok -->
A `var` clone of a parameter is writable, and the caller's `let` stays as it was.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function grow(mutates d IntArray)
	d.push(3)
end 'grow'

function caller(p IntArray) returns Integer
	var a = p.clone()
	grow(a)
	return a.count()
end 'caller'

function main() returns ExitCode
	let v = IntArray.create(0)
	return try caller(v) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: parameter-passed-on-to-mutating-param-ok -->
A `mutates` parameter may be passed on to another `mutates` parameter: the refusal happens at the OUTERMOST call, against
the binding that owns the value.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function inner(mutates d IntArray)
	d.push(7)
end 'inner'

function outer(mutates d IntArray) returns Integer
	inner(d)
	return d.count()
end 'outer'

function main() returns ExitCode
	var a = IntArray.create(0)
	return try outer(a) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: let-struct-to-self-mutating-method-ok -->
A method declared `mutates self` that writes its receiver's field runs on a `var` struct. This is the BARE
spelling; the `self.`-prefixed one is `self-keyword.md`'s `self-with-params`, and the two must mean the same thing.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create() returns Counter
		return Self{n: 0}
	end 'create'

	function bump(mutates self)
		n = try n + 1 otherwise panic("out of range")
	end 'bump'
end 'Counter'

function main() returns ExitCode
	var c = Counter.create()
	c.bump()
	return try c.n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: var-struct-to-self-mutating-method-ok -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create() returns Counter
		return Self{n: 0}
	end 'create'

	function bump(mutates self)
		n = try n + 1 otherwise panic("out of range")
	end 'bump'
end 'Counter'

function main() returns ExitCode
	var c = Counter.create()
	c.bump()
	return try c.n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: let-struct-to-transitive-self-mutating-method-ok -->
`bumpTwice` writes no field itself; it calls a sibling that does, passing `self` on, and a `var` receiver
takes both writes.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create() returns Counter
		return Self{n: 0}
	end 'create'

	function bump(mutates self)
		n = try n + 1 otherwise panic("out of range")
	end 'bump'

	function bumpTwice(mutates self)
		bump()
		bump()
	end 'bumpTwice'
end 'Counter'

function main() returns ExitCode
	var c = Counter.create()
	c.bumpTwice()
	return try c.n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: self-to-sibling-mutating-method-ok -->
`self` is a parameter, so a sibling call that passes it on is never refused: the caller's own binding is
where the rule applies.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create() returns Counter
		return Self{n: 0}
	end 'create'

	function bump(mutates self)
		n = try n + 1 otherwise panic("out of range")
	end 'bump'

	function bumpTwice(mutates self)
		bump()
		bump()
	end 'bumpTwice'
end 'Counter'

function main() returns ExitCode
	var c = Counter.create()
	c.bumpTwice()
	return try c.n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: let-struct-read-only-method-ok -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create() returns Counter
		return Self{n: 7}
	end 'create'

	function value() returns Integer
		return n
	end 'value'
end 'Counter'

function main() returns ExitCode
	let c = Counter.create()
	return try c.value() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: let-struct-with-array-field-to-mutating-method-ok -->
A method that pushes onto a container held in a self FIELD is the same ruling once more: writing the array
`self.items` points at takes a `mutates self` receiver, as writing `self.total` does.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Bag
	export var items as IntArray

	static function create() returns Bag
		return Self{items: IntArray.create(0)}
	end 'create'

	function add(mutates self, v Integer)
		items.push(v)
	end 'add'

	function size() returns Integer
		return items.count()
	end 'size'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.add(1)
	return try b.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: var-struct-with-array-field-to-mutating-method-ok -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Bag
	export var items as IntArray

	static function create() returns Bag
		return Self{items: IntArray.create(0)}
	end 'create'

	function add(mutates self, v Integer)
		items.push(v)
	end 'add'

	function size() returns Integer
		return items.count()
	end 'size'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.add(1)
	return try b.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: function-value-call-writes-a-let -->
A call through a function VALUE writes the record the `mutates` position names: `grow`
writes its parameter, so `f(a)` writes the `var` array `a`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function grow(mutates d IntArray)
	d.push(9)
end 'grow'

function main() returns ExitCode
	var a = IntArray.create(0)
	let f = grow
	f(a)
	return try a.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: function-value-call-writes-a-var -->
The same call with a second `var`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function grow(mutates d IntArray)
	d.push(9)
end 'grow'

function main() returns ExitCode
	var a = IntArray.create(0)
	let f = grow
	f(a)
	return try a.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: function-value-forwarded-through-a-parameter-writes-a-let -->
The function value arrives as a parameter, so `apply` names no callee at all: its `mutates` position is the value
type's, and `grow` writes it.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias Grower = function(mutates IntArray)

function grow(mutates d IntArray)
	d.push(9)
end 'grow'

function apply(g Grower, mutates d IntArray)
	g(d)
end 'apply'

function main() returns ExitCode
	var a = IntArray.create(0)
	apply(grow, d: a)
	return try a.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: function-value-call-of-an-unrelated-type-leaves-a-let-alone -->
Only the function type's own positions are `mutates`. `grow` writes its parameter, but it is not a `Sizer`, so
calling a `Sizer` through `apply` hands `a` to a reader and the `let` is accepted.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias Sizer = function(IntArray) returns Integer

function grow(mutates d IntArray)
	d.push(9)
end 'grow'

function size(d IntArray) returns Integer
	return d.count() as Integer
end 'size'

function apply(s Sizer, d IntArray) returns Integer
	return s(d)
end 'apply'

function main() returns ExitCode
	let a = IntArray.create(0)
	var b = IntArray.create(0)
	let g = grow
	g(b)
	let total = apply(size, d: a)
	return try (total + (b.count() as Integer)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```
<!-- test: error.a-function-value-call-that-keeps-its-argument-moves-it -->
The same judgement covers what a function value KEEPS: `shelve` stores its parameter in a `let` field, so the
call through `build`'s `Maker` keeps `v`. A kept value has one owner, so `v` is moved by the call and the
later push is refused.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Shelf
	export let items as IntArray

	static function create(consumes items IntArray) returns Self
		return Self{items: items}
	end 'create'
end 'Shelf'

typealias Maker = function(consumes IntArray) returns Shelf

function shelve(consumes d IntArray) returns Shelf
	return Shelf.create(d)
end 'shelve'

function build(m Maker, consumes d IntArray) returns Shelf
	return m(d)
end 'build'

function main() returns ExitCode
	var v = IntArray.create(0)
	v.push(1)
	let shelf = build(shelve, d: v)
	v.push(2)
	return try shelf.items.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:2: use of moved value 'v': its ownership moved to parameter 'd'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: function-value-call-keeps-an-argument-it-is-last-used-in -->
The same call when `v` is not read after it. The function value keeps its parameter, so `Maker` and
`shelve` declare it `consumes`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Shelf
	export let items as IntArray

	static function create(items IntArray) returns Self
		return Self{items: items.clone()}
	end 'create'
end 'Shelf'

typealias Maker = function(mutates IntArray) returns Shelf

function shelve(mutates d IntArray) returns Shelf
	return Shelf.create(d)
end 'shelve'

function build(m Maker, mutates d IntArray) returns Shelf
	return m(d)
end 'build'

function main() returns ExitCode
	var v = IntArray.create(0)
	v.push(1)
	let shelf = build(shelve, d: v)
	return try shelf.items.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: error.function-value-call-with-a-literal-container-is-refused -->
A call through a function VALUE may still not carry a LITERAL container: `a` is a `let` array literal, a
constant, and the call may write it, so the argument of the `mutates` position has to be a `var`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function grow(mutates d IntArray)
	d.push(9)
end 'grow'

function main() returns ExitCode
	let a = [1 as Integer]
	let f = grow
	f(a)
	return try a.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2013: <fragment>:13:4: 'a' cannot be changed because 'a' is a let; declare it with 'var'
```

<!-- test: function-value-call-with-a-let-array-to-a-read-only-callback-is-accepted -->
The same call through a value naming a callback that only reads is accepted.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function size(d IntArray) returns Count
	return d.count()
end 'size'

function main() returns ExitCode
	let a = [1 as Integer, 2 as Integer, 3 as Integer]
	let f = size
	return try f(a) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: function-value-call-with-a-let-map-to-a-read-only-callback-is-accepted -->
A `let` map literal is accepted by a read-only callback too.

```maxon
typealias CountMap = Map with (Count, Count)

function size(m CountMap) returns Count
	return m.count()
end 'size'

function main() returns ExitCode
	let m = [1 as Count: 10 as Count]
	let f = size
	return try f(m) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: function-value-call-with-a-let-record-to-a-read-only-callback-is-accepted -->
So is a `let` record.

```maxon
type Box
	export var n = 7 as Count

	static function create() returns Self
		return Self{n: 7}
	end 'create'
end 'Box'

function read(b Box) returns Count
	return b.n
end 'read'

function main() returns ExitCode
	let b = Box.create()
	let f = read
	return try f(b) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: function-value-call-with-a-let-record-to-a-writing-callback-is-accepted -->
A `var` record handed to a callback that writes one of its fields takes the write.

```maxon
type Box
	export var n = 7 as Count

	static function create() returns Self
		return Self{n: 7}
	end 'create'
end 'Box'

function bump(mutates b Box)
	b.n = 99
end 'bump'

function main() returns ExitCode
	var b = Box.create()
	let f = bump
	f(b)
	return try b.n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
99
```

<!-- test: a-closure-literal-callee-that-writes-its-parameter-accepts-a-var -->
A closure literal is the exact callee, and its body's write lands in the `var` array.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function growAndCount(mutates d IntArray) returns Count
	d.push(9)
	return d.count()
end 'growAndCount'

function main() returns ExitCode
	var a = IntArray.create(0)
	let f = function(mutates d IntArray) gives growAndCount(d)
	return try f(a) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: a-callback-parameter-that-may-write-accepts-a-let-handed-through-the-caller -->
`apply` forwards its array to a callback whose type has a `mutates` position, so `apply` has one too, and a `var`
handed to `apply` takes the write.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias Mutator = function(mutates IntArray)

function grow(mutates d IntArray)
	d.push(9)
end 'grow'

function apply(mutates xs IntArray, f Mutator)
	f(xs)
end 'apply'

function main() returns ExitCode
	var a = IntArray.create(0)
	let g = grow
	apply(a, f: g)
	return try a.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: a-callback-parameter-whose-candidates-only-read-accepts-a-let -->
When the callback's type has no `mutates` position, the `let` is accepted.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias Reader = function(IntArray) returns Count

function look(d IntArray) returns Count
	return d.count()
end 'look'

function apply(xs IntArray, f Reader) returns Count
	return f(xs)
end 'apply'

function main() returns ExitCode
	let a = IntArray.create(0)
	let g = look
	_ = apply(a, f: g)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-higher-order-call-is-written-through-two-levels -->
The write is carried through a second forwarding function, and lands in the `var` array.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias Mutator = function(mutates IntArray)

function grow(mutates d IntArray)
	d.push(9)
end 'grow'

function apply(mutates xs IntArray, f Mutator)
	f(xs)
end 'apply'

function relay(mutates ys IntArray, g Mutator)
	apply(ys, f: g)
end 'relay'

function main() returns ExitCode
	var a = IntArray.create(0)
	let w = grow
	relay(a, g: w)
	return try a.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: var-self-field-passed-to-mutating-param-ok -->
A `var` field is writable BOTH ways: as a method receiver (`items.push(v)`) and as an ARGUMENT handed to a
callee that writes it (`grow(items)`). They are one question about one field, answered one way.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function grow(mutates d IntArray)
	d.push(9)
end 'grow'

type Bag
	export var items as IntArray

	static function create() returns Bag
		return Self{items: IntArray.create(0)}
	end 'create'

	function add(mutates self, v Integer)
		items.push(v)
		grow(items)
	end 'add'

	function size() returns Integer
		return items.count()
	end 'size'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.add(1)
	return try b.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: let-self-field-passed-to-mutating-param-ok -->
The same pair from a second method: a `var` field handed to a callee that writes it, in a method that declares
`mutates self`. The receiver half of this (`items.push(v)`) is `immutable-method-call.md`'s
`push-on-let-self-field-array`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function grow(mutates d IntArray)
	d.push(9)
end 'grow'

type Bag
	export var items as IntArray

	static function create() returns Bag
		return Self{items: IntArray.create(0)}
	end 'create'

	function add(mutates self)
		grow(items)
	end 'add'

	function size() returns Integer
		return items.count()
	end 'size'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.add()
	return try b.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: a-returned-string-bound-to-a-var-is-a-copy-the-callee-writes-nothing-through -->
A `String` a callee returns is a value of its own, so the `var` made from `pass(p)` is the callee's own string:
`tag` extends the copy and writes nothing through `p`. The same shape over an array is
`a-returned-array-bound-to-a-var-is-a-copy-the-callee-writes-nothing-through`.

```maxon
function pass(s String) returns String
	return s.clone()
end 'pass'

function tag(p String)
	var x = pass(p)
	x = "{x} TAGGED"
	print("{x}\n")
end 'tag'

function main() returns ExitCode
	let n = 7
	let a = "lit{n}"
	tag(a)
	print("{a}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
lit7 TAGGED
lit7
```

<!-- test: a-returned-array-bound-to-a-var-is-a-copy-the-callee-writes-nothing-through -->
An array a callee returns is a value of its own, so the `var` made from `pass(p)` is the callee's own array:
`tag` pushes onto the copy and writes nothing through `p`. The same shape over a `String` is
`a-returned-string-bound-to-a-var-is-a-copy-the-callee-writes-nothing-through`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function pass(s IntArray) returns IntArray
	return s.clone()
end 'pass'

function tag(p IntArray)
	var x = pass(p)
	x.push(9)
end 'tag'

function main() returns ExitCode
	let a = IntArray.create(0)
	tag(a)
	return try a.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: error.a-var-bound-to-a-borrowed-parameter-is-refused -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Blk
	export var id as Integer

	static function create(id Integer) returns Blk
		return Blk{id: id}
	end 'create'
end 'Blk'

function retarget(block Blk, id Integer)
	var target = block
	target.id = id
end 'retarget'

function main() returns ExitCode
	let a = Blk.create(1)
	retarget(a, id: 5)
	return try a.id as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:13:15: 'block' is borrowed, not owned, so it cannot be moved into variable 'target'; use 'block.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-var-bound-to-a-mutates-parameter-is-refused -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Blk
	export var id as Integer

	static function create(id Integer) returns Blk
		return Blk{id: id}
	end 'create'
end 'Blk'

function retarget(mutates block Blk, id Integer)
	var target = block
	target.id = id
end 'retarget'

function main() returns ExitCode
	var a = Blk.create(1)
	retarget(a, id: 5)
	return try a.id as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:13:15: 'block' is borrowed, not owned, so it cannot be moved into variable 'target'; use 'block.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-var-bound-to-a-field-of-a-borrowed-parameter-is-refused -->
A `var` made from a field of a parameter would name a record inside the caller's, so the binding is
refused: the field is borrowed, not owned.

```maxon
typealias Integer = int(i64.min to i64.max)

type Blk
	export var id as Integer

	static function create(id Integer) returns Blk
		return Blk{id: id}
	end 'create'
end 'Blk'

type Outer
	export var inner as Blk

	static function create(id Integer) returns Outer
		return Outer{inner: Blk.create(id)}
	end 'create'
end 'Outer'

function retargetInner(outer Outer, id Integer)
	var target = outer.inner
	target.id = id
end 'retargetInner'

function main() returns ExitCode
	let o = Outer.create(2)
	retargetInner(o, id: 6)
	return try o.inner.id as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:21:21: 'outer.inner' is borrowed, not owned, so it cannot be moved into variable 'target'; use 'outer.inner.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-var-bound-to-a-field-of-a-mutates-parameter-is-refused -->
The same binding from a `mutates` parameter, with a `var` argument, is refused as well: a `mutates`
parameter lends its field and does not give it away.

```maxon
typealias Integer = int(i64.min to i64.max)

type Blk
	export var id as Integer

	static function create(id Integer) returns Blk
		return Blk{id: id}
	end 'create'
end 'Blk'

type Outer
	export var inner as Blk

	static function create(id Integer) returns Outer
		return Outer{inner: Blk.create(id)}
	end 'create'
end 'Outer'

function retargetInner(mutates outer Outer, id Integer)
	var target = outer.inner
	target.id = id
end 'retargetInner'

function main() returns ExitCode
	var o = Outer.create(2)
	retargetInner(o, id: 6)
	return try o.inner.id as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:21:21: 'outer.inner' is borrowed, not owned, so it cannot be moved into variable 'target'; use 'outer.inner.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-var-bound-to-either-of-two-parameters-is-refused -->
A `var` that is one parameter or the other would write whichever it is, so each of the two operands is
refused: both are borrowed, not owned.

```maxon
typealias Integer = int(i64.min to i64.max)

type Blk
	export var id as Integer

	static function create(id Integer) returns Blk
		return Blk{id: id}
	end 'create'
end 'Blk'

function retargetEither(first Blk, second Blk, which bool, id Integer)
	var target = first if which else second
	target.id = id
end 'retargetEither'

function main() returns ExitCode
	let c = Blk.create(4)
	let b = Blk.create(3)
	retargetEither(c, second: b, which: false, id: 7)
	return try b.id as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:13:15: 'first' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'first.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:13:35: 'second' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'second.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-var-bound-to-either-of-two-mutates-parameters-is-refused -->
The same merge over `mutates` parameters, with `var` arguments, is refused too.

```maxon
typealias Integer = int(i64.min to i64.max)

type Blk
	export var id as Integer

	static function create(id Integer) returns Blk
		return Blk{id: id}
	end 'create'
end 'Blk'

function retargetEither(mutates first Blk, mutates second Blk, which bool, id Integer)
	var target = first if which else second
	target.id = id
end 'retargetEither'

function main() returns ExitCode
	var c = Blk.create(4)
	var b = Blk.create(3)
	retargetEither(c, second: b, which: false, id: 7)
	return try b.id as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:13:15: 'first' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'first.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:13:35: 'second' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'second.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-array-in-parentheses-to-mutating-param-ok -->
Parentheses around the argument change nothing: `grow((g))` hands `g` to the parameter the callee pushes onto, as `grow(g)` does.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function grow(mutates dest IntArray)
	dest.push(9)
end 'grow'

function main() returns ExitCode
	var g = IntArray.create(0)
	grow((g))
	return try (try g.get(0) otherwise -1) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

<!-- test: let-to-callee-appending-to-a-string-field-ok -->
`nudge` extends a `String` field of its `mutates` parameter, which writes the parameter's record, and a `var`
handed to it takes the write.

```maxon
type Holder
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Holder'

function nudge(mutates t Holder)
	t.name = "{t.name}XY"
end 'nudge'

function main() returns ExitCode
	var h = Holder.create("ab")
	nudge(h)
	print("{h.name}\n")
	return 0
end 'main'
```
```stdout
abXY
```
```exitcode
0
```

<!-- test: let-to-callee-passing-a-string-field-to-an-appending-param-ok -->
`nudge` hands a `String` field of its `mutates` parameter to `grow`, which extends its parameter, so the field is passed
by reference and `nudge` writes `t`; a `var` handed to it takes the write.

```maxon
type Holder
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Holder'

function grow(mutates s String)
	s = "{s}XY"
end 'grow'

function nudge(mutates t Holder)
	grow(t.name)
end 'nudge'

function main() returns ExitCode
	var h = Holder.create("ab")
	nudge(h)
	print("{h.name}\n")
	return 0
end 'main'
```
```stdout
abXY
```
```exitcode
0
```

<!-- test: error.a-let-literal-array-is-refused-at-a-mutating-param -->
A `let` bound to an array literal is a constant, so a callee that pushes onto its `mutates` parameter is
refused at the call.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function grow(mutates d IntArray)
	d.push(9)
end 'grow'

function main() returns ExitCode
	let a = [1 as Integer]
	grow(a)
	return try a.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2013: <fragment>:12:7: 'a' cannot be changed because 'a' is a let; declare it with 'var'
```
