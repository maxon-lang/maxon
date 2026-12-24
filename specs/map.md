---
feature: map
status: stable
keywords: map, dictionary, hash, key-value, contains, insert, remove, get
category: collections
---
# Map

## Documentation

A `map` is a collection that stores key-value pairs. It provides fast lookup, insertion, and removal using hash-based indexing.

## Creating a Map

Use map literal syntax with key-value pairs:

```text
let scores = [1: 100, 2: 85, 3: 92]
let lookup = [10: 1000, 20: 2000, 30: 3000]
```

The key and value types are inferred from the literal. The bare numbers of one column keep their range as the
type of that column, so `lookup` holds the keys `10 to 30`, and a key outside that range (`lookup.contains(40)`)
is refused at compile time. Where later keys or values may lie outside the literal's range, type the elements
(`[1 as Count: 10 as Count]`) or build the map from an alias.

You can also create an empty map with a type alias:

```text
typealias Integer = int(i64.min to i64.max)
typealias IntIntMap = Map with (Integer, Integer)
var m = IntIntMap.create()
```

A `let` map is read-only: a method that writes its receiver, such as `upsert`, needs a `var`.

## Methods

The examples below use `m` of `IntIntMap`.

### insert(key, value) throws MapError

Add a key-value pair to the map. Throws `MapError.keyAlreadyExists` if the key is already present.

```text
try m.insert(3, value: 300) otherwise ignore    // adds 3: 300
try m.insert(3, value: 150) otherwise ignore    // throws MapError.keyAlreadyExists
```

### upsert(key, value)

Insert or update a key-value pair. If the key already exists, updates the value.

```text
m.upsert(3, value: 300)    // adds 3: 300
m.upsert(3, value: 150)    // updates key 3 to 150
```

### get(key) returns Value throws MapError

Get the value for a key. Throws `MapError.keyNotFound` if the key is not in the map.

```text
let v = try m.get(10) otherwise 0    // the value of 10
let w = try m.get(30) otherwise 0    // 0 if 30 is not a key: the fallback is used
```

### contains(key) returns bool

Check if a key exists in the map. Returns `true` if found, `false` otherwise.

```text
m.contains(1)      // true if 1 is a key
m.contains(3)      // false if it is not
```

### remove(key) returns bool

Remove a key-value pair from the map. Returns `true` if the key was present and removed, `false` if it wasn't in the map.

```text
m.remove(2)        // true if 2 was a key; the map no longer has it
m.remove(9)        // false if 9 was not a key
```

### count() returns int

Get the number of key-value pairs in the map.

```text
m.count()
```

### getCapacity() returns int

Get the current capacity (number of slots) of the map's tables. An empty map has none, and the first entry
allocates a table of eight.

```text
m.upsert(1, value: 100)
m.getCapacity()    // 8
```

## Automatic Growth

A table doubles when its entries pass its load limit, seven slots in eight, and its entries move to the larger
table. A table of 1024 slots splits in two instead, unless its keys' hashes are too alike to part, when it grows
in place.

## Tests

<!-- test: literal.basic -->
```maxon
function main() returns ExitCode
	let m = [1: 10, 2: 20, 3: 30]
	return try m.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: literal.int-keys -->
```maxon
function main() returns ExitCode
	let m = [1: 10, 2: 20, 3: 30]
	let result = try m.get(2) otherwise 0
	return result
end 'main'
```
```exitcode
20
```

<!-- test: contains.true -->
```maxon
function main() returns ExitCode
	let m = [10: 100, 20: 200, 30: 300]
	if m.contains(20) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: contains.false -->
```maxon
function main() returns ExitCode
	let m = [10 as Count: 100 as Count, 20 as Count: 200 as Count, 30 as Count: 300 as Count]
	if m.contains(40) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: get.existing -->
```maxon
function main() returns ExitCode
	let m = [1: 10, 2: 20, 3: 30]
	let result = try m.get(2) otherwise 0
	return result
end 'main'
```
```exitcode
20
```

<!-- test: get.missing -->
```maxon
function main() returns ExitCode
	let m = [1 as Count: 10 as Count, 2 as Count: 20 as Count]
	let result = try m.get(0) otherwise 0
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: insert.new -->
```maxon
function main() returns ExitCode
	var m = [1 as Count: 10 as Count, 2 as Count: 20 as Count].clone()
	try m.insert(3, value: 30) otherwise ignore
	return try m.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: upsert.update -->
```maxon
function main() returns ExitCode
	var m = [1 as Count: 10 as Count, 2 as Count: 20 as Count].clone()
	m.upsert(1, value: 100)
	let result = try m.get(1) otherwise 0
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
100
```

<!-- test: insert.then-contains -->
```maxon
function main() returns ExitCode
	var m = [10 as Count: 1 as Count].clone()
	try m.insert(20, value: 2) otherwise ignore
	if m.contains(20) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: remove.existing -->
```maxon
function main() returns ExitCode
	var m = [1 as Count: 10 as Count, 2 as Count: 20 as Count, 3 as Count: 30 as Count].clone()
	let removed = m.remove(2)
	if removed 'check'
		return try m.count() as ExitCode otherwise panic("out of range")
	end 'check'
	return 1
end 'main'
```
```exitcode
2
```

<!-- test: remove.nonexistent -->
```maxon
function main() returns ExitCode
	var m = [1 as Count: 10 as Count, 2 as Count: 20 as Count].clone()
	let removed = m.remove(99)
	if removed 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: remove.then-contains -->
```maxon
function main() returns ExitCode
	var m = [1 as Count: 10 as Count, 2 as Count: 20 as Count, 3 as Count: 30 as Count].clone()
	_ = m.remove(2)
	if m.contains(2) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: empty-map.from-syntax -->
```maxon
function main() returns ExitCode
	var m = [0 as Count: 0 as Count].clone()
	_ = m.remove(0)
	try m.insert(1, value: 100) otherwise ignore
	let result = try m.get(1) otherwise 0
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
100
```

<!-- test: single-entry -->
```maxon
function main() returns ExitCode
	let m = [42: 99]
	let result = try m.get(42) otherwise 0
	return result
end 'main'
```
```exitcode
99
```

<!-- test: negative-keys -->
```maxon
function main() returns ExitCode
	let m = [-5: 50, -3: 30, -1: 10]
	let result = try m.get(-3) otherwise 0
	return result
end 'main'
```
```exitcode
30
```

<!-- test: remove-reinsert -->
```maxon
function main() returns ExitCode
	var m = [1 as Count: 10 as Count, 2 as Count: 20 as Count, 3 as Count: 30 as Count].clone()
	_ = m.remove(2)
	try m.insert(2, value: 99) otherwise ignore
	let result = try m.get(2) otherwise 0
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
99
```

<!-- test: map-type-in-field -->
```maxon
typealias StrMap = Map with (String, String)

type Container
	export var data as StrMap

	static function create(data StrMap) returns Self
		return Self{data: data.clone()}
	end 'create'
end 'Container'

function main() returns ExitCode
	var m = StrMap.create()
	try m.insert("key", value: "val") otherwise ignore
	let c = Container.create(m)
	let result = try c.data.get("key") otherwise ""
	if result == "val" 'check'
		return 42
	end 'check'
	return 0
end 'main'
```
```exitcode
42
```
<!-- test: string-keys-basic -->
```maxon
function main() returns ExitCode
	let m = ["a": 1, "b": 2]
	let result = try m.get("a") otherwise 0
	return result
end 'main'
```
```exitcode
1
```

<!-- test: string-keys-get-multiple -->
```maxon
function main() returns ExitCode
	let m = ["hello": 10, "world": 20, "foo": 30]
	let a = try m.get("hello") otherwise 0
	let b = try m.get("world") otherwise 0
	return a + b
end 'main'
```
```exitcode
30
```

<!-- test: string-keys-contains -->
```maxon
function main() returns ExitCode
	let m = ["key1": 100, "key2": 200]
	if m.contains("key1") 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: string-keys-upsert-update -->
```maxon
function main() returns ExitCode
	var m = ["x": 10 as Count].clone()
	m.upsert("x", value: 99)
	let result = try m.get("x") otherwise 0
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
99
```

<!-- test: string-keys-remove -->
```maxon
function main() returns ExitCode
	var m = ["alpha": 1 as Count, "beta": 2 as Count, "gamma": 3 as Count].clone()
	_ = m.remove("beta")
	if m.contains("beta") 'check'
		return 1
	end 'check'
	return try m.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: string-keys-early-return -->
```maxon
function main() returns ExitCode
	let m = ["test": 42]
	let v = try m.get("test") otherwise 0
	return v
end 'main'
```
```exitcode
42
```

<!-- test: multiline-map-literal -->
```maxon
function main() returns ExitCode
	let m = [1: 100, 2: 200, 3: 300]
	return try m.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: map-literal-with-enum-values -->
```maxon
enum TokenKind
	Function
	Var
end 'TokenKind'

function main() returns ExitCode
	let keywords = ["function": TokenKind.Function, "var": TokenKind.Var]
	let kind = try keywords.get("function") otherwise TokenKind.Var
	match kind 'match'
		Function then return 1
		Var then return 2
	end 'match'
end 'main'
```
```exitcode
1
```

<!-- test: insert.duplicate-throws -->
```maxon
function main() returns ExitCode
	var m = [1 as Count: 10 as Count, 2 as Count: 20 as Count].clone()
	try m.insert(1, value: 99) otherwise 'err'
		return 42
	end 'err'
	return 0
end 'main'
```
```exitcode
42
```

<!-- test: insert.duplicate-error-binding -->
```maxon
function main() returns ExitCode
	var m = [1 as Count: 10 as Count].clone()
	try m.insert(1, value: 99) otherwise (e) 'err'
		match e 'check'
			keyAlreadyExists then return 1
			keyNotFound then return 2
		end 'check'
	end 'err'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: insert.duplicate-does-not-update -->
```maxon
function main() returns ExitCode
	var m = [1 as Count: 10 as Count].clone()
	try m.insert(1, value: 99) otherwise ignore
	let result = try m.get(1) otherwise 0
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: upsert.new-key -->
```maxon
function main() returns ExitCode
	var m = [1 as Count: 10 as Count].clone()
	m.upsert(2, value: 20)
	return try m.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: upsert.existing-key -->
```maxon
function main() returns ExitCode
	var m = [1 as Count: 10 as Count, 2 as Count: 20 as Count].clone()
	m.upsert(1, value: 100)
	let result = try m.get(1) otherwise 0
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
100
```

<!-- test: upsert.then-contains -->
```maxon
function main() returns ExitCode
	var m = [10 as Count: 1 as Count].clone()
	m.upsert(20, value: 2)
	if m.contains(20) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: upsert.preserves-count -->
```maxon
function main() returns ExitCode
	var m = [1 as Count: 10 as Count, 2 as Count: 20 as Count].clone()
	m.upsert(1, value: 100)
	return try m.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: function-valued.dispatch -->
A `Map<String, FunctionType>` lets the caller dispatch by string key.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

typealias HandlerMap = Map with String, UnaryOp

function double(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
end 'double'

function triple(x Integer) returns Integer
	return try x * 3 otherwise panic("out of range")
end 'triple'

function main() returns ExitCode
	var m = HandlerMap.create()
	m.upsert("d", value: double)
	m.upsert("t", value: triple)
	let f = try m.get("d") otherwise panic("missing 'd'")
	let g = try m.get("t") otherwise panic("missing 't'")
	return try f(7) + g(7) otherwise panic("out of range")
end 'main'
```
```exitcode
35
```

<!-- test: for-in.nested -->
Nested for-in loops on the same map must not corrupt each other's iteration state.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntMap = Map with (Integer, Integer)

function innerSum(m IntMap) returns Integer
	var total = 0 as Integer
	for (_, v) in m 'inner'
		total = try total + v otherwise panic("out of range")
	end 'inner'
	return total
end 'innerSum'

function main() returns ExitCode
	let m = [1: 1, 2: 2, 3: 3]
	var outerTotal = 0 as Integer
	for (_, v) in m 'outer'
		outerTotal = try outerTotal + v + innerSum(m) otherwise panic("out of range")
	end 'outer'
	// Each outer iteration: v + innerSum = v + 6
	// (1+6) + (2+6) + (3+6) = 7+8+9 = 24
	if outerTotal == 24 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: a-user-type-can-be-a-map-key -->
⭐⭐ **ANY TYPE THAT DECLARES THE CONFORMANCES IS A MAP KEY.** `Map` is the library's own, declared
`where Key is Hashable and Equatable`, so **the set of key types is not a roster: it is the constraint**,
and a user type that declares both conformances is a key like any other.

⛔⛔ **THE UPSERTS ARE IN A LOOP, AND THAT IS THE WHOLE POINT OF THE SHAPE.** Two STRAIGHT-LINE
`upsert`s would pass for a reason that has nothing to do with the capability: a straight-line
`Point.create(…)` temporary is promoted to a binding of `main`'s OWN frame (`giveTemporaryScopeLifetime`),
so it happens to outlive every read that follows. In a loop the promotion scopes each key to the **loop
body**, so a map that did not own its keys would hold a key freed at the end of every iteration —
**`total 0` instead of `total 15`, exit 0, no diagnostic**, with `count()` right and every
key dangling. A capability that evaporates the moment its subject is written in a loop is not a
capability, and a case that cannot tell the difference does not test one.

A `Map` key is an `immutable` slot, so a key built at run time enters it frozen: the upserts write
`freeze Point.create(…)`.

⚠ the compiler's signature match erases a ranged alias to its underlying primitive, so `hash()` written
`returns Val` — an `int` alias of `HashValue`'s span — is ACCEPTED rather than refused with
`E3016: Partial interface implementation … expected hash() returns HashValue`. It is recorded here
because this is the program that surfaces it, not because it is this case's subject.
```maxon
typealias Val = int(i64.min to i64.max)

type Point implements Hashable, Equatable
	export var x as Val
	export var y as Val

	static function create(x Val, y Val) returns Self
		return Self{x: x, y: y}
	end 'create'

	function hash() returns HashValue
		return try x * 31 + y otherwise panic("out of range")
	end 'hash'

	function equals(other Self) returns bool
		return x == other.x and y == other.y
	end 'equals'
end 'Point'

typealias PointMap = Map with (Point, Val)

function main() returns ExitCode
	var m = PointMap.create()
	for i in 1 upto 4 'fill'
		m.upsert(thaw(freeze(Point.create(i, y: i * 2))), value: i * 7)
	end 'fill'
	return try (try m.get(Point.create(1, y: 2)) otherwise 0) + (try m.get(Point.create(2, y: 4)) otherwise 0) + (try m.get(Point.create(3, y: 6)) otherwise 0) otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

### A TRIVIAL key column is co-owned, and survives every rehash its load factor triggers

⭐⭐ **THE TRIVIAL-KEY TWIN OF THE TWO MANAGED-COLUMN CASES BELOW.** A `String` key and a
`String`-owning-struct key both reach the map by being **CONSUMED** — `typeArgIsOwned` says they own
heap, so the call site MOVES them in and the column's own element walk frees them. An all-scalar struct
key answers that question `false`; BORROWED, with a scope-lifetime extension as its entire protection, it
would dangle, because the container outlives the scope in every loop and every `get` would miss.

So a trivial aggregate key is **CO-OWNED**, exactly as a trivial `Box with Point` constructor field is:
the call site takes a real `__mm_retain`, and the column's element walk releases it. Both ends read
`typeIsManaged`, so the descriptor's `retainFunc@64` and its `destroyFunc@40` are non-zero together — two
DIFFERENT questions there would be the same defect stated at the descriptor.

The three sizes are not decoration. **5** is below the first `grow()`, **50** crosses it three times
(16 → 32 → 64 → 128) and **500** eight; a rehash re-inserts every key through the shared body's
BORROWED path, so co-ownership on the concrete call site alone would be green at 5 and red at 50.

<!-- test: trivial-key-column-survives-rehash -->
```maxon
typealias Val = int(i64.min to i64.max)

type Point implements Hashable, Equatable
	export var x as Val
	export var y as Val

	static function create(x Val, y Val) returns Self
		return Self{x: x, y: y}
	end 'create'

	function hash() returns HashValue
		return try x * 31 + y otherwise panic("out of range")
	end 'hash'

	function equals(other Self) returns bool
		return x == other.x and y == other.y
	end 'equals'
end 'Point'

typealias PointMap = Map with (Point, Val)

function build(n Val) returns Val
	var m = PointMap.create()
	for i in 0 upto n 'fill'
		m.upsert(thaw(freeze(Point.create(i, y: try i * 3 otherwise panic("out of range")))), value: i)
	end 'fill'
	var seen = 0 as Val
	for i in 0 upto n 'read'
		seen = try seen + (try m.get(Point.create(i, y: try i * 3 otherwise panic("out of range"))) otherwise -1) otherwise panic("out of range")
	end 'read'
	if seen != (try (n * (n - 1)) / 2 otherwise panic("out of range")) 'sum'
		return -1
	end 'sum'
	return try m.count() as Val otherwise panic("out of range")
end 'build'

function main() returns ExitCode
	print("5 {build(5)} 50 {build(50)} 500 {build(500)}")
	return 0
end 'main'
```
```stdout
5 5 50 50 500 500
```
```exitcode
0
```

### A trivial KEY beside a managed VALUE — the two columns take different protocols in one map

The pair that proves the descriptor is read **per type parameter** and not once per instance: the key
column co-owns a trivial aggregate by `__mm_retain`, the value column consumes a `String` outright, and
the two blocks sit at `layoutBlockOffsetFor(0)` and `(1)` of one `__layout_Map_Point_String`. Stamping
one column's protocol into the other's block is a wild free, so a map whose two arguments DISAGREE
about their protocol is the program that would find it. The value is read back and compared, so a rehash that merely
survived without faulting would still fail here.

<!-- test: trivial-key-with-managed-value-column -->
```maxon
typealias Val = int(i64.min to i64.max)

type Point implements Hashable, Equatable
	export var x as Val
	export var y as Val

	static function create(x Val, y Val) returns Self
		return Self{x: x, y: y}
	end 'create'

	function hash() returns HashValue
		return try x * 31 + y otherwise panic("out of range")
	end 'hash'

	function equals(other Self) returns bool
		return x == other.x and y == other.y
	end 'equals'
end 'Point'

typealias PointStrMap = Map with (Point, String)

function main() returns ExitCode
	var m = PointStrMap.create()
	for i in 0 upto 40 'fill'
		m.upsert(thaw(freeze(Point.create(i, y: i * 3))), value: "value number {i}, long enough to escape any small-string envelope")
	end 'fill'
	var seen = 0 as Count
	for i in 0 upto 40 'read'
		if (try m.get(Point.create(i, y: i * 3)) otherwise "").equals("value number {i}, long enough to escape any small-string envelope") 'hit'
			seen = seen + 1
		end 'hit'
	end 'read'
	print("hits {seen} count {m.count()}")
	return 0
end 'main'
```
```stdout
hits 40 count 40
```
```exitcode
0
```

### A managed KEY column survives the rehash its load factor triggers

⛔ **A rehash moves every entry, and only a map filled past its load factor exercises it.** `Map.grow()`
reads a BORROWED key out of the old column and hands it to `insertAtSlot`, whose parameter is enrolled
OWNED and moved into the new one — so unless the new column takes its own reference, the new array's
element walk and the old array's each destroy the same record. `Map with (String, …)` then prints the
right answer for 12 entries and **segfaults at 13**, which is exactly `trunc(16 * 3/4) + 1`: the first
insert that calls `grow()`.

The guard is the ENTRY COUNT and nothing else, so this case crosses the threshold three times over
(16 → 32 → 64 → 128 → 256): a case that stopped at 12 would be green on the defect.

<!-- test: managed-key-column-survives-rehash -->
```maxon
typealias Count = int(i64.min to i64.max)

typealias StrMap = Map with (String, Count)

function build(n Count) returns Count
	var m = StrMap.create()
	for i in 0 upto n 'fill'
		m.upsert("key number {i}, long enough to escape any small-string envelope", value: i)
	end 'fill'
	var seen = 0 as Count
	for i in 0 upto n 'read'
		seen = try seen + (try m.get("key number {i}, long enough to escape any small-string envelope") otherwise 0) otherwise panic("out of range")
	end 'read'
	if seen != (try (n * (n - 1)) / 2 otherwise panic("out of range")) 'sum'
		return -1
	end 'sum'
	return try m.count() as Count otherwise panic("out of range")
end 'build'

function main() returns ExitCode
	print("count {build(200)}")
	return 0
end 'main'
```
```stdout
count 200
```
```exitcode
0
```

### A managed AGGREGATE column survives the rehash too — the retain arm, not the clone arm

The same store, one ownership protocol along: a `String` column takes its reference by COPYING
(`__str_clone`, because an immortal `.rdata` record admits no incref) and an aggregate takes it with a
real `__mm_retain`. Both words are read out of the same layout descriptor, so a column that takes its
reference by only one of them fails here the same way (`0xC0000005` at the first `grow()`) instead of
printing `total 21190`. The value is read back and summed, so a rehash that merely survived without
faulting would still fail here.

<!-- test: managed-aggregate-column-survives-rehash -->
```maxon
typealias Count = int(i64.min to i64.max)

type Tagged
	var label as String
	var n as Count

	static function create(label String, n Count) returns Self
		return Self{label: label.clone(), n: n}
	end 'create'

	function score() returns Count
		return try n + (label.byteLength() as Count) otherwise panic("out of range")
	end 'score'
end 'Tagged'

typealias TaggedMap = Map with (Count, Tagged)

function build(n Count) returns Count
	var m = TaggedMap.create()
	for i in 0 upto n 'fill'
		m.upsert(i, value: Tagged.create("tag {i}", n: i))
	end 'fill'
	var total = 0 as Count
	for i in 0 upto n 'read'
		let t = try m.get(i) otherwise panic("Map lost an entry across its rehash")
		total = try total + t.score() otherwise panic("out of range")
	end 'read'
	return total
end 'build'

function main() returns ExitCode
	print("total {build(200)}")
	return 0
end 'main'
```
```stdout
total 21190
```
```exitcode
0
```

## The `[k: v]` LITERAL is the same map

⭐⭐ **A LITERAL IS HELD TO THE SAME `Map` EVERY OTHER DOOR IS.** `Map` is the library's own, and a
`[k: v]` literal takes both its COLUMN RULES and its OWNERSHIP PROTOCOL from that declaration: its keys
are judged by `Map`'s own `where` clause, and its values reach the table through ordinary `Map.upsert`
calls. So a `[k: v]` literal and the `create()` + `upsert` spelling of the identical map are one
container.

The four cases below are the two halves of that, each with its control.

### A user `Hashable` key is a literal's key too

⭐ **THE GATE HALF.** `map.md`'s `a-user-type-can-be-a-map-key` pins a user `Point` reaching a map
through `PointMap.create()` + `upsert`; this is the byte-identical key written in a LITERAL, which no
fixed roster of key types may refuse. The program exits **42**.

<!-- test: literal.user-type-key -->
```maxon
typealias Val = int(i64.min to i64.max)

type Point implements Hashable, Equatable
	export var x as Val
	export var y as Val

	static function create(x Val, y Val) returns Self
		return Self{x: x, y: y}
	end 'create'

	function hash() returns HashValue
		return try x * 31 + y otherwise panic("out of range")
	end 'hash'

	function equals(other Self) returns bool
		return x == other.x and y == other.y
	end 'equals'
end 'Point'

function main() returns ExitCode
	let m = [Point.create(1, y: 2): 7, Point.create(3, y: 4): 11, Point.create(5, y: 6): 24]
	var total = 0 as Val
	for i in 1 upto 4 'read'
		total = total + (try m.get(Point.create(i * 2 - 1, y: i * 2)) otherwise panic("map literal lost a user-type key"))
	end 'read'
	print("total {total} count {m.count()}")
	return total as ExitCode
end 'main'
```
```stdout
total 42 count 3
```
```exitcode
42
```

### A literal's key column outlives the frame that built it

⚠ **THE KEY HALF OF THE OWNERSHIP QUESTION, WHICH THE STRAIGHT-LINE CASE ABOVE CANNOT ASK.** An
all-scalar `Point` is `typeArgIsOwned` FALSE, so `Map.upsert` BORROWS it and the call site takes the
second reference (`coOwnConcreteAggregateFeed`) — the arrangement `trivial-key-column-survives-rehash`
pins for the written spelling. Reading it back inside the builder's own frame passes whether or not
that reference was ever taken, because the builder's temporaries are still alive there. Returning the
map is what makes the reference load-bearing: the keys' own frame is gone by the time `main` reads
them.

The program prints `total 42 count 3` and exits **42**.

<!-- test: literal.user-type-key-escapes-its-builder -->
```maxon
typealias Val = int(i64.min to i64.max)

type Point implements Hashable, Equatable
	export var x as Val
	export var y as Val

	static function create(x Val, y Val) returns Self
		return Self{x: x, y: y}
	end 'create'

	function hash() returns HashValue
		return try x * 31 + y otherwise panic("out of range")
	end 'hash'

	function equals(other Self) returns bool
		return x == other.x and y == other.y
	end 'equals'
end 'Point'

typealias PointMap = Map with (Point, Val)

function build() returns PointMap
	return [Point.create(1, y: 2): 7, Point.create(3, y: 4): 11, Point.create(5, y: 6): 24]
end 'build'

function main() returns ExitCode
	let m = build()
	var total = 0 as Val
	for i in 1 upto 4 'read'
		total = try total + (try m.get(Point.create(i * 2 - 1, y: i * 2)) otherwise panic("map literal lost a user-type key")) otherwise panic("out of range")
	end 'read'
	print("total {total} count {m.count()}")
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```stdout
total 42 count 3
```
```exitcode
42
```

### An AGGREGATE value column in a literal leaks nothing

⛔⛔ **THE OWNERSHIP HALF: ONE PROTOCOL PER VALUE, OR AN OUTRIGHT LEAK (exit 101 instead
of 42).** The literal desugars to `Map.create()` plus one `Map.upsert(map, key, value:)` per pair —
an ORDINARY call, whose arguments the ordinary machinery transfers or co-owns (`applyCallerConsume`),
and nothing else. A second, move-in protocol on the same value (a parse-time move that drains
the value from the statement's pending drops) would let the map take its reference while the statement
skipped releasing its own.

⚠ **ONLY AN AGGREGATE COLUMN SHOWS IT.** The two protocols AGREE for the other columns: an `int` column
owns no record and moves nothing, and a `String` column is `typeArgIsOwned` TRUE, so the ordinary
machinery MOVES it — exactly what a move-in does. An all-scalar struct is the one class the call site
BORROWS, and there a drained temporary is a reference nobody releases.

<!-- test: literal.aggregate-value-column -->
```maxon
typealias Val = int(i64.min to i64.max)

type Pair
	export var a as Val
	export var b as Val

	static function create(a Val, b Val) returns Self
		return Self{a: a, b: b}
	end 'create'

	function sum() returns Val
		return try a + b otherwise panic("out of range")
	end 'sum'
end 'Pair'

function main() returns ExitCode
	let m = [1: Pair.create(3, b: 4), 2: Pair.create(10, b: 25)]
	let first = try m.get(1) otherwise panic("map literal lost an aggregate value")
	let second = try m.get(2) otherwise panic("map literal lost an aggregate value")
	let total = try first.sum() + second.sum() otherwise panic("out of range")
	print("total {total} count {m.count()}")
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```stdout
total 42 count 2
```
```exitcode
42
```

### A MANAGED column pair through a literal — the control for the aggregate column

⚠ **THE COLUMNS WHERE A MOVE-IN AND THE ORDINARY CALL AGREE, PINNED SO THAT THE AGGREGATE RULE CANNOT
BREAK THEM.** A `String` key and a `String` value are `typeArgIsOwned` TRUE and therefore CONSUMED at the
call, which is the arm where a move-in and the ordinary call machinery agree. Read back and printed
rather than merely counted: a lost reference here is a use-after-free, not a missing entry, and
`count()` cannot see one.

⚠ **THE PROMOTION OF EACH BORROWED `.rdata` String HAPPENS INSIDE `emitCall`,** which runs after
`Map.create` rather than before it — the emitted call sequence is `Map.create`, three `Map.upsert`, six
`__mm_alloc` + `__str_copy` literal promotions and `__destruct_Map_String_String`. More values are
therefore live across that call and the allocator spills more slots. That is the price of the literal
and the written `upsert` sharing ONE ownership protocol, and it is paid only on this path.

<!-- test: literal.managed-column-pair -->
```maxon
function main() returns ExitCode
	let m = ["alpha": "one", "beta": "two", "gamma": "three"]
	let a = try m.get("alpha") otherwise panic("map literal lost a String key")
	let g = try m.get("gamma") otherwise panic("map literal lost a String key")
	print("{a}/{g} count {m.count()}")
	return try m.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```stdout
one/three count 3
```
```exitcode
3
```

### A literal key that conforms to NEITHER is still refused, at the literal

⛔ **THE REFUSAL THE GATE HALF MUST NOT LOSE.** A literal is the one door a map can be born through
with no `with (K, V)` annotation to anchor an E3017 on, so a literal with no key rule at all would admit
a key nothing can hash. It is `Map`'s OWN declared
`where Key is Hashable and Equatable` that refuses it — the same sentence, code and shape a
written `typealias OpaqueMap = Map with (Opaque, Val)` gets (`array-conditional-conformance-withheld`'s
`error.a-key-type-nothing-conforms-for-still-reads-as-a-later-slice`) — anchored on the literal's
first key, which is the only position the program offers.

<!-- test: error.literal-key-conforming-to-neither -->
```maxon
typealias Val = int(i64.min to i64.max)

type Opaque
	export var x as Val

	static function create(x Val) returns Self
		return Self{x: x}
	end 'create'
end 'Opaque'

function main() returns ExitCode
	let m = [Opaque.create(1): 5]
	return m.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3017: specs/map/error.literal-key-conforming-to-neither.maxon:13:11: 'Opaque' must be Equatable for 'Key': declare 'type Opaque implements stdlib.core.Equatable' and add the method(s) equals
error E3017: specs/map/error.literal-key-conforming-to-neither.maxon:13:11: 'Opaque' must be Hashable for 'Key': declare 'type Opaque implements stdlib.core.Hashable' and add the method(s) hash
```

### `getCapacity` and `createIterator`

Every case above this section uses only `count`, `contains`, `get`, `upsert`, `insert`, `remove` and `map`.
`Map` has `getCapacity()` and `createIterator()` as well, and the three cases in this section call them.

<!-- test: capacity.grows-with-the-entries -->
```maxon
typealias Val = int(i64.min to i64.max)

typealias ValMap = Map with (Val, Val)

function main() returns ExitCode
	var m = ValMap.create()
	let empty = m.getCapacity()
	m.upsert(1, value: 1)
	let one = m.getCapacity()
	for i in 0 upto 40 'fill'
		m.upsert(i, value: i * 10)
	end 'fill'
	print("capacity {empty} {one} {m.getCapacity()} count {m.count()}")
	return try m.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```stdout
capacity 0 8 64 count 40
```
```exitcode
40
```

The three capacities are the library's own schedule: a map created empty holds no table at all
(`capacity = 0`), the first `upsert` allocates one group of eight slots, and a table doubles when its
entries pass its load limit, so forty entries rest at 64 slots.

<!-- test: corpus.create-iterator -->
```maxon
typealias Val = int(i64.min to i64.max)

typealias ValMap = Map with (Val, Val)

function main() returns ExitCode
	var m = ValMap.create()
	m.upsert(1, value: 10)
	m.upsert(2, value: 20)
	m.upsert(3, value: 30)
	var it = try m.createIterator() otherwise panic("a three-entry map has an occupied first slot")
	var total = 0 as Val
	var more = true
	while more 'walk'
		let entry = it.current()
		total = try total + entry.0 * entry.1 otherwise panic("out of range")
		try it.advance() otherwise 'exhausted'
			more = false
		end 'exhausted'
	end 'walk'
	print("total {total} count {m.count()}")
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```stdout
total 140 count 3
```
```exitcode
140
```

⚠ **DRIVEN BY HAND RATHER THAN THROUGH `for … in`, which is the point.** A `for (k, v) in m` reaches
`MapIterator` too, but it reaches it through the cursor-protocol rewrite that `Range` and `views`
also take — so it would still compile if `Map` were served by something else that happened to publish
a cursor. Naming `createIterator()`, `current()` and `advance()` at the call site pins the declared
protocol itself: the `(Key, Value)` tuple `current()` returns, and `advance()`'s
`throws IterationError` as the loop's own termination.

### An empty map iterates ZERO times, however it became empty

⚠ **THE EDGE THE CURSOR FORM MAKES NON-OBVIOUS.** `for … in` over a
cursor is a DO-WHILE — its first test is licensed by the protocol's invariant that a live cursor is
already positioned on an element — so an empty source has to be refused by the FACTORY rather than by
the loop, and `Map.createIterator()` is the throwing factory that does it
(`IterationError.exhausted`). A map that never held an entry has `capacity == 0`; one emptied by
`remove` has a full slot array of tombstones and a non-zero capacity, and `findNextOccupied` has to
walk all of it to reach the same answer. Both must run the body zero times, and the body is written to
say so loudly if either does not: it adds `1 + v`, so one spurious trip moves `trips` off zero whatever
the slot it read held.

<!-- test: corpus.empty-map-iterates-zero-trips -->
```maxon
typealias Val = int(i64.min to i64.max)

typealias ValMap = Map with (Val, Val)

function main() returns ExitCode
	let never = ValMap.create()
	var trips = 0 as Val
	for (_, v) in never 'neverPopulated'
		trips = try trips + 1 + v otherwise panic("out of range")
	end 'neverPopulated'
	var emptied = ValMap.create()
	emptied.upsert(1, value: 10)
	emptied.upsert(2, value: 20)
	_ = emptied.remove(1)
	_ = emptied.remove(2)
	for (_, v) in emptied 'allRemoved'
		trips = try trips + 1 + v otherwise panic("out of range")
	end 'allRemoved'
	print("trips {trips} counts {never.count()} {emptied.count()}")
	return try trips as ExitCode otherwise panic("out of range")
end 'main'
```
```stdout
trips 0 counts 0 0
```
```exitcode
0
```

## A map literal at FILE SCOPE

A `[k: v]` written as a top-level `let`/`var` initializer is parsed by the body's expression parser, so it is
the same desugar a body's literal is — `Map.create()` plus one `Map.upsert(k, value: v)` per pair — in an
initializer function `__module_init` calls before `main`. Each column has one type, found from all of its
pairs, as in a body's literal.

⛔⛔ **BOTH HALVES OF EVERY PAIR ARE KEPT BY THE TABLE.** `Map.upsert` pushes its `key` and its `value` into
`Array with Key` / `Array with Value`, which is a type-parameter FEED and not a consume bit. Releasing either
half after the call is a use-after-free: the first case below would print `0 0` (both lookups missing, the
keys having been freed the instant they were stored) and then **segfault**, where it prints `1 2`.

<!-- test: top-level-literal.managed-value-column -->
Both columns managed, and the map is read only AFTER `main` has allocated over whatever the init freed —
so a released key or value is a wrong answer here rather than a lucky one.
```maxon
let m = [b"alpha": "one", b"beta": "two"]

function main() returns ExitCode
	var churn = ByteArray.create(0)
	var i = 0 as Count
	while i < 64 'allocate'
		churn.push(65)
		i = i + 1
	end 'allocate'
	let a = try m.get(b"alpha") otherwise panic("the file-scope literal lost a key")
	let b = try m.get(b"beta") otherwise panic("the file-scope literal lost a key")
	print("{a}/{b} count {m.count()} churn {churn.count()}")
	return 0
end 'main'
```
```stdout
one/two count 2 churn 64
```
```exitcode
0
```

<!-- test: error.body-literal-mixed-value-column -->
```maxon
function main() returns ExitCode
	let m = [b"a": 1, b"b": "two"]
	return m.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:3:26: the values of this literal are 'String' and 'int', and no one type holds both: give them one type
```

<!-- test: error.top-level-literal-mixed-value-column -->
A column whose pairs have no one type is refused at the later written of the two that show it, in the
words a body's literal gets.
```maxon
let m = [b"a": 1, b"b": "two"]

function main() returns ExitCode
	return m.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:2:25: the values of this literal are 'String' and 'int', and no one type holds both: give them one type
```

<!-- test: body-literal.enum-value-column -->
```maxon
enum Kind
	one
	two
end 'Kind'

function main() returns ExitCode
	let m = [b"a": Kind.one, b"b": Kind.two]
	let k = try m.get(b"b") otherwise Kind.one
	print("{k.name}\n")
	return try m.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```
```stdout
two
```

<!-- test: top-level-literal.enum-value-column -->
An enum case is a column value at file scope as it is in a body, and the column is the enum: what `m.get`
hands back is a `Kind`.
```maxon
enum Kind
	one
	two
end 'Kind'

let m = [b"a": Kind.one, b"b": Kind.two]

function main() returns ExitCode
	var grown = m.clone()
	grown.upsert(b"c", value: Kind.one)
	let k = try m.get(b"b") otherwise Kind.one
	print("{k.name}\n")
	return try grown.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```
```stdout
two
```

## A table under insert/remove churn stays flat

⛔⛔ **A REMOVED ENTRY LEAVES A TOMBSTONE, AND A PROBE STOPS ONLY AT AN EMPTY SLOT.** So a table that is
inserted into and removed from in turn spends its empty slots one at a time — an insert takes one when no
tombstone lies before it on the probe path, and a removal never gives one back — until a lookup for an
absent key probes every slot in the table. The live count never moves, so a load factor that counts only
`count` never grows or rehashes, and the table's cost per operation ends up its CAPACITY rather than a
constant. A table therefore counts its tombstones as occupancy and is rebuilt to clear them.

The case is a COST case and it reads as one: 2,000 live keys and 2,000 rounds of one insert and one
removal each is 8,000,000 operations, which finish in well under a second at constant cost and take
minutes at a cost per operation of 4,096 probes. Nothing else here is new — the assertion is the count the
churn leaves behind.

<!-- test: churn.insert-and-remove-stays-flat -->
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyMap = Map with (Tally, Tally)

let Live = 2000 as Tally

let Rounds = 2000 as Tally

function main() returns ExitCode
	var m = TallyMap.create()
	for i in 0 upto Live 'seed'
		m.upsert(i, value: i)
	end 'seed'
	for round in 1 to Rounds 'eachRound'
		for i in 0 upto Live 'eachKey'
			m.upsert(round * Live + i, value: i)
			_ = m.remove((round - 1) * Live + i)
		end 'eachKey'
	end 'eachRound'
	let survivor = try m.get(Rounds * Live + 1) otherwise 0
	return 7 if m.count() == (Live as EntryCount) and survivor == 1 else 1
end 'main'
```
```exitcode
7
```

## A clone is a map of its own

`m.clone()` copies every key and value, so writing the copy leaves the map it was taken from unchanged.

<!-- test: clone.writing-the-copy-leaves-the-source-unchanged -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Stock = Map with (String, Integer)

function main() returns ExitCode
	var original = Stock.create()
	original.upsert("apples", value: 3)
	original.upsert("pears", value: 5)
	var copy = original.clone()
	copy.upsert("apples", value: 30)
	copy.upsert("plums", value: 7)
	_ = copy.remove("pears")
	let apples = try original.get("apples") otherwise 0
	let pears = try original.get("pears") otherwise 0
	let copiedApples = try copy.get("apples") otherwise 0
	let copiedPlums = try copy.get("plums") otherwise 0
	print("original {original.count()}: apples {apples}, pears {pears}, plums {original.contains("plums")}\n")
	print("copy {copy.count()}: apples {copiedApples}, plums {copiedPlums}, pears {copy.contains("pears")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
original 2: apples 3, pears 5, plums false
copy 2: apples 30, plums 7, pears false
```

<!-- test: table-aliases-admit-two-to-the-63 -->
The hashtable's entry-count aliases, `EntryCount` for a map and `MemberCount` for a set, are unsigned and reach 2^63, the largest power of two a u64 holds.
```maxon
function main() returns ExitCode
	let entries = 9223372036854775808 as EntryCount
	let members = 9223372036854775808 as MemberCount
	let counted = entries == 9223372036854775808 as EntryCount and members == 9223372036854775808 as MemberCount
	if counted 'counted'
		return 7
	end 'counted'
	return 3
end 'main'
```
```exitcode
7
```

## Keys that differ only above bit 32

A key's hash is 32 bits wide, and `int.hash()` folds all 64 bits of the key into it, so the bits above bit 31 reach the table. A hash that kept the low half alone would give every key below the same hash, and the table would degrade to one probe chain as it grew.

<!-- test: high-bits.keys-differing-above-bit-32-hash-apart -->
Two of these 4096 keys share a 32-bit hash by chance in about 1 run in 500, and more than six of them fail to have
one of their own less than once in 10^20 runs.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallySet = Set with Tally

let KeyCount = 4096 as Tally

let HighShift = 40

function main() returns ExitCode
	var hashes = TallySet.create()
	for k in 0 upto KeyCount 'eachKey'
		let key = k shl HighShift
		hashes.insert(key.hash() as Tally)
	end 'eachKey'
	return 7 if hashes.count() >= 4090 else 1
end 'main'
```
```exitcode
7
```

<!-- test: a-let-map-value-read-is-range-known -->
A `let` map literal is a constant, so a value read from it carries the range of the values written, and fits an alias that admits them.
```maxon
typealias Small = int(0 to 100)

function take(v Small) returns Small
	return v
end 'take'

function main() returns ExitCode
	let m = [1: 10, 2: 40]
	let v = try m.get(2) otherwise 0
	print("{take(v)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
40
```

<!-- test: error.a-let-map-value-read-outside-a-narrower-alias -->
The range a `let` map's values carry is checked at the use, and the reachable extreme is named.
```maxon
typealias Small = int(0 to 100)

function take(v Small) returns Small
	return v
end 'take'

function main() returns ExitCode
	let m = [1: 10, 2: 400]
	let v = try m.get(1) otherwise 0
	let w = take(v)
	return w as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:11:10: Value 400 is outside the range of 'Small' (int(0 to 100)) — 'Small' does not hold every value of 'int(0 to 400)': cast it with 'as Small', which fails or converts a value outside 'Small', or give it a type that 'Small' holds
```

<!-- test: a-let-map-for-in-keys-and-values-are-range-known -->
Both columns of a `let` map literal keep their range through a destructuring `for … in`.
```maxon
typealias Small = int(0 to 100)

function take(v Small) returns Small
	return v
end 'take'

function main() returns ExitCode
	let m = [7: 40]
	for (k, v) in m 'each'
		print("{take(k)} {take(v)}\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 40
```

<!-- test: error.a-let-map-for-in-key-outside-a-narrower-alias -->
A key read through `for … in` is checked against the alias it is handed to.
```maxon
typealias Small = int(0 to 100)

function take(v Small) returns Small
	return v
end 'take'

function main() returns ExitCode
	let m = [700: 40]
	for (k, v) in m 'each'
		print("{take(k)} {take(v)}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:11:11: Value 700 is outside the range of 'Small' (int(0 to 100)) — 'Small' does not hold every value of 'int(700 to 700)': cast it with 'as Small', which fails or converts a value outside 'Small', or give it a type that 'Small' holds
```

<!-- test: a-top-level-let-map-read-is-range-known -->
A top-level `let` map literal is a constant too, so a value read from it carries the range of the values written.
```maxon
typealias Small = int(0 to 100)

let TABLE = [1: 10, 2: 40]

function take(v Small) returns Small
	return v
end 'take'

function main() returns ExitCode
	let v = try TABLE.get(2) otherwise 0
	print("{take(v)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
40
```

<!-- test: error.a-top-level-let-map-read-outside-a-narrower-alias -->
The range a top-level `let` map's values carry is checked at the use, and the reachable extreme is named.
```maxon
typealias Small = int(0 to 100)

let TABLE = [1: 10, 2: 400]

function take(v Small) returns Small
	return v
end 'take'

function main() returns ExitCode
	let v = try TABLE.get(1) otherwise 0
	let w = take(v)
	return w as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:12:10: Value 400 is outside the range of 'Small' (int(0 to 100)) — 'Small' does not hold every value of 'int(0 to 400)': cast it with 'as Small', which fails or converts a value outside 'Small', or give it a type that 'Small' holds
```

<!-- test: error.a-top-level-let-map-mutation-is-refused -->
A top-level `let` map is a constant, so a write through its name is refused.
```maxon
let TABLE = [1 as Count: 10 as Count]

function main() returns ExitCode
	TABLE.upsert(2, value: 20)
	return try TABLE.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2013: specs/map/error.a-top-level-let-map-mutation-is-refused.maxon:5:2: 'TABLE' is a module-level let, so the 'mutates' parameter 'self' cannot change it; bind a copy to a `var` and change that
```

<!-- test: a-let-map-read-after-a-reading-call-keeps-its-range -->
A call that only reads the map cannot change the literal, so the range read after it still holds.
```maxon
typealias Small = int(0 to 100)

function take(v Small) returns Small
	return v
end 'take'

function main() returns ExitCode
	let m = [1: 10, 2: 40]
	let known = m.contains(2)
	let v = try m.get(2) otherwise 0
	print("{known} {take(v)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true 40
```

<!-- test: error.a-let-map-read-after-a-reading-call-outside-a-narrower-alias -->
The same map with an out-of-range value: the column survives the reading call, so the read is refused at compile time.
```maxon
typealias Small = int(0 to 100)

function take(v Small) returns Small
	return v
end 'take'

function main() returns ExitCode
	let m = [1: 10, 2: 400]
	let known = m.contains(2)
	let v = try m.get(2) otherwise 0
	print("{known} {take(v)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:12:18: Value 400 is outside the range of 'Small' (int(0 to 100)) — 'Small' does not hold every value of 'int(0 to 400)': cast it with 'as Small', which fails or converts a value outside 'Small', or give it a type that 'Small' holds
```

<!-- test: error.a-call-result-is-no-receiver-for-a-mutating-method -->
A call's result is a temporary, so a method that writes its receiver cannot be called on it. The `let` map
the argument was copied from is left as it was.
```maxon
typealias CountMap = Map with (Count, Count)

function pass(consumes m CountMap) returns CountMap
	return m
end 'pass'

function main() returns ExitCode
	let m = [1 as Count: 10 as Count]
	pass(m.clone()).upsert(2, value: 20)
	return try m.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2013: <fragment>:10:2: the 'mutates' parameter 'self' changes its argument, so pass a variable, or a field or an element of one
```

<!-- test: error.a-closure-capturing-a-let-map-cannot-write-it -->
A closure of a plain function type that captures a `let` map and writes it through its receiver is refused at the closure: a closure writes what it captured only where its function type declares `mutates captures`.
```maxon
function main() returns ExitCode
	let m = [1 as Count: 10 as Count]
	let f = function() gives m.remove(1)
	if f() 'removed'
		return 1
	end 'removed'
	return 0
end 'main'
```
```maxoncstderr
error E3210: <fragment>:4:27: function value for 'fn() returns bool' writes data it captured, but 'fn() returns bool' does not declare `mutates captures`
```

<!-- test: error.a-let-map-moved-into-a-record-field-is-not-read-again -->
A `let` map handed to a record's constructor moves into the record's field. The record's `var` owns it, so a write through `h.m` is no write to the `let`, which is gone: reading it again is refused.
```maxon
typealias CountMap = Map with (Count, Count)

type Holder
	export var m as CountMap

	static function create(consumes m CountMap) returns Self
		return Self{m: m}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let m = [1 as Count: 10 as Count]
	var h = Holder.create(m)
	h.m.upsert(2, value: 20)
	return try m.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3102: <fragment>:16:13: use of moved value 'm': its ownership moved to parameter 'm'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-let-map-handed-to-a-function-value-that-writes-it-is-refused -->
A `let` map handed through a function value to a parameter that `mutates` is refused at the call: nothing may write a `let`.
```maxon
typealias CountMap = Map with (Count, Count)

function grow(mutates m CountMap)
	m.upsert(2, value: 20)
end 'grow'

function main() returns ExitCode
	let m = [1 as Count: 10 as Count]
	let f = grow
	f(m)
	return try m.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2013: <fragment>:11:4: 'm' cannot be changed because 'm' is a let; declare it with 'var'
```

<!-- test: error.a-closure-handing-a-captured-let-map-to-a-function-value-is-refused -->
A `let` map captured by a closure of a plain function type may not be handed to a function value whose parameter `mutates`: the closure writes what it captured, and only a `mutates captures` closure may.
```maxon
typealias CountMap = Map with (Count, Count)

function grow(mutates m CountMap) returns Count
	m.upsert(2, value: 20)
	return m.count()
end 'grow'

function main() returns ExitCode
	let m = [1 as Count: 10 as Count]
	let f = grow
	let g = function() gives f(m)
	return try g() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3210: <fragment>:12:29: function value for 'fn() returns Count' writes data it captured, but 'fn() returns Count' does not declare `mutates captures`
```

<!-- test: a-closure-of-a-mutates-captures-type-may-hand-its-captured-map-to-a-function-value -->
A closure of a `mutates captures` type owns the map it captures, so it may hand it to a function value that writes it. The map has the entry the call added.
```maxon
typealias CountMap = Map with (Count, Count)

typealias Handing = function() returns Count mutates captures

function grow(mutates m CountMap) returns Count
	m.upsert(2, value: 20)
	return m.count()
end 'grow'

function run(mutates action Handing) returns Count
	return action()
end 'run'

function main() returns ExitCode
	var m = [1 as Count: 10 as Count].clone()
	let f = grow
	return try run(function() gives f(m)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: error.a-map-literal-mixing-a-negative-and-a-value-above-i64-max-in-its-keys-is-refused -->
Each column of a map literal has one integer type.
```maxon
function main() returns ExitCode
	let m = [-1: 10, u64.max: 20]
	return m.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:3:19: no common integer type for -1 and 18446744073709551615: cast the elements to an alias
```

<!-- test: error.a-map-literal-mixing-a-negative-and-a-value-above-i64-max-in-its-values-is-refused -->
The value column is held to the same rule.
```maxon
function main() returns ExitCode
	let m = [1: -1, 2: u64.max]
	return m.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:3:21: no common integer type for -1 and 18446744073709551615: cast the elements to an alias
```

<!-- test: a-churn-of-inserts-and-removes-makes-the-same-allocations-wherever-the-keys-hash -->
How many allocations a sequence of inserts and removes makes is a function of the sequence, not of where
the keys' hashes land. The same churn is run four times over keys whose hash multiplies the key by a
different odd constant, so each run lays the keys and the tombstones out differently, and the four runs
count the same allocations.
```maxon
typealias Key = int(0 to 4000)

typealias Wide = int(0 to u64.max)

typealias SaltedMap = Map with (Salted, Key)

typealias Multipliers = Array with Wide

typealias Tallies = Array with HeapCount

let HashSpace = 4294967296

let ChurnLength = 2000

let LiveWindow = 5

type Salted implements Hashable, Equatable
	let value as Key
	let multiplier as Wide

	static function create(value Key, multiplier Wide) returns Self
		return Self{value: value, multiplier: multiplier}
	end 'create'

	function hash() returns HashValue
		return try ((self.value as Wide * self.multiplier) mod HashSpace) as HashValue otherwise panic("out of range")
	end 'hash'

	function equals(other Salted) returns bool
		return self.value == other.value
	end 'equals'
end 'Salted'

function churnAllocations(multiplier Wide) returns HeapCount
	var table = SaltedMap.create()
	let before = HeapStats.allocationsMade()
	for i in 0 upto ChurnLength 'eachStep'
		let k = i as Key
		table.upsert(Salted.create(k, multiplier: multiplier), value: k)
		if k >= LiveWindow 'oneLeavesTheWindow'
			_ = table.remove(Salted.create((k - LiveWindow) as Key, multiplier: multiplier))
		end 'oneLeavesTheWindow'
	end 'eachStep'
	return try HeapStats.allocationsMade() - before otherwise panic("out of range")
end 'churnAllocations'

function main() returns ExitCode
	var tallies = Tallies.create(0)
	for multiplier in Multipliers from [2654435761, 2246822519, 3266489917, 668265263] 'eachLayout'
		tallies.push(churnAllocations(multiplier))
	end 'eachLayout'
	let first = try tallies.get(0) otherwise panic("four tallies were pushed")
	for tally in tallies 'eachTally'
		if tally != first 'differs'
			for shown in tallies 'eachShown'
				print("{shown} ")
			end 'eachShown'
			return 1
		end 'differs'
	end 'eachTally'
	print("equal\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
equal
```

## Keys whose hashes are alike

A map tells keys apart by `equals`, and `hash()` only says where to look, so keys that share a hash, or a few hashes,
are stored and found like any others. No split of a table parts keys of one hash, so their table grows in place and the
map's memory stays linear in its entries. Lookups among such keys compare with each one.

<!-- test: keys-of-one-hash-are-found-and-walked-once-each -->
Each map holds more keys than one table of 1024 slots takes, under one, two and five hash values.
```maxon
typealias Id = int(0 to 100000)

typealias Classes = int(1 to 8)

typealias Clashes = Map with (Clash, Id)

typealias Seen = Array with bool

type Clash implements Hashable, Equatable
	export let id as Id
	let classes as Classes

	static function create(id Id, classes Classes) returns Self
		return Self{id: id, classes: classes}
	end 'create'

	function hash() returns HashValue
		return (self.id mod self.classes as Id) as HashValue
	end 'hash'

	function equals(other Clash) returns bool
		return self.id == other.id
	end 'equals'
end 'Clash'

function fillAndCheck(size Id, classes Classes)
	var m = Clashes.create()
	for id in 0 upto size 'fill'
		m.upsert(Clash.create(id, classes: classes), value: id)
	end 'fill'
	var found = 0 as Count
	for id in 0 upto size 'find'
		if (try m.get(Clash.create(id, classes: classes)) otherwise size) == id then found = found + 1
	end 'find'
	var seen = Seen.filled(size as ElementIndex, value: false)
	var walked = 0 as Count
	for (key, value) in m 'walk'
		if value == key.id and not (try seen.get(value as ElementIndex) otherwise panic("a value is an id")) 'new'
			try seen.set(value as ElementIndex, value: true) otherwise panic("a value is an id")
			walked = try walked + 1 otherwise panic("more entries than a walk can have")
		end 'new'
	end 'walk'
	let stray = m.contains(Clash.create(size, classes: classes))
	print("{classes} hash(es), {m.count()} keys: {found} found, {walked} walked, stray {stray}, ")
	if classes == 1 'one'
		print("capacity {m.getCapacity()}\n")
	end 'one' else 'several'
		print("at most 8 slots a key {m.getCapacity() as Count / 8 <= m.count() as Count}\n")
	end 'several'
end 'fillAndCheck'

function main() returns ExitCode
	fillAndCheck(897, classes: 1)
	fillAndCheck(1000, classes: 1)
	fillAndCheck(5000, classes: 1)
	fillAndCheck(5000, classes: 2)
	fillAndCheck(5000, classes: 5)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 hash(es), 897 keys: 897 found, 897 walked, stray false, capacity 2048
1 hash(es), 1000 keys: 1000 found, 1000 walked, stray false, capacity 2048
1 hash(es), 5000 keys: 5000 found, 5000 walked, stray false, capacity 8192
2 hash(es), 5000 keys: 5000 found, 5000 walked, stray false, at most 8 slots a key true
5 hash(es), 5000 keys: 5000 found, 5000 walked, stray false, at most 8 slots a key true
```

<!-- test: keys-of-one-hash-survive-removal-reinsertion-and-a-clone -->
Removal and reinsertion of keys of one hash leave the table its size, a clone is a map of its own, and a table whose
free slots removals took is rebuilt at the size it has.
```maxon
typealias Id = int(0 to 100000)

typealias Wide = int(0 to u64.max)

typealias Keys = Map with (Key, Id)

// A clashing key's hash is one for all of them; every other key's is its own.
type Key implements Hashable, Equatable
	let id as Id
	let clashes as bool

	static function create(id Id, clashes bool) returns Self
		return Self{id: id, clashes: clashes}
	end 'create'

	function hash() returns HashValue
		if self.clashes then return 7
		return ((self.id as Wide * 2654435761) mod 4294967296) as HashValue
	end 'hash'

	function equals(other Key) returns bool
		return self.id == other.id and self.clashes == other.clashes
	end 'equals'
end 'Key'

function store(mutates m Keys, from Id, past Id, step Id, clashes bool)
	var id = from
	while id < past 'each'
		m.upsert(Key.create(id, clashes: clashes), value: id)
		id = try id + step otherwise panic("an id past the ids")
	end 'each'
end 'store'

function discard(mutates m Keys, from Id, past Id, step Id, clashes bool)
	var id = from
	while id < past 'each'
		_ = m.remove(Key.create(id, clashes: clashes))
		id = try id + step otherwise panic("an id past the ids")
	end 'each'
end 'discard'

function held(m Keys, from Id, past Id, step Id, clashes bool) returns Count
	var found = 0 as Count
	var id = from
	while id < past 'each'
		if (try m.get(Key.create(id, clashes: clashes)) otherwise past) == id then found = try found + 1 otherwise panic("more keys than ids")
		id = try id + step otherwise panic("an id past the ids")
	end 'each'
	return found
end 'held'

// Half of the keys go, a clone of what is left is filled again, the map it was taken from gets the same keys back, and then
// every key is removed and stored three times over.
function removeAndReinsert()
	var m = Keys.create()
	store(m, from: 0, past: 2000, step: 1, clashes: true)
	let capacity = m.getCapacity()
	discard(m, from: 0, past: 2000, step: 2, clashes: true)
	print("half removed: {m.count()} keys, {held(m, from: 0, past: 2000, step: 2, clashes: true)} even, {held(m, from: 1, past: 2000, step: 2, clashes: true)} odd\n")
	var copy = m.clone()
	store(copy, from: 0, past: 2000, step: 2, clashes: true)
	print("clone filled again: {copy.count()} keys, {held(copy, from: 0, past: 2000, step: 1, clashes: true)} found\n")
	print("its source: {m.count()} keys, {held(m, from: 0, past: 2000, step: 2, clashes: true)} even\n")
	store(m, from: 0, past: 2000, step: 2, clashes: true)
	print("reinserted: {m.count()} keys, {held(m, from: 0, past: 2000, step: 1, clashes: true)} found, capacity kept {m.getCapacity() == capacity}\n")
	for _ in 0 upto 3 'round'
		for id in 0 upto 2000 'each'
			let at = id as Id
			discard(m, from: at, past: at + 1, step: 1, clashes: true)
			store(m, from: at, past: at + 1, step: 1, clashes: true)
		end 'each'
	end 'round'
	print("churned: {m.count()} keys, {held(m, from: 0, past: 2000, step: 1, clashes: true)} found, capacity kept {m.getCapacity() == capacity}\n")
end 'removeAndReinsert'

// The keys that stay are the last of their hash's to go in, so every slot the removals free lies on a probe to one of them.
// The keys that follow run the empty slots out while entries take under half of the table's load.
function refillAroundRemovals()
	var m = Keys.create()
	store(m, from: 0, past: 1700, step: 1, clashes: true)
	let capacity = m.getCapacity()
	discard(m, from: 0, past: 1600, step: 1, clashes: true)
	store(m, from: 0, past: 750, step: 1, clashes: false)
	print("refilled: {m.count()} keys, {held(m, from: 1600, past: 1700, step: 1, clashes: true)} clashing, {held(m, from: 0, past: 750, step: 1, clashes: false)} others, capacity {capacity} then {m.getCapacity()}\n")
end 'refillAroundRemovals'

function main() returns ExitCode
	removeAndReinsert()
	refillAroundRemovals()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
half removed: 1000 keys, 0 even, 1000 odd
clone filled again: 2000 keys, 2000 found
its source: 1000 keys, 0 even
reinserted: 2000 keys, 2000 found, capacity kept true
churned: 2000 keys, 2000 found, capacity kept true
refilled: 850 keys, 100 clashing, 750 others, capacity 2048 then 2048
```

<!-- test: a-window-of-mostly-one-hash-slides-without-outgrowing-its-entries -->
A window of 2000 live keys, three in four of one hash, slides over 20000.
```maxon
typealias Id = int(0 to 200000)

typealias Wide = int(0 to u64.max)

typealias Keys = Map with (Key, Id)

let windowKeys = 2000

let storedKeys = 20000

// Three keys in four share one hash.
type Key implements Hashable, Equatable
	let id as Id

	static function create(id Id) returns Self
		return Self{id: id}
	end 'create'

	function hash() returns HashValue
		if self.id mod 4 != 0 then return 7
		return ((self.id as Wide * 2654435761) mod 4294967296) as HashValue
	end 'hash'

	function equals(other Key) returns bool
		return self.id == other.id
	end 'equals'
end 'Key'

function main() returns ExitCode
	var m = Keys.create()
	var outgrown = 0 as Count
	for id in 0 upto storedKeys 'slide'
		let at = id as Id
		m.upsert(Key.create(at), value: at)
		if at >= windowKeys then _ = m.remove(Key.create((at - windowKeys) as Id))
		if m.getCapacity() > 8 * windowKeys then outgrown = outgrown + 1
	end 'slide'
	var kept = 0 as Count
	var stale = 0 as Count
	for id in 0 upto storedKeys 'check'
		let at = id as Id
		if (try m.get(Key.create(at)) otherwise storedKeys) == at 'held'
			if at >= storedKeys - windowKeys 'live'
				kept = kept + 1
			end 'live' else 'gone'
				stale = stale + 1
			end 'gone'
		end 'held'
	end 'check'
	print("{m.count()} keys, {kept} of the window found, {stale} of those removed, {outgrown} steps past 8 slots a key\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2000 keys, 2000 of the window found, 0 of those removed, 0 steps past 8 slots a key
```

<!-- test: keys-of-one-hash-among-others-leave-the-map-its-size -->
Keys of one hash, put in before and after many keys of their own hashes.
```maxon
typealias Id = int(0 to 200000)

typealias Wide = int(0 to u64.max)

typealias Keys = Map with (Key, Id)

let ordinaryKeys = 40000

type Key implements Hashable, Equatable
	let id as Id
	let clashes as bool

	static function create(id Id, clashes bool) returns Self
		return Self{id: id, clashes: clashes}
	end 'create'

	function hash() returns HashValue
		if self.clashes then return 7
		return ((self.id as Wide * 2654435761) mod 4294967296) as HashValue
	end 'hash'

	function equals(other Key) returns bool
		return self.id == other.id and self.clashes == other.clashes
	end 'equals'
end 'Key'

function store(mutates m Keys, count Id, clashes bool)
	for id in 0 upto count 'each'
		m.upsert(Key.create(id as Id, clashes: clashes), value: id as Id)
	end 'each'
end 'store'

function held(m Keys, count Id, clashes bool) returns Count
	var found = 0 as Count
	for id in 0 upto count 'each'
		if (try m.get(Key.create(id as Id, clashes: clashes)) otherwise count) == id then found = found + 1
	end 'each'
	return found
end 'held'

function mix(clashing Id, clashingFirst bool)
	var m = Keys.create()
	if clashingFirst then store(m, count: clashing, clashes: true)
	store(m, count: ordinaryKeys, clashes: false)
	if not clashingFirst then store(m, count: clashing, clashes: true)
	let order = "first" if clashingFirst else "last"
	print("{clashing} of one hash put in {order}: {m.count()} keys, {held(m, count: clashing, clashes: true)} clashing and {held(m, count: ordinaryKeys, clashes: false)} others found, at most 8 slots a key {m.getCapacity() as Count / 8 <= m.count() as Count}\n")
end 'mix'

function main() returns ExitCode
	mix(1000, clashingFirst: true)
	mix(1000, clashingFirst: false)
	mix(5000, clashingFirst: true)
	mix(5000, clashingFirst: false)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1000 of one hash put in first: 41000 keys, 1000 clashing and 40000 others found, at most 8 slots a key true
1000 of one hash put in last: 41000 keys, 1000 clashing and 40000 others found, at most 8 slots a key true
5000 of one hash put in first: 45000 keys, 5000 clashing and 40000 others found, at most 8 slots a key true
5000 of one hash put in last: 45000 keys, 5000 clashing and 40000 others found, at most 8 slots a key true
```

## Number keys under the process's seed

A number's `hash()` starts from the seed that its process draws, so which number keys share a hash, and where a map puts them, is not known before the process runs.

<!-- test: number-keys.an-int-keys-hash-is-the-processes-own -->
<!-- unsupported-targets: wasm32-wasi -->
The program runs itself as a child three times, twice under one `MAXON_HASH_SEED` and once under another. The pins
are fixed, so the run's own seed decides nothing here.
```maxon
typealias Key = int(i64.min to i64.max)

typealias Keys = Array with Key

typealias Line = int(0 to 1000)

let childRunDeadlineMs = 60000 as WaitDeadlineMs

// The child's standard output: the hash of each int key, a line for each.
function printHashes() returns ExitCode
	for key in Keys from [0, 1, -1, 42, 4294967296, -4294967297, i64.min, i64.max] 'eachKey'
		print("{key.hash()}\n")
	end 'eachKey'
	return 0
end 'printHashes'

// What the child prints under the seed that `pin` names.
function hashesUnder(pin String) returns String
	let me = try Process.executablePath() otherwise panic("the program has no path of its own")
	var argv = StringArray.create(0)
	argv.push("child")
	var config = Configuration.create(Executable.path(me), deadline: childRunDeadlineMs)
	config.arguments = argv
	config.environment = Environment.inheritUpdating(["MAXON_HASH_SEED": pin.clone()])
	let run = try MxSubprocess.runConfiguration(config) otherwise panic("the child did not run")
	return run.stdout.clone()
end 'hashesUnder'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'iAmTheChild'
		return printHashes()
	end 'iAmTheChild'
	let first = hashesUnder("0123456789abcdef")
	let again = hashesUnder("0123456789abcdef")
	let other = hashesUnder("fedcba9876543210").split("\n")
	var at = 0 as Line
	var hashes = 0 as Line
	var differing = 0 as Line
	for line in first.split("\n") 'eachLine'
		if line.byteLength() > 0 'aHash'
			hashes = try hashes + 1 otherwise panic("more hashes than lines")
			if line != try other.get(at as ElementIndex) otherwise "" 'another'
				differing = try differing + 1 otherwise panic("more differences than lines")
			end 'another'
		end 'aHash'
		at = try at + 1 otherwise panic("more lines than a child prints")
	end 'eachLine'
	print("one pin, one answer: {first == again}\n")
	print("{hashes} hashes, {differing} of them another under another pin\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
one pin, one answer: true
8 hashes, 8 of them another under another pin
```

## Where a small map's entries lie

A map of at most eight entries is one group of eight slots, and an entry takes the first free slot from the one its
hash names, going round the group. Lookup, removal and iteration do not depend on where an entry lies.

<!-- test: a-small-map-finds-removes-and-walks-its-entries-wherever-they-lie -->
Many maps of eight entries each, whose keys differ from map to map, so their entries start at every slot of the group and
go round it. Each map is filled, searched and walked; half its keys are removed, searched for and walked without, and put
back. An absent key ends its search in a group with no empty slot.
```maxon
typealias Base = int(0 to 100000)

typealias Sum = int(0 to 1000000000)

typealias Words = Map with (String, String)

typealias Numbers = Map with (Sum, Sum)

let Maps = 500

let Entries = 8

// Each fault is one wrong answer: a key missed, found when removed, or walked a wrong number of times.
function searchFaults(m Numbers, base Base, halved bool) returns Sum
	var faults = 0 as Sum
	var held = 0 as Sum
	var expected = 0 as Sum
	for i in 0 upto Entries 'eachKey'
		let key = (base + i) as Sum
		let removed = halved and i mod 2 == 1
		if m.contains(key) == removed then faults = try faults + 1 otherwise panic("a fault too many")
		if not removed 'kept'
			let value = try m.get(key) otherwise 0 as Sum
			if value as Count != key as Count * 2 then faults = try faults + 1 otherwise panic("a fault too many")
			held = try held + 1 otherwise panic("a key too many")
			expected = try (expected as Count + key as Count * 3) as Sum otherwise panic("a sum past the sums")
		end 'kept'
	end 'eachKey'
	if m.contains((base + Entries) as Sum) then faults = try faults + 1 otherwise panic("a fault too many")
	var walked = 0 as Sum
	var sum = 0 as Sum
	for (key, value) in m 'walk'
		walked = try walked + 1 otherwise panic("a walk too long")
		sum = try (sum as Count + key as Count + value as Count) as Sum otherwise panic("a sum past the sums")
	end 'walk'
	if walked != held or sum != expected or m.count() as Count != held as Count then faults = try faults + 1 otherwise panic("a fault too many")
	return faults
end 'searchFaults'

function numberFaults(base Base) returns Count
	var m = Numbers.create()
	for i in 0 upto Entries 'fill'
		let key = (base + i) as Sum
		try m.insert(key, value: (key as Count * 2) as Sum) otherwise panic("a key of its own")
	end 'fill'
	var faults = searchFaults(m, base: base, halved: false) as Count
	for i in 0 upto Entries 'remove'
		let key = (base + i) as Sum
		if i mod 2 == 1 and not m.remove(key) then faults = faults + 1
	end 'remove'
	let halved = searchFaults(m, base: base, halved: true)
	for i in 0 upto Entries 'putBack'
		let key = (base + i) as Sum
		m.upsert(key, value: (key as Count * 2) as Sum)
	end 'putBack'
	let whole = searchFaults(m, base: base, halved: false)
	return faults + halved as Count + whole as Count
end 'numberFaults'

function wordFaults(base Base) returns Count
	var m = Words.create()
	for i in 0 upto Entries 'fill'
		m.upsert("key {base + i}", value: "value {base + i}")
	end 'fill'
	var faults = 0 as Count
	for i in 0 upto Entries 'eachKey'
		if (try m.get("key {base + i}") otherwise "") != "value {base + i}" then faults = faults + 1
		if i mod 2 == 1 and not m.remove("key {base + i}") then faults = faults + 1
	end 'eachKey'
	var walked = 0 as Count
	for (key, value) in m 'walk'
		if value.replace("value", with: "key") != key then faults = try faults + 1 otherwise panic("a fault too many")
		walked = try walked + 1 otherwise panic("a walk too long")
	end 'walk'
	if walked != Entries / 2 then faults = try faults + 1 otherwise panic("a fault too many")
	return faults
end 'wordFaults'

function main() returns ExitCode
	var faults = 0 as Count
	for n in 0 upto Maps 'eachMap'
		let base = (n * (Entries + 1)) as Base
		faults = try faults + numberFaults(base) + wordFaults(base) otherwise panic("a fault too many")
	end 'eachMap'
	print("{Maps} maps of {Entries}: {faults} faults\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
500 maps of 8: 0 faults
```
