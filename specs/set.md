---
feature: set
status: stable
keywords: [set, collection, hash, unique, contains, insert, remove]
category: collections
---

# Set

## Documentation

A `Set` is a collection of unique elements backed by an open-addressing hash table. It provides `insert`, `contains`,
`remove`, `count`, and automatic growth, as the `Map` it is made of grows: at a load of seven slots in eight. The
element's `hash()` and `equals()` come from its `Hashable` and `Equatable` conformances, so one set implementation serves every key type.

A set is constructed with `Set from [1, 2, 3]`, an array literal whose element type is inferred from its first member,
or with `IntSet.create()` for an empty typed set. `Set from` takes the literal itself: an `Array` value after `from`
is refused (`E3005`), and a set is filled from one by inserting each element. A `Set` held in a `var` field
is inserted into and counted through its bare field name.

## Tests

<!-- test: empty-set -->
Create an empty set and verify it starts empty.

```maxon
typealias Int = int(i64.min to i64.max)

typealias IntSet = Set with Int

function main() returns ExitCode
	let s = IntSet.create()
	if s.count() != 0 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: basic.creation -->
```maxon
function main() returns ExitCode
	let s = Set from [1, 2, 3]
	return try s.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: basic.contains-true -->
```maxon
function main() returns ExitCode
	let s = Set from [10, 20, 30]
	if s.contains(20) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: basic.contains-false -->
```maxon
function main() returns ExitCode
	let s = Set from [10, 20, 30]
	if s.contains(99) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: insert.new-element -->
```maxon
function main() returns ExitCode
	var s = Set from [1, 2, 3]
	s.insert(4)
	return try s.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: insert.duplicate -->
```maxon
function main() returns ExitCode
	var s = Set from [1, 2, 3]
	s.insert(2)
	return try s.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: insert.then-contains -->
```maxon
function main() returns ExitCode
	var s = Set from [1, 2, 3]
	s.insert(5)
	if s.contains(5) 'check'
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
	var s = Set from [1, 2, 3]
	let removed = s.remove(2)
	if removed 'check'
		return try s.count() as ExitCode otherwise panic("out of range")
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
	var s = Set from [1, 2, 3]
	let removed = s.remove(99)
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
	var s = Set from [1, 2, 3]
	_ = s.remove(2)
	if s.contains(2) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: grow.preserves-elements -->
```maxon
function main() returns ExitCode
	let s = Set from [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]
	var allPresent = 1 as FullRangeInt
	var i = 1 as FullRangeInt
	while i <= 15 'check'
		if not s.contains(i) 'missing'
			allPresent = 0
		end 'missing'
		i = i + 1
	end 'check'
	return try allPresent as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: empty.single-element -->
```maxon
function main() returns ExitCode
	let s = Set from [42]
	return try s.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: remove-reinsert -->
```maxon
function main() returns ExitCode
	var s = Set from [1, 2, 3]
	_ = s.remove(2)
	s.insert(2)
	if s.contains(2) 'check'
		return try s.count() as ExitCode otherwise panic("out of range")
	end 'check'
	return 1
end 'main'
```
```exitcode
3
```

<!-- test: negative-values -->
```maxon
function main() returns ExitCode
	let s = Set from [-5, -3, -1, 0, 1, 3, 5]
	if s.contains(-3) 'check'
		return try s.count() as ExitCode otherwise panic("out of range")
	end 'check'
	return 1
end 'main'
```
```exitcode
7
```

<!-- test: grow.insert-loop -->
Growing a `.create()`d set past the 75% load factor of the initial 16-slot table by repeated `insert`
forces a grow-and-rehash; every element survives, the count is exact, and a never-inserted key is absent.

```maxon
typealias Int = int(i64.min to i64.max)

typealias IntSet = Set with Int

function main() returns ExitCode
	var s = IntSet.create()
	var i = 0 as Int
	while i < 20 'fill'
		s.insert(i)
		i = i + 1
	end 'fill'
	if s.count() != 20 'count'
		return 1
	end 'count'
	var j = 0 as Int
	while j < 20 'check'
		if not s.contains(j) 'missing'
			return 2
		end 'missing'
		j = j + 1
	end 'check'
	if s.contains(20) 'phantom'
		return 3
	end 'phantom'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: insert.alias-typed-key -->
A key whose static type is a ranged ALIAS (`typealias Int = int(...)`) is an int key: it is inserted, found and counted like a bare `int`, as a parameter and as a field read.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntSet = Set with Int

function add(mutates s IntSet, v Int)
	s.insert(v)
end 'add'

function main() returns ExitCode
	var s = IntSet.create()
	add(s, v: 3)
	add(s, v: 4)
	add(s, v: 3)
	return try s.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: insert.self-field-set -->
A `Set` held in a `var` FIELD, inserted into and counted through the bare field name inside a method of the holder.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntSet = Set with Int

type Reg
	export var seen as IntSet

	static function create() returns Reg
		return Self{seen: IntSet.create()}
	end 'create'

	function add(mutates self, v Int)
		seen.insert(v)
	end 'add'

	function size() returns Int
		return try seen.count() as Int otherwise panic("out of range")
	end 'size'
end 'Reg'

function main() returns ExitCode
	var r = Reg.create()
	r.add(3)
	r.add(4)
	r.add(3)
	return try r.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

## A set under insert/remove churn stays flat

⛔⛔ **A REMOVED MEMBER LEAVES A TOMBSTONE, AND A PROBE STOPS ONLY AT AN EMPTY SLOT** — `Map`'s defect in
the same table, and the same cure: the load factor counts tombstones as occupancy, so a table that is
inserted into and removed from in turn rehashes to clear them instead of spending its empty slots until
every miss probes the whole capacity. `specs/map.md`'s churn case states it in full.

<!-- test: churn.insert-and-remove-stays-flat -->
```maxon
typealias Tally = int(0 to u64.max)

typealias TallySet = Set with Tally

let Live = 2000 as Tally

let Rounds = 2000 as Tally

function main() returns ExitCode
	var s = TallySet.create()
	for i in 0 upto Live 'seed'
		s.insert(i)
	end 'seed'
	for round in 1 to Rounds 'eachRound'
		for i in 0 upto Live 'eachKey'
			s.insert(round * Live + i)
			_ = s.remove((round - 1) * Live + i)
		end 'eachKey'
	end 'eachRound'
	return 7 if s.count() == (Live as MemberCount) and s.contains(Rounds * Live + 1) else 1
end 'main'
```
```exitcode
7
```

<!-- test: error.a-set-from-head-another-file-keeps-private-is-refused -->
A `Set` instance alias at the head of `from […]` is a type name, and another directory's unexported one is refused.
```maxon
// --- file: probe/probe.maxon
typealias Counts = Set with ExitCode

export function probeCounts() returns ExitCode
	let s = Counts from [1, 2]
	print("{s.count()}")
	return 0
end 'probeCounts'

// --- file: main.maxon
function main() returns ExitCode
	let s = Counts from [3]
	print("{s.count()}")
	return probeCounts()
end 'main'
```
```maxoncstderr
error E3008: specs/set/error.a-set-from-head-another-file-keeps-private-is-refused.maxon:13:10: 'Counts' is not exported from module probe: mark it 'export' to use it from the project root
```

<!-- test: from-an-array-variable-is-refused-for-an-alias-head -->
An alias head takes an array literal as the source of `from`; an array held in a variable is refused (`E3005`).
```maxon
typealias Code = int(0 to 100)

typealias Codes = Array with Code

typealias CodeSet = Set with Code

function main() returns ExitCode
	var codes = Codes.create(0)
	codes.push(3)
	codes.push(7)
	codes.push(11)
	let s = CodeSet from codes
	print("{s.count()} {s.contains(7)} {s.contains(8)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:13:23: 'Set with Code from' takes an array literal: 'Set with Code from [a, b]'
```

<!-- test: from-a-call-result-is-refused-for-a-bare-head -->
A bare `Set` head takes its element type from an array literal; the array a call returns is refused (`E3005`).
```maxon
typealias Code = int(0 to 100)

typealias Codes = Array with Code

function makeCodes() returns Codes
	var codes = Codes.create(0)
	codes.push(40)
	codes.push(2)
	return codes
end 'makeCodes'

function main() returns ExitCode
	let s = Set from makeCodes()
	print("{s.count()} {s.contains(40)} {s.contains(2)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:14:19: 'Set from' takes an array literal: 'Set from [a, b]'
```

<!-- test: from-an-array-literal-collapses-duplicates -->
A literal holding an element twice yields a set holding it once.
```maxon
typealias Code = int(0 to 100)

typealias CodeSet = Set with Code

function main() returns ExitCode
	let s = CodeSet from [5, 9, 5, 9, 5]
	print("{s.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: a-set-filled-from-an-empty-array-is-empty -->
Inserting each element of an empty array into a set leaves the set empty: an empty literal `[]` has no element type to take, so a set is built from an empty array by inserting its elements.
```maxon
typealias Code = int(0 to 100)

typealias Codes = Array with Code

typealias CodeSet = Set with Code

function main() returns ExitCode
	let codes = Codes.create(0)
	var s = CodeSet.create()
	for code in codes 'each'
		s.insert(code)
	end 'each'
	print("{s.count()} {s.contains(0)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 false
```

<!-- test: error.from-a-value-that-is-not-an-array-literal-is-refused -->
The source of `from` must be an array literal; any other value, here a number, is refused with the same message as an array value (`E3005`).
```maxon
typealias Code = int(0 to 100)

typealias CodeSet = Set with Code

function main() returns ExitCode
	let s = CodeSet from 5
	return s.count()
end 'main'
```
```maxoncstderr
error E3005: <fragment>:7:23: 'Set with Code from' takes an array literal: 'Set with Code from [a, b]'
```

<!-- test: error.from-an-array-of-another-element-is-refused -->
An alias head takes an array literal of its own element type; an array variable of another element type is refused the same way as any array value (`E3005`).
```maxon
typealias Code = int(0 to 100)

typealias Codes = Array with Code

typealias Names = Set with String

function main() returns ExitCode
	var codes = Codes.create(0)
	codes.push(1)
	let s = Names from codes
	return s.count()
end 'main'
```
```maxoncstderr
error E3005: <fragment>:11:21: 'Set with String from' takes an array literal: 'Set with String from [a, b]'
```

<!-- test: from-a-call-to-a-function-declared-later-is-refused -->
A bare `Set` head over a call to a function declared further down the file is refused (`E3005`) like any call result.
```maxon
typealias Code = int(0 to 100)

typealias Codes = Array with Code

function main() returns ExitCode
	let s = Set from laterCodes()
	print("{s.count()} {s.contains(6)}\n")
	return 0
end 'main'

function laterCodes() returns Codes
	var codes = Codes.create(0)
	codes.push(6)
	codes.push(6)
	codes.push(1)
	return codes
end 'laterCodes'
```
```maxoncstderr
error E3005: <fragment>:7:19: 'Set from' takes an array literal: 'Set from [a, b]'
```

<!-- test: a-set-filled-from-a-struct-array-keys-by-the-struct -->
A set of a user `Hashable` struct, filled by inserting a copy of each element of an array, holds each distinct struct once and leaves the array whole.
```maxon
typealias Coord = int(0 to 1000)

type Point implements Hashable, Equatable
	let x as Coord
	let y as Coord

	static function create(x Coord, y Coord) returns Self
		return Self{x: x, y: y}
	end 'create'

	function hash() returns HashValue
		return self.x * 1000 + self.y
	end 'hash'

	function equals(other Point) returns bool
		return self.x == other.x and self.y == other.y
	end 'equals'
end 'Point'

typealias Points = Array with Point

typealias PointSet = Set with Point

function main() returns ExitCode
	var points = Points.create(0)
	points.push(Point.create(1, y: 2))
	points.push(Point.create(3, y: 4))
	points.push(Point.create(1, y: 2))
	var s = PointSet.create()
	for point in points 'each'
		s.insert(point.clone())
	end 'each'
	print("{s.count()} {s.contains(Point.create(3, y: 4))} {points.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 true 3
```

<!-- test: error.a-bare-head-literal-of-an-unhashable-element-is-refused -->
A bare `Set` head over a literal whose element is not `Hashable` and `Equatable` is refused by `Set`'s `where` clause, at the head.
```maxon
typealias Coord = int(0 to 1000)

type Spot
	let x as Coord

	static function create(x Coord) returns Self
		return Self{x: x}
	end 'create'
end 'Spot'

function main() returns ExitCode
	let s = Set from [Spot.create(1)]
	return s.count()
end 'main'
```
```maxoncstderr
error E3017: <fragment>:13:14: 'Spot' must be Equatable for 'Element': declare 'type Spot implements stdlib.core.Equatable' and add the method(s) equals
error E3017: <fragment>:13:14: 'Spot' must be Hashable for 'Element': declare 'type Spot implements stdlib.core.Hashable' and add the method(s) hash
```

<!-- test: two-files-each-build-the-same-inferred-instance -->
Two files that each build a bare `Set from` over a literal of the same element type mint one instance between them.
```maxon
// --- file: a.maxon
function countA() returns Count
	let s = Set from [2, 2, 9]
	return s.count()
end 'countA'

// --- file: main.maxon
function main() returns ExitCode
	let s = Set from [2, 2, 9]
	print("{s.count()} {countA()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 2
```

<!-- test: a-character-literal-is-a-source-under-an-alias-head-and-a-bare-head -->
A literal of `Character` members is a source for an alias head of `Set with Character` and for a bare `Set` head alike.
```maxon
typealias CharSet = Set with Character

function main() returns ExitCode
	let named = CharSet from ['a', 'b', 'a']
	let bare = Set from ['a', 'b', 'a']
	print("{named.count()} {named.contains('b')} {bare.count()} {bare.contains('c')}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 true 2 false
```

<!-- test: an-alias-head-literal-of-user-structs-builds-the-alias-instance -->
An alias head over a user `Hashable` struct takes a literal of that struct.
```maxon
typealias Coord = int(0 to 1000)

type Cell implements Hashable, Equatable
	let x as Coord

	static function create(x Coord) returns Self
		return Self{x: x}
	end 'create'

	function hash() returns HashValue
		return self.x
	end 'hash'

	function equals(other Cell) returns bool
		return self.x == other.x
	end 'equals'
end 'Cell'

typealias CellSet = Set with Cell

function main() returns ExitCode
	let s = CellSet from [Cell.create(4), Cell.create(4), Cell.create(5)]
	print("{s.count()} {s.contains(Cell.create(5))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 true
```

<!-- test: an-alias-head-literal-builds-the-alias-instance -->
An alias head states the set's key type for a literal source, so each literal builds a value of the alias's type.
```maxon
typealias Code = int(0 to 100)

typealias CodeSet = Set with Code

function total(s CodeSet) returns Count
	return s.count()
end 'total'

function main() returns ExitCode
	print("{total(CodeSet from [1, 2])} {total(CodeSet from [4])}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 1
```

<!-- test: a-bare-head-literal-of-struct-members-infers-the-key -->
A bare `Set` head over a literal of user `Hashable` struct members infers the key from the first member, as it does over an array of them.
```maxon
typealias Coord = int(0 to 1000)

type Tile implements Hashable, Equatable
	let x as Coord

	static function create(x Coord) returns Self
		return Self{x: x}
	end 'create'

	function hash() returns HashValue
		return self.x
	end 'hash'

	function equals(other Tile) returns bool
		return self.x == other.x
	end 'equals'
end 'Tile'

function main() returns ExitCode
	let s = Set from [Tile.create(1), Tile.create(1), Tile.create(2)]
	print("{s.count()} {s.contains(Tile.create(2))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 true
```

<!-- test: error.an-alias-head-literal-member-of-another-type -->
Every member of an alias-headed literal is held to the alias's key type.
```maxon
typealias Code = int(0 to 100)

typealias CodeSet = Set with Code

function main() returns ExitCode
	let s = CodeSet from [1, "two"]
	return s.count()
end 'main'
```
```maxoncstderr
error E3005: specs/set/error.an-alias-head-literal-member-of-another-type.maxon:7:27: argument type mismatch for 'value': expected 'Code', got 'String'
```

<!-- test: a-churn-of-inserts-and-removes-makes-the-same-allocations-wherever-the-keys-hash -->
How many allocations a sequence of a set's inserts and removes makes is a function of the sequence, not of where
the keys' hashes land. The same churn is run four times over keys whose hash multiplies the key by a
different odd constant, so each run lays the keys and the tombstones out differently, and the four runs
count the same allocations.
```maxon
typealias Key = int(0 to 4000)

typealias Wide = int(0 to u64.max)

typealias SaltedSet = Set with Salted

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
	var table = SaltedSet.create()
	let before = HeapStats.allocationsMade()
	for i in 0 upto ChurnLength 'eachStep'
		let k = i as Key
		table.insert(Salted.create(k, multiplier: multiplier))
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

## Elements whose hashes are alike

A set is its map's keys, so elements that share a hash are members like any others, in a table that grows in place.

<!-- test: members-of-one-hash-are-found-and-walked-once-each -->
Each set holds more elements than one table of 1024 slots takes, under one, two and five hash values.
```maxon
typealias Id = int(0 to 100000)

typealias Classes = int(1 to 8)

typealias Members = Set with Clash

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
	var s = Members.create()
	for id in 0 upto size 'fill'
		s.insert(Clash.create(id, classes: classes))
	end 'fill'
	var found = 0 as Count
	for id in 0 upto size 'find'
		if s.contains(Clash.create(id, classes: classes)) then found = found + 1
	end 'find'
	var seen = Seen.filled(size as ElementIndex, value: false)
	var walked = 0 as Count
	for member in s 'walk'
		if not (try seen.get(member.id as ElementIndex) otherwise panic("a member's id is below the size")) 'new'
			try seen.set(member.id as ElementIndex, value: true) otherwise panic("a member's id is below the size")
			walked = try walked + 1 otherwise panic("more entries than a walk can have")
		end 'new'
	end 'walk'
	let stray = s.contains(Clash.create(size, classes: classes))
	print("{classes} hash(es), {s.count()} members: {found} found, {walked} walked, stray {stray}, ")
	if classes == 1 'one'
		print("capacity {s.getCapacity()}\n")
	end 'one' else 'several'
		print("at most 8 slots a member {s.getCapacity() as Count / 8 <= s.count() as Count}\n")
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
1 hash(es), 897 members: 897 found, 897 walked, stray false, capacity 2048
1 hash(es), 1000 members: 1000 found, 1000 walked, stray false, capacity 2048
1 hash(es), 5000 members: 5000 found, 5000 walked, stray false, capacity 8192
2 hash(es), 5000 members: 5000 found, 5000 walked, stray false, at most 8 slots a member true
5 hash(es), 5000 members: 5000 found, 5000 walked, stray false, at most 8 slots a member true
```

<!-- test: members-of-one-hash-survive-removal-reinsertion-and-a-clone -->
Removal and reinsertion of elements of one hash leave the table its size, and a clone is a set of its own.
```maxon
typealias Id = int(0 to 100000)

typealias Members = Set with Clash

type Clash implements Hashable, Equatable
	let id as Id

	static function create(id Id) returns Self
		return Self{id: id}
	end 'create'

	function hash() returns HashValue
		return 7
	end 'hash'

	function equals(other Clash) returns bool
		return self.id == other.id
	end 'equals'
end 'Clash'

function store(mutates s Members, from Id, step Id)
	var id = from
	while id < 2000 'each'
		s.insert(Clash.create(id))
		id = try id + step otherwise panic("an id past the ids")
	end 'each'
end 'store'

function held(s Members, from Id, step Id) returns Count
	var found = 0 as Count
	var id = from
	while id < 2000 'each'
		if s.contains(Clash.create(id)) then found = try found + 1 otherwise panic("more keys than ids")
		id = try id + step otherwise panic("an id past the ids")
	end 'each'
	return found
end 'held'

function main() returns ExitCode
	var s = Members.create()
	store(s, from: 0, step: 1)
	let capacity = s.getCapacity()
	for id in 0 upto 1000 'half'
		_ = s.remove(Clash.create((id * 2) as Id))
	end 'half'
	print("half removed: {s.count()} members, {held(s, from: 0, step: 2)} even, {held(s, from: 1, step: 2)} odd\n")
	var copy = s.clone()
	store(copy, from: 0, step: 2)
	print("clone filled again: {copy.count()} members, {held(copy, from: 0, step: 1)} found\n")
	print("its source: {s.count()} members, {held(s, from: 0, step: 2)} even\n")
	store(s, from: 0, step: 2)
	for _ in 0 upto 3 'round'
		for id in 0 upto 2000 'each'
			_ = s.remove(Clash.create(id as Id))
			s.insert(Clash.create(id as Id))
		end 'each'
	end 'round'
	print("churned: {s.count()} members, {held(s, from: 0, step: 1)} found, capacity kept {s.getCapacity() == capacity}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
half removed: 1000 members, 0 even, 1000 odd
clone filled again: 2000 members, 2000 found
its source: 1000 members, 0 even
churned: 2000 members, 2000 found, capacity kept true
```

## Float members under the process's seed

A float's `hash()` folds all 64 bits of its pattern from the seed that its process draws, so which float members share a hash is not known before the process runs.

<!-- test: float-members.a-float-members-hash-is-the-processes-own -->
<!-- unsupported-targets: wasm32-wasi -->
The program runs itself as a child three times, twice under one `MAXON_HASH_SEED` and once under another. The pins
are fixed, so the run's own seed decides nothing here.
```maxon
typealias Members = Array with FullRangeFloat

typealias Line = int(0 to 1000)

let childRunDeadlineMs = 60000 as WaitDeadlineMs

// The child's standard output: the hash of each float member, a line for each.
function printHashes() returns ExitCode
	for member in Members from [0.0, 1.0, -1.0, 2.5, 5.0, 4294967296.0, 1.0e300, -1.0e300] 'eachMember'
		print("{member.hash()}\n")
	end 'eachMember'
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

<!-- test: float-members.whole-numbers-hash-apart -->
Every whole float below 4096 has 32 zero bits at the bottom of its pattern, so they differ in the high half alone. Two
of them share a 32-bit hash by chance in about 1 run in 500, and more than six of them fail to have one of their own
less than once in 10^20 runs.
```maxon
typealias Whole = float(0.0 to 4096.0)

typealias Hashes = Set with HashValue

function main() returns ExitCode
	var hashes = Hashes.create()
	for i in 0 upto 4096 'eachNumber'
		let number = i as Whole
		hashes.insert(number.hash())
	end 'eachNumber'
	return 7 if hashes.count() >= 4090 else 1
end 'main'
```
```exitcode
7
```

## The order of a walk

A walk follows where the members lie, which the process's hash seed decides, a set of few members as much as a large one.

<!-- test: a-small-sets-order-of-a-walk-is-the-seeds -->
<!-- tier: stdlib -->
The program re-executes itself under eight pins on the software tier, and each child prints the members of a set of four
strings in the order it walks them. The eight children do not all walk one order, and one pin walks one order twice. Not
on `wasm32-wasi`, where the subprocess band is refused at compile time.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

typealias Words = Set with String

typealias Orders = Set with String

typealias Pins = Array with String

function child() returns ExitCode
	let words = Words from ["alpha", "beta", "gamma", "delta"]
	for word in words 'eachWord'
		print("{word} ")
	end 'eachWord'
	return 0
end 'child'

function orderUnder(me FilePath, pin String) returns String
	var argv = StringArray.create(0)
	argv.push("child")
	var config = Configuration.create(Executable.path(me.clone()), deadline: childRunDeadlineMs)
	config.arguments = argv
	config.environment = Environment.inheritUpdating(["MAXON_HASH_SEED": pin.clone(), "MAXON_HASH_TIER": "software"])
	let run = try MxSubprocess.runConfiguration(config) otherwise panic("the child could not be spawned")
	if not run.succeeded() then panic("the child failed: {run.stderr}")
	return run.stdout.clone()
end 'orderUnder'

function holdsAllFour(order String) returns bool
	return order.byteLength() == 23 and order.contains("alpha ") and order.contains("beta ") and order.contains("gamma ") and order.contains("delta ")
end 'holdsAllFour'

function main() returns ExitCode
	if CommandLine.args().count() > 1 then return child()
	let me = try Process.executablePath() otherwise return 2
	let pins = Pins from ["0000000000000001", "0123456789abcdef", "fedcba9876543210", "1111111111111111", "deadbeefcafef00d", "0f0f0f0f0f0f0f0f", "8000000000000000", "5a5a5a5a5a5a5a5a"]
	var orders = Orders.create()
	var whole = true
	for pin in pins 'eachPin'
		let order = orderUnder(me, pin: pin)
		whole = whole and holdsAllFour(order)
		orders.insert(order)
	end 'eachPin'
	print("every walk holds the four: {whole}\n")
	print("eight pins give more than one order: {orders.count() > 1}\n")
	print("one pin gives one order: {orderUnder(me, pin: "0123456789abcdef") == orderUnder(me, pin: "0123456789abcdef")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
every walk holds the four: true
eight pins give more than one order: true
one pin gives one order: true
```
