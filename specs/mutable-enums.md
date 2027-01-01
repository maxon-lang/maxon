---
feature: mutable-enums
status: experimental
keywords: [enum, mutable, associated values, match, write-through]
category: type-system
---

# Writing through a payload binding

## Documentation

A match binding of a payload that lacks `mutates` is a read-only place whatever the scrutinee is: a `var` or `let` local, a union-typed parameter, a union constructed at the `match` or the result of a call. Assigning to it is `E2013`, and so is writing a field of a payload record through it, calling a `mutates self` method on it, or passing it to a `mutates` parameter. Where the subject is a place the function may change, `mutates` before the name lends the payload to be changed in place (the spec of `match-mutates`).

## Tests

## Tests

<!-- test: error.assign-to-let-enum-binding -->
Error: assigning to a match binding when the enum variable is `let`.
```maxon
typealias Integer = int(i64.min to i64.max)

union Box
	empty
	full(value Integer)
end 'Box'

function main() returns ExitCode
	let b = Box.full(10)
	match b 'bad'
		full(value) then value = 42
		empty then return 0
	end 'bad'
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/mutable-enums/error.assign-to-let-enum-binding.maxon:12:20: 'value' is a let and cannot be reassigned
```

<!-- test: error.a-field-of-a-payload-of-a-union-parameter-is-not-written-through-its-binding -->
A union-typed parameter's payload binding is a read-only place: writing a field of the record it names, `c.n = ...`, is refused (E2013), because the binding borrows part of the match subject.
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

union Slot
	empty
	holding(c Counter)
end 'Slot'

function bump(s Slot)
	match s 'step'
		holding(c) then c.n = try c.n + 32 otherwise panic("out of range")
		empty then return
	end 'step'
end 'bump'

function main() returns ExitCode
	let s = Slot.holding(Counter.create(10))
	bump(s)
	match s 'read'
		holding(c) then return try c.n as ExitCode otherwise panic("out of range")
		empty then return 0
	end 'read'
end 'main'
```
```maxoncstderr
error E2013: <fragment>:19:19: 'c' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = c.clone()', or change the subject itself instead of a binding of it
```

<!-- test: error.a-payload-of-a-union-parameter-is-not-handed-to-a-writing-callee -->
The payload of a union held by a parameter cannot be handed to a callee that writes it: the binding is read-only, so passing it to a `mutates` parameter is refused (E2013).
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

union Slot
	empty
	holding(c Counter)
end 'Slot'

function raise(mutates c Counter)
	c.n = try c.n + 32 otherwise panic("out of range")
end 'raise'

function bump(s Slot)
	match s 'step'
		holding(c) then raise(c)
		empty then return
	end 'step'
end 'bump'

function main() returns ExitCode
	let s = Slot.holding(Counter.create(10))
	bump(s)
	match s 'read'
		holding(c) then return try c.n as ExitCode otherwise panic("out of range")
		empty then return 0
	end 'read'
end 'main'
```
```maxoncstderr
error E2013: <fragment>:23:25: 'c' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = c.clone()', or change the subject itself instead of a binding of it
```

<!-- test: error.a-payload-of-a-temporary-union-is-not-handed-to-a-writing-callee -->
A union constructed at the `match` is a temporary, and its payload binding is still read-only: handing it to a callee that writes it is refused (E2013).
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

union Slot
	empty
	holding(c Counter)
end 'Slot'

function raiseAndRead(mutates c Counter) returns Integer
	c.n = try c.n + 32 otherwise panic("out of range")
	return c.n
end 'raiseAndRead'

function main() returns ExitCode
	match Slot.holding(Counter.create(10)) 'step'
		holding(c) then return try raiseAndRead(c) as ExitCode otherwise panic("out of range")
		empty then return 0
	end 'step'
end 'main'
```
```maxoncstderr
error E2013: <fragment>:24:43: 'c' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = c.clone()', or change the subject itself instead of a binding of it
```

<!-- test: error.a-payload-of-a-let-union-is-not-handed-to-a-writing-callee -->
The payload of a union held by a `let` is not written by a callee either: a match binding is a read-only place whatever the scrutinee is, so passing it to a `mutates` parameter is refused (E2013).
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

union Slot
	empty
	holding(c Counter)
end 'Slot'

function raise(mutates c Counter)
	c.n = try c.n + 32 otherwise panic("out of range")
end 'raise'

function makeSlot() returns Slot
	return Slot.holding(Counter.create(10))
end 'makeSlot'

function main() returns ExitCode
	let s = makeSlot()
	match s 'step'
		holding(c) then raise(c)
		empty then return 0
	end 'step'
	match s 'read'
		holding(c) then return try c.n as ExitCode otherwise panic("out of range")
		empty then return 0
	end 'read'
end 'main'
```
```maxoncstderr
error E2013: <fragment>:28:25: 'c' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = c.clone()', or change the subject itself instead of a binding of it
```

<!-- test: a-freshly-built-scalar-payload-union-passed-to-a-let-field-keeper-is-sole -->
A union whose payload is a scalar is stored in a `let` field of a holder: `Holder.create` keeps a clone of the union it is given. A union built in the argument itself is stored, and both holders are kept: the count is 2.

```maxon
typealias Integer = int(i64.min to i64.max)

union Settle
	moved
	someMoved(count Integer)
	unmoved
end 'Settle'

type Holder
	export let settle as Settle

	static function create(settle Settle) returns Self
		return Self{settle: settle.clone()}
	end 'create'
end 'Holder'

typealias HolderArray = Array with Holder

type Registry
	export var held as HolderArray

	static function create() returns Self
		return Self{held: HolderArray.create(0)}
	end 'create'

	function keep(mutates self, settle Settle)
		self.held.push(Holder.create(settle))
	end 'keep'

	function run(mutates self, count Integer)
		self.keep(Settle.someMoved(count))
		self.keep(Settle.moved)
	end 'run'
end 'Registry'

function main() returns ExitCode
	var registry = Registry.create()
	registry.run(3)
	return try registry.held.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: a-scalar-payload-union-var-at-its-last-use-passed-to-a-let-field-keeper-is-sole -->
A union bound to a local whose last use is the call is stored in the `let` field of the holder: the count is 1.

```maxon
typealias Integer = int(i64.min to i64.max)

union Settle
	moved
	someMoved(count Integer)
	unmoved
end 'Settle'

type Holder
	export let settle as Settle

	static function create(settle Settle) returns Self
		return Self{settle: settle.clone()}
	end 'create'
end 'Holder'

typealias HolderArray = Array with Holder

type Registry
	export var held as HolderArray

	static function create() returns Self
		return Self{held: HolderArray.create(0)}
	end 'create'

	function keep(mutates self, settle Settle)
		self.held.push(Holder.create(settle))
	end 'keep'

	function run(mutates self, count Integer)
		let settle = Settle.someMoved(count)
		self.keep(settle)
	end 'run'
end 'Registry'

function main() returns ExitCode
	var registry = Registry.create()
	registry.run(3)
	return try registry.held.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: a-scalar-payload-union-var-read-after-the-call-is-kept-too -->
A union the program passes twice is stored in a `let` field of each holder, which keeps a clone: both pushes succeed and the count is 2.

```maxon
typealias Integer = int(i64.min to i64.max)

union Settle
	moved
	someMoved(count Integer)
	unmoved
end 'Settle'

type Holder
	export let settle as Settle

	static function create(settle Settle) returns Self
		return Self{settle: settle.clone()}
	end 'create'
end 'Holder'

typealias HolderArray = Array with Holder

type Registry
	export var held as HolderArray

	static function create() returns Self
		return Self{held: HolderArray.create(0)}
	end 'create'

	function keep(mutates self, settle Settle)
		self.held.push(Holder.create(settle))
	end 'keep'

	function run(mutates self, count Integer)
		let settle = Settle.someMoved(count)
		self.keep(settle)
		self.keep(settle)
	end 'run'
end 'Registry'

function main() returns ExitCode
	var registry = Registry.create()
	registry.run(3)
	return try registry.held.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: a-scalar-payload-union-also-stored-elsewhere-is-kept-too -->
A union cloned into a collection before the call is also stored in the `let` field of the holder, and clearing the collection afterwards leaves the holder's union in place: the count is 1.

```maxon
typealias Integer = int(i64.min to i64.max)

union Settle
	moved
	someMoved(count Integer)
	unmoved
end 'Settle'

// lint: accept W3001, clearing the spare array must release its copy of the wide union
typealias SettleArray = Array with Settle

type Holder
	export let settle as Settle

	static function create(settle Settle) returns Self
		return Self{settle: settle.clone()}
	end 'create'
end 'Holder'

typealias HolderArray = Array with Holder

type Registry
	export var held as HolderArray

	static function create() returns Self
		return Self{held: HolderArray.create(0)}
	end 'create'

	function keep(mutates self, settle Settle)
		self.held.push(Holder.create(settle))
	end 'keep'

	function run(mutates self, count Integer)
		let settle = Settle.someMoved(count)
		var spare = SettleArray.create(0)
		spare.push(settle.clone())
		self.keep(settle)
		spare.clear()
	end 'run'
end 'Registry'

function main() returns ExitCode
	var registry = Registry.create()
	registry.run(3)
	return try registry.held.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: error.a-var-union-from-a-call-has-no-writable-payload-binding -->
A `var` holding a call's result gives no writable payload binding without `mutates` either: calling a `mutates self` method on the binding is refused (E2013), the same as for a union constructed in place.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	function raise(mutates self)
		self.n = try self.n + 32 otherwise panic("out of range")
	end 'raise'
end 'Counter'

union Slot
	empty
	holding(c Counter)
end 'Slot'

function makeSlot() returns Slot
	return Slot.holding(Counter.create(10))
end 'makeSlot'

function main() returns ExitCode
	var s = makeSlot()
	var seen = 0 as Integer
	match s 'step'
		holding(c) then c.raise()
		empty then seen = 1
	end 'step'
	match s 'read'
		holding(c) then return try (c.n + seen) as ExitCode otherwise panic("out of range")
		empty then return 0
	end 'read'
end 'main'
```
```maxoncstderr
error E2013: specs/mutable-enums/error.a-var-union-from-a-call-has-no-writable-payload-binding.maxon:29:19: 'c' cannot be changed because 'c' is bound without 'mutates', which only reads the payload; write 'mutates c' in the pattern to change the payload in place
```

<!-- test: error.a-let-union-from-a-call-has-no-writable-payload-binding -->
The twin: the same call result bound by a `let` gives a payload binding that is read-only, and calling a `mutates self` method on it is refused (E2013).

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	function raise(mutates self)
		self.n = try self.n + 32 otherwise panic("out of range")
	end 'raise'
end 'Counter'

union Slot
	empty
	holding(c Counter)
end 'Slot'

function makeSlot() returns Slot
	return Slot.holding(Counter.create(10))
end 'makeSlot'

function main() returns ExitCode
	let s = makeSlot()
	var seen = 0 as Integer
	match s 'step'
		holding(c) then c.raise()
		empty then seen = 1
	end 'step'
	match s 'read'
		holding(c) then return try (c.n + seen) as ExitCode otherwise panic("out of range")
		empty then return 0
	end 'read'
end 'main'
```
```maxoncstderr
error E2013: <fragment>:29:19: 'c' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = c.clone()', or change the subject itself instead of a binding of it
```
