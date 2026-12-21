---
feature: deep-let-generic-instantiation
status: experimental
keywords: [generic, instantiation, let, Set, type parameter]
category: type-system
---

# A generic body keeps and stores values of its type parameter

## Documentation

A generic body is checked once against its opaque type parameter, so a value of that type is owned or borrowed as any other.
A `let` field keeps any value of its type parameter that a factory takes by `consumes`, and the name the value had before is
refused after the move (E3102). A `Set` owns its elements, so a body that inserts a borrowed value of its type parameter
into a `Set` is refused in the body (E3900), whatever type argument instantiates it.

## Tests

<!-- test: a-set-of-strings-is-built-from-a-literal -->
A `Set` instantiates bodies that keep a value of its element type in an `immutable` slot; a `String` element
satisfies them all.

```maxon
typealias NameSet = Set with String

function main() returns ExitCode
	let names = NameSet from ["a", "b", "a"]
	if names.contains("a") 'has'
		return try names.count() as ExitCode otherwise panic("out of range")
	end 'has'
	return 0
end 'main'
```
```exitcode
2
```

<!-- test: a-generic-body-keeping-its-type-parameter-takes-a-value-type -->
A user type whose method stores its elements into a `Set` is judged where it is instantiated: with `String`
it is accepted.

```maxon
typealias StringArray = Array with String

typealias StringRegistry = Registry with String

type Registry uses Key where Key implements Hashable and Equatable
	typealias KeySet = Set with Key
	typealias KeyArray = Array with Key
	var seen as KeySet

	static function create() returns Self
		return Self{seen: KeySet.create()}
	end 'create'

	function remember(mutates self, keys KeyArray) where Key implements Copyable
		for key in keys 'eachKey'
			self.seen.insert(key.clone())
		end 'eachKey'
	end 'remember'

	function size() returns Count
		return self.seen.count()
	end 'size'
end 'Registry'

function main() returns ExitCode
	var names = StringArray.create(0)
	names.push("a")
	names.push("b")
	var registry = StringRegistry.create()
	registry.remember(names)
	return try registry.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: error.a-generic-body-does-not-move-its-borrowed-key-into-a-set -->
`remember` walks the `keys` it borrows and inserts each into a `Set`, which owns its elements. A generic body is checked once, so
the refusal is at the `insert` in the body (E3900) and not at the call that instantiates it with a record that has a `var`
field.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias CounterArray = Array with Counter

typealias CounterRegistry = Registry with Counter

type Counter implements Hashable, Equatable
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	function hash() returns HashValue
		return try self.n as HashValue otherwise panic("a small hash")
	end 'hash'

	function equals(other Counter) returns bool
		return self.n == other.n
	end 'equals'
end 'Counter'

type Registry uses Key where Key implements Hashable and Equatable and Droppable
	typealias KeySet = Set with Key
	typealias KeyArray = Array with Key
	var seen as KeySet

	static function create() returns Self
		return Self{seen: KeySet.create()}
	end 'create'

	function remember(mutates self, keys KeyArray)
		for key in keys 'eachKey'
			self.seen.insert(key)
		end 'eachKey'
	end 'remember'

	function size() returns Count
		return self.seen.count()
	end 'size'
end 'Registry'

function main() returns ExitCode
	var counters = CounterArray.create(0)
	counters.push(Counter.create(1))
	var registry = CounterRegistry.create()
	registry.remember(counters)
	return try registry.size() as ExitCode otherwise panic("a small size")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:35:21: 'key' is borrowed, not owned, so it cannot be moved into parameter 'element'; use 'key.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-set-does-not-take-a-record-another-array-still-holds -->
A record read out of an array the program still holds is borrowed by the loop, so it is not moved into a `Set`, which owns its
elements; the refusal is at the `insert` in the program's own loop.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias CounterArray = Array with Counter

typealias CounterSet = Set with Counter

type Counter implements Hashable, Equatable
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	function hash() returns HashValue
		return try self.n as HashValue otherwise panic("a small hash")
	end 'hash'

	function equals(other Counter) returns bool
		return self.n == other.n
	end 'equals'
end 'Counter'

function main() returns ExitCode
	var counters = CounterArray.create(0)
	counters.push(Counter.create(1))
	var members = CounterSet.create()
	for counter in counters 'eachCounter'
		members.insert(counter)
	end 'eachCounter'
	return try members.count() as ExitCode otherwise panic("a small count")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:29:18: 'counter' is borrowed, not owned, so it cannot be moved into parameter 'element'; use 'counter.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-set-of-writable-records-takes-frozen-members -->
The twin: members frozen where they are inserted are the only reference to their records.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias CounterSet = Set with Counter

type Counter implements Hashable, Equatable
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	function hash() returns HashValue
		return try self.n as HashValue otherwise panic("out of range")
	end 'hash'

	function equals(other Counter) returns bool
		return self.n == other.n
	end 'equals'
end 'Counter'

function main() returns ExitCode
	var members = CounterSet.create()
	members.insert(thaw(freeze(Counter.create(1))))
	members.insert(thaw(freeze(Counter.create(2))))
	return try members.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: a-generic-create-keeps-its-type-parameter-argument-in-a-let-field -->
A generic type whose `create` stores its type-parameter argument in a `let` field is judged where it is
instantiated: a `String` is a value, so the box takes it.

```maxon
typealias StringBox = Box with String

type Box uses Item
	let kept as Item

	static function create(item Item) returns Self where Item implements Copyable
		return Self{kept: item.clone()}
	end 'create'

	function peek() returns Item where Item implements Copyable
		return self.kept.clone()
	end 'peek'
end 'Box'

function main() returns ExitCode
	let box = StringBox.create("a")
	return try box.peek().byteLength() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: a-generic-create-keeps-an-argument-another-name-still-holds -->
The same `create` instantiated with a record that has a `var` field takes the argument at the user's call, though the array still holds the element: the box keeps it.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias CounterBox = Box with Counter

typealias CounterArray = Array with Counter

type Counter
	export var n as Integer
	export var label as String

	static function create(n Integer) returns Self
		return Self{n: n, label: "x"}
	end 'create'
end 'Counter'

type Box uses Item
	let kept as Item

	static function create(item Item) returns Self where Item implements Copyable
		return Self{kept: item.clone()}
	end 'create'

	function peek() returns Item where Item implements Copyable
		return self.kept.clone()
	end 'peek'
end 'Box'

function main() returns ExitCode
	var counters = CounterArray.create(0)
	counters.push(Counter.create(1))
	let box = CounterBox.create(counters.get(0))
	return try box.peek().n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: a-generic-store-of-a-value-read-out-of-an-array-is-judged-at-the-call -->
A static function that builds the box from an element it reads out of an array is judged at the call that
instantiates it, like a `create` that takes the value as an argument: a `String` element is accepted.

```maxon
typealias StringBox = Box with String

typealias StringArray = Array with String

type Box uses Item
	typealias ItemArray = Array with Item
	let kept as Item

	static function first(items ItemArray) returns Self where Item implements Copyable
		return Self{kept: try items.get(0).clone() otherwise panic("empty")}
	end 'first'

	function peek() returns Item where Item implements Copyable
		return self.kept.clone()
	end 'peek'
end 'Box'

function main() returns ExitCode
	var items = StringArray.create(0)
	items.push("abc")
	let box = StringBox.first(items)
	return try box.peek().byteLength() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: a-generic-store-of-a-value-read-out-of-an-array-takes-a-writable-record -->
The same `first` instantiated with a record that has a `var` field is accepted at the call that instantiates it.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias CounterBox = Box with Counter

typealias CounterArray = Array with Counter

type Counter
	export var n as Integer
	export var label as String

	static function create(n Integer) returns Self
		return Self{n: n, label: "x"}
	end 'create'
end 'Counter'

type Box uses Item
	typealias ItemArray = Array with Item
	let kept as Item

	static function first(items ItemArray) returns Self where Item implements Copyable
		return Self{kept: try items.get(0).clone() otherwise panic("empty")}
	end 'first'

	function peek() returns Item where Item implements Copyable
		return self.kept.clone()
	end 'peek'
end 'Box'

function main() returns ExitCode
	var items = CounterArray.create(0)
	items.push(Counter.create(1))
	let box = CounterBox.first(items)
	return try box.peek().n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: a-type-parameter-value-read-out-of-a-let-field-may-be-stored-in-a-var-field-of-a-value-type -->
A value of the type parameter read out of a `let` field and stored into a `var` field is judged where the
method is instantiated, and a `String` satisfies it.

```maxon
typealias StringPair = Pair with String

type Pair uses Item
	let first as Item
	var second as Item

	static function create(one Item, two Item) returns Self where Item implements Copyable
		return Self{first: one.clone(), second: two.clone()}
	end 'create'

	function mirror(mutates self, extra Item) returns Item where Item implements Copyable
		self.second = self.first.clone()
		return extra.clone()
	end 'mirror'
end 'Pair'

function main() returns ExitCode
	var pair = StringPair.create("a", two: "b")
	let extra = pair.mirror("c")
	return try extra.byteLength() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: a-type-parameter-value-read-out-of-a-let-field-is-stored-in-a-var-field-of-a-writable-record -->
The same method instantiated with a record that has a `var` field is accepted at the call: both fields then name one record.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias CounterPair = Pair with Counter

type Counter
	export var n as Integer
	export var label as String

	static function create(n Integer) returns Self
		return Self{n: n, label: "x"}
	end 'create'
end 'Counter'

type Pair uses Item
	let first as Item
	var second as Item

	static function create(one Item, two Item) returns Self where Item implements Copyable
		return Self{first: one.clone(), second: two.clone()}
	end 'create'

	function mirror(mutates self, extra Item) returns Item where Item implements Copyable
		self.second = self.first.clone()
		return extra.clone()
	end 'mirror'
end 'Pair'

function main() returns ExitCode
	var pair = CounterPair.create(Counter.create(1), two: Counter.create(2))
	let extra = pair.mirror(Counter.create(3))
	return try extra.n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: a-method-with-only-its-receiver-is-judged-by-the-receivers-type-argument -->
A method with no parameter of its own is judged by the type argument of the receiver it is called on.

```maxon
typealias StringPair = Pair with String

type Pair uses Item
	let first as Item
	var second as Item

	static function create(one Item, two Item) returns Self where Item implements Copyable
		return Self{first: one.clone(), second: two.clone()}
	end 'create'

	function mirror(mutates self) where Item implements Copyable
		self.second = self.first.clone()
	end 'mirror'
end 'Pair'

function main() returns ExitCode
	var pair = StringPair.create("a", two: "b")
	pair.mirror()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-method-with-only-its-receiver-takes-a-receiver-of-writable-records -->
The same method called on a pair of records that have a `var` field is accepted at the call.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias CounterPair = Pair with Counter

type Counter
	export var n as Integer
	export var label as String

	static function create(n Integer) returns Self
		return Self{n: n, label: "x"}
	end 'create'
end 'Counter'

type Pair uses Item
	let first as Item
	var second as Item

	static function create(one Item, two Item) returns Self where Item implements Copyable
		return Self{first: one.clone(), second: two.clone()}
	end 'create'

	function mirror(mutates self) where Item implements Copyable
		self.second = self.first.clone()
	end 'mirror'
end 'Pair'

function main() returns ExitCode
	var pair = CounterPair.create(Counter.create(1), two: Counter.create(2))
	pair.mirror()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-generic-body-reached-through-an-interface-takes-a-value-type -->
A call through an interface hands the body an erased receiver, so the instantiation is judged where the instance
becomes an interface value: at that conversion the type argument is known. `Pair with String` keeps a `String`,
a value type, in a place something may write, so the conversion is accepted and the call through the interface
runs.

```maxon
typealias StringPair = Pair with String

interface Mirrored
	function mirror(mutates self)
	function agrees() returns bool
end 'Mirrored'

type Pair uses Item implements Mirrored where Item implements Equatable and Copyable
	let first as Item
	var second as Item

	static function create(one Item, two Item) returns Self where Item implements Copyable
		return Self{first: one.clone(), second: two.clone()}
	end 'create'

	function mirror(mutates self)
		self.second = self.first.clone()
	end 'mirror'

	function agrees() returns bool
		return self.first.equals(self.second)
	end 'agrees'
end 'Pair'

type Holder
	var held as Mirrored

	static function create(consumes held Mirrored) returns Holder
		return Holder{held: held}
	end 'create'

	function run(mutates self)
		self.held.mirror()
	end 'run'

	function agrees() returns bool
		return self.held.agrees()
	end 'agrees'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.create(StringPair.create("a", two: "b"))
	print("{holder.agrees()}\n")
	holder.run()
	print("{holder.agrees()}\n")
	return 0
end 'main'
```
```stdout
false
true
```
```exitcode
0
```

<!-- test: a-generic-body-reached-through-an-interface-takes-a-writable-record-at-the-conversion -->
The same body instantiated with a record that has a `var` field is accepted where the instance becomes a `Mirrored`, and every call through the interface reaches it.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias CounterPair = Pair with Counter

type Counter
	export var n as Integer
	export var label as String

	static function create(n Integer) returns Self
		return Self{n: n, label: "x"}
	end 'create'
end 'Counter'

interface Mirrored
	function mirror(mutates self)
end 'Mirrored'

type Pair uses Item implements Mirrored where Item implements Copyable
	let first as Item
	var second as Item

	static function create(one Item, two Item) returns Self where Item implements Copyable
		return Self{first: one.clone(), second: two.clone()}
	end 'create'

	function mirror(mutates self)
		self.second = self.first.clone()
	end 'mirror'
end 'Pair'

type Holder
	var held as Mirrored

	static function create(consumes held Mirrored) returns Holder
		return Holder{held: held}
	end 'create'

	function run(mutates self)
		self.held.mirror()
	end 'run'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.create(CounterPair.create(Counter.create(1), two: Counter.create(2)))
	holder.run()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-generic-body-returned-at-an-interface-type-is-accepted-at-the-conversion -->
A return at an interface type is a conversion too: the returned pair of records that have a `var` field becomes a `Mirrored` at the `return`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias CounterPair = Pair with Counter

type Counter
	export var n as Integer
	export var label as String

	static function create(n Integer) returns Self
		return Self{n: n, label: "x"}
	end 'create'
end 'Counter'

interface Mirrored
	function mirror(mutates self)
end 'Mirrored'

type Pair uses Item implements Mirrored where Item implements Copyable
	let first as Item
	var second as Item

	static function create(one Item, two Item) returns Self where Item implements Copyable
		return Self{first: one.clone(), second: two.clone()}
	end 'create'

	function mirror(mutates self)
		self.second = self.first.clone()
	end 'mirror'
end 'Pair'

function make() returns Mirrored
	return CounterPair.create(Counter.create(1), two: Counter.create(2))
end 'make'

function main() returns ExitCode
	var made = make()
	made.mirror()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-generic-body-stored-in-an-interface-field-is-accepted-at-the-conversion -->
A store into a field declared at an interface type is a conversion as well: the pair becomes a `Mirrored` where `Holder` is built.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias CounterPair = Pair with Counter

type Counter
	export var n as Integer
	export var label as String

	static function create(n Integer) returns Self
		return Self{n: n, label: "x"}
	end 'create'
end 'Counter'

interface Mirrored
	function mirror(mutates self)
end 'Mirrored'

type Pair uses Item implements Mirrored where Item implements Copyable
	let first as Item
	var second as Item

	static function create(one Item, two Item) returns Self where Item implements Copyable
		return Self{first: one.clone(), second: two.clone()}
	end 'create'

	function mirror(mutates self)
		self.second = self.first.clone()
	end 'mirror'
end 'Pair'

type Holder
	export var held as Mirrored

	static function create() returns Holder
		return Holder{held: CounterPair.create(Counter.create(5), two: Counter.create(6))}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.create()
	holder.held.mirror()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-var-at-its-last-use-moves-into-a-static-factorys-let-field -->
A `var` handed to a static factory that keeps it in a `let` field is accepted at its last use: the call moves it
into the box, which is then the only name that reaches the record.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer
	export var label as String

	static function create(n Integer) returns Self
		return Self{n: n, label: "x"}
	end 'create'
end 'Counter'

type Box
	let kept as Counter

	static function create(item Counter) returns Self
		return Self{kept: item.clone()}
	end 'create'

	function peek() returns Integer
		return self.kept.n
	end 'peek'
end 'Box'

function main() returns ExitCode
	var counter = Counter.create(1)
	counter.n = 3
	let box = Box.create(counter)
	return try box.peek() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: a-var-at-its-last-use-moves-into-a-generic-factorys-let-field -->
The generic spelling of the same keeper, reached through an alias of the instance, takes a `var` at its last use.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias CounterBox = Box with Counter

type Counter
	export var n as Integer
	export var label as String

	static function create(n Integer) returns Self
		return Self{n: n, label: "x"}
	end 'create'
end 'Counter'

type Box uses Item
	let kept as Item

	static function create(item Item) returns Self where Item implements Copyable
		return Self{kept: item.clone()}
	end 'create'

	function peek() returns Item where Item implements Copyable
		return self.kept.clone()
	end 'peek'
end 'Box'

function main() returns ExitCode
	var counter = Counter.create(1)
	counter.n = 4
	let box = CounterBox.create(counter)
	return try box.peek().n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: a-var-read-after-a-static-factory-keeps-it-is-accepted -->
The `var` is read again after the call, so the factory's `let` field shares the record with a name that still reads it.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer
	export var label as String

	static function create(n Integer) returns Self
		return Self{n: n, label: "x"}
	end 'create'
end 'Counter'

type Box
	let kept as Counter

	static function create(item Counter) returns Self
		return Self{kept: item.clone()}
	end 'create'

	function peek() returns Integer
		return self.kept.n
	end 'peek'
end 'Box'

function main() returns ExitCode
	let counter = Counter.create(1)
	let box = Box.create(counter)
	let seen = counter.n
	return try (box.peek() + seen) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: error.a-var-moved-into-a-factory-is-not-written-through-its-old-name -->
A `consumes` factory keeps the record in a `let` field, so `counter` has moved into the box: the write through the `var` after the call is refused as a use of a moved value (E3102), and `peek` cannot read a write made through another name.
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer
	export var label as String

	static function create(n Integer) returns Self
		return Self{n: n, label: "x"}
	end 'create'
end 'Counter'

type Box
	let kept as Counter

	static function create(consumes item Counter) returns Self
		return Self{kept: item}
	end 'create'

	function peek() returns Integer
		return self.kept.n
	end 'peek'
end 'Box'

function main() returns ExitCode
	var counter = Counter.create(1)
	let box = Box.create(counter)
	counter.n = 2
	return try box.peek() as ExitCode otherwise panic("a small value")
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:2: use of moved value 'counter': its ownership moved to parameter 'item'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-var-moved-into-a-generic-factory-is-not-written-through-its-old-name -->
The generic spelling refuses the same write after the move (E3102), and a `peek` that returns the borrowed field is refused at its own return (E3900).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias CounterBox = Box with Counter

type Counter
	export var n as Integer
	export var label as String

	static function create(n Integer) returns Self
		return Self{n: n, label: "x"}
	end 'create'
end 'Counter'

type Box uses Item
	let kept as Item

	static function create(consumes item Item) returns Self
		return Self{kept: item}
	end 'create'

	function peek() returns Item
		return self.kept
	end 'peek'
end 'Box'

function main() returns ExitCode
	var counter = Counter.create(1)
	let box = CounterBox.create(counter)
	counter.n = 2
	return try box.peek().n as ExitCode otherwise panic("a small value")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:23:15: 'self.kept' is borrowed, not owned, so it cannot be moved into the return value; use 'self.kept.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3102: <fragment>:30:2: use of moved value 'counter': its ownership moved to parameter 'item'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-binding-of-a-vars-field-moves-with-the-record-into-the-keeper -->
A `let` binding of the record a `var`'s field holds moves it out of the field, and the factory takes it from the binding: reading the binding and writing the field after the call are each refused as a use of a moved value (E3102).
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer
	export var label as String

	static function create(n Integer) returns Self
		return Self{n: n, label: "x"}
	end 'create'
end 'Counter'

type Holder
	export var field as Counter

	static function create(n Integer) returns Self
		return Self{field: Counter.create(n)}
	end 'create'
end 'Holder'

type Box
	let kept as Counter

	static function create(consumes item Counter) returns Self
		return Self{kept: item}
	end 'create'

	function peek() returns Integer
		return self.kept.n
	end 'peek'
end 'Box'

function main() returns ExitCode
	let holder = Holder.create(1)
	let view = holder.field
	let box = Box.create(view)
	let seen = view.n
	holder.field.n = 2
	return try (try box.peek() + seen otherwise panic("a small sum")) as ExitCode otherwise panic("a small value")
end 'main'
```
```maxoncstderr
error E3102: <fragment>:37:13: use of moved value 'view': its ownership moved to parameter 'item'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3102: <fragment>:38:2: 'holder.field.n' lies inside 'holder.field', which was moved into variable 'view' at line 35; assign 'holder.field' again first
```

<!-- test: a-let-moved-from-a-var-is-sole-so-a-let-field-keeps-it -->
`let b = a` moves the `var` `a` into `b`, which is then the record's only name, so a `let` field may keep it.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer
	export var label as String

	static function create(n Integer) returns Self
		return Self{n: n, label: "x"}
	end 'create'
end 'Counter'

type Box
	let kept as Counter

	static function create(item Counter) returns Self
		return Self{kept: item.clone()}
	end 'create'

	function peek() returns Integer
		return self.kept.n
	end 'peek'
end 'Box'

function main() returns ExitCode
	var a = Counter.create(1)
	a.n = 2
	let b = a
	let box = Box.create(b)
	let seen = b.n
	return try (box.peek() + seen) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: a-let-view-of-a-vars-field-is-kept-by-a-factorys-struct-literal -->
`x` views the record `holder.field` holds. The struct literal's `let` field keeps it.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer
	export var label as String

	static function create(n Integer) returns Self
		return Self{n: n, label: "x"}
	end 'create'
end 'Counter'

type Holder
	export var field as Counter

	static function create(n Integer) returns Self
		return Self{field: Counter.create(n)}
	end 'create'
end 'Holder'

type Box
	let kept as Counter

	static function create(n Integer) returns Self
		var holder = Holder.create(n)
		holder.field.n = try n + 1 otherwise panic("out of range")
		let x = holder.field
		return Self{kept: x}
	end 'create'

	function peek() returns Integer
		return self.kept.n
	end 'peek'
end 'Box'

function main() returns ExitCode
	let box = Box.create(1)
	return try box.peek() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: a-let-bound-to-a-fresh-record-is-kept-by-a-factorys-struct-literal -->
A `let` bound to a freshly built record is its only name, so the struct literal's `let` field keeps it.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer
	export var label as String

	static function create(n Integer) returns Self
		return Self{n: n, label: "x"}
	end 'create'
end 'Counter'

type Box
	let kept as Counter

	static function create(n Integer) returns Self
		let x = Counter.create(n)
		return Self{kept: x}
	end 'create'

	function peek() returns Integer
		return self.kept.n
	end 'peek'
end 'Box'

function main() returns ExitCode
	let box = Box.create(3)
	return try box.peek() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```
