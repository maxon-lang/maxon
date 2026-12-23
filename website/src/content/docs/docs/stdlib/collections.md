---
title: Collections
description: Array, List, Map, Set, Vector, Range, iterators, and the collection interfaces.
sidebar:
  order: 3
---

## Array

`Array` is a growable, contiguous, generic sequence. Declare a concrete type with `typealias`, or write a
literal: `[1, 2, 3]`. `Array` implements `Iterable` and `Cloneable`; it is also `Hashable` and `Equatable`
when its element is. `equals` (and `==`) compares two arrays element by element through the element's own
`equals`, and equal arrays hash equal. `hash()` is a [`Hasher`](/docs/stdlib/data/#hasher) fold, so it differs between
processes. An array whose elements are equal exactly when their bits are (every integer type, `Byte`
included, and a payload-free enum that declares neither `hash` nor `equals`) is folded as one run of its
storage bytes; any other array (`float`, `String`, an element with its own `hash` or `equals`)
folds each element's `hash()` in turn.

```maxon
typealias Score = int(i64.min to i64.max)

typealias ScoreArray = Array with Score

function main() returns ExitCode
	var a = ScoreArray.create(0)
	a.push(5)
	a.push(1)
	a.push(4)
	let last = a.pop()
	a.insert(0, value: 9)
	a.sort()
	for x in a 'each'
		print("{x} ")
	end 'each'
	a.sortBy(function(x Score, y Score) gives y.compare(x))
	let first = try a.first() otherwise 0
	let missing = try a.get(50) otherwise -1
	print("\n{last} {first} {missing} {a.contains(9)}\n")
	return 0
end 'main'
```

Output: `1 5 9` and `4 9 -1 true`.

### Creating

| Member | Returns | Description |
|--------|---------|-------------|
| `Array.create(0)` | `Array` | An empty array. A call with no argument is refused at compile time (E3195): every array states its capacity. |
| `Array.create(n)` | `Array` | `n` zero-valued elements, in one allocation when they take at most 232 bytes. `n` is an `ElementIndex`. Refused at compile time (E3106) for an element type with no zero value — a struct, a `String`, a nested container, a `Promise`, a ranged alias that excludes 0, or an enum or union whose raw values include no 0; create those with `create(n, zeroed: false)`. `create(n, zeroed: true)` follows the same rule. |
| `Array.create(n, zeroed: false)` | `Array` | An empty array with room for `n` elements, in one allocation when they take at most 232 bytes; append with `push`. `n` is an `ElementIndex` and `zeroed:` is a literal `true` or `false`. Available for every element type. |
| `[a, b, c]` | `Array` | A literal; its element type is inferred from context or from the first element. |
| `clone()` | `Array` | An independent copy. Each record, `String` or union element is cloned; an array of scalars shares its storage copy-on-write, which separates on the first write to either, unless the storage was created at a known size of at most 256 bytes, which is copied at once. An element that is a record holding a field at an interface type is copied through that field's conformer; an element held at an interface type itself is refused (an element slot is one machine word). A copy of an element that is or holds a promise is E3141, here and at `slice` and `append`. |
| `Array.from(source Iterable)` | `Array` | Collect every element of an iterable, called through an alias (`ScoreArray.from(range)`). The iterable must bind `Element` to the alias's own element (E3127). |
| `Array.ElementArray` | alias | `Array with Element`, the array of the same element; declared where `Element` is `Equatable`. A program's extension of `Array` may name it bare. |
| `Array.init(managed)` | `Array` | Wrap raw compiler-managed storage; used by the compiler and the library. |
| `managed` | field | The array's raw storage, for `appendMemory` and library code. Library tier: reading it elsewhere is E3185. |

### Reading

| Member | Returns | Description |
|--------|---------|-------------|
| `count()` | `Count` | Number of elements. |
| `isEmpty()` | `bool` | True when `count()` is 0. |
| `capacity()` | `int(i64.min to i64.max)` | Slots allocated. Negative when the storage is not this array's own yet: `-1` for a slice view that has not been written, other negative values for a literal's or a module-level constant's read-only storage. Treat any negative value as "not owned yet". A `clone` owns its storage and reports its length, which is 0 for an empty array. |
| `get(index)` | `borrowed Element` | Lends the element, so the array still owns it; a copy is `.clone()`. Throws `ArrayError.indexOutOfBounds` at or past `count()`, `ArrayError.emptySlot` for a slot that was never written. |
| `first()` | `borrowed Element` | Lends the element. Throws like `get(0)`. |
| `last()` | `borrowed Element` | Lends the element. Throws `indexOutOfBounds` when empty. |
| `slice(start, endIndex)` | `ArrayView with Element` | A view of the elements `[start, endIndex)` that owns nothing and holds a borrow of the array. Throws `indexOutOfBounds` for a reversed or out-of-range pair; nothing is clamped. A view is read, iterated and passed to a `let` parameter of the view's type; keeping or changing one, storing it or returning it past the array is refused, and `toArray()` is the copy. |
| `findFirst(element Element)` | `ElementIndex` | The index of the first element equal to `element`; throws `ArraySearchError.notFound`. Requires `Element implements Equatable`. |
| `findFirstWhere(keep function(Element) returns bool)` | `ElementIndex` | The index of the first element `keep` holds for, as Go's `slices.IndexFunc` finds it; throws `ArraySearchError.notFound`. Any element type. `containsWhere(keep)`, Go's `slices.ContainsFunc`, is the iterable's. |
| `binarySearch(target Element)` | `(ElementIndex, bool)` | In a sorted array, where `target` is or would go to keep it sorted, and whether it is there, as Go's `slices.BinarySearch` answers: the first index whose element is not below `target`, and whether that element equals it. Requires `Element implements Comparable`. |
| `binarySearchBy(probe function(Element) returns Ordering)` | `(ElementIndex, bool)` | `binarySearch` for an array sorted by what `probe` compares, as Go's `slices.BinarySearchFunc`: `probe` says how an element compares to a target it captures (`lessThan` before it, `equalTo`, `greaterThan` after it). Any element type. |
| `joined(separator String = "")` | `String` | The elements written one after another as interpolation writes them, with `separator` between each two. Requires `Element implements Stringable`. |
| `contains(element Element)` | `bool` | Element test. Requires `Element implements Equatable`. |
| `containsSequence(sequence Array)` | `bool` | True when `sequence` occurs contiguously. An empty sequence is always contained. Requires `Element implements Equatable`. |

### Writing

| Member | Description |
|--------|-------------|
| `set(index, consumes value Element)` | Replace an element. Throws `indexOutOfBounds` at or past `count()`, even when capacity exists there. |
| `push(consumes value Element)` | Move one element in at the end. |
| `append(other Array)` | Append every element of another array. |
| `appendMemory(source)` | Append every element of raw storage (another array's `managed`) without wrapping it in an `Array`. Its argument is library-tier storage, so library code calls it; a program appends another array with `append`. |
| `pop()` | Remove and return the last element. Throws `indexOutOfBounds` when empty. |
| `insert(at, consumes value Element)` | Insert, shifting later elements right. An `at` past the end appends. |
| `remove(at)` | Remove and return the element at `at`. Throws `indexOutOfBounds`. |
| `swapRemove(at)` | Remove and return the element at `at` in constant time by moving the last element into the gap, so the order of the rest changes. Throws as `remove` does. |
| `awaitAny(mutates self)` | Wait for a promise to finish and return its `ElementIndex`. Each promise can have only one waiter, so use a `var` array or a `mutates` parameter or receiver. All promises remain in the array. An empty array panics. |
| `dropEmpty(consumes self)` | End an empty array whose elements cannot be dropped. |
| `clear()` | Remove every element, keeping the capacity. |

### Capacity and length

| Member | Description |
|--------|-------------|
| `reserve(minCapacity)` | Ensure an existing array has at least `minCapacity` slots; a new array is sized by `create(n, zeroed: false)`. A capacity no allocation can satisfy (`u64.max`) panics. |
| `resize(newLength)` | Set the length. Growing exposes zero-valued elements, and which half a call is is known only when it runs, so the call is refused at compile time (E3106), a shrink included, for an element type that is not a plain value — a struct, a `String`, a nested container, a `Promise` — and for a ranged alias that excludes 0 or an enum or union whose raw values include no 0, as `create(n)` is. Use `growFilled` or `truncate` for those. |
| `truncate(newLength)` | Shorten to `newLength`, releasing the removed elements. A longer `newLength` does nothing. |
| `growFilled(newLength, value Element)` | Lengthen to `newLength`, setting only the added elements to `value`. Grows capacity geometrically, so repeated small extensions stay amortized linear. A shorter `newLength` does nothing. |
| `refill(newLength, value Element)` | Set the length to `newLength` and write `value` into every element, growing or shrinking. |

An array grows by doubling while small and eases toward 1.25x once it is large.

### Sorting

| Member | Description |
|--------|-------------|
| `sort()` | Stable sort by `Comparable.compare`. Requires `Element implements Comparable`. |
| `sortUnstable()` | Unstable sort (pattern-defeating quicksort). Requires `Element implements Comparable`. |
| `sortBy(cmp function(Element, Element) returns Ordering)` | Stable sort by a comparator; any element type. |
| `sortUnstableBy(cmp function(Element, Element) returns Ordering)` | Unstable sort by a comparator. |

### Iterating

| Member | Returns | Description |
|--------|---------|-------------|
| `createIterator()` | `ArrayIterator` | Positioned at the first element. Throws `IterationError.exhausted` when empty. |
| `cursor()` | `ArrayIterator` | The same as `createIterator()`. |
| `filter(consumes self, keep function(Element) returns bool)` | `Array` | The elements `keep` holds for, in order: the array is consumed, each kept element is moved into the result and the rest are dropped, so nothing is copied and an element of any type is kept. Requires `Element implements Droppable`. |
| `swap(mutates self, i ElementIndex, j ElementIndex)` | — | Exchanges the elements at `i` and `j` in place, moving them between their slots; an index at or past `count()` panics. |
| `hash()` | `HashValue` | The array's hash, where its element is `Hashable` and `Equatable`: a [`Hasher`](/docs/stdlib/data/#hasher) fold, so it differs between processes. |

`map` and `containsWhere(predicate)` come from [Iterable](#interfaces), and so does `filter` for an array that is borrowed rather than consumed: it copies each kept element.

### ArrayError

```maxon
enum ArrayError implements Error
	indexOutOfBounds
	emptySlot
end 'ArrayError'
```

`indexOutOfBounds`: the index was outside `[0, count())`. `emptySlot`: the index was inside and the slot
there was never filled.

### ArraySearchError

```maxon
enum ArraySearchError implements Error
	notFound
end 'ArraySearchError'
```

`notFound`: `findFirst` found no element equal to the one it was given, or `findFirstWhere` no element a test holds for.

### ArrayView

A view that `Array.slice` returns searches as the array does, over the run it sees, and its indexes are in the view:

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `findFirst(element Element)` | `ElementIndex` | `ArraySearchError` | The index in the view of its first element equal to `element`. Requires `Element implements Equatable`. |
| `findFirstWhere(keep function(Element) returns bool)` | `ElementIndex` | `ArraySearchError` | The index in the view of its first element that `keep` holds for, as Go's `slices.IndexFunc` finds it. |
| `containsWhere(keep function(Element) returns bool)` | `bool` | — | Whether `keep` holds for an element of the view, as Go's `slices.ContainsFunc` tests. |
| `binarySearch(target Element)` | `(ElementIndex, bool)` | — | Where `target` is in the view, which is sorted, or would go to keep it sorted, and whether it is there, as Go's `slices.BinarySearch` answers. Requires `Element implements Comparable`. |
| `binarySearchBy(probe function(Element) returns Ordering)` | `(ElementIndex, bool)` | — | `binarySearch` for a view sorted by what `probe` compares, as Go's `slices.BinarySearchFunc`. |

## List

`List` is a ring buffer over an array: O(1) insertion and removal at both ends and O(1) access by index, and O(n) insertion
and removal in the middle, which move the elements on the nearer side of the index. It implements
`Iterable` and array construction: `List from [1, 2, 3]`, an array literal. An `Array` value after `from` is refused
(`E3005`); a list is filled from one by appending each element.

| Member | Returns | Complexity | Description |
|--------|---------|-----------|-------------|
| `List.create()` | `List` | O(1) | An empty list. |
| `count()` | `Count` | O(1) | Number of elements. |
| `isEmpty()` | `bool` | O(1) | True when empty. |
| `first()` | `borrowed Element` | O(1) | Lends the element; throws `ArrayError` when empty. A copy is `.clone()`. |
| `last()` | `borrowed Element` | O(1) | Lends the element; throws `ArrayError` when empty. |
| `get(index)` | `borrowed Element` | O(1) | Lends the element; throws `ArrayError.indexOutOfBounds`. |
| `prepend(consumes value Element)` | — | O(1) | Move `value` to the front. |
| `append(consumes value Element)` | — | O(1) | Move `value` to the back. |
| `insert(at, consumes value Element)` | — | O(n) | `at` may be `0` through `count()`. Past `count()` throws `ArrayError.indexOutOfBounds`. Needs an `Element` that can be dropped. |
| `removeFirst()` | `Element` | O(1) | Throws `ArrayError` when empty. |
| `removeLast()` | `Element` | O(1) | Throws `ArrayError` when empty. |
| `remove(at)` | `Element` | O(n) | Throws `ArrayError.indexOutOfBounds`. |
| `clear()` | — | O(n) | Remove every element. Needs an `Element` that can be dropped. |
| `dropEmpty(consumes self)` | — | O(1) | End an empty list of values that have destructors. |
| `clone()` | `List` | O(n) | The built-in deep copy, as of every `Copyable` type. A copy of an element that is or holds a promise is E3141. |
| `createIterator()` | `ListIterator` | O(1) | Throws `IterationError.exhausted` when empty. |
| `List.ElementArray` | alias | — | `Array with Element`, the array of the list's element. |

`ListIterator` implements `Iterator with Element`:

| `ListIterator` member | Returns | Throws | Description |
|-----------------------|---------|--------|-------------|
| `current()` | `borrowed Element` | — | Lends the element at the position; the list keeps it. |
| `advance()` | — | `IterationError` | Moves to the next element, wrapping round the ring; `exhausted` after the last. |

The list's throwing methods throw `ArrayError`.

```maxon
typealias Score = int(i64.min to i64.max)

typealias ScoreList = List with Score

function main() returns ExitCode
	var list = ScoreList.create()
	list.append(2)
	list.prepend(1)
	try list.insert(2, value: 3) otherwise panic("index is within [0, count]")
	let front = try list.removeFirst() otherwise 0
	for value in list 'each'
		print("{value} ")
	end 'each'
	print("\n{front} {list.count()}\n")
	return 0
end 'main'
```

Output: `2 3` and `1 2`.

## Map

`Map` is a hash table from keys to values. The key type must be `Hashable` and `Equatable`. Maps are built
with `create()` or a dictionary literal `["a": 1, "b": 2]`, and iterate as `(key, value)` tuples in table
order, which is unspecified and, for keys that hash through the process seed, differs from run to run.
The seed's resistance to keys chosen to collide covers `String`, `Character` and `Array` keys and keys
whose `hash()` is built with [`Hasher`](/docs/stdlib/data/#hasher); integer and float keys hash without it. The table
resizes when it is three-quarters full.

| Member | Returns | Description |
|--------|---------|-------------|
| `Map.create()` | `Map` | An empty map. |
| `insert(consumes key Key, consumes value Value)` | — | Add a new entry. Throws `MapError.keyAlreadyExists` when the key is present. |
| `upsert(consumes key Key, consumes value Value)` | — | Add the entry, or replace the value of an existing key. |
| `get(key Key)` | `borrowed Value` | Lends the value; throws `MapError.keyNotFound`. A copy is `.clone()`. |
| `contains(key Key)` | `bool` | Key test. |
| `remove(key Key)` | `bool` | Remove the entry; true when the key was present. |
| `count()` | `EntryCount` | Number of entries. |
| `getCapacity()` | table capacity | Total slots in the table: `0` for a map from `create()` until its first insert, `16` after that for a small map. A table is rebuilt, at its capacity or twice it, once its entries plus the removals since its last rebuild reach 3/4 of the slots, so the capacity after a run of inserts and removes follows that sequence. |
| `clone()` | `Map` | The built-in independent copy of every key and value; writing either map leaves the other unchanged. A map whose values are or hold promises is E3141. |
| `createIterator()` | `MapIterator` | Throws `IterationError.exhausted` when empty. |

`MapIterator` implements `Iterator with (Key, Value)`:

| `MapIterator` member | Returns | Throws | Description |
|----------------------|---------|--------|-------------|
| `current()` | `borrowed (Key, Value)` | — | The entry at the position, a pair of lent key and value. |
| `key()` | `borrowed Key` | — | The key of the current entry alone, which a `Set` walks. |
| `advance()` | — | `IterationError` | Moves to the next entry in table order; `exhausted` after the last. |

`insert` and `upsert` take the key and the value `consumes`: a value built for the call moves in with no copy, and a caller
that goes on using its key writes `key.clone()`. A key that is an element of a collection is E3901, and one used after the
call is E3102. A frozen value given for a key or value of the type it holds is E3197; `thaw(...)` gives an owned copy. The
table owns its keys, which it never writes, so a key's hash stays the one it was filed under. `insert`, `upsert` and `remove`
need a `Key` and a `Value` that can be dropped.

### MapError

```maxon
enum MapError implements Error
	keyNotFound
	keyAlreadyExists
end 'MapError'
```

`keyNotFound`: `get` was given a key the map does not hold. `keyAlreadyExists`: `insert` was given a key the map holds.

### Using a Map

```maxon
typealias Age = int(0 to 150)

typealias Ages = Map with String, Age

function main() returns ExitCode
	var ages = Ages.create()
	try ages.insert("ann", value: 30) otherwise panic("new key")
	try ages.insert("ann", value: 31) otherwise 'duplicate'
		print("ann is already present\n")
	end 'duplicate'
	ages.upsert("bob", value: 25)
	ages.upsert("ann", value: 32)
	let ann = try ages.get("ann") otherwise 0
	print("{ann} {ages.contains("bob")} {ages.remove("bob")} {ages.count()}\n")
	for (name, age) in ages 'each'
		print("{name}: {age}\n")
	end 'each'
	return 0
end 'main'
```

Output: `ann is already present`, `32 true true 1`, `ann: 32`.

## Set

`Set` is a hash set. The element type must be `Hashable` and `Equatable`. Build one with `create()`,
`Set from [1, 2, 3]`, an array literal; an `Array` value after `from` is refused (`E3005`), and a set is filled from
one by inserting each element. Iteration order is unspecified and, for
elements that hash through the process seed, differs from run to run. The seed's resistance to elements
chosen to collide covers `String`, `Character` and `Array` elements and elements whose `hash()` is built
with [`Hasher`](/docs/stdlib/data/#hasher); integer and float elements hash without it.

| Member | Returns | Description |
|--------|---------|-------------|
| `Set.create()` | `Set` | An empty set. |
| `insert(consumes element Element)` | — | Move an element in; inserting a present element does nothing. Needs an `Element` that can be dropped. |
| `contains(element Element)` | `bool` | Membership test. |
| `remove(element Element)` | `bool` | Remove; true when the element was present. |
| `count()` | `MemberCount` | Number of elements. |
| `getCapacity()` | table capacity | Total slots in the table. A table is rebuilt, at its capacity or twice it, once its members plus the removals since its last rebuild reach 3/4 of the slots, so the capacity after a run of inserts and removes follows that sequence. |
| `clone()` | `Set` | The built-in independent copy of every element; changing either set leaves the other unchanged. |
| `createIterator()` | `SetIterator` | Throws `IterationError.exhausted` when empty. |

`SetIterator` implements `Iterator with Element`:

| `SetIterator` member | Returns | Throws | Description |
|----------------------|---------|--------|-------------|
| `current()` | `borrowed Element` | — | The element at the position. |
| `advance()` | — | `IterationError` | Moves to the next element in table order; `exhausted` after the last. |

`insert` takes the element `consumes`, as `Map.insert` takes a key: an element built for the call moves in with no copy, and a
caller that goes on using it writes `element.clone()`. The set owns its elements, which it never writes.

```maxon
typealias Tags = Set with String

function main() returns ExitCode
	var tags = Tags.create()
	tags.insert("red")
	tags.insert("red")
	tags.insert("blue")
	print("{tags.count()} {tags.contains("red")} {tags.remove("red")} {tags.count()}\n")
	return 0
end 'main'
```

Output: `2 true true 1`.

## Cell

`Cell with T` is a named place that holds one `T` or none (maxon's `Slot`). `T` is any type, a noncopyable one included. A cell
is an ordinary record, so it lives in a field and inside an `isolated` region. It keeps its value in an array of none or one,
so a value that is 0 is a value, and a value moves in with `fill` and out with `take`; `held` lends it in place.

```maxon
type Job
	export var n as ElementIndex

	static function create(n ElementIndex) returns Self
		return Self{n: n}
	end 'create'
end 'Job'

typealias JobCell = Cell with Job

function main() returns ExitCode
	var cell = JobCell.create("jobs")
	cell.fill(Job.create(3))
	print("{cell.isFull()} {cell.held().n}\n")
	let job = cell.take()
	print("{job.n} {cell.isEmpty()}\n")
	return 0
end 'main'
```

Output: `true 3` and `3 true`.

| Member | Returns | Description |
|--------|---------|-------------|
| `Cell.create(name String)` | `Cell` | An empty cell. `name` appears in the panic of a misuse. |
| `isEmpty()` / `isFull()` | `bool` | Whether the cell holds a value. |
| `fill(mutates self, consumes item T)` | — | Moves `item` into the cell. Panics naming the cell when it is full. |
| `replace(mutates self, consumes item T)` | — | Moves `item` in whether or not the cell was full, dropping what it held; `T` is `Droppable`. |
| `held()` | `borrowed T` | Lends the value and leaves it in the cell. Panics naming the cell when it is empty. |
| `take(mutates self)` | `T` | Moves the value out. Panics naming the cell when it is empty. |
| `clear(mutates self)` | — | Empties the cell, dropping what it held; an empty cell stays empty. `T` is `Droppable`. |

### Slots

`Slots with T` is a fixed number of slots, each holding one `T` or none, at indexes that never move. `put` fills an empty slot, `take` moves a value out and leaves its slot empty, and `get` lends the value in place; each misuse is a `SlotError` the caller handles. Whether a slot is filled is a flag of its own, never read off the value, which may be 0.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Slots.create(count ElementIndex)` | `Slots` | — | `count` empty slots. |
| `Slots.from(consumes values Array with T)` | `Slots` | — | A slot for each of `values`, in their order, every one filled: how slots of values that cannot be dropped, which `put` does not take, are filled. |
| `count()` | `Count` | — | How many slots there are, filled or empty. |
| `isEmpty(at ElementIndex)` | `bool` | — | Whether the slot at `at` holds nothing; a slot past the last holds nothing, so it answers true there rather than failing. |
| `put(mutates self, at ElementIndex, consumes value T)` | — | `SlotError` | Puts `value` in the empty slot at `at`; `full` where the slot holds a value, `outOfRange` past the last slot, dropping `value` either way. `T` is `Droppable`. |
| `replace(mutates self, at ElementIndex, consumes value T)` | — | `SlotError` | Puts `value` in the slot at `at`, dropping what it held; `outOfRange` past the last slot, dropping `value`. `T` is `Droppable`. |
| `take(mutates self, at ElementIndex)` | `T` | `SlotError` | Moves the value at `at` out, leaving its slot empty; `empty` where the slot holds none, `outOfRange` past the last slot. |
| `get(at ElementIndex)` | `borrowed T` | `SlotError` | Lends the value at `at`, which stays in its slot; `empty` where the slot holds none, `outOfRange` past the last slot. |
| `awaitAny(mutates self)` | `ElementIndex` | — | Waits for a promise to finish and gives its slot's index. As with `Array.awaitAny`, only one coroutine can wait on the collection at a time. Each promise remains in its slot, including the winner. Empty slots are skipped. The call panics if all slots are empty. `T` is `Awaitable`. |
| `dropEmpty(consumes self)` | — | — | Ends the slots, none of which may hold a value, so slots of values that cannot be dropped end; slots that hold one panic. |
| `drain(mutates self)` | `Array with T` | — | Moves every value out, in the order of their slots, and leaves every slot empty. |

### SlotError

```maxon
enum SlotError implements Error
	full
	empty
	outOfRange
end 'SlotError'
```

`full`: `put` met a filled slot. `empty`: `take` or `get` met an empty one. `outOfRange`: the index is past the last slot.

### SlotMap

`SlotMap with T` is a keyed store of elements, unordered, that replaces pointers: `insert` gives the key of the element it stores, and the key finds the element until `remove` takes it out. A graph, a tree or a linked structure is a `SlotMap` of nodes that name each other by key. A key finds its element only while its slot holds that element: `remove` makes every key of it stale, and a slot that `remove` freed is reused by a later `insert` under a new generation, which the old key does not match. `insert` never makes a key stale, but it may move the elements' storage, which is why a place `get` lends does not outlive a change of the map. A `SlotMap` implements `Iterable with (T, SlotMapIterator)`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `SlotMap.create()` | `SlotMap` | — | An empty map. |
| `count()` | `Count` | — | How many elements the map holds. |
| `isEmpty()` | `bool` | — | Whether the map holds none. |
| `contains(key SlotKey with T)` | `bool` | — | Whether the key names an element of this map. |
| `insert(mutates self, consumes value T)` | `SlotKey with T` | — | Stores the value and gives its key. A key the map gave before stays valid. |
| `get(key SlotKey with T)` | `borrowed T` | `ArrayError` | Lends the element the key names, to read or to change; `emptySlot` where the key names none, as a key of a removed element does. |
| `remove(mutates self, key SlotKey with T)` | `T` | `ArrayError` | Takes the element the key names out of the map, which makes every key of it stale; `emptySlot` where the key names none. |
| `dropEmpty(consumes self)` | — | — | Ends the map, which must hold no element, so a map of values with destructors ends; a map that holds one panics. |
| `createIterator()` | `SlotMapIterator` | `IterationError` | Walks the elements in the order of their slots, which no program may rely on. |

### SlotMapIterator

A `SlotMapIterator` yields each element lent, skipping the free slots:

| `SlotMapIterator` member | Returns | Throws | Description |
|--------------------------|---------|--------|-------------|
| `current()` | `borrowed T` | — | The element at the position. |
| `advance()` | — | `IterationError` | Moves to the next element that a key names; `exhausted` after the last. |

## Table

`Table with (K, T)` is a grow-only array whose elements are named by keys of a type of their own. The range analysis proves
that a key names an element, so `get` and `set` test nothing when the program runs and need no `try`. A graph, a tree or an
arena of nodes that name each other is a table and keys. [`SlotMap`](#slotmap) is the keyed store that removes elements.

The key `K` is a typealias of its own that implements the built-in `TableKey` over its whole range,
`int(0 to i64.max)`; any other key is **E3005**. A plain integer is not a `K`, and each table's key type keeps its keys
apart from another's.

```maxon
typealias NodeKey = int(0 to i64.max) implements TableKey

type Node
	export var name as String
	export var next as Option with NodeKey

	static function create(consumes name String) returns Self
		return Self{name: name, next: Option.none}
	end 'create'
end 'Node'

typealias Nodes = Table with (NodeKey, Node)

function main() returns ExitCode
	var nodes = Nodes.create()
	let a = nodes.push(Node.create("a"))
	let b = nodes.push(Node.create("b"))
	nodes.get(a).next = Option.some(b)
	nodes.set(b, value: Node.create("c"))
	for k in nodes.keys() 'each'
		print("{k}={nodes.get(k).name} ")
	end 'each'
	print("{nodes.count()}\n")
	return 0
end 'main'
```

Output: `0=a 1=c 2`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Table.create()` | `Table` | — | An empty table, called through a typealias of the instance. There is no `create(n)`. |
| `count()` / `isEmpty()` | `Count` / `bool` | — | How many elements the table holds. |
| `reserve(mutates self, minCapacity ElementIndex)` | — | — | Makes room for at least `minCapacity` elements. |
| `push(mutates self, consumes value T)` | `K` | — | Adds the element and gives its key. |
| `get(key K)` | `borrowed T` | — | Lends the element, to change where the table may change. |
| `set(mutates self, key K, consumes value T)` | — | — | Replaces the element. `T` is `Droppable`. |
| `check(key K)` | `K` | `ArrayError` | Gives `key` back as a key of this table; `indexOutOfBounds` at or past the count. |
| `keys()` | `KeyRange with K` | — | The run of keys from 0 up to the count. |
| `keys(from: a)` | `KeyRange with K` | — | The run from `a` up to the count. |
| `keys(from: a, to: b)` | `KeyRange with K` | — | The run from `a` up to `b`, with `a <= b <= count()` proven where it is made (**E3057**). |
| `side(consumes value V)` | `SideTable with (K, V)` | — | A side table with a copy of `value` for each key. `V` is `Copyable`. |

`for x in table` lends each element, as an array's loop does. Nothing removes an element, so a key stays a key of its table
while the table lives. A lent element does not outlive a change of the table (**E3186**).

A `KeyRange with K` is a value that a program stores, passes and walks: `for k in run` gives each key of it, and holds no
borrow of the table, so the body may push. Only a table makes one (**E3076**).

### Which keys are known

`get` and `set` take a key that the compiler knows is one of that table's; any other is **E3057**. A key is known where:

- the table's `push` gave it;
- it is the variable of a `for` over the table's `keys()`;
- `let key = try table.check(k) otherwise ...` gave it, and the failure leaves. Bind the result before passing it to `get`;
- it is read out of the table's [owner](#the-owner-of-a-table);
- it is a parameter of a function whose parameters hold exactly one table of its key type.

The last is a [precondition](/docs/language/functions/#preconditions) that the function states with no line of its own,
`requires k < t.count()`, and every call proves it (**E3976**). With two tables of the key type among the parameters, a
`requires` line says which one. A `KeyRange` parameter is tied the same way, by its end. A requirement of an interface ties
its parameters likewise, and a method that meets several requirements has the same ties from each (**E3977**). A message of
a service has no tie to a table of the service's state: it converts such a key with `check`.

A call that only grows a table keeps its keys known. Replacing the table, or passing it to a call that may replace it, ends
them. A clone is another table, whose keys `check` gives.

### The owner of a table

A record with a `Table` field owns that table, and holds at most one table of each key type (**E3005**). Every key,
`Option` of a key and `KeyRange` of that type that the record holds, in any field or element, is a key of its table. The
compiler proves each at the store and knows it at the read:

```maxon
typealias NodeKey = int(0 to i64.max) implements TableKey

typealias Weight = int(0 to 1000)

typealias Weights = Table with (NodeKey, Weight)

typealias Keys = Array with NodeKey

type Graph
	export var weights as Weights
	export var roots as Keys

	static function create() returns Self
		return Self{weights: Weights.create(), roots: Keys.create(0)}
	end 'create'

	function addRoot(mutates self, weight Weight)
		self.roots.push(self.weights.push(weight))
	end 'addRoot'

	function firstWeight() returns Weight
		let k = try self.roots.get(0) otherwise return 0
		return self.weights.get(k)
	end 'firstWeight'
end 'Graph'

function main() returns ExitCode
	var graph = Graph.create()
	graph.addRoot(3)
	print("{graph.firstWeight()}\n")
	return 0
end 'main'
```

The variable of a `for` over an array of keys is not known to be the table's; convert it with `check`.

These are **E3057**:

- a stored key that is not proven, such as a number (`roots.push(0)`), and `resize(n)` on an array of keys;
- a key stored, or a table replaced, through a method that lends a place in a value holding the owner, or through a
  requirement: the call does not name the owner;
- a part of the owner passed to a call that may store a key in it: pass the owner;
- the table replaced alone, or passed to a call that may replace it, while the owner holds keys of it: replace the owner
  whole.

### SideTable

`SideTable with (K, V)` holds one value for each key of the table it was made from, such as a mark for each node of a graph.
`table.side(value)` makes it.

| Member | Returns | Description |
|--------|---------|-------------|
| `count()` | `Count` | How many values it holds. |
| `get(key K)` | `borrowed V` | Lends the value for the key. |
| `set(mutates self, key K, consumes value V)` | — | Replaces the value. `V` is `Droppable`. |
| `extend(mutates self, to: table)` | — | Grows it to the table's count, each new value a copy of the one it was made with. |

A key of the table reads and writes a side table only where `side()` made it, or `extend(to:)` grew it, after the table last
grew; otherwise `get` and `set` are **E3057**. A function that takes a side table beside the one table of its key requires
`s.count() >= t.count()`, which every call proves (**E3976**). A `for` does not walk a side table (**E3005**): walk the
table's `keys()`.

```maxon
typealias NodeKey = int(0 to i64.max) implements TableKey

typealias Nodes = Table with (NodeKey, String)

function main() returns ExitCode
	var nodes = Nodes.create()
	let a = nodes.push("a")
	var marks = nodes.side(false)
	marks.set(a, value: true)
	let b = nodes.push("b")
	marks.extend(to: nodes)
	print("{marks.get(a)} {marks.get(b)}\n")
	return 0
end 'main'
```

Output: `true false`.

## Option

`Option with T` is a value that may be missing: `some(value)` holds one, `none` holds nothing. It is a union of the library, and a
program's own `Option` hides it. Use it through an alias that names the element type.

| Member | Returns | Description |
|--------|---------|-------------|
| `isSome()` | `bool` | Whether the option holds a value. |
| `unwrap(consumes self)` | `T` | The value the option holds, which it gives up. Panics on `none`. |
| `holds(value T)` | `bool` | Whether the option holds a value equal to `value`: false for `none`. `T` is `Equatable`. |

```maxon
union Option uses T
	some(value T)
	none
end 'Option'
```

```maxon
typealias MaybeCount = Option with Count

function firstEven(numbers Array with Count) returns MaybeCount
	for n in numbers 'each'
		if n mod 2 == 0 then return MaybeCount.some(n)
	end 'each'
	return MaybeCount.none
end 'firstEven'

function main() returns ExitCode
	let found = firstEven([3, 5, 8, 9])
	let missing = firstEven([1, 3])
	print("{found.isSome()} {missing.isSome()} {found.unwrap()}\n")
	return 0
end 'main'
```

Output: `true false 8`.

## FixedArray

`FixedArray` is a fixed-size array whose element count is part of its type: `FixedArray with 3 Coord`
holds exactly three elements, and `countof(Vec3)` is the constant `3`. A `FixedArray with Coord` with no count
is [runtime-sized](/docs/language/expressions/#runtime-sized-fixed-arrays): its length is given to `create(n)`. It
implements `Iterable`. The growable array is [`Array`](#array).

| Member | Returns | Description |
|--------|---------|-------------|
| `FixedArray.create()` | `FixedArray` | Every element zero; refused (E3106) for a managed element (a `String`, a record, an array or a union), for an element alias whose range excludes 0 and for an enum or union whose raw values include no 0. A fixed array is one allocation at any size. Called through an alias that states a count (`Vec3.create()`); a length argument is **E3194**. |
| `FixedArray.create(n)` | `FixedArray` | Through a runtime-sized alias (`typealias Buf = FixedArray with Coord`): `n` zero elements in one allocation, `n` an `ElementIndex`. A constant `n` gives the sized type `FixedArray with n Coord`. The length is fixed at creation, so `push` and `reserve` are refused; an argument other than `n` and `value:`, or no `n`, is **E3194**. |
| `FixedArray.create(value: v)` | `FixedArray` | Through an alias that states a count (`Vec3.create(value: v)`): every element starts as `v`. The element may be a managed value, a ranged alias that excludes 0 or an enum whose raw values include no 0, which `Vec3.create()` refuses (E3106); each slot of a managed element holds its own reference to `v`. A length argument is **E3194**. |
| `FixedArray.create(n, value: v)` | `FixedArray` | Through a runtime-sized alias: `n` elements, each starting as `v`, in one allocation. Legal for an element with no zero value, as `create(value: v)` is. A constant `n` gives the sized type `FixedArray with n Coord`. |
| `FixedArray from [a, b, c]` | `FixedArray` | A literal; the count is the literal's length, through a runtime-sized alias too. |
| `count()` | `Count` | The fixed size: answered from the type, and for a runtime-sized value read from the record's length. |
| `get(index)` | `Element` | Throws `ArrayError.indexOutOfBounds` at or past the fixed size, unless the index is proven inside it. |
| `set(index, value Element)` | — | Throws `ArrayError.indexOutOfBounds` at or past the fixed size, unless the index is proven inside it. |
| `refill(value Element)` | — | Writes `value` into every element in place; the length is unchanged. |
| `clone()` | `FixedArray` | An independent copy. A fixed array of scalars shares its storage copy-on-write, which separates on the first write to either; a fixed array of managed elements clones each element. |

A fixed array's length is set when it is built, by the count its type states or by `create(n)`, and holds for
its whole life; the members above are all it has.

An index the compiler proves inside `0 to N-1` makes `get` and `set` total: the call cannot throw, is
written without `try`, and a `try` on it is **E3944**. A proven index is a constant, a value whose ranged
type lies inside (`typealias Lane = int(0 to 2) implements ElementIndex` for a `FixedArray with 3`), the
counter of a counted `for` loop between compile-time bounds inside the size, or a `let` computed from
those. A constant index at or past the size is **E3005**. Any other index is checked at run time and needs
`try` (**E3057** without it), as every index into a runtime-sized fixed array is. See
[Fixed arrays](/docs/language/expressions/#fixed-arrays-and-proven-indices).

```maxon
typealias Coord = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Coord

function readOr(v Vec3, index ElementIndex, fallback Coord) returns Coord
	return try v.get(index) otherwise fallback
end 'readOr'

function main() returns ExitCode
	var v = Vec3.create()
	v.set(1, value: 7)
	for i in 0 upto countof(Vec3) 'fill'
		v.set(i, value: try v.get(i) + 1 otherwise 0)
	end 'fill'
	let literal = FixedArray from [1, 2, 3]
	var sum = 0 as Count
	for x in literal 'each'
		sum = try sum + x otherwise 0
	end 'each'
	print("{v.count()} {countof(Vec3)} {v.get(1)} {readOr(v, index: 3, fallback: -1)} {sum}\n")
	return 0
end 'main'
```

Output: `3 3 8 -1 6`.

## Range

In a `for` header, `start to end` and `start upto end` compile to a counted loop with no allocation.
Anywhere else they are values:

| Expression | Type | Visits |
|------------|------|--------|
| `start to end` | `Range` | `start` through `end`, both included |
| `start upto end` | `OpenRange` | `start` up to but excluding `end` |

Both implement `Iterable with (RangeBound, RangeIterator)`; `RangeBound` is `int(i64.min to i64.max)`.

### OpenRange

`OpenRange` is the half-open range, and `Range` the inclusive one; their members:

| Member | Returns | Description |
|--------|---------|-------------|
| `Range.create(start RangeBound, finish RangeBound)` | `Range` | The same as `start to finish`. |
| `OpenRange.create(start RangeBound, endExclusive RangeBound)` | `OpenRange` | The same as `start upto endExclusive`. |
| `Range.createIterator()` | `RangeIterator` | Throws `IterationError.exhausted` for an empty range (`finish < start`). |
| `OpenRange.createIterator()` | `RangeIterator` | Throws `IterationError.exhausted` for an empty range (`endExclusive <= start`). |

`RangeIterator` implements `BidirectionalIterator with RangeBound`, and so `Iterator with RangeBound`:

| `RangeIterator` member | Returns | Description |
|------------------------|---------|-------------|
| `RangeIterator.create(first RangeBound, last RangeBound)` | `RangeIterator` | Both inclusive. Throws `exhausted` when `last < first`. |
| `current()` | `RangeBound` | The current value. |
| `index()` | `IterPos` | Steps taken from `first`. |
| `advance()` | — | Throws `exhausted` at `last`. |
| `retreat()` | — | Throws `atStart` at `first`. |

```maxon
function main() returns ExitCode
	let inclusive = 1 to 4
	var total = 0 as RangeBound
	for x in inclusive 'sum'
		total = try total + x otherwise 0
	end 'sum'
	for (i, x) in (10 upto 13).enumerated() 'each'
		print("{i}:{x} ")
	end 'each'
	print("total={total}\n")
	return 0
end 'main'
```

Output: `0:10 1:11 2:12 total=10`.

## Iterators

A live iterator always points at a valid element, so `current()` cannot fail; navigation throws
`IterationError`. `createIterator()` on an empty collection throws `IterationError.exhausted` instead of
returning an iterator with nothing under it.

```maxon
enum IterationError implements Error
	exhausted
	atStart
end 'IterationError'
```

`exhausted`: an `advance` past the last element. `atStart`: a `retreat` before the first. A failed move
leaves the position unchanged.

### ArrayIterator

`ArrayIterator` (what `Array.createIterator()` and `Array.cursor()` return)
implements `BidirectionalIterator with Element` and adds random access:

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `ArrayIterator.create(source)` | `ArrayIterator` | `IterationError` | Over raw array storage; `exhausted` when it is empty. |
| `current()` | `Element` | — | The element at the position. |
| `index()` | `int(0 to u64.max)` | — | The position. |
| `advance()` | — | `IterationError` | Forward one; `exhausted` at the end. |
| `retreat()` | — | `IterationError` | Back one; `atStart` at position 0. |
| `seek(index)` | — | `IterationError` | Jump to an absolute position; `exhausted` when out of bounds. |
| `peek(ahead)` | `Element` | `IterationError` | The element `ahead` positions on, without moving. |

`advanceBy(n)` and `retreatBy(n)` come from `Iterator` and `BidirectionalIterator` (see [Default methods](#default-methods)).
They step one at a time, so a move that fails part-way leaves the iterator where the
throw happened. `IterStep` is unsigned: the direction is the method you call, so a negative step is refused
at the argument door rather than read as a move the other way.

`create` takes the raw array storage of an array, which library code holds.

```maxon
typealias Score = int(i64.min to i64.max)

typealias ScoreArray = Array with Score

function main() returns ExitCode
	var values = ScoreArray.create(0)
	for i in 1 to 5 'fill'
		values.push(i * 10)
	end 'fill'
	var c = try values.cursor() otherwise panic("not empty")
	try c.advance() otherwise panic("has a second element")
	let ahead = try c.peek(2) otherwise 0
	print("{c.index()} {c.current()} {ahead}\n")
	try c.advanceBy(3) otherwise panic("in range")
	let beyond = try c.peek(1) otherwise -1
	print("{c.current()} {beyond}\n")
	return 0
end 'main'
```

Output: `1 20 40` and `50 -1`.

### The other iterators

| Iterator | Produced by | Element |
|----------|-------------|---------|
| `ListIterator` | `List.createIterator()` | the list's element |
| `MapIterator` | `Map.createIterator()` | `(Key, Value)` |
| `SetIterator` | `Set.createIterator()` | the set's element |
| `StringIterator` | `String.createIterator()` | `Character` |
| `RangeIterator` | `Range`/`OpenRange.createIterator()` | `RangeBound` |

Each has `current()` and `advance()`, listed with its collection ([List](#list), [Map](#map), [Set](#set),
[String](/docs/stdlib/text/#string), [Range](#range)). A program takes one from its collection's `createIterator()`; an iterator
built over a collection's storage is the library's own.

## Interfaces

The protocols the library and the language are built on.

| Interface | Requirement | Used by |
|-----------|-------------|---------|
| `Error` | none | Every throwable type: `enum E implements Error` |
| `Equatable` | `function equals(other Self) returns bool` | `==`, `!=`, `contains` |
| `Comparable` | `function compare(other Self) returns Ordering` | `sort()` |
| `Hashable` | `function hash() returns HashValue` | `Map` keys, `Set` elements |
| `Cloneable` | extends `Copyable`: the built-in `clone()` meets it, and a type that declares its own `clone` is refused (E3006) | a bound that may call `clone()` |
| `Stringable` | `function toString() returns String` | `"{value}"` |
| `FormattedStringable` | `function toString(format String) returns String` | `"{value:format}"` — the text after the colon is passed as `format` |
| `Iterator with Element` | `current() returns Element`, `advance(mutates self) throws IterationError` | iterators |
| `BidirectionalIterator with Element` | extends `Iterator with Element`; `retreat(mutates self) throws IterationError` | reversible iterators |
| `Iterable with (Element, Iter)` | `createIterator() returns Iter throws IterationError` | `for`-`in` |
| `Parsable` | `static fromString(input String) returns Self throws Error` | `int.fromString` and friends |
| `InitableFromArrayLiteral with Element` | `static function init(value Array with Element) returns Self`, which the literal is handed to, its elements moved into the array | `Type from [a, b, c]`: `List`, `Set` |

Each requirement, as the interface declares it:

| Requirement | Returns | Description |
|-------------|---------|-------------|
| `Equatable.equals(other Self)` | `bool` | Whether the two values are equal; `==` and `!=` call it. |
| `Comparable.compare(other Self)` | `Ordering` | Where the value orders against `other`. |
| `Hashable.hash()` | `HashValue` | The value's hash; two equal values hash equal. |
| `Cloneable.clone()` | `Self` | An independent copy. |
| `Stringable.toString()` | `String` | The text `"{value}"` writes. |
| `FormattedStringable.toString(format String)` | `String` | The text `"{value:format}"` writes, `format` being the text after the colon. |
| `Iterator.current()` | `borrowed Element` | The element at the position; it cannot fail, because a live iterator points at a valid element. |
| `Iterator.advance(mutates self)` | — | Moves to the next element; throws `IterationError.exhausted` on the last one and leaves the position unchanged. |
| `BidirectionalIterator.retreat(mutates self)` | — | Moves to the previous element; throws `IterationError.atStart` on the first. |
| `Iterable.createIterator()` | `Iter` | A fresh iterator at the first element, each call independent; throws `IterationError.exhausted` when empty. |
| `Parsable.fromString(input String)` | `Self` | The value the text is; throws `ParseError`. |

The literal-initialization interfaces (`InitableFromStringLiteral`, `InitableFromArrayLiteral`) let a type be written as
`MyType from <literal>`;
see Initializing From Literals in [LANGUAGE_REFERENCE.md](/docs/language/overview/).

A type declares `toString` once, so it implements `Stringable` or `FormattedStringable`, not both.

### Ordering

```maxon
enum Ordering
	lessThan
	equalTo
	greaterThan
end 'Ordering'
```

### Supporting types

`HashValue` is `int(0 to u32.max)`; `IterStep` is `int(0 to u64.max)`.

| Function | Returns | Description |
|----------|---------|-------------|
| `spreadHash(hash HashValue)` | `HashValue` | Mix a hash's bits (the MurmurHash3 32-bit finalizer). `Map` and `Set` apply it before choosing a slot, so keys with regular structure do not cluster. A `hash()` implementation does not need to call it. |

### Default methods

| Method | Returns | Description |
|--------|---------|-------------|
| `Iterator.advanceBy(n IterStep)` | — | Call `advance()` `n` times; throws `IterationError` where one of them does. |
| `BidirectionalIterator.retreatBy(n IterStep)` | — | Call `retreat()` `n` times; throws `IterationError` where one of them does. |
| `Iterable.map(transform function(Element) returns Element)` | `Array with Element` | Each element transformed. |
| `Iterable.filter(keep function(Element) returns bool)` | `Array with Element` | The elements `keep` accepts. |
| `Iterable.containsWhere(predicate function(Element) returns bool)` | `bool` | True when any element matches. |
| `Iterable.ElementArray` | alias | `Array with Element`, what `map` and `filter` return. |

`filter` needs `Element` to be `Copyable`, since it keeps a clone of each element. `for (i, x) in xs.enumerated()` is a form of the `for`, not a method: it binds each element's `ElementIndex` to `i`.

```maxon
typealias Cents = int(0 to u32.max)

type Money implements FormattedStringable, Equatable, Comparable, Hashable
	let cents as Cents

	static function create(cents Cents) returns Money
		return Money{cents: cents}
	end 'create'

	function toString(format String) returns String
		return "{format} {cents}"
	end 'toString'

	function equals(other Money) returns bool
		return cents == other.cents
	end 'equals'

	function compare(other Money) returns Ordering
		return cents.compare(other.cents)
	end 'compare'

	function hash() returns HashValue
		return cents.hash()
	end 'hash'
end 'Money'

typealias Prices = Set with Money

function main() returns ExitCode
	let price = Money.create(250)
	var prices = Prices.create()
	prices.insert(price.clone())
	prices.insert(price.clone())
	print("{price:EUR} | {price:USD} | {price == Money.create(250)} {price.compare(Money.create(1))} {prices.count()}\n")
	return 0
end 'main'
```

Output: `EUR 250 | USD 250 | true greaterThan 1`.
