---
feature: operator-by-reference
keywords: [operator, comparison, equals, compare, witness, byref, param, reassign, conformer, equatable, comparable]
category: type-system
---

# The Methods Behind the Comparison Operators Do Not Write Their Operand

## Documentation

`a == b` and `a != b` dispatch to `equals`, and `a < b`, `a <= b`, `a > b` and `a >= b` to `compare`. A comparison
never changes what it compares, so a method named `equals` or `compare` that takes one operand besides its
receiver may not write that operand or its receiver, directly or by handing it to a function that does: that is
refused at the method's declaration (`E3187`), whichever type declares it, whichever interface it satisfies and
whether or not it satisfies one. A method that stores a clone of its operand or its receiver and writes the clone leaves
the operand and the receiver as they were. Operator operands are always read, so a `let`, a `var`, a field or an expression is an equally
good operand.

Any other requirement keeps the direct-call rule, and a position the requirement marks `mutates` is passed by
reference (`witness-by-reference.md`).

## Tests

<!-- test: operator-by-reference.error.a-write-through-a-helper-is-refused -->
```maxon
typealias Count = int(i64.min to i64.max)

type Tagged implements Equatable
	export var tag as Count

	static function create(tag Count) returns Self
		return Self{tag: tag}
	end 'create'

	function equals(other Self) returns bool
		let same = self.tag == other.tag
		clear(other)
		return same
	end 'equals'
end 'Tagged'

function clear(mutates target Tagged)
	target.tag = 0
end 'clear'

function main() returns ExitCode
	let a = Tagged.create(2)
	let b = Tagged.create(2)
	print("{a == b}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3187: specs/operator-by-reference/operator-by-reference.error.a-write-through-a-helper-is-refused.maxon:11:11: 'Tagged.equals' writes its parameter 'other', but a method behind the comparison operators may not modify its operand — `==`, `!=`, `<`, `<=`, `>` and `>=` pass it by value
error E3210: specs/operator-by-reference/operator-by-reference.error.a-write-through-a-helper-is-refused.maxon:11:11: 'Tagged.equals' writes its parameter 'other', but 'Equatable.equals' does not declare it `mutates`
```

<!-- test: operator-by-reference.error.an-enum-conformer-may-not-reassign-its-operand -->
An operand is a `let` like every unmarked parameter, so reassigning it is refused as any parameter reassignment is.
```maxon
enum Shade implements Equatable
	light
	dark

	function equals(other Self) returns bool
		let same = self == other
		other = Shade.light
		return same
	end 'equals'
end 'Shade'

function main() returns ExitCode
	print("{Shade.light == Shade.dark}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/operator-by-reference/operator-by-reference.error.an-enum-conformer-may-not-reassign-its-operand.maxon:8:3: 'other' cannot be changed because 'other' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: operator-by-reference.error.an-enum-conformer-marking-its-operand-mutable-does-not-conform -->
A `mutates` marker is part of the requirement's signature, and `equals(other Self)` is unmarked, so a conformer that marks its operand does not implement it.
```maxon
enum Shade implements Equatable
	light
	dark

	function equals(mutates other Self) returns bool
		let same = self == other
		other = Shade.light
		return same
	end 'equals'
end 'Shade'

function main() returns ExitCode
	print("{Shade.light == Shade.dark}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/operator-by-reference/operator-by-reference.error.an-enum-conformer-marking-its-operand-mutable-does-not-conform.maxon:2:6: Partial interface implementation: type 'Shade' has 1 method(s) with wrong signature:
  - equals(mutates other Shade) returns bool (expected equals(other Shade) returns bool)
```

<!-- test: operator-by-reference.error.a-conformer-through-an-extending-interface-may-not-write-its-operand -->
```maxon
typealias Count = int(i64.min to i64.max)

interface Keyed extends Equatable
	function key() returns Count
end 'Keyed'

type Tagged implements Keyed
	export var tag as Count

	static function create(tag Count) returns Self
		return Self{tag: tag}
	end 'create'

	function key() returns Count
		return self.tag
	end 'key'

	function equals(other Self) returns bool
		let same = self.tag == other.tag
		other.tag = 0
		return same
	end 'equals'
end 'Tagged'

function main() returns ExitCode
	let a = Tagged.create(2)
	print("{a.key()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3187: specs/operator-by-reference/operator-by-reference.error.a-conformer-through-an-extending-interface-may-not-write-its-operand.maxon:19:11: 'Tagged.equals' writes its parameter 'other', but a method behind the comparison operators may not modify its operand — `==`, `!=`, `<`, `<=`, `>` and `>=` pass it by value
error E3210: specs/operator-by-reference/operator-by-reference.error.a-conformer-through-an-extending-interface-may-not-write-its-operand.maxon:19:11: 'Tagged.equals' writes its parameter 'other', but 'Equatable.equals' does not declare it `mutates`
```

<!-- test: operator-by-reference.error.a-method-named-equals-is-judged-with-or-without-a-conformance -->
```maxon
typealias Count = int(i64.min to i64.max)

type Plain
	export var tag as Count

	static function create(tag Count) returns Self
		return Self{tag: tag}
	end 'create'

	function equals(other Self) returns bool
		other.tag = 0
		return true
	end 'equals'
end 'Plain'

function main() returns ExitCode
	let a = Plain.create(2)
	let b = Plain.create(2)
	print("{a == b}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3187: <fragment>:11:11: 'Plain.equals' writes its parameter 'other', but a method behind the comparison operators may not modify its operand — `==`, `!=`, `<`, `<=`, `>` and `>=` pass it by value
```

<!-- test: operator-by-reference.a-method-named-equals-without-a-conformance-is-what-the-operator-calls -->
`==` on two values of a type that declares `equals` calls that method whether or not the type implements `Equatable`, which is why the method is the operator's to judge.
```maxon
typealias Count = int(i64.min to i64.max)

type Plain
	export var tag as Count

	static function create(tag Count) returns Self
		return Self{tag: tag}
	end 'create'

	function equals(other Self) returns bool
		print("equals called\n")
		return self.tag == other.tag
	end 'equals'
end 'Plain'

function main() returns ExitCode
	let a = Plain.create(2)
	let b = Plain.create(2)
	print("{a == b}\n")
	return 0
end 'main'
```
```stdout
equals called
true
```
```exitcode
0
```

<!-- test: operator-by-reference.a-reading-equals-takes-every-kind-of-operand -->
```maxon
typealias Count = int(i64.min to i64.max)

type Tagged implements Equatable
	export var tag as Count

	static function create(tag Count) returns Self
		return Self{tag: tag}
	end 'create'

	function equals(other Self) returns bool
		return self.tag == other.tag
	end 'equals'
end 'Tagged'

type Slot
	export var held as Tagged

	static function create(held Tagged) returns Self
		return Self{held: held.clone()}
	end 'create'
end 'Slot'

function main() returns ExitCode
	let a = Tagged.create(2)
	let fixed = Tagged.create(2)
	var moving = Tagged.create(2)
	let slot = Slot.create(Tagged.create(3))
	print("{a == fixed} {a == moving} {a == Tagged.create(2)} {a != slot.held}\n")
	moving = Tagged.create(5)
	print("{a == moving} {moving.tag}\n")
	return 0
end 'main'
```
```stdout
true true true true
false 5
```
```exitcode
0
```

<!-- test: operator-by-reference.a-reading-compare-takes-every-kind-of-operand -->
```maxon
typealias Count = int(i64.min to i64.max)

type Ranked implements Comparable
	export var rank as Count

	static function create(rank Count) returns Self
		return Self{rank: rank}
	end 'create'

	function compare(other Self) returns Ordering
		if self.rank < other.rank 'lower'
			return Ordering.lessThan
		end 'lower'
		if self.rank > other.rank 'higher'
			return Ordering.greaterThan
		end 'higher'
		return Ordering.equalTo
	end 'compare'
end 'Ranked'

function main() returns ExitCode
	let a = Ranked.create(1)
	var b = Ranked.create(2)
	print("{a < b} {a >= b} {a <= Ranked.create(1)} {b > a}\n")
	b = Ranked.create(0)
	print("{a < b} {a >= b}\n")
	return 0
end 'main'
```
```stdout
true false true true
false true
```
```exitcode
0
```

<!-- test: operator-by-reference.a-reading-equals-is-dispatched-through-a-witness-with-any-operand -->
```maxon
typealias Count = int(i64.min to i64.max)

type Tagged implements Equatable
	export var tag as Count

	static function create(tag Count) returns Self
		return Self{tag: tag}
	end 'create'

	function equals(other Self) returns bool
		return self.tag == other.tag
	end 'equals'
end 'Tagged'

type Probe uses T where T implements Equatable
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function pick() returns T where T implements Copyable
		return self.item.clone()
	end 'pick'

	function matches(candidate T) returns bool where T implements Copyable
		let copy = self.item.clone()
		return self.item == candidate and self.item == copy and self.item == self.pick()
	end 'matches'
end 'Probe'

typealias TaggedProbe = Probe with Tagged

typealias CountProbe = Probe with Count

function main() returns ExitCode
	let tagged = TaggedProbe.create(Tagged.create(2))
	let counted = CountProbe.create(5)
	let fixed = Tagged.create(2)
	let moving = Tagged.create(2)
	print("{tagged.matches(fixed)} {tagged.matches(moving)} {counted.matches(5)}\n")
	return 0
end 'main'
```
```stdout
true true true
```
```exitcode
0
```

<!-- test: operator-by-reference.a-method-with-more-parameters-is-not-behind-an-operator -->
```maxon
typealias Count = int(i64.min to i64.max)

type Tagged
	export var tag as Count

	static function create(tag Count) returns Self
		return Self{tag: tag}
	end 'create'

	function equals(other Self, mutates tolerance Count) returns bool
		tolerance = try tolerance + 1 otherwise panic("out of range")
		return self.tag == other.tag
	end 'equals'
end 'Tagged'

function main() returns ExitCode
	let a = Tagged.create(2)
	let b = Tagged.create(2)
	var slack = 1 as Count
	print("{a.equals(b, tolerance: slack)} {slack}\n")
	return 0
end 'main'
```
```stdout
true 2
```
```exitcode
0
```

<!-- test: operator-by-reference.error.a-comparison-method-may-not-write-a-field-of-its-operand -->
Writing a field of the operand modifies it as surely as reassigning it.
```maxon
typealias Count = int(i64.min to i64.max)

type Tagged
	export var tag as Count

	static function create(tag Count) returns Self
		return Self{tag: tag}
	end 'create'

	function equals(other Self) returns bool
		other.tag = 0
		return true
	end 'equals'
end 'Tagged'

function main() returns ExitCode
	let a = Tagged.create(2)
	print("{a.tag}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3187: <fragment>:11:11: 'Tagged.equals' writes its parameter 'other', but a method behind the comparison operators may not modify its operand — `==`, `!=`, `<`, `<=`, `>` and `>=` pass it by value
```

<!-- test: operator-by-reference.error.a-comparison-method-may-not-grow-a-container-its-operand-holds -->
```maxon
typealias Count = int(0 to 1000)

typealias Counts = Array with Count

type Bag
	export var items as Counts

	static function create() returns Self
		return Self{items: Counts.create(0)}
	end 'create'

	function equals(other Self) returns bool
		other.items.push(1)
		return true
	end 'equals'
end 'Bag'

function main() returns ExitCode
	let a = Bag.create()
	print("{a.items.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3187: specs/operator-by-reference/operator-by-reference.error.a-comparison-method-may-not-grow-a-container-its-operand-holds.maxon:13:11: 'Bag.equals' writes its parameter 'other', but a method behind the comparison operators may not modify its operand — `==`, `!=`, `<`, `<=`, `>` and `>=` pass it by value
```

<!-- test: operator-by-reference.error.a-comparison-method-may-not-hand-its-operand-to-a-writer -->
The write is found through the call graph: `equals` hands its operand to a method that writes a field of it.
```maxon
typealias Count = int(0 to 1000)

type Tagged
	export var tag as Count

	static function create(tag Count) returns Self
		return Self{tag: tag}
	end 'create'

	function clear(mutates other Self)
		other.tag = 0
	end 'clear'

	function equals(other Self) returns bool
		self.clear(other)
		return true
	end 'equals'
end 'Tagged'

function main() returns ExitCode
	let a = Tagged.create(2)
	print("{a.tag}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3187: <fragment>:15:11: 'Tagged.equals' writes its parameter 'other', but a method behind the comparison operators may not modify its operand — `==`, `!=`, `<`, `<=`, `>` and `>=` pass it by value
```

<!-- test: operator-by-reference.error.a-comparison-method-may-not-write-a-field-of-its-receiver -->
```maxon
typealias Count = int(0 to 1000)

type Tagged
	export var tag as Count

	static function create(tag Count) returns Self
		return Self{tag: tag}
	end 'create'

	function equals(other Self) returns bool
		self.tag = 0
		return true
	end 'equals'
end 'Tagged'

function main() returns ExitCode
	let a = Tagged.create(2)
	print("{a.tag}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3187: <fragment>:11:11: 'Tagged.equals' writes its receiver, but a method behind the comparison operators may not modify its receiver — `==`, `!=`, `<`, `<=`, `>` and `>=` pass it by value
```

<!-- test: operator-by-reference.error.a-comparison-method-may-not-grow-a-container-its-receiver-holds -->
```maxon
typealias Count = int(0 to 1000)

typealias Counts = Array with Count

type Bag
	export var items as Counts

	static function create() returns Self
		return Self{items: Counts.create(0)}
	end 'create'

	function equals(other Self) returns bool
		self.items.push(1)
		return true
	end 'equals'
end 'Bag'

function main() returns ExitCode
	let a = Bag.create()
	print("{a.items.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3187: specs/operator-by-reference/operator-by-reference.error.a-comparison-method-may-not-grow-a-container-its-receiver-holds.maxon:13:11: 'Bag.equals' writes its receiver, but a method behind the comparison operators may not modify its receiver — `==`, `!=`, `<`, `<=`, `>` and `>=` pass it by value
```

<!-- test: operator-by-reference.error.a-comparison-method-may-not-call-a-helper-that-writes-its-receiver -->
```maxon
typealias Count = int(0 to 1000)

type Tagged
	export var tag as Count

	static function create(tag Count) returns Self
		return Self{tag: tag}
	end 'create'

	function clear(mutates self)
		tag = 0
	end 'clear'

	function equals(other Self) returns bool
		self.clear()
		return true
	end 'equals'
end 'Tagged'

function main() returns ExitCode
	let a = Tagged.create(2)
	print("{a.tag}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3187: <fragment>:15:11: 'Tagged.equals' writes its receiver, but a method behind the comparison operators may not modify its receiver — `==`, `!=`, `<`, `<=`, `>` and `>=` pass it by value
```

<!-- test: operator-by-reference.error.a-comparison-method-may-not-reach-a-writing-requirement-through-its-receiver -->
`self.item.reset()` is a call through a requirement whose implementation writes its own receiver, and that receiver lies within `self`.
```maxon
typealias Count = int(0 to 1000)

interface Resetter
	function reset(mutates self)
end 'Resetter'

type Cell implements Resetter
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'

	function reset(mutates self)
		n = 0
	end 'reset'
end 'Cell'

type Holder uses T where T implements Resetter
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'

	function equals(other Self) returns bool
		self.item.reset()
		return true
	end 'equals'
end 'Holder'

typealias CellHolder = Holder with Cell

function main() returns ExitCode
	let a = CellHolder.create(Cell.create(2))
	print("{a.item.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3187: <fragment>:27:11: 'Holder.equals' writes its receiver, but a method behind the comparison operators may not modify its receiver — `==`, `!=`, `<`, `<=`, `>` and `>=` pass it by value
```

<!-- test: operator-by-reference.error.a-comparison-method-may-not-reach-a-writing-requirement-through-its-operand -->
`other.item.reset()` is a call through a requirement whose implementation writes its own receiver, and that receiver lies within `other`.
```maxon
typealias Count = int(0 to 1000)

interface Resetter
	function reset(mutates self)
end 'Resetter'

type Cell implements Resetter
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'

	function reset(mutates self)
		n = 0
	end 'reset'
end 'Cell'

type Holder uses T where T implements Resetter
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'

	function equals(other Self) returns bool
		other.item.reset()
		return true
	end 'equals'
end 'Holder'

typealias CellHolder = Holder with Cell

function main() returns ExitCode
	let a = CellHolder.create(Cell.create(2))
	print("{a.item.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3187: <fragment>:27:11: 'Holder.equals' writes its parameter 'other', but a method behind the comparison operators may not modify its operand — `==`, `!=`, `<`, `<=`, `>` and `>=` pass it by value
```

<!-- test: operator-by-reference.error.a-comparison-method-may-not-write-its-operand-through-a-closure -->
The closure captures `other` and the call inside it writes `other`'s record.
```maxon
typealias Count = int(0 to 1000)

type Tagged
	export var tag as Count

	static function create(tag Count) returns Self
		return Self{tag: tag}
	end 'create'

	function clear(mutates self) returns Count
		tag = 0
		return 0
	end 'clear'

	function equals(other Self) returns bool
		let f = function() gives other.clear()
		let r = f()
		return r == 0
	end 'equals'
end 'Tagged'

function main() returns ExitCode
	let a = Tagged.create(2)
	print("{a.tag}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3187: <fragment>:16:11: 'Tagged.equals' writes its parameter 'other', but a method behind the comparison operators may not modify its operand — `==`, `!=`, `<`, `<=`, `>` and `>=` pass it by value
```

<!-- test: operator-by-reference.error.a-comparison-method-may-not-write-its-receiver-through-a-closure -->
```maxon
typealias Count = int(0 to 1000)

type Tagged
	export var tag as Count

	static function create(tag Count) returns Self
		return Self{tag: tag}
	end 'create'

	function clear(mutates self) returns Count
		tag = 0
		return 0
	end 'clear'

	function equals(other Self) returns bool
		let f = function() gives self.clear()
		let r = f()
		return r == other.tag
	end 'equals'
end 'Tagged'

function main() returns ExitCode
	let a = Tagged.create(2)
	print("{a.tag}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3187: <fragment>:16:11: 'Tagged.equals' writes its receiver, but a method behind the comparison operators may not modify its receiver — `==`, `!=`, `<`, `<=`, `>` and `>=` pass it by value
```

<!-- test: operator-by-reference.a-comparison-method-writing-a-held-copy-of-its-operand-leaves-the-operand -->
A comparison method that stores a clone of its operand in a record whose method writes it writes the clone: the operand is as it was, so `a == b` is true and `b.tag` is still 2.

```maxon
typealias Count = int(0 to 1000)

type Tagged
	export var tag as Count

	static function create(tag Count) returns Self
		return Self{tag: tag}
	end 'create'

	function clear(mutates self) returns Count
		tag = 0
		return 0
	end 'clear'

	function equals(other Self) returns bool
		var holder = Holder.create(other.clone())
		let r = holder.run()
		return r == 0
	end 'equals'
end 'Tagged'

type Holder
	export var held as Tagged

	static function create(consumes held Tagged) returns Self
		return Self{held: held}
	end 'create'

	function run(mutates self) returns Count
		return self.held.clear()
	end 'run'
end 'Holder'

function main() returns ExitCode
	let a = Tagged.create(2)
	let b = Tagged.create(2)
	print("{a == b} {b.tag}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true 2
```

<!-- test: operator-by-reference.a-comparison-method-writing-a-held-copy-of-its-receiver-leaves-the-receiver -->
A comparison method that stores a clone of its receiver in a record whose method writes it writes the clone: the receiver is as it was, so `a == b` is false and `a.tag` is still 2.

```maxon
typealias Count = int(0 to 1000)

type Tagged
	export var tag as Count

	static function create(tag Count) returns Self
		return Self{tag: tag}
	end 'create'

	function clear(mutates self) returns Count
		tag = 0
		return 0
	end 'clear'

	function equals(other Self) returns bool
		var holder = Holder.create(self.clone())
		let r = holder.run()
		return r == other.tag
	end 'equals'
end 'Tagged'

type Holder
	export var held as Tagged

	static function create(consumes held Tagged) returns Self
		return Self{held: held}
	end 'create'

	function run(mutates self) returns Count
		return self.held.clear()
	end 'run'
end 'Holder'

function main() returns ExitCode
	let a = Tagged.create(2)
	let b = Tagged.create(2)
	print("{a == b} {a.tag}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
false 2
```

<!-- test: operator-by-reference.error.a-comparison-method-may-not-store-its-operand-in-a-holder -->
A comparison method cannot hand its operand to a record whose method writes it: the operand is borrowed, so storing it is a move out of a borrow, and the write could not reach the caller's value.

```maxon
typealias Count = int(0 to 1000)

type Tagged
	export var tag as Count

	static function create(tag Count) returns Self
		return Self{tag: tag}
	end 'create'

	function clear(mutates self) returns Count
		tag = 0
		return 0
	end 'clear'

	function equals(other Self) returns bool
		var holder = Holder.create(other)
		let r = holder.run()
		return r == 0
	end 'equals'
end 'Tagged'

type Holder
	export var held as Tagged

	static function create(consumes held Tagged) returns Self
		return Self{held: held}
	end 'create'

	function run(mutates self) returns Count
		return self.held.clear()
	end 'run'
end 'Holder'

function main() returns ExitCode
	let a = Tagged.create(2)
	let b = Tagged.create(2)
	print("{a == b} {b.tag}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:17:30: 'other' is borrowed, not owned, so it cannot be moved into parameter 'held'; use 'other.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: operator-by-reference.error.a-comparison-method-may-not-store-its-receiver-in-a-holder -->
A comparison method cannot hand its receiver to a record whose method writes it: the receiver is borrowed, so storing it is a move out of a borrow, and the write could not reach the caller's value.

```maxon
typealias Count = int(0 to 1000)

type Tagged
	export var tag as Count

	static function create(tag Count) returns Self
		return Self{tag: tag}
	end 'create'

	function clear(mutates self) returns Count
		tag = 0
		return 0
	end 'clear'

	function equals(other Self) returns bool
		var holder = Holder.create(self)
		let r = holder.run()
		return r == other.tag
	end 'equals'
end 'Tagged'

type Holder
	export var held as Tagged

	static function create(consumes held Tagged) returns Self
		return Self{held: held}
	end 'create'

	function run(mutates self) returns Count
		return self.held.clear()
	end 'run'
end 'Holder'

function main() returns ExitCode
	let a = Tagged.create(2)
	let b = Tagged.create(2)
	print("{a == b} {a.tag}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:17:30: 'self' is borrowed, not owned, so it cannot be moved into parameter 'held'; use 'self.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```
