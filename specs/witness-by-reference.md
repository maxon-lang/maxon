---
feature: witness-by-reference
keywords: [witness, interface, dispatch, mutable, param, cell, existential, where]
category: memory-safety
---
# Witness Dispatch Passes a `mutable` Parameter by Reference

## Documentation

A parameter declared `mutable` is passed as the address of a cell rather than as a value
(`pass-by-reference.md`), and a function type spells the marker position by position
(`function(mutable Wide)`). A call through an interface follows the same rule. The callee is not known
at the call — the shared body of a type constrained with `where T is Bumper`, or a value held at the
interface `Bumper`, reaches its method through a witness table — so the convention belongs to the
REQUIREMENT: a position of `Bumper.bump` is passed as the argument's own storage when the requirement
declares it `mutable`, and every conformer's `bump` declares the position `mutable` too. A conformer whose
marker differs from the requirement's does not conform.

A conformer that declares such a position and only reads it leaves the caller's variable unchanged. A direct
call to a conformer, which names its callee, passes exactly what that callee declares.

The caller's `var` is updated by the call. A `let` handed to such a position is refused with the same
diagnostic a direct call earns, and a narrow variable handed to a position whose declared alias is wider is
range-checked when the call returns.

## Tests

<!-- test: witness-by-reference.a-writing-conformer-updates-the-callers-var -->
`self.item.bump(x)` dispatches through the witness of `Doubler`, whose `bump` reassigns its parameter, so the
shared body of `Holder.run` hands over `x`'s cell and the write reaches `x`.
```maxon
typealias Wide = int(0 to 100)

interface Bumper
	function bump(mutates n Wide)
end 'Bumper'

type Doubler implements Bumper
	export let seed as Wide

	static function create(seed Wide) returns Self
		return Self{seed: seed}
	end 'create'

	function bump(mutates n Wide)
		n = 50
	end 'bump'
end 'Doubler'

type Holder uses T where T implements Bumper
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run()
		var x = 3 as Wide
		self.item.bump(x)
		print("{x}\n")
	end 'run'
end 'Holder'

typealias DoublerHolder = Holder with Doubler

function main() returns ExitCode
	let h = DoublerHolder.create(Doubler.create(1))
	h.run()
	return 0
end 'main'
```
```stdout
50
```
```exitcode
0
```

<!-- test: witness-by-reference.a-reading-conformer-is-reached-through-an-adapter -->
One requirement, two conformers: `Doubler.bump` writes its parameter and `Reader.bump` only reads it. The
requirement declares the position `mutable`, so both conformers declare it `mutable` and receive the
caller's storage, and the caller's variable is unchanged by the reader.
```maxon
typealias Wide = int(0 to 100)

interface Bumper
	function bump(mutates n Wide)
end 'Bumper'

type Doubler implements Bumper
	export let seed as Wide

	static function create(seed Wide) returns Self
		return Self{seed: seed}
	end 'create'

	function bump(mutates n Wide)
		n = 50
	end 'bump'
end 'Doubler'

type Reader implements Bumper
	export let seed as Wide

	static function create(seed Wide) returns Self
		return Self{seed: seed}
	end 'create'

	function bump(mutates n Wide)
		print("read {n}\n")
	end 'bump'
end 'Reader'

type Holder uses T where T implements Bumper
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run()
		var x = 3 as Wide
		self.item.bump(x)
		print("{x}\n")
	end 'run'
end 'Holder'

typealias DoublerHolder = Holder with Doubler

typealias ReaderHolder = Holder with Reader

function main() returns ExitCode
	let d = DoublerHolder.create(Doubler.create(1))
	let r = ReaderHolder.create(Reader.create(1))
	r.run()
	d.run()
	return 0
end 'main'
```
```stdout
read 3
3
50
```
```exitcode
0
```

<!-- test: witness-by-reference.a-direct-call-to-the-conformer-is-unchanged -->
The same conformers called by name, beside the dispatch through the witness.
```maxon
typealias Wide = int(0 to 100)

interface Bumper
	function bump(mutates n Wide)
end 'Bumper'

type Doubler implements Bumper
	export let seed as Wide

	static function create(seed Wide) returns Self
		return Self{seed: seed}
	end 'create'

	function bump(mutates n Wide)
		n = 50
	end 'bump'
end 'Doubler'

type Reader implements Bumper
	export let seed as Wide

	static function create(seed Wide) returns Self
		return Self{seed: seed}
	end 'create'

	function bump(mutates n Wide)
		print("read {n}\n")
	end 'bump'
end 'Reader'

type Holder uses T where T implements Bumper
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run(x Wide)
		var y = x
		self.item.bump(y)
		print("{y}\n")
	end 'run'
end 'Holder'

typealias DoublerHolder = Holder with Doubler

function main() returns ExitCode
	var a = 3 as Wide
	Doubler.create(1).bump(a)
	print("{a}\n")
	var b = 4 as Wide
	Reader.create(1).bump(b)
	print("{b}\n")
	DoublerHolder.create(Doubler.create(1)).run(5)
	return 0
end 'main'
```
```stdout
50
read 4
4
50
```
```exitcode
0
```

<!-- test: witness-by-reference.a-position-forwarded-to-a-writer-is-a-cell -->
A conformer that hands its `mutable` parameter on to a function that reassigns it writes the position too.
```maxon
typealias Wide = int(0 to 100)

interface Bumper
	function bump(mutates n Wide)
end 'Bumper'

function reset(mutates n Wide)
	n = 7
end 'reset'

type Forwarder implements Bumper
	export let seed as Wide

	static function create(seed Wide) returns Self
		return Self{seed: seed}
	end 'create'

	function bump(mutates n Wide)
		reset(n)
	end 'bump'
end 'Forwarder'

type Holder uses T where T implements Bumper
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run()
		var x = 3 as Wide
		self.item.bump(x)
		print("{x}\n")
	end 'run'
end 'Holder'

typealias ForwarderHolder = Holder with Forwarder

function main() returns ExitCode
	ForwarderHolder.create(Forwarder.create(1)).run()
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: witness-by-reference.a-throwing-requirement-passes-the-cell -->
The throwing form of the dispatch passes the cell exactly as the plain one does.
```maxon
typealias Wide = int(0 to 100)

enum BumpError implements Error
	refused
end 'BumpError'

interface Bumper
	function bump(mutates n Wide) throws BumpError
end 'Bumper'

type Doubler implements Bumper
	export let seed as Wide

	static function create(seed Wide) returns Self
		return Self{seed: seed}
	end 'create'

	function bump(mutates n Wide) throws BumpError
		n = 50
		if n > 60 'never'
			throw BumpError.refused
		end 'never'
	end 'bump'
end 'Doubler'

type Holder uses T where T implements Bumper
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run() throws BumpError
		var x = 3 as Wide
		try self.item.bump(x)
		print("{x}\n")
	end 'run'
end 'Holder'

typealias DoublerHolder = Holder with Doubler

function main() returns ExitCode
	let h = DoublerHolder.create(Doubler.create(1))
	try h.run() otherwise return 1
	return 0
end 'main'
```
```stdout
50
```
```exitcode
0
```

<!-- test: witness-by-reference.an-existential-receiver-passes-the-cell -->
A value held at the interface dispatches through the witness its fat pointer carries, and follows the same rule.
```maxon
typealias Wide = int(0 to 100)

interface Bumper
	function bump(mutates n Wide)
end 'Bumper'

type Doubler implements Bumper
	export let seed as Wide

	static function create(seed Wide) returns Self
		return Self{seed: seed}
	end 'create'

	function bump(mutates n Wide)
		n = 50
	end 'bump'
end 'Doubler'

function bumpThrough(b Bumper)
	var x = 3 as Wide
	b.bump(x)
	print("{x}\n")
end 'bumpThrough'

function main() returns ExitCode
	bumpThrough(Doubler.create(1))
	return 0
end 'main'
```
```stdout
50
```
```exitcode
0
```

<!-- test: witness-by-reference.a-field-at-a-written-position-is-updated -->
A field of the shared body's own receiver is storage with an address, and the dispatch writes it.
```maxon
typealias Wide = int(0 to 100)

interface Bumper
	function bump(mutates n Wide)
end 'Bumper'

type Doubler implements Bumper
	export let seed as Wide

	static function create(seed Wide) returns Self
		return Self{seed: seed}
	end 'create'

	function bump(mutates n Wide)
		n = 50
	end 'bump'
end 'Doubler'

type Holder uses T where T implements Bumper
	export var item as T
	export var level as Wide

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone(), level: 3}
	end 'create'

	function run(mutates self, helper T)
		helper.bump(self.level)
		print("{self.level}\n")
	end 'run'
end 'Holder'

typealias DoublerHolder = Holder with Doubler

function main() returns ExitCode
	var h = DoublerHolder.create(Doubler.create(1))
	h.run(Doubler.create(2))
	return 0
end 'main'
```
```stdout
50
```
```exitcode
0
```

<!-- test: witness-by-reference.error.a-narrow-var-at-a-wider-requirement-formal-is-refused-at-the-call -->
The declared alias of the requirement's position is `Wide`; the variable is `Narrow`, and a conformer may write any `Wide` through the position, so the call is refused.
```maxon
typealias Wide = int(0 to 100)

typealias Narrow = int(0 to 10) implements Wide

interface Bumper
	function bump(mutates n Wide)
end 'Bumper'

type Doubler implements Bumper
	export let seed as Wide

	static function create(seed Wide) returns Self
		return Self{seed: seed}
	end 'create'

	function bump(mutates n Wide)
		n = 50
	end 'bump'
end 'Doubler'

type Holder uses T where T implements Bumper
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run()
		var x = 3 as Narrow
		self.item.bump(x)
		print("{x}\n")
	end 'run'
end 'Holder'

typealias DoublerHolder = Holder with Doubler

function main() returns ExitCode
	let h = DoublerHolder.create(Doubler.create(1))
	h.run()
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/witness-by-reference/witness-by-reference.error.a-narrow-var-at-a-wider-requirement-formal-is-refused-at-the-call.maxon:31:13: argument type mismatch for 'n': expected 'Wide', got 'Narrow': the callee may write any 'Wide' through a by-reference parameter, which a 'Narrow' variable cannot hold. Declare the variable or field it names as Wide, or pass a Wide local
```

<!-- test: witness-by-reference.a-narrow-var-written-within-its-range-needs-no-adapter-check -->
A conformer whose parameter is the variable's own alias writes only values that alias admits.
```maxon
typealias Wide = int(0 to 100)

typealias Narrow = int(0 to 10) implements Wide

interface Bumper
	function bump(mutates n Narrow)
end 'Bumper'

type Settler implements Bumper
	export let seed as Wide

	static function create(seed Wide) returns Self
		return Self{seed: seed}
	end 'create'

	function bump(mutates n Narrow)
		n = 7
	end 'bump'
end 'Settler'

type Holder uses T where T implements Bumper
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run()
		var x = 3 as Narrow
		self.item.bump(x)
		print("{x}\n")
	end 'run'
end 'Holder'

typealias SettlerHolder = Holder with Settler

function main() returns ExitCode
	let h = SettlerHolder.create(Settler.create(1))
	h.run()
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: witness-by-reference.error.a-let-at-a-written-position-is-refused -->
A `let` handed to a position some conformer writes is refused, as it is at a direct call.
```maxon
typealias Wide = int(0 to 100)

interface Bumper
	function bump(mutates n Wide)
end 'Bumper'

type Doubler implements Bumper
	export let seed as Wide

	static function create(seed Wide) returns Self
		return Self{seed: seed}
	end 'create'

	function bump(mutates n Wide)
		n = 50
	end 'bump'
end 'Doubler'

type Holder uses T where T implements Bumper
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run()
		let x = 3 as Wide
		self.item.bump(x)
		print("{x}\n")
	end 'run'
end 'Holder'

typealias DoublerHolder = Holder with Doubler

function main() returns ExitCode
	let h = DoublerHolder.create(Doubler.create(1))
	h.run()
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/witness-by-reference/witness-by-reference.error.a-let-at-a-written-position-is-refused.maxon:29:18: 'x' cannot be changed because 'x' is a let; declare it with 'var'
```

<!-- test: witness-by-reference.error.a-let-handed-to-an-existential-at-a-written-position-is-refused -->
The same refusal through a value held at the interface.
```maxon
typealias Wide = int(0 to 100)

interface Bumper
	function bump(mutates n Wide)
end 'Bumper'

type Doubler implements Bumper
	export let seed as Wide

	static function create(seed Wide) returns Self
		return Self{seed: seed}
	end 'create'

	function bump(mutates n Wide)
		n = 50
	end 'bump'
end 'Doubler'

function bumpThrough(b Bumper)
	let x = 3 as Wide
	b.bump(x)
end 'bumpThrough'

function main() returns ExitCode
	bumpThrough(Doubler.create(1))
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/witness-by-reference/witness-by-reference.error.a-let-handed-to-an-existential-at-a-written-position-is-refused.maxon:22:9: 'x' cannot be changed because 'x' is a let; declare it with 'var'
```

<!-- test: witness-by-reference.a-let-is-accepted-where-no-conformer-writes-the-position -->
Control: the position is written by no conformer, so a `let` is a legal argument and the adapter-free dispatch is unchanged.
```maxon
typealias Wide = int(0 to 100)

interface Bumper
	function bump(n Wide)
end 'Bumper'

type Reader implements Bumper
	export let seed as Wide

	static function create(seed Wide) returns Self
		return Self{seed: seed}
	end 'create'

	function bump(n Wide)
		print("read {n}\n")
	end 'bump'
end 'Reader'

type Holder uses T where T implements Bumper
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run()
		let x = 3 as Wide
		self.item.bump(x)
		print("{x}\n")
	end 'run'
end 'Holder'

typealias ReaderHolder = Holder with Reader

function main() returns ExitCode
	let h = ReaderHolder.create(Reader.create(1))
	h.run()
	return 0
end 'main'
```
```stdout
read 3
3
```
```exitcode
0
```

<!-- test: witness-by-reference.a-parameter-handed-on-through-a-witness-is-written-in-the-caller -->
A parameter the shared body hands to the dispatch is declared `mutable` itself, so the write reaches the
variable the body's own caller passed.
```maxon
typealias Wide = int(0 to 100)

interface Bumper
	function bump(mutates n Wide)
end 'Bumper'

type Doubler implements Bumper
	export let seed as Wide

	static function create(seed Wide) returns Self
		return Self{seed: seed}
	end 'create'

	function bump(mutates n Wide)
		n = 50
	end 'bump'
end 'Doubler'

type Holder uses T where T implements Bumper
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run(mutates n Wide)
		self.item.bump(n)
	end 'run'
end 'Holder'

typealias DoublerHolder = Holder with Doubler

function main() returns ExitCode
	let h = DoublerHolder.create(Doubler.create(1))
	var x = 3 as Wide
	h.run(x)
	print("{x}\n")
	return 0
end 'main'
```
```stdout
50
```
```exitcode
0
```

<!-- test: witness-by-reference.a-requirement-inherited-through-extends-follows-the-same-rule -->
The requirement is declared by `Base` and reached through `Derived`; its convention belongs to the
requirement, not to the interface the constraint names.
```maxon
typealias Wide = int(0 to 100)

interface Base
	function bump(mutates n Wide)
end 'Base'

interface Derived extends Base
	function label() returns Wide
end 'Derived'

type Doubler implements Derived
	export let seed as Wide

	static function create(seed Wide) returns Self
		return Self{seed: seed}
	end 'create'

	function bump(mutates n Wide)
		n = 50
	end 'bump'

	function label() returns Wide
		return self.seed
	end 'label'
end 'Doubler'

type Holder uses T where T implements Derived
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run()
		var x = 3 as Wide
		self.item.bump(x)
		print("{x} {self.item.label()}\n")
	end 'run'
end 'Holder'

typealias DoublerHolder = Holder with Doubler

function main() returns ExitCode
	let h = DoublerHolder.create(Doubler.create(1))
	h.run()
	return 0
end 'main'
```
```stdout
50 1
```
```exitcode
0
```

<!-- test: witness-by-reference.error.a-requirement-two-conformers-write-under-different-names-is-refused-once -->
Two conformers write the position under different parameter names, and the call is refused once: the refusal names the `let` and the `mutable` position, not a parameter.
```maxon
typealias Wide = int(0 to 100)

interface Bumper
	function bump(mutates n Wide)
end 'Bumper'

type Doubler implements Bumper
	export let seed as Wide

	static function create(seed Wide) returns Self
		return Self{seed: seed}
	end 'create'

	function bump(mutates n Wide)
		n = 50
	end 'bump'
end 'Doubler'

type Tripler implements Bumper
	export let seed as Wide

	static function create(seed Wide) returns Self
		return Self{seed: seed}
	end 'create'

	function bump(mutates amount Wide)
		amount = 75
	end 'bump'
end 'Tripler'

type Holder uses T where T implements Bumper
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run()
		let x = 3 as Wide
		self.item.bump(x)
	end 'run'
end 'Holder'

typealias DoublerHolder = Holder with Doubler

typealias TriplerHolder = Holder with Tripler

function main() returns ExitCode
	let a = DoublerHolder.create(Doubler.create(1))
	let b = TriplerHolder.create(Tripler.create(1))
	a.run()
	b.run()
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/witness-by-reference/witness-by-reference.error.a-requirement-two-conformers-write-under-different-names-is-refused-once.maxon:41:18: 'x' cannot be changed because 'x' is a let; declare it with 'var'
```

<!-- test: witness-by-reference.error.a-narrow-var-at-an-associated-type-formal-is-refused-at-the-call -->
<!-- skip: language difference: a generic body is checked once, so a bound names the associated types of its interface (E2056 for a bare bound) and its body cannot pass a value of a concrete type to one, where maxon checks the body of each instance with the conformer's binding (docs/DIFFERENCES.md: a bound names its associated types) -->
A requirement formal that names an associated type declares no alias of its own, so each conformer binds it and may write any value of the type it binds, which a variable naming a ranged alias cannot be shown to hold.
```maxon
typealias Wide = int(0 to 10000)

typealias Narrow = int(0 to 10) implements Wide

interface Sink uses Item
	function put(mutates n Item)
end 'Sink'

type WideSink implements Sink with Wide
	export var last as Wide

	static function create(last Wide) returns Self
		return Self{last: last}
	end 'create'

	function put(mutates n Wide)
		n = 5000
	end 'put'
end 'WideSink'

type Holder uses T where T implements Sink
	export var item as T

	static function create(item T) returns Self
		return Self{item: item}
	end 'create'

	function run()
		var x = 3 as Narrow
		self.item.put(x)
		print("{x}\n")
	end 'run'
end 'Holder'

typealias SinkHolder = Holder with WideSink

function main() returns ExitCode
	let h = SinkHolder.create(WideSink.create(1))
	h.run()
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:30:17: argument type mismatch for 'n': expected 'Item', got 'Narrow': the callee may write any 'Item' through a by-reference parameter, which a 'Narrow' variable cannot hold. Each conformer binds 'Item' itself, so hand the call a variable whose type is 'Item', such as one read back through the interface
```

<!-- test: witness-by-reference.a-var-read-back-through-the-interface-is-written-at-an-associated-type-formal -->
<!-- skip: language difference: a generic body is checked once, so a bound names the associated types of its interface (E2056 for a bare bound) and its body cannot pass a value of a concrete type to one, where maxon checks the body of each instance with the conformer's binding (docs/DIFFERENCES.md: a bound names its associated types) -->
A variable whose type is the associated type itself, read back through the interface, is the type the conformer binds, so the formal takes it.
```maxon
typealias Wide = int(0 to 10000)

interface Sink uses Item
	function get() returns Item
	function put(mutates n Item)
end 'Sink'

type WideSink implements Sink with Wide
	export var last as Wide

	static function create(last Wide) returns Self
		return Self{last: last}
	end 'create'

	function get() returns Wide
		return self.last
	end 'get'

	function put(mutates n Wide)
		n = 5000
	end 'put'
end 'WideSink'

type Holder uses T where T implements Sink
	export var item as T

	static function create(item T) returns Self
		return Self{item: item}
	end 'create'

	function run()
		var x = self.item.get()
		self.item.put(x)
		print("done\n")
	end 'run'
end 'Holder'

typealias SinkHolder = Holder with WideSink

function main() returns ExitCode
	let h = SinkHolder.create(WideSink.create(1))
	h.run()
	return 0
end 'main'
```
```stdout
done
```
```exitcode
0
```

<!-- test: witness-by-reference.a-string-var-at-an-associated-type-formal-is-written-in-the-caller -->
<!-- skip: language difference: a generic body is checked once, so a bound names the associated types of its interface (E2056 for a bare bound) and its body cannot pass a value of a concrete type to one, where maxon checks the body of each instance with the conformer's binding (docs/DIFFERENCES.md: a bound names its associated types) -->
A variable that names no ranged alias has no range for a conformer's write to leave, so an associated-type formal takes it.
```maxon
interface Sink uses Item
	function put(mutates n Item)
end 'Sink'

type NameSink implements Sink with String
	export var last as String

	static function create(last String) returns Self
		return Self{last: last}
	end 'create'

	function put(mutates n String)
		n = "put"
	end 'put'
end 'NameSink'

type Holder uses T where T implements Sink
	export var item as T

	static function create(item T) returns Self
		return Self{item: item}
	end 'create'

	function run()
		var s = "start"
		self.item.put(s)
		print("{s}\n")
	end 'run'
end 'Holder'

typealias SinkHolder = Holder with NameSink

function main() returns ExitCode
	let h = SinkHolder.create(NameSink.create("a"))
	h.run()
	return 0
end 'main'
```
```stdout
put
```
```exitcode
0
```

<!-- test: witness-by-reference.error.an-impl-taking-a-wider-alias-than-its-requirement-is-refused -->
A conformer's parameter names the requirement's alias exactly, so no conformer can take a wider one than the requirement states.
```maxon
typealias Wide = int(0 to 10000)

typealias Narrow = int(0 to 10) implements Wide

interface Bumper
	function bump(mutates n Narrow)
end 'Bumper'

type Impl implements Bumper
	export var last as Wide

	static function create(last Wide) returns Self
		return Self{last: last}
	end 'create'

	function bump(mutates n Wide)
		n = 5000
	end 'bump'
end 'Impl'

type Holder uses T where T implements Bumper
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run()
		var x = 3 as Narrow
		self.item.bump(x)
		print("{x}\n")
	end 'run'
end 'Holder'

typealias ImplHolder = Holder with Impl

function main() returns ExitCode
	let h = ImplHolder.create(Impl.create(1))
	h.run()
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/witness-by-reference/witness-by-reference.error.an-impl-taking-a-wider-alias-than-its-requirement-is-refused.maxon:10:6: Partial interface implementation: type 'Impl' has 1 method(s) with wrong signature:
  - bump(n mutable Wide) returns void (expected bump(n mutable Narrow) returns void)
```

<!-- test: witness-by-reference.a-conformance-declared-by-an-extension-of-a-generic-base-passes-the-cell -->
A conformance an `extension` of a generic base declares is read for the cell convention like one the type declares, so the caller's variable is the one the conformer writes.
```maxon
typealias Wide = int(0 to 100)

interface Bumper
	function bump(mutates n Wide)
end 'Bumper'

type Box uses T
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Box'

extension Box implements Bumper
	function bump(mutates n Wide)
		n = 50
	end 'bump'
end 'Box'

typealias WideBox = Box with Wide

type Holder uses T where T implements Bumper
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run()
		var x = 3 as Wide
		self.item.bump(x)
		print("{x}\n")
	end 'run'
end 'Holder'

typealias BoxHolder = Holder with WideBox

function main() returns ExitCode
	let h = BoxHolder.create(WideBox.create(1))
	h.run()
	return 0
end 'main'
```
```stdout
50
```
```exitcode
0
```

<!-- test: witness-by-reference.error.a-conformance-declared-on-a-generic-instance-alias-is-refused -->
<!-- skip: language difference: a generic body is checked once against its bounds, never per instance, so the narrow var that the generic body hands to the requirement's by-reference parameter is refused in the body here, where maxon checks the body only for its one instance, which it refuses (docs/DIFFERENCES.md: Generics are checked once against their bounds, never per instantiation) -->
An alias of a generic instance cannot declare a conformance, so no conformer is ever filed under an alias name.
```maxon
typealias Wide = int(0 to 10000)

typealias Narrow = int(0 to 10) implements Wide

interface Bumper
	function bump(mutates n Wide)
end 'Bumper'

type Box uses T
	export var item as T

	static function create(item T) returns Self
		return Self{item: item}
	end 'create'
end 'Box'

typealias WideBox = Box with Wide

extension WideBox implements Bumper
	function bump(mutates n Wide)
		n = 5000
	end 'bump'
end 'WideBox'

type Holder uses T where T implements Bumper
	export var item as T

	static function create(item T) returns Self
		return Self{item: item}
	end 'create'

	function run()
		var x = 3 as Narrow
		self.item.bump(x)
		print("{x}\n")
	end 'run'
end 'Holder'

typealias BoxHolder = Holder with WideBox

function main() returns ExitCode
	let h = BoxHolder.create(WideBox.create(1))
	h.run()
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:19:11: Unsupported: `extension WideBox` — 'WideBox' is a typealias, which declares no methods of its own; extend the `type`, `enum`, `union`, `interface` or primitive it names
error E3017: <fragment>:39:11: Type 'WideBox' does not satisfy constraint 'Bumper' required by type parameter 'T' of 'Holder'
```

<!-- test: witness-by-reference.error.a-float-var-handed-to-an-integer-requirement-formal-is-refused-before-any-cell-is-shared -->
```maxon
typealias Count = int(0 to 100)

typealias Real = float(0.0 to 100.0)

interface Bumper
	function bump(mutates k Count)
end 'Bumper'

type Impl implements Bumper
	export let seed as Count

	static function create(seed Count) returns Self
		return Self{seed: seed}
	end 'create'

	function bump(mutates k Count)
		k = 7
	end 'bump'
end 'Impl'

type Holder uses T where T implements Bumper
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run()
		var r = 2.5 as Real
		self.item.bump(r)
		print("{r}\n")
	end 'run'
end 'Holder'

typealias ImplHolder = Holder with Impl

function main() returns ExitCode
	let h = ImplHolder.create(Impl.create(1))
	h.run()
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/witness-by-reference/witness-by-reference.error.a-float-var-handed-to-an-integer-requirement-formal-is-refused-before-any-cell-is-shared.maxon:31:13: argument type mismatch for 'k': expected 'Count', got 'Real'
```

<!-- test: witness-by-reference.error.an-integer-var-handed-to-a-float-requirement-formal-is-refused-before-any-cell-is-shared -->
```maxon
typealias Count = int(0 to 100)

typealias Real = float(0.0 to 100.0)

interface Scaler
	function scale(mutates k Real)
end 'Scaler'

type Doubler implements Scaler
	export let seed as Count

	static function create(seed Count) returns Self
		return Self{seed: seed}
	end 'create'

	function scale(mutates k Real)
		k = 2.5
	end 'scale'
end 'Doubler'

type Holder uses T where T implements Scaler
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run()
		var n = 3 as Count
		self.item.scale(n)
		print("{n}\n")
	end 'run'
end 'Holder'

typealias DHolder = Holder with Doubler

function main() returns ExitCode
	let h = DHolder.create(Doubler.create(1))
	h.run()
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/witness-by-reference/witness-by-reference.error.an-integer-var-handed-to-a-float-requirement-formal-is-refused-before-any-cell-is-shared.maxon:31:13: argument type mismatch for 'k': expected 'Real', got 'Count'
```

<!-- test: witness-by-reference.error.a-static-function-is-not-an-impl-of-an-instance-requirement -->
Only an instance method, whose receiver is its first parameter, can satisfy a requirement, so no impl is ever filed without a receiver.
```maxon
typealias Wide = int(0 to 10000)

interface Bumper
	function bump(mutates n Wide)
end 'Bumper'

type Impl implements Bumper
	export var last as Wide

	static function create(last Wide) returns Self
		return Self{last: last}
	end 'create'

	static function bump(mutates n Wide)
		n = 5000
	end 'bump'
end 'Impl'

function main() returns ExitCode
	let i = Impl.create(1)
	return 0
end 'main'
```
```maxoncstderr
error E3016: <fragment>:8:6: Partial interface implementation: type 'Impl' has 1 method(s) with wrong signature:
  - static bump(n mutable Wide) returns void (expected bump(n mutable Wide) returns void)
```
