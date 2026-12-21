---
feature: generic-opaque-call-result
status: stable
keywords: [generics, type-parameter, ownership, drop, substitution]
category: type-system
---

# What a `returns <type parameter>` call gives back INSIDE a shared body

## Documentation

A `returns T` hand-off gives the caller an owned value, which it adopts and drops at scope exit. When the caller is itself
a shared generic body:

- **what the result IS.** A call whose receiver is a generic INSTANCE has its opaque return substituted through that
  instance: `c.get()` on a `Cell with Num` gives a `Num`. When the instance's argument at that position is the CALLER'S OWN
  type parameter, the substitution fixes nothing and the result stays the type parameter it was, so a comparison under
  `where T implements Equatable` against a genuine `T` is accepted, both operands being `T`.

- **what the result OWES.** The adopted value is dropped once at scope exit, for an instantiation that owns heap and for a
  trivial one alike.

## Tests

### An opaque result adopted from a nested instance is released

`Holder uses T` holds a `Cell with T`. `cell.get()` is a `returns U` hand-off substituted through an
instance whose argument is `T`, so the caller adopts a `+1` on the enclosing `T` and owes exactly one
`__drop_type_param` — read out of `Holder`'s own descriptor, which the method must therefore carry.

<!-- test: an-opaque-result-adopted-from-a-nested-instance-is-released -->
```maxon
type Cell uses U
	export var slot as U

	static function make(slot U) returns Self where U implements Copyable
		return Self{slot: slot.clone()}
	end 'make'

	function get() returns U where U implements Copyable
		return slot.clone()
	end 'get'
end 'Cell'

type Holder uses T where T implements Equatable
	export typealias TCell = Cell with T
	export var cell as TCell

	static function make(cell TCell) returns Self where T implements Copyable
		return Self{cell: cell.clone()}
	end 'make'

	function holds(other T) returns bool where T implements Copyable
		let mine = cell.get()
		return mine == other
	end 'holds'
end 'Holder'

typealias StrCell = Cell with String

typealias StrHolder = Holder with String

function main() returns ExitCode
	let h = StrHolder.make(StrCell.make("a held string long enough to force a heap allocation"))
	if not h.holds("a held string long enough to force a heap allocation") 'mismatch'
		return 1
	end 'mismatch'
	if h.holds("a different string long enough to force a heap allocation") 'falsePositive'
		return 2
	end 'falsePositive'
	print("held\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
held
```

### A trivial instantiation of the same shape is inert

The identical bodies at `Holder with Num`. The adopted result owes a `__drop_type_param` whose
`destroyFunc@40` is the zero word, so the release is a load and nothing else.

<!-- test: a-trivial-instantiation-of-an-adopted-opaque-result-is-inert -->
```maxon
typealias Num = int(0 to 1000)

type Cell uses U
	export var slot as U

	static function make(slot U) returns Self where U implements Copyable
		return Self{slot: slot.clone()}
	end 'make'

	function get() returns U where U implements Copyable
		return slot.clone()
	end 'get'
end 'Cell'

type Holder uses T where T implements Equatable
	export typealias TCell = Cell with T
	export var cell as TCell

	static function make(cell TCell) returns Self where T implements Copyable
		return Self{cell: cell.clone()}
	end 'make'

	function holds(other T) returns bool where T implements Copyable
		let mine = cell.get()
		return mine == other
	end 'holds'
end 'Holder'

typealias NumCell = Cell with Num

typealias NumHolder = Holder with Num

function main() returns ExitCode
	let h = NumHolder.make(NumCell.make(7 as Num))
	if not h.holds(7 as Num) 'mismatch'
		return 1
	end 'mismatch'
	if h.holds(8 as Num) 'falsePositive'
		return 2
	end 'falsePositive'
	return 0
end 'main'
```
```exitcode
0
```
