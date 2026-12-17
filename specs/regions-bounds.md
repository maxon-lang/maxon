---
feature: regions-bounds
status: experimental
keywords: [region, bound, sendable, isolated, where, generic, instantiation, unique]
category: semantics
---

# `where T implements sendable` and `where T implements isolated`

## Documentation

A generic type may bound a type parameter with `sendable` or `isolated` in its own `where` clause, and every
instantiation is checked against the bound. A `sendable` bound takes a value (a scalar, `String`, `Character`,
`cstring`, or an aggregate that is not `unique` and owes no drop), a service or `SharedValue` handle, or
`immutable` data that is not `unique`; it refuses a plain record, which the caller keeps sharing, and a `unique`
type, whose values move. An
`isolated` bound takes a value, a service handle or a `unique` type. A function's or an extension's `where`
clause cannot spell either bound.

## Tests

<!-- test: a-sendable-bound-refuses-a-plain-record -->
`Pool with Job` binds `T` to a mutable record the caller keeps, which a `sendable` bound refuses.

```maxon
typealias Tally = int(0 to 1024)

type Job
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Job'

type Pool uses T where T implements sendable
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Pool'

typealias JobPool = Pool with Job

function main() returns ExitCode
	let pool = JobPool.create(Job.create(1))
	print("{pool.item.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3215: specs/regions-bounds/a-sendable-bound-refuses-a-plain-record.maxon:20:11: 'Job' is not sendable, so it cannot be 'T' of 'Pool', which declares `where T implements sendable`: a plain value is shared with the caller; use `frozen with Job`, or a value or a service handle
```

<!-- test: a-sendable-bound-accepts-an-immutable-record -->
`immutable Job` is shared read-only, so the bound holds.

```maxon
typealias Tally = int(0 to 1024)

type Job
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Job'

type Pool uses T where T implements sendable
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Pool'

typealias FrozenPool = Pool with frozen with Job

function main() returns ExitCode
	let pool = FrozenPool.create(freeze(Job.create(2)))
	print("{pool.item.n}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: a-sendable-bound-accepts-a-value -->
A value type is copied, so it is sendable as it stands.

```maxon
typealias Tally = int(0 to 1024)

type Pool uses T where T implements sendable
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Pool'

typealias TallyPool = Pool with Tally

function main() returns ExitCode
	let pool = TallyPool.create(7)
	print("{pool.item}\n")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: a-sendable-bound-refuses-a-unique-type -->
A `unique` value is never sendable as a type: whether it can be sent depends on the value.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

type Pool uses T where T implements sendable
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Pool'

typealias TokenPool = Pool with Token

function main() returns ExitCode
	let pool = TokenPool.create(Token.create(1))
	print("{pool.item.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3215: specs/regions-bounds/a-sendable-bound-refuses-a-unique-type.maxon:20:11: 'Token' is `noncopyable`, so it cannot be 'T' of 'Pool', which declares `where T implements sendable`: a noncopyable value moves between owners instead of being shared; bound 'T' with `isolated` instead
```

<!-- test: an-isolated-bound-refuses-a-plain-record -->
`Cell with Job` is a mutable record the caller keeps, which an `isolated` bound refuses.

```maxon
typealias Tally = int(0 to 1024)

type Job
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Job'

type Cell uses T where T implements isolated
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Cell'

typealias JobCell = Cell with Job

function main() returns ExitCode
	let cell = JobCell.create(Job.create(1))
	print("{cell.item.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3215: specs/regions-bounds/an-isolated-bound-refuses-a-plain-record.maxon:20:11: 'Job' is not isolated, so it cannot be 'T' of 'Cell', which declares `where T implements isolated`: the bound takes a value, a service handle or a `noncopyable` type
```

<!-- test: an-isolated-bound-accepts-a-unique-type -->
A `unique` type is owned and move-only, so an `isolated` bound takes it.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

type Cell uses T where T implements isolated
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Cell'

typealias TokenCell = Cell with Token

function main() returns ExitCode
	let cell = TokenCell.create(Token.create(3))
	print("{cell.item.n}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: a-function-where-clause-cannot-spell-a-region-bound -->
A bound belongs to a generic type, where every instantiation is checked; a function's clause would be a bound nothing checks.

```maxon
function larger(a T, b T) uses T returns T where T implements sendable
	return a
end 'larger'

function main() returns ExitCode
	print("{larger(1, b: 2)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3215: specs/regions-bounds/a-function-where-clause-cannot-spell-a-region-bound.maxon:2:63: a function's `where` clause cannot bound a type parameter with `sendable` or `isolated`: those bounds belong to a generic type's own `where` clause, where every instantiation is checked against them
```

<!-- test: an-extension-where-clause-cannot-spell-a-region-bound -->
An extension's clause is no bound of the type either: an instance written elsewhere is checked against the type's own `where`, never against the clause of an extension that adds a conformance. The refusal is the one error: a call of the extension's method is no second.

```maxon
interface Shown
	function shown() returns String
end 'Shown'

type Box uses T
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Box'

extension Box implements Shown where T implements sendable
	function shown() returns String
		return "box"
	end 'shown'
end 'Box'

function main() returns ExitCode
	print("{Box.create(1).item} {Box.create(2).shown()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3215: specs/regions-bounds/an-extension-where-clause-cannot-spell-a-region-bound.maxon:14:51: an extension's `where` clause cannot bound a type parameter with `sendable` or `isolated`: those bounds belong to a generic type's own `where` clause, where every instantiation is checked against them
```

<!-- test: a-sendable-bound-refuses-a-type-parameter-its-owner-does-not-bound -->
`Outer uses T` holds `Pool with T` and declares no bound on `T`, so the instance is refused once, where `Outer` writes it; `JobOuter` fills `T` with a plain record and adds no report.

```maxon
typealias Tally = int(0 to 1024)

type Job
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Job'

type Pool uses T where T implements sendable
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Pool'

type Outer uses T
	typealias Inner = Pool with T
	export var pool as Inner

	static function create(consumes item T) returns Self
		return Self{pool: Inner.create(item)}
	end 'create'
end 'Outer'

typealias JobOuter = Outer with Job

function main() returns ExitCode
	let outer = JobOuter.create(Job.create(1))
	print("{outer.pool.item.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3215: <fragment>:21:12: 'T' of 'Outer' is not bounded `sendable`, so it cannot be 'T' of 'Pool', which declares `where T implements sendable`: declare `where T implements sendable` on 'Outer'
```

<!-- test: a-generic-function-where-clause-with-a-bound-is-refused-at-its-template -->
A generic function whose `where` clause bounds `T` with `isolated` is refused where it is declared, with the same rule as an extension's.

```maxon
typealias Tally = int(0 to 1024)

type Job
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Job'

function hold(item T) uses T returns T where T implements isolated
	return item
end 'hold'

function main() returns ExitCode
	let job = hold(Job.create(1))
	print("{job.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3215: specs/regions-bounds/a-generic-function-where-clause-with-a-bound-is-refused-at-its-template.maxon:12:59: a function's `where` clause cannot bound a type parameter with `sendable` or `isolated`: those bounds belong to a generic type's own `where` clause, where every instantiation is checked against them
```

<!-- test: a-sendable-bound-refuses-a-container-instance-named-through-a-conformance-an-extension-gives -->
`extension Digits implements Seq with Tally` gives `Digits` its conformance, as a clause of its own declaration would, so
`Digits.Items` is the `Array with Tally` that `extension Seq` declares for it, and `Pool with Digits.Items` is refused.

```maxon
typealias Tally = int(0 to 1024)

type Pool uses T where T implements sendable
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Pool'

interface Seq uses Item
	function first() returns Item
end 'Seq'

type Digits
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Digits'

extension Digits implements Seq with Tally
	function first() returns Tally
		return self.n
	end 'first'
end 'Digits'

extension Seq
	typealias Items = Array with Item

	function all() returns Items
		return Items.create(0)
	end 'all'
end 'Seq'

typealias ItemsPool = Pool with Digits.Items

function main() returns ExitCode
	let pool = ItemsPool.create(Digits.create(3).all())
	print("{pool.item.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3215: <fragment>:38:11: 'Array with Tally' is not sendable, so it cannot be 'T' of 'Pool', which declares `where T implements sendable`: a plain value is shared with the caller; use `frozen with Array with Tally`, or a value or a service handle
```
