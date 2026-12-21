---
feature: immutable-element-types
status: experimental
keywords: [immutable, Array, Map, List, element, freeze, read-only, type argument]
category: type-system
---

# `immutable` element types

## Documentation

`Array with immutable T`, `List with immutable T` and `Map with K, immutable V` hold frozen values that nothing
writes once they are stored. The qualifier is part of the type argument, so `Array with immutable T` and
`Array with T` are two types and neither converts to the other.

- **Storing.** A value put into an `immutable` position is frozen: a `freeze` expression, a value read from
  another `immutable` slot, or a value type. A mutable record is E3196. Nothing is copied.
- **Reading.** An element read out by `get`, `first`, a `for` variable or a cursor is immutable. Writing through
  it is E3197.
- **The container** is as mutable as its binding: `push`, `set`, `remove`, `insert` and `clear` need no
  reassignment of the container.
- **Where it may appear.** `immutable` qualifies an element type, written `Array with immutable T`, or a
  `Map`'s value type, written `Map with K, immutable V` (or `Map with (K, immutable V)`). A `Map` key and a `Set`
  element are read-only already and take no qualifier: the key or element a `for` reads is read-only, and storing
  it follows the same rule.
- **Generics.** A generic body over `T` works unchanged on an `immutable` instance: the instance stores frozen
  values, so a frozen argument satisfies it.

## Tests

<!-- test: values-that-nothing-writes-are-stored-and-read -->
A `let` value and a fresh value are frozen and stored, an `immutable` element is read through `for`,
`get` and `first`, and the container itself is pushed to, set, removed from and cleared.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias Roster = Array with Counter

function main() returns ExitCode
	var roster = Roster.create(0)
	let shared = freeze(Counter.create(4))
	roster.push(thaw(shared))
	roster.push(thaw(freeze(Counter.create(5))))
	let built = freeze(Counter.create(6))
	roster.push(thaw(built))
	var total = 0 as Integer
	for entry in roster 'each'
		total = try total + entry.n otherwise panic("out of range")
	end 'each'
	let head = roster.first()
	let second = roster.get(1)
	total = try total + head.n + second.n otherwise panic("out of range")
	roster.set(0, value: thaw(freeze(Counter.create(10))))
	let removed = roster.remove(2)
	total = try total + removed.n otherwise panic("out of range")
	roster.insert(0, value: thaw(shared))
	total = try total + (roster.count() as Integer) otherwise panic("out of range")
	roster.clear()
	return try (total + (roster.count() as Integer)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
33
```

<!-- test: a-map-stores-frozen-values-and-stays-mutable -->
A `Map`'s value type takes the qualifier: values are stored by `upsert` and `insert`, read back by `get`, and the
map is still `upsert`ed over and removed from.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias Index = Map with String, Counter

function main() returns ExitCode
	var index = Index.create()
	let shared = freeze(Counter.create(5))
	index.upsert("a", value: thaw(shared))
	index.upsert("b", value: thaw(freeze(Counter.create(6))))
	let late = freeze(Counter.create(2))
	try index.insert("c", value: thaw(late)) otherwise return 1
	index.upsert("a", value: thaw(freeze(Counter.create(7))))
	let seen = (try index.get("a") otherwise return 1).clone()
	let gone = index.remove("b")
	var total = try seen.n + shared.n otherwise panic("out of range")
	if gone 'removed'
		total = try total + 1 otherwise panic("out of range")
	end 'removed'
	return try (total + (index.count() as Integer)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
15
```

<!-- test: the-parenthesized-spelling-of-a-map-and-a-list-take-the-qualifier -->
`Map with (K, immutable V)` and `Map with K, immutable V` both qualify the value type, and a `List` qualifies its
element. Each takes a `let` record that other names can still read, which a container of writable records would
refuse; two aliases are two types, so the spellings are told apart by what they accept and not by passing one
where the other is declared.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias Index = Map with (String, Counter)

typealias Spelled = Map with String, Counter

typealias Queue = List with Counter

function main() returns ExitCode
	let shared = freeze(Counter.create(2))
	var index = Index.create()
	index.upsert("a", value: thaw(shared))
	var spelled = Spelled.create()
	spelled.upsert("b", value: thaw(shared))
	var queue = Queue.create()
	queue.append(thaw(shared))
	let first = try queue.first() otherwise return 1
	let total = try (index.count() as Integer) + (spelled.count() as Integer) + (queue.count() as Integer) + first.n + shared.n otherwise panic("out of range")
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: a-generic-body-over-t-takes-an-immutable-instance -->
`count`, `contains`, `sort` and a `for` loop are generic over the element type and work unchanged on an `immutable`
instance of records that can be written elsewhere.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter implements Comparable, Equatable
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	function compare(other Counter) returns Ordering
		return self.n.compare(other.n)
	end 'compare'

	function equals(other Counter) returns bool
		return self.n == other.n
	end 'equals'
end 'Counter'

typealias Counters = Array with Counter

function main() returns ExitCode
	var counters = Counters.create(0)
	counters.push(thaw(freeze(Counter.create(3))))
	counters.push(thaw(freeze(Counter.create(1))))
	counters.push(thaw(freeze(Counter.create(2))))
	counters.sort()
	var total = 0 as Integer
	for counter in counters 'each'
		total = try total + counter.n otherwise panic("out of range")
	end 'each'
	if counters.contains(Counter.create(2)) 'found'
		total = try total + 1 otherwise panic("out of range")
	end 'found'
	return try (total + (counters.count() as Integer)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: error.a-var-pushed-and-written-afterwards-is-refused -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (docs/DIFFERENCES.md: No alias subtyping (an alias implementing another), characters, region capabilities) -->
A mutable record has another writer, so an `immutable` element refuses it until it is frozen: E3196.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias Roster = Array with Counter

function main() returns ExitCode
	var roster = Roster.create(0)
	var counter = Counter.create(1)
	roster.push(counter)
	counter.n = 2
	return roster.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3196: specs/readonly-element-types/error.a-var-pushed-and-written-afterwards-is-refused.maxon:17:14: cannot store a mutable 'Counter' into 'an element of the container push writes', which holds an immutable 'Counter'; freeze it
```

<!-- test: error.a-map-value-upserted-and-written-afterwards-is-refused -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (docs/DIFFERENCES.md: No alias subtyping (an alias implementing another), characters, region capabilities) -->
The same refusal for a `Map`'s `immutable` value.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias Index = Map with String, Counter

function main() returns ExitCode
	var index = Index.create()
	var counter = Counter.create(1)
	index.upsert("a", value: counter)
	counter.n = 2
	return index.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3196: specs/readonly-element-types/error.a-map-value-upserted-and-written-afterwards-is-refused.maxon:17:27: cannot store a mutable 'Counter' into 'Map.upsert.value', which holds an immutable 'Counter'; freeze it
```

<!-- test: error.an-element-read-by-get-is-not-written -->
An element read out by `get` is immutable, so a write through it is E3197.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias Roster = Array with Counter

function main() returns ExitCode
	var roster = Roster.create(0)
	roster.push(freeze(Counter.create(1)))
	let first = try roster.get(0) otherwise return 1
	first.n = 5
	return first.n as ExitCode
end 'main'
```
```maxoncstderr
error E3197: specs/readonly-element-types/error.an-element-read-by-get-is-not-written.maxon:16:14: the consumes parameter 'value' of '(Array with Element).push' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: error.a-for-variable-over-immutable-elements-is-not-written -->
A `for` variable over an `immutable` array is immutable even though the array itself is mutable.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias Roster = Array with Counter

function main() returns ExitCode
	var roster = Roster.create(0)
	roster.push(freeze(Counter.create(1)))
	for entry in roster 'each'
		entry.n = 7
	end 'each'
	return roster.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3197: specs/readonly-element-types/error.a-for-variable-over-immutable-elements-is-not-written.maxon:16:14: the consumes parameter 'value' of '(Array with Element).push' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: error.an-element-is-not-bound-to-a-var -->
An element bound to a `var` is still immutable: a write through the `var` is E3197.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias Roster = Array with Counter

function main() returns ExitCode
	var roster = Roster.create(0)
	roster.push(freeze(Counter.create(1)))
	var mine = try roster.get(0) otherwise return 1
	mine.n = 3
	return mine.n as ExitCode
end 'main'
```
```maxoncstderr
error E3197: specs/readonly-element-types/error.an-element-is-not-bound-to-a-var.maxon:16:14: the consumes parameter 'value' of '(Array with Element).push' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: error.an-element-is-not-pushed-into-a-plain-array -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (docs/DIFFERENCES.md: No alias subtyping (an alias implementing another), characters, region capabilities) -->
Storing an element into an array of writable elements would give it a second, writable holder.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias Roster = Array with Counter

typealias Plain = Array with Counter

function main() returns ExitCode
	var roster = Roster.create(0)
	roster.push(freeze(Counter.create(1)))
	var plain = Plain.create(0)
	let first = try roster.get(0) otherwise return 1
	plain.push(first)
	return plain.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3196: specs/readonly-element-types/error.an-element-is-not-pushed-into-a-plain-array.maxon:20:13: cannot store an immutable 'Counter' into 'an element of the container push writes', which holds a mutable 'Counter'; declare the element `immutable Counter`
```

<!-- test: error.an-immutable-array-is-not-a-plain-array -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (docs/DIFFERENCES.md: No alias subtyping (an alias implementing another), characters, region capabilities) -->
An `Array with immutable T` is not accepted where an `Array with T` is declared.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias Roster = Array with Counter

typealias Plain = Array with Counter

function takesPlain(items Plain) returns Count
	return items.count()
end 'takesPlain'

function main() returns ExitCode
	var roster = Roster.create(0)
	return takesPlain(roster) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/readonly-element-types/error.an-immutable-array-is-not-a-plain-array.maxon:22:9: argument type mismatch for 'items': expected 'Plain', got 'Roster'
```

<!-- test: error.a-plain-array-is-not-an-immutable-array -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (docs/DIFFERENCES.md: No alias subtyping (an alias implementing another), characters, region capabilities) -->
And an `Array with T` is not accepted where an `Array with immutable T` is declared.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias Roster = Array with Counter

typealias Plain = Array with Counter

function takesRoster(items Roster) returns Count
	return items.count()
end 'takesRoster'

function main() returns ExitCode
	var plain = Plain.create(0)
	return takesRoster(plain) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/readonly-element-types/error.a-plain-array-is-not-an-immutable-array.maxon:22:9: argument type mismatch for 'items': expected 'Roster', got 'Plain'
```

<!-- test: error.immutable-on-a-map-key-is-refused -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (docs/DIFFERENCES.md: No alias subtyping (an alias implementing another), characters, region capabilities) -->
A `Map` key is read-only once stored already, so it takes no qualifier.

```maxon
typealias Index = Map with String, String

function main() returns ExitCode
	var index = Index.create()
	index.upsert("a", value: "b")
	return index.count() as ExitCode
end 'main'
```
```maxoncstderr
error E2010: <fragment>:2:28: Expected 'a type' but got 'immutable'
```

<!-- test: error.immutable-on-a-set-element-is-refused -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (docs/DIFFERENCES.md: No alias subtyping (an alias implementing another), characters, region capabilities) -->
A `Set` element is read-only once stored already, so it takes no qualifier.

```maxon
typealias Names = Set with String

function main() returns ExitCode
	var names = Names.create()
	names.insert("a")
	return names.count() as ExitCode
end 'main'
```
```maxoncstderr
error E2010: <fragment>:2:28: Expected 'a type' but got 'immutable'
```

<!-- test: error.a-for-variable-over-an-immutable-list-is-not-written -->
A `List` iterates through a cursor, and the cursor reads the same read-only elements.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias Queue = List with Counter

function main() returns ExitCode
	var queue = Queue.create()
	queue.append(freeze(Counter.create(1)))
	for item in queue 'each'
		item.n = 7
	end 'each'
	return queue.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3197: specs/readonly-element-types/error.a-for-variable-over-an-immutable-list-is-not-written.maxon:16:15: the consumes parameter 'value' of '(List with Element).append' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: error.a-frozen-element-walked-by-for-mutates-is-not-passed-to-mutates -->
A `for mutates` over an array of frozen values may replace each one, but the contents of each are immutable, so the variable
is not passed to a `mutates` parameter of the type it holds, as no field of it is changed.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias FrozenCounters = Array with (frozen with Counter)

function bump(mutates c Counter)
	c.n = 9
end 'bump'

function main() returns ExitCode
	var counters = FrozenCounters.create(0)
	counters.push(freeze(Counter.create(1)))
	for mutates c in counters 'each'
		bump(c)
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/readonly-element-types/error.a-frozen-element-walked-by-for-mutates-is-not-passed-to-mutates.maxon:22:8: the mutates parameter 'c' of 'bump' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: error.a-for-value-over-an-immutable-map-is-not-written -->
A `Map`'s `immutable` value stays immutable when a `for` loop destructures an entry.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias Index = Map with String, Counter

function main() returns ExitCode
	var index = Index.create()
	index.upsert("a", value: freeze(Counter.create(1)))
	for (_, value) in index 'each'
		value.n = 7
	end 'each'
	return index.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3197: specs/readonly-element-types/error.a-for-value-over-an-immutable-map-is-not-written.maxon:16:27: the consumes parameter 'value' of '(Map with (Key, Value)).upsert' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: error.an-element-an-iterator-pair-yields-is-not-written -->
The element of a `withIterator()` pair is read out of the same array.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias Roster = Array with Counter

function main() returns ExitCode
	var roster = Roster.create(0)
	roster.push(freeze(Counter.create(1)))
	for (_, item) in roster.enumerated() 'each'
		item.n = 7
	end 'each'
	return roster.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3197: specs/readonly-element-types/error.an-element-an-iterator-pair-yields-is-not-written.maxon:16:14: the consumes parameter 'value' of '(Array with Element).push' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: error.the-element-a-cursor-reads-is-not-bound-to-a-var -->
An explicit cursor over an `immutable` array hands back the stored element, which nothing may write through.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias Roster = Array with Counter

function main() returns ExitCode
	var roster = Roster.create(0)
	roster.push(freeze(Counter.create(1)))
	var cursor = try roster.createIterator() otherwise return 1
	var current = cursor.current()
	current.n = 9
	return roster.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3197: specs/readonly-element-types/error.the-element-a-cursor-reads-is-not-bound-to-a-var.maxon:16:14: the consumes parameter 'value' of '(Array with Element).push' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-wrapper-storing-into-an-immutable-element-takes-a-frozen-argument -->
`add` stores its parameter into an `Array with immutable ByteArray`, directly and through `register`. Neither keeps
the value where something may write it, so the immutable `source.title` is accepted for both.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Roster = Array with ByteArray

type Source
	export let title as frozen with ByteArray

	static function create() returns Self
		return Self{title: freeze(b"title")}
	end 'create'
end 'Source'

type Catalog
	var names as Roster

	static function create() returns Self
		return Self{names: Roster.create(0)}
	end 'create'

	function add(mutates self, name ByteArray)
		self.names.push(name.clone())
	end 'add'

	function register(mutates self, name ByteArray)
		self.add(name)
	end 'register'

	function total() returns Integer
		return self.names.count() as Integer
	end 'total'
end 'Catalog'

function main() returns ExitCode
	var catalog = Catalog.create()
	let source = Source.create()
	catalog.add(source.title)
	catalog.register(source.title)
	return try catalog.total() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: error.a-wrapper-storing-into-a-plain-element-refuses-an-immutable-argument -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (docs/DIFFERENCES.md: No alias subtyping (an alias implementing another), characters, region capabilities) -->
The same wrappers over an `Array with ByteArray` keep the value where something may write it, so the read-only
`source.title` is refused for `register`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Roster = Array with ByteArray

type Source
	export let title as frozen with ByteArray

	static function create() returns Self
		return Self{title: b"title"}
	end 'create'
end 'Source'

type Catalog
	var names as Roster

	static function create() returns Self
		return Self{names: Roster.create(0)}
	end 'create'

	function add(name ByteArray)
		self.names.push(name)
	end 'add'

	function register(name ByteArray)
		self.add(name)
	end 'register'

	function total() returns Integer
		return self.names.count() as Integer
	end 'total'
end 'Catalog'

function main() returns ExitCode
	var catalog = Catalog.create()
	let source = Source.create()
	catalog.register(source.title)
	return catalog.total() as ExitCode
end 'main'
```
```maxoncstderr
error E3207: <fragment>:36:19: 'register' writes 'name' (it calls 'add', which writes 'name'); 'source' is immutable
```

<!-- test: a-set-element-read-by-for-is-kept-without-a-copy -->
The elements of a `Set` are read-only once stored, so the element a `for` reads out of a set goes to a
function that keeps it in a `let` field with no copy.

```maxon
typealias NameSet = Set with ByteArray

typealias CreditArray = Array with Credit

type Credit
	export let name as frozen with ByteArray

	static function create(name frozen with ByteArray) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Credit'

function note(mutates credits CreditArray, name frozen with ByteArray)
	credits.push(Credit.create(name))
end 'note'

function main() returns ExitCode
	var reached = NameSet.create()
	reached.insert(b"a")
	var credits = CreditArray.create(0)
	for name in reached 'eachReached'
		note(credits, name: freeze(name.clone()))
	end 'eachReached'
	return try credits.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: error.a-map-key-read-by-for-is-not-stored-into-a-var-field -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (docs/DIFFERENCES.md: No alias subtyping (an alias implementing another), characters, region capabilities) -->
A key read back out of a `Map` is read-only, so it cannot be stored into a `var` field, where it would have a
second writer.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias CountMap = Map with (ByteArray, Integer)

type Tally
	var counts as CountMap
	export var last as ByteArray

	static function create() returns Self
		return Self{counts: CountMap.create(), last: ByteArray.create(0)}
	end 'create'

	function record(name ByteArray)
		self.counts.upsert(name, value: 1)
	end 'record'

	function rememberKeys()
		for (name, _) in self.counts 'eachName'
			self.last = name
		end 'eachName'
	end 'rememberKeys'
end 'Tally'

function main() returns ExitCode
	var tally = Tally.create()
	tally.record(b"a")
	tally.rememberKeys()
	return tally.last.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3196: specs/readonly-element-types/error.a-map-key-read-by-for-is-not-stored-into-a-var-field.maxon:19:16: cannot store an immutable 'ByteArray' into 'last', which holds a mutable 'ByteArray'; declare the field `immutable ByteArray`
```

<!-- test: error.a-set-element-read-by-for-is-not-stored-into-a-var-field -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (docs/DIFFERENCES.md: No alias subtyping (an alias implementing another), characters, region capabilities) -->
An element read back out of a `Set` is read-only, so it cannot be stored into a `var` field, where it would have a
second writer.

```maxon
typealias NameSet = Set with ByteArray

type Tally
	var names as NameSet
	export var last as ByteArray

	static function create() returns Self
		return Self{names: NameSet.create(), last: ByteArray.create(0)}
	end 'create'

	function record(name ByteArray)
		self.names.insert(name)
	end 'record'

	function rememberElements()
		for name in self.names 'eachName'
			self.last = name
		end 'eachName'
	end 'rememberElements'
end 'Tally'

function main() returns ExitCode
	var tally = Tally.create()
	tally.record(b"a")
	tally.rememberElements()
	return tally.last.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3196: specs/readonly-element-types/error.a-set-element-read-by-for-is-not-stored-into-a-var-field.maxon:18:16: cannot store an immutable 'ByteArray' into 'last', which holds a mutable 'ByteArray'; declare the field `immutable ByteArray`
```

<!-- test: an-immutable-element-is-carried-to-the-ninth-argument-of-a-nested-instance -->
An `extension Array` member returns a nine-argument instance whose last argument is the array's element type. On an
`Array with immutable Counter` that argument is immutable, and the position it occupies is the ninth, past the eight a
one-byte mask could hold.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

type Wide uses A, B, C, D, E, F, G, H, I
	let last as I

	static function create(last I) returns Self where I implements Copyable
		return Self{last: last.clone()}
	end 'create'

	function item() returns I where I implements Copyable
		return self.last.clone()
	end 'item'
end 'Wide'

extension Array
	typealias NineWide = Wide with (Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Element)

	function wide() returns NineWide throws ArrayError where Element implements Copyable
		let first = try self.get(0)
		return NineWide.create(first)
	end 'wide'
end 'Array'

typealias Roster = Array with Counter

function main() returns ExitCode
	var roster = Roster.create(0)
	roster.push(thaw(freeze(Counter.create(7))))
	let nine = try roster.wide() otherwise return 1
	return try nine.item().n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: an-immutable-element-is-carried-to-the-sixty-fourth-argument-of-a-nested-instance -->
The sixty-fourth argument is the last position an instance records, and an `Array with immutable Counter`'s element
reaches it.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

type Widest uses P0, P1, P2, P3, P4, P5, P6, P7, P8, P9, P10, P11, P12, P13, P14, P15, P16, P17, P18, P19, P20, P21, P22, P23, P24, P25, P26, P27, P28, P29, P30, P31, P32, P33, P34, P35, P36, P37, P38, P39, P40, P41, P42, P43, P44, P45, P46, P47, P48, P49, P50, P51, P52, P53, P54, P55, P56, P57, P58, P59, P60, P61, P62, P63
	let last as P63

	static function create(last P63) returns Self where P63 implements Copyable
		return Self{last: last.clone()}
	end 'create'

	function item() returns P63 where P63 implements Copyable
		return self.last.clone()
	end 'item'
end 'Widest'

extension Array
	typealias SixtyFourWide = Widest with (Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Element)

	function widest() returns SixtyFourWide throws ArrayError where Element implements Copyable
		let first = try self.get(0)
		return SixtyFourWide.create(first)
	end 'widest'
end 'Array'

typealias Roster = Array with Counter

function main() returns ExitCode
	var roster = Roster.create(0)
	roster.push(thaw(freeze(Counter.create(9))))
	let wide = try roster.widest() otherwise return 1
	return try wide.item().n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

### Programs of the adversarial reviews

<!-- test: error.f1 -->
A program of the review of constant fits, `review-num/f1.maxon`, is refused: a 'for mutates' changes the elements of the array it walks, and those of 'self.pts' are the contents of a frozen value, which are immutable and shared with its other owners.
```maxon
typealias Num = int(i64.min to i64.max)

type Point
	export var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function bump(mutates self)
		n = 0
	end 'bump'
end 'Point'

typealias Points = Array with Point

typealias FrozenRows = Array with (frozen with Points)

typealias FrozenEach = Array with (frozen with Point)

typealias PointMap = Map with String, Point

typealias PointList = List with Point

type Box
	export var pts as frozen with Points

	static function make() returns Self
		return Self{pts: freeze(made())}
	end 'make'

	function head() returns borrowed Point
		return try pts.get(0) otherwise panic("no")
	end 'head'

	function walkOwn(mutates self)
		for mutates p in pts 'each'
			p.n = 9
		end 'each'
	end 'walkOwn'
end 'Box'

function made() returns Points
	var items = Points.create(0)
	items.push(Point.create(1))
	return items
end 'made'

function setN(mutates p Point)
	p.n = 9
end 'setN'

function rowsOfFrozen()
	var rows = FrozenRows.create(0)
	rows.push(freeze(made()))
	for mutates fp in rows 'outer'
		for mutates p in fp 'inner'
			p.n = 9
		end 'inner'
	end 'outer'
end 'rowsOfFrozen'

function eachFrozen()
	var each = FrozenEach.create(0)
	each.push(freeze(Point.create(1)))
	for mutates p in each 'e'
		p.n = 9
	end 'e'
end 'eachFrozen'

function eachFrozenSet()
	var each = FrozenEach.create(0)
	each.push(freeze(Point.create(1)))
	for mutates p in each 'e'
		setN(p)
	end 'e'
end 'eachFrozenSet'

function wholeReplace()
	var fr = freeze(made())
	for mutates p in fr 'e'
		p = Point.create(9)
	end 'e'
end 'wholeReplace'

function exchangePlain()
	let fr = freeze(made())
	for p in fr 'e'
		_ = exchange(p, value: Point.create(9))
	end 'e'
end 'exchangePlain'

function borrowedHead()
	var b = Box.make()
	b.head().n = 9
	setN(b.head())
end 'borrowedHead'

function mapGet()
	var m = PointMap.create()
	m.upsert("a", value: Point.create(1))
	var fm = freeze(m)
	setN(try fm.get("a") otherwise panic("no"))
	for (k, v) in fm 'e'
		setN(v)
	end 'e'
end 'mapGet'

function listGet()
	var l = PointList.create()
	l.append(Point.create(1))
	var fl = freeze(l)
	setN(try fl.get(0) otherwise panic("no"))
end 'listGet'

function indexed()
	var fr = freeze(made())
	for i in 0 upto fr.count() 'e'
		(try fr.get(i) otherwise panic("x")).bump()
		setN(try fr.get(i) otherwise panic("x"))
	end 'e'
end 'indexed'

function main() returns ExitCode
	rowsOfFrozen()
	eachFrozen()
	eachFrozenSet()
	wholeReplace()
	exchangePlain()
	borrowedHead()
	mapGet()
	listGet()
	indexed()
	var b = Box.make()
	b.walkOwn()
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/readonly-element-types/error.f1.maxon:38:20: a 'for mutates' changes the elements of the array it walks, and those of 'self.pts' are the contents of a frozen value, which are immutable and shared with its other owners; walk a copy, 'var c = thaw(...)', or drop 'mutates'
error E3197: specs/readonly-element-types/error.f1.maxon:39:4: 'p.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
error E3197: specs/readonly-element-types/error.f1.maxon:58:20: a 'for mutates' changes the elements of the array it walks, and those of 'fp' are the contents of a frozen value, which are immutable and shared with its other owners; walk a copy, 'var c = thaw(...)', or drop 'mutates'
error E3197: specs/readonly-element-types/error.f1.maxon:59:4: 'p.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
error E3197: specs/readonly-element-types/error.f1.maxon:68:3: 'p.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
error E3197: specs/readonly-element-types/error.f1.maxon:76:8: the mutates parameter 'p' of 'setN' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
error E3197: specs/readonly-element-types/error.f1.maxon:82:19: a 'for mutates' changes the elements of the array it walks, and those of 'fr' are the contents of a frozen value, which are immutable and shared with its other owners; walk a copy, 'var c = thaw(...)', or drop 'mutates'
error E3197: specs/readonly-element-types/error.f1.maxon:83:3: 'p' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
error E3197: specs/readonly-element-types/error.f1.maxon:90:16: 'p' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
error E2013: specs/readonly-element-types/error.f1.maxon:96:2: 'head' returns a borrowed place to be read, so what it gives cannot be assigned; change the place it borrows from instead, or change a copy: 'var x = head(...).clone()'
error E2013: specs/readonly-element-types/error.f1.maxon:97:9: 'head' returns a borrowed place to be read, so what it gives cannot be passed to the 'mutates' parameter 'p'; change the place it borrows from instead, or change a copy: 'var x = head(...).clone()'
error E3197: specs/readonly-element-types/error.f1.maxon:104:7: 'get' lends from 'fm', whose contents are those of a frozen value, immutable and shared with its other owners, so what it gives cannot be passed to the 'mutates' parameter 'p'; change a copy: 'var c = thaw(...)'
error E2013: specs/readonly-element-types/error.f1.maxon:106:8: 'v' borrows part of what the call it is bound to lends from and cannot be changed; copy it into a var first: 'var x = v.clone()', or change the subject itself instead of a binding of it
error E3197: specs/readonly-element-types/error.f1.maxon:114:7: 'get' lends from 'fl', whose contents are those of a frozen value, immutable and shared with its other owners, so what it gives cannot be passed to the 'mutates' parameter 'p'; change a copy: 'var c = thaw(...)'
error E3197: specs/readonly-element-types/error.f1.maxon:120:4: 'get' lends from 'fr', whose contents are those of a frozen value, immutable and shared with its other owners, so what it gives cannot be passed to the 'mutates' parameter 'self'; change a copy: 'var c = thaw(...)'
error E3197: specs/readonly-element-types/error.f1.maxon:121:8: 'get' lends from 'fr', whose contents are those of a frozen value, immutable and shared with its other owners, so what it gives cannot be passed to the 'mutates' parameter 'p'; change a copy: 'var c = thaw(...)'
```

<!-- test: error.f2 -->
A program of the review of constant fits, `review-num/f2.maxon`, is refused: 'b' is part of a frozen value, whose contents are immutable and shared with its other owners.
```maxon
typealias Num = int(i64.min to i64.max)

interface Bumper
	function bump(mutates self)
	function value() returns Num
end 'Bumper'

type Point implements Bumper
	export var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function bump(mutates self)
		n = 9
	end 'bump'

	function value() returns Num
		return n
	end 'value'
end 'Point'

typealias Points = Array with Point

typealias Bumpers = Array with Bumper

typealias Pair = (Points, Num)

typealias MaybePoint = Option with Point

type Inner
	export var p as Point

	static function create() returns Self
		return Self{p: Point.create(1)}
	end 'create'
end 'Inner'

typealias Inners = Array with Inner

function made() returns Points
	var items = Points.create(0)
	items.push(Point.create(1))
	return items
end 'made'

function bumpAny(mutates v T) uses T where T implements Bumper
	v.bump()
end 'bumpAny'

function interfaceElements()
	var bs = Bumpers.create(0)
	bs.push(Point.create(1))
	let fr = freeze(bs)
	for b in fr 'e'
		b.bump()
	end 'e'
	parallel b in fr 'p'
		b.bump()
	end 'p'
end 'interfaceElements'

function genericOnElement()
	let fr = freeze(made())
	for (i, p) in fr.enumerated() 'e'
		bumpAny(p)
	end 'e'
end 'genericOnElement'

function tupleFrozen()
	var t = freeze((made(), 1 as Num))
	for mutates p in t.0 'e'
		p.n = 9
	end 'e'
end 'tupleFrozen'

function nestedField()
	var xs = Inners.create(0)
	xs.push(Inner.create())
	let fr = freeze(xs)
	for x in fr 'e'
		x.p.bump()
		bumpAny(x.p)
	end 'e'
	parallel x in fr 'q'
		x.p.n = 3
	end 'q'
end 'nestedField'

function optionFrozen()
	let o = freeze(MaybePoint.some(Point.create(1)))
	match o 'm'
		some(p) then bumpAny(p)
		none then return
	end 'm'
end 'optionFrozen'

function main() returns ExitCode
	interfaceElements()
	genericOnElement()
	tupleFrozen()
	nestedField()
	optionFrozen()
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/readonly-element-types/error.f2.maxon:58:3: 'b' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
error E3197: specs/readonly-element-types/error.f2.maxon:61:3: 'b' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
error E3197: specs/readonly-element-types/error.f2.maxon:68:11: 'p' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
error E3197: specs/readonly-element-types/error.f2.maxon:74:21: a 'for mutates' changes the elements of the array it walks, and those of 't.0' are the contents of a frozen value, which are immutable and shared with its other owners; walk a copy, 'var c = thaw(...)', or drop 'mutates'
error E3197: specs/readonly-element-types/error.f2.maxon:75:3: 'p.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
error E3197: specs/readonly-element-types/error.f2.maxon:84:5: 'x.p' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
error E3197: specs/readonly-element-types/error.f2.maxon:85:13: 'x.p' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
error E3197: specs/readonly-element-types/error.f2.maxon:88:3: 'x.p.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
error E2013: specs/readonly-element-types/error.f2.maxon:95:24: 'p' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = p.clone()', or change the subject itself instead of a binding of it
```

<!-- test: error.f3 -->
A program of the review of constant fits, `review-num/f3.maxon`, is refused: a 'for mutates' changes the elements of the array it walks, and those of 'h.points' are the contents of a frozen value, which are immutable and shared with its other owners.
```maxon
typealias Num = int(i64.min to i64.max)

type Point
	export var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Point'

typealias Points = Array with Point

type Holder
	export var points as Points

	static function create() returns Self
		var items = Points.create(0)
		items.push(Point.create(1))
		return Self{points: items}
	end 'create'
end 'Holder'

typealias Holders = Array with Holder

function frozenRecord()
	var h = freeze(Holder.create())
	for mutates p in h.points 'e'
		p.n = 9
	end 'e'
end 'frozenRecord'

function frozenHolders()
	var hs = Holders.create(0)
	hs.push(Holder.create())
	let fr = freeze(hs)
	for h in fr 'e'
		for mutates p in h.points 'i'
			p.n = 9
		end 'i'
	end 'e'
	parallel h in fr 'p'
		for mutates p in h.points 'q'
			p.n = 9
		end 'q'
	end 'p'
end 'frozenHolders'

function frozenHoldersEnumerated()
	var hs = Holders.create(0)
	hs.push(Holder.create())
	var fr = freeze(hs)
	for (i, h) in fr.enumerated() 'e'
		for mutates p in h.points 'i'
			p.n = 9
		end 'i'
	end 'e'
end 'frozenHoldersEnumerated'

function main() returns ExitCode
	frozenRecord()
	frozenHolders()
	frozenHoldersEnumerated()
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/readonly-element-types/error.f3.maxon:28:21: a 'for mutates' changes the elements of the array it walks, and those of 'h.points' are the contents of a frozen value, which are immutable and shared with its other owners; walk a copy, 'var c = thaw(...)', or drop 'mutates'
error E3197: specs/readonly-element-types/error.f3.maxon:29:3: 'p.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
error E3197: specs/readonly-element-types/error.f3.maxon:38:22: a 'for mutates' changes the elements of the array it walks, and those of 'h.points' are the contents of a frozen value, which are immutable and shared with its other owners; walk a copy, 'var c = thaw(...)', or drop 'mutates'
error E3197: specs/readonly-element-types/error.f3.maxon:39:4: 'p.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
error E3197: specs/readonly-element-types/error.f3.maxon:43:22: a 'for mutates' changes the elements of the array it walks, and those of 'h.points' are the contents of a frozen value, which are immutable and shared with its other owners; walk a copy, 'var c = thaw(...)', or drop 'mutates'
error E3197: specs/readonly-element-types/error.f3.maxon:44:4: 'p.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
error E3197: specs/readonly-element-types/error.f3.maxon:54:22: a 'for mutates' changes the elements of the array it walks, and those of 'h.points' are the contents of a frozen value, which are immutable and shared with its other owners; walk a copy, 'var c = thaw(...)', or drop 'mutates'
error E3197: specs/readonly-element-types/error.f3.maxon:55:4: 'p.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: f4 -->
A program of the review of constant fits, `review-num/f4.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Num = int(i64.min to i64.max)

typealias Nums = Array with Num

type Holder
	export var count as Num
	export var pts as frozen with Nums

	static function create() returns Self
		var items = Nums.create(0)
		items.push(1)
		return Self{count: 0, pts: freeze(items)}
	end 'create'

	function bump(mutates self)
		count = try count + 1 otherwise 0
	end 'bump'
end 'Holder'

typealias Holders = Array with Holder

typealias Shared = Array with (frozen with Nums)

function setCount(mutates h Holder)
	h.count = 7
end 'setCount'

function main() returns ExitCode
	var hs = Holders.create(0)
	hs.push(Holder.create())
	for mutates h in hs 'e'
		h.count = 5
		h.bump()
		setCount(h)
		var fresh = Nums.create(0)
		fresh.push(2)
		h.pts = freeze(fresh)
	end 'e'
	parallel h in hs 'p'
		h.count = 3
	end 'p'
	var sh = Shared.create(0)
	sh.push(freeze(Nums.create(0)))
	for mutates s in sh 'f'
		var fresh = Nums.create(0)
		fresh.push(4)
		s = freeze(fresh)
	end 'f'
	let h0 = hs.get(0)
	let s0 = sh.get(0)
	print("{h0.count} {try h0.pts.get(0) otherwise 0} {try s0.get(0) otherwise 0}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 2 4
```

<!-- test: error.f5 -->
A program of the review of constant fits, `review-num/f5.maxon`, is refused: the mutates parameter 'p' of 'setN' would change or keep the contents of a frozen value, which are immutable and shared.
```maxon
typealias Num = int(i64.min to i64.max)

type Point
	export var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Point'

typealias FrozenEach = Array with (frozen with Point)

function setN(mutates p Point)
	p.n = 9
end 'setN'

function main() returns ExitCode
	var each = FrozenEach.create(0)
	each.push(freeze(Point.create(1)))
	for mutates p in each 'e'
		setN(p)
	end 'e'
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/readonly-element-types/error.f5.maxon:22:8: the mutates parameter 'p' of 'setN' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: error.f6 -->
A program of the review of constant fits, `review-num/f6.maxon`, is refused: 'slot' lends a place to be changed, and 'self.pts' is part of a frozen value, which nothing changes.
```maxon
typealias Num = int(i64.min to i64.max)

type Point
	export var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Point'

typealias Points = Array with Point

type Box
	var pts as frozen with Points

	static function make() returns Self
		var items = Points.create(0)
		items.push(Point.create(1))
		return Self{pts: freeze(items)}
	end 'make'

	function slot(mutates self) returns borrowed Point
		return try pts.get(0) otherwise panic("no")
	end 'slot'

	function value() returns Num
		return (try pts.get(0) otherwise panic("no")).n
	end 'value'
end 'Box'

function setN(mutates p Point)
	p.n = 9
end 'setN'

function main() returns ExitCode
	let shared = freeze(Points.create(0))
	var b = Box.make()
	let before = b.value()
	setN(b.slot())
	print("{before} {b.value()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/readonly-element-types/error.f6.maxon:24:14: 'slot' lends a place to be changed, and 'self.pts' is part of a frozen value, which nothing changes; return a place outside it, or take 'self' as a let to lend it to be read
```

<!-- test: fr1 -->
A program of the review of constant fits, `review-num/fr1.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Full = int(0 to u64.max)

enum Tok
	first = 18446744073709551518
	second = 1
end 'Tok'

enum Other
	a = 18446744073709551518
	b = 2
end 'Other'

let Big = Other.a

function nameOf(o Other) returns String
	let t = try Tok.fromRawValue(o.rawValue) otherwise return "none"
	return t.name
end 'nameOf'

function nameOfConst() returns String
	let t = try Tok.fromRawValue(Big.rawValue) otherwise return "none"
	return t.name
end 'nameOfConst'

function nameOfMax() returns String
	let t = try Tok.fromRawValue(u64.max - 97) otherwise return "none"
	return t.name
end 'nameOfMax'

function main() returns ExitCode
	print("{nameOf(Other.a)} {nameOf(Other.b)} {nameOfConst()} {nameOfMax()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
first none first first
```

<!-- test: error.r19-lent -->
A program of the review of constant fits, `review-num2/r19_lent.maxon`, is refused: 'viaWhole' lends a place to be changed, and 'self.whole.pts' is part of a frozen value, which nothing changes.
```maxon
typealias Num = int(i64.min to i64.max)

type Point
	export var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Point'

typealias Points = Array with Point

type Inner
	export var pts as Points

	static function make() returns Self
		var items = Points.create(0)
		items.push(Point.create(1))
		return Self{pts: items}
	end 'make'
end 'Inner'

type Box
	var plain as Points
	var whole as frozen with Inner

	static function make() returns Self
		var items = Points.create(0)
		items.push(Point.create(1))
		return Self{plain: items, whole: freeze(Inner.make())}
	end 'make'

	function viaPlain(mutates self) returns borrowed Point
		return try plain.get(0) otherwise panic("no")
	end 'viaPlain'

	function viaWhole(mutates self) returns borrowed Point
		return try whole.pts.get(0) otherwise panic("no")
	end 'viaWhole'
end 'Box'

function setN(mutates p Point)
	p.n = 9
end 'setN'

function main() returns ExitCode
	var b = Box.make()
	setN(b.viaPlain())
	setN(b.viaWhole())
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/readonly-element-types/error.r19-lent.maxon:39:20: 'viaWhole' lends a place to be changed, and 'self.whole.pts' is part of a frozen value, which nothing changes; return a place outside it, or take 'self' as a let to lend it to be read
```

<!-- test: r21-frozen -->
A program of the review of constant fits, `review-num2/r21_frozen.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias FrozenCounters = Array with (frozen with Counter)

function replace(mutates c frozen with Counter)
	c = freeze(Counter.create(try c.n + 10 otherwise 0))
end 'replace'

function look(c Counter) returns Integer
	return c.n
end 'look'

function main() returns ExitCode
	var counters = FrozenCounters.create(0)
	counters.push(freeze(Counter.create(1)))
	counters.push(freeze(Counter.create(2)))
	for mutates c in counters 'each'
		replace(c)
	end 'each'
	for c in counters 'show'
		print("{look(c)}\n")
	end 'show'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
11
12
```

<!-- test: error.r22-frozenlet -->
A program of the review of constant fits, `review-num2/r22_frozenlet.maxon`, is refused: the mutates parameter 'c' of 'bump' would change or keep the contents of a frozen value, which are immutable and shared.
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

function bump(mutates c Counter) returns Integer
	c.n = 9
	return c.n
end 'bump'

function keep(consumes c Counter) returns Integer
	return c.n
end 'keep'

function main() returns ExitCode
	let f = freeze(Counter.create(1))
	var g = freeze(Counter.create(2))
	print("{bump(f)}\n")
	print("{bump(g)}\n")
	let h = function() gives bump(f)
	print("{h()} {keep(g)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/readonly-element-types/error.r22-frozenlet.maxon:24:15: the mutates parameter 'c' of 'bump' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
error E3197: specs/readonly-element-types/error.r22-frozenlet.maxon:25:15: the mutates parameter 'c' of 'bump' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
error E3197: specs/readonly-element-types/error.r22-frozenlet.maxon:26:32: the mutates parameter 'c' of 'bump' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: error.r23-consumes -->
A program of the review of constant fits, `review-num2/r23_consumes.maxon`, is refused: the consumes parameter 'c' of 'keep' would change or keep the contents of a frozen value, which are immutable and shared.
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

function bump(mutates c Counter) returns Integer
	c.n = 9
	return c.n
end 'bump'

function keep(consumes c Counter) returns Integer
	return c.n
end 'keep'

function main() returns ExitCode
	let f = freeze(Counter.create(1))
	var g = freeze(Counter.create(2))
	print("{keep(g)} {f.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/readonly-element-types/error.r23-consumes.maxon:24:15: the consumes parameter 'c' of 'keep' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```
