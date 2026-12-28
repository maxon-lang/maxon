---
feature: argument-overlap
status: stable
keywords: [argument, overlap, alias, exclusivity, parameter, mutates, consumes, clone, E3186]
category: memory
---
# Argument overlap (E3186) — a place passed `mutates` or `consumes` overlaps no other argument

## Documentation

A call may not reach one place through two names while it changes it. A local, a field of it, or the record that
holds it, passed `mutates` or `consumes`, overlaps no other argument of the same call and no receiver: a local and
its own field overlap, a record and one of its fields overlap, and a local handed to two parameters overlaps itself.
E3186 refuses the call at the argument whose place overlaps another one, and names both places:

```text
error E3186: 'h.n' and 'h' overlap, and 'h.n' is passed mutates, so the callee would reach one place through two names; pass separate values, or pass a copy of the borrowed one: 'h.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

The refusal depends on the declaration of the function that is called: only a parameter declared `mutates` or
`consumes` is changed, so a callee that takes both parameters by value (the default) accepts the same local twice,
and a record beside one of its fields. A call result is a fresh value that overlaps nothing, so
`bump(h.n, h: Holder.create(7))` is accepted. A value that holds a view of an array is an argument that overlaps that
array when the array is passed `mutates` or `consumes`, and a value whose view lies in a field of itself may not
be passed `mutates`.

The fix is the one the message names: pass a `.clone()` of the borrowed place, pass separate values, or pass the
place `mutates` to what changes it and read the result afterwards.

## Tests

<!-- test: a-record-handed-beside-a-field-the-callee-clears -->
`readThenClear` reads `r.ids` through `r` and clears `log`, which is `r.ids`. The element it read keeps
its value, and the caller's `r.ids` is the array the callee cleared.
```maxon
typealias Coord = int(i64.min to i64.max)

type Inner
	export var v as Coord

	static function create(v Coord) returns Inner
		return Inner{v: v}
	end 'create'
end 'Inner'

typealias InnerArray = Array with Inner

type Rec
	export var ids as InnerArray
	export var log as InnerArray

	static function create() returns Rec
		return Rec{ids: InnerArray.create(0), log: InnerArray.create(0)}
	end 'create'
end 'Rec'

function readThenClear(r Rec, mutates log InnerArray) returns Coord
	let s = try r.ids.get(0) otherwise panic("present")
	log.clear()
	let filler = Inner.create(77)
	return try s.v + filler.v - 77 otherwise panic("out of range")
end 'readThenClear'

function main() returns ExitCode
	var r = Rec.create()
	r.ids.push(Inner.create(1234))
	let got = readThenClear(r.clone(), log: r.ids)
	print("{got} {r.ids.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1234 0
```

<!-- test: one-record-handed-to-a-callee-that-stores-a-field-of-one-parameter -->
`assign` stores a field of `dst` and reads `src`, and both are `a`: the store puts the array back where
it was read from, element intact.
```maxon
typealias Num = int(i64.min to i64.max)

typealias NumArray = Array with Num

type Blk
	export var args as NumArray

	static function create() returns Blk
		return Self{args: NumArray.create(0)}
	end 'create'
end 'Blk'

function assign(mutates dst Blk, src Blk)
	dst.args = src.args.clone()
end 'assign'

function main() returns ExitCode
	var a = Blk.create()
	a.args.push(7)
	assign(a, src: a.clone())
	let v = try a.args.get(0) otherwise 0
	print("{a.args.count()} {v}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 7
```

<!-- test: a-receiver-handed-to-its-own-method-that-writes-its-fields -->
`absorb` stores a field of its receiver and reads `other`, and both are `a`.
```maxon
typealias Num = int(i64.min to i64.max)

typealias NumArray = Array with Num

type Blk
	export var args as NumArray

	static function create() returns Blk
		return Self{args: NumArray.create(0)}
	end 'create'

	function absorb(mutates self, other Blk)
		self.args = other.args.clone()
	end 'absorb'
end 'Blk'

function main() returns ExitCode
	var a = Blk.create()
	a.args.push(7)
	a.absorb(a.clone())
	let v = try a.args.get(0) otherwise 0
	print("{a.args.count()} {v}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 7
```

<!-- test: one-array-handed-twice-to-a-callee-that-only-reads-both -->
`areSame` writes neither parameter, so handing it `x` twice is legal.
```maxon
typealias StringArray = Array with String

function areSame(a StringArray, b StringArray) returns bool
	return a.count() == b.count()
end 'areSame'

function main() returns ExitCode
	var x = StringArray.create(0)
	x.push("hello {40 + 2} world, long enough for the heap")
	print("{areSame(x, b: x)} {x.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true 1
```

<!-- test: a-string-appended-to-itself -->
A string rebuilt from itself, `s = "{s}{s}"`, reads `s` and then stores the result: the read finishes before the store,
so the two uses of `s` overlap nothing.
```maxon
function main() returns ExitCode
	var s = "ab"
	s = "{s}{s}"
	print("{s}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
abab
```

<!-- test: error.a-field-handed-beside-its-owner-to-a-callee-that-takes-the-field-mutable -->
`bump` takes `n` as `mutates`, so `n` is the caller's `h.n`, and the record `h` handed beside it holds the
place `bump` changes.
```maxon
typealias Coord = int(i64.min to i64.max)

type Holder
	export var n as Coord

	static function create(n Coord) returns Holder
		return Holder{n: n}
	end 'create'

	function copy() returns Holder
		return Holder.create(self.n)
	end 'copy'
end 'Holder'

function bump(mutates n Coord, h Holder) returns Coord
	n = try n + 1 otherwise panic("out of range")
	return h.n
end 'bump'

function main() returns ExitCode
	var h = Holder.create(5)
	print("{bump(h.n, h: h)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/argument-overlap/error.a-field-handed-beside-its-owner-to-a-callee-that-takes-the-field-mutable.maxon:23:23: 'h.n' and 'h' overlap, and 'h.n' is passed mutates, so the callee would reach one place through two names; pass separate values, or pass a copy of the borrowed one: 'h.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-record-handed-first-and-a-field-of-it-to-a-mutable-parameter-second -->
The overlap is the same whichever order the two arguments are written in.
```maxon
typealias Coord = int(i64.min to i64.max)

type Holder
	export var n as Coord

	static function create(n Coord) returns Holder
		return Holder{n: n}
	end 'create'
end 'Holder'

function bump(h Holder, mutates n Coord) returns Coord
	n = try n + 1 otherwise panic("out of range")
	return h.n
end 'bump'

function main() returns ExitCode
	var h = Holder.create(5)
	print("{bump(h, n: h.n)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/argument-overlap/error.a-record-handed-first-and-a-field-of-it-to-a-mutable-parameter-second.maxon:19:23: 'h' and 'h.n' overlap, and 'h.n' is passed mutates, so the callee would reach one place through two names; pass separate values, or pass a copy of the borrowed one: 'h.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.only-the-function-that-takes-the-parameter-mutable-refuses-the-overlap -->
`peek` takes `n` by value, so the call to it is legal; `settle` takes `n` as `mutates`, and only the call to
`settle` is refused.
```maxon
typealias Coord = int(i64.min to i64.max)

type Holder
	export var n as Coord

	static function create(n Coord) returns Holder
		return Holder{n: n}
	end 'create'
end 'Holder'

function settle(mutates n Coord, h Holder) returns Coord
	n = try n + 1 otherwise panic("out of range")
	return h.n
end 'settle'

function peek(n Coord, h Holder) returns Coord
	return try n + h.n otherwise panic("out of range")
end 'peek'

function main() returns ExitCode
	var h = Holder.create(5)
	print("{peek(h.n, h: h)}\n")
	print("{settle(h.n, h: h)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/argument-overlap/error.only-the-function-that-takes-the-parameter-mutable-refuses-the-overlap.maxon:24:25: 'h.n' and 'h' overlap, and 'h.n' is passed mutates, so the callee would reach one place through two names; pass separate values, or pass a copy of the borrowed one: 'h.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: the-function-that-takes-the-parameter-by-value-accepts-the-overlap -->
`peek` reads `n` and `h` and reassigns nothing, so handing it a record and a field of that record is legal.
```maxon
typealias Coord = int(i64.min to i64.max)

type Holder
	export var n as Coord

	static function create(n Coord) returns Holder
		return Holder{n: n}
	end 'create'
end 'Holder'

function peek(n Coord, h Holder) returns Coord
	return try n + h.n otherwise panic("out of range")
end 'peek'

function main() returns ExitCode
	let h = Holder.create(5)
	print("{peek(h.n, h: h)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
```

<!-- test: error.a-receiver-handed-beside-a-field-the-method-takes-mutable -->
A receiver is borrowed from its record, so a method that takes a field of the receiver as `mutates` is refused at the
receiver.
```maxon
typealias Coord = int(i64.min to i64.max)

type Holder
	export var n as Coord

	static function create(n Coord) returns Holder
		return Holder{n: n}
	end 'create'

	function settle(mutates m Coord) returns Coord
		m = try m + 1 otherwise panic("out of range")
		return self.n
	end 'settle'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create(5)
	print("{h.settle(h.n)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/argument-overlap/error.a-receiver-handed-beside-a-field-the-method-takes-mutable.maxon:19:21: 'h' and 'h.n' overlap, and 'h.n' is passed mutates, so the callee would reach one place through two names; pass separate values, or pass a copy of the borrowed one: 'h.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-call-result-beside-a-mutable-parameter-is-a-fresh-counted-value -->
`Holder.create(7)` is a fresh record, not `h`, so it may travel beside the `mutates` field.
```maxon
typealias Coord = int(i64.min to i64.max)

type Holder
	export var n as Coord

	static function create(n Coord) returns Holder
		return Holder{n: n}
	end 'create'
end 'Holder'

function bump(mutates n Coord, h Holder) returns Coord
	n = try n + 1 otherwise panic("out of range")
	return h.n
end 'bump'

function main() returns ExitCode
	var h = Holder.create(5)
	let seen = bump(h.n, h: Holder.create(7))
	print("{seen} {h.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 6
```

### A value that holds a view, beside what it views

<!-- test: a-value-holding-a-view-passed-consumes-beside-the-array-it-views-passed-let -->
A value passed consumes that holds a view of `long`, beside a read of `long`: accepted, and the value still reads `long` intact.
```maxon
typealias Names = Array with String

type Holder
	export var v as ArrayView with String
	export var name as String

	static function make(v ArrayView with String, consumes name String) returns Holder
		return Holder{v: v, name: name}
	end 'make'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'each'
		xs.push("churn and churn again {i}")
	end 'each'
	return xs.count()
end 'churn'

function use(consumes h Holder, other Names) returns String
	if churn() == 0 then panic("no churn")
	return "{try h.v.get(0) otherwise "none"} {h.name} {try other.get(1) otherwise "none"}"
end 'use'

function main() returns ExitCode
	var long = Names.create(0)
	long.push("the first long string of the array")
	long.push("the second long string of the array")
	print("{use(Holder.make(long.slice(0, endIndex: 1), name: "name of the holder {1}"), other: long)}\n")
	print("{use(Holder.make(long, name: "name of the holder {2}"), other: long)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
the first long string of the array name of the holder 1 the second long string of the array
the first long string of the array name of the holder 2 the second long string of the array
```

<!-- test: error.a-value-holding-a-view-passed-beside-the-array-it-views-passed-mutates -->
A value that holds a view of `long` passed beside `long` passed mutates: the callee changes `long` while the view lies in it.
```maxon
typealias Names = Array with String

type Holder
	export var v as ArrayView with String
	export var name as String

	static function make(v ArrayView with String, consumes name String) returns Holder
		return Holder{v: v, name: name}
	end 'make'
end 'Holder'

function grow(consumes h Holder, mutates other Names) returns String
	for i in 0 upto 50 'each'
		other.push("grown long string number {i}")
	end 'each'
	return "{try h.v.get(0) otherwise "none"} {h.name}"
end 'grow'

function main() returns ExitCode
	var long = Names.create(0)
	long.push("the first long string of the array")
	print("{grow(Holder.make(long.slice(0, endIndex: 1), name: "name of the holder {1}"), other: long)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/argument-overlap/error.a-value-holding-a-view-passed-beside-the-array-it-views-passed-mutates.maxon:23:95: 'long' is passed mutates to this call, and 'long' is borrowed by the argument 'Holder.make(long.slice(0, endIndex: 1), name: "name of the holder {1}")' of this call, which overlaps it, so the callee would reach one place through two names; build the argument from a copy of 'long' made before the call, or pass separate values
```

<!-- test: error.an-element-lent-by-a-view-passed-consumes-beside-the-array-passed-mutates -->
An element lent out of a view of `long`, passed consumes beside `long` passed mutates.
```maxon
typealias Names = Array with String

function take(consumes s String, mutates other Names) returns String
	for i in 0 upto 50 'each'
		other.push("grown long string number {i}")
	end 'each'
	return s
end 'take'

function main() returns ExitCode
	var long = Names.create(0)
	long.push("the first long string of the array")
	let v = long.slice(0, endIndex: 1)
	print("{take(try v.get(0) otherwise "none", other: long)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3901: specs/argument-overlap/error.an-element-lent-by-a-view-passed-consumes-beside-the-array-passed-mutates.maxon:15:15: 'get' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into parameter 's'; copy it with '.clone()', or take it out with remove, swapRemove, pop or drain, or keep it in a Slots and take it
error E3186: specs/argument-overlap/error.an-element-lent-by-a-view-passed-consumes-beside-the-array-passed-mutates.maxon:15:53: 'long' and 'long' overlap, and 'long' is passed mutates, so the callee would reach one place through two names; pass a copy of the borrowed one: '(try v.get(0) otherwise "none").clone()', or pass separate values
```

<!-- test: error.an-element-lent-by-a-view-is-no-place-to-change-or-move -->
An element lent out of a view of `long` passed mutates, and passed consumes: the callee would change or move an element of `long` that a view only reads.
```maxon
typealias Names = Array with String

function bump(mutates s String)
	s = "a replaced string long enough for the heap"
end 'bump'

function take(consumes s String) returns String
	return s
end 'take'

function main() returns ExitCode
	var long = Names.create(0)
	long.push("the first long string of the array")
	let v = long.slice(0, endIndex: 1)
	bump(try v.get(0) otherwise panic("none"))
	print("{take(try v.get(0) otherwise panic("none"))}\n")
	print("{try long.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/argument-overlap/error.an-element-lent-by-a-view-is-no-place-to-change-or-move.maxon:16:7: 'get' lends from a receiver passed in registers, a copy of the caller's value, so what it gives is no place to change and cannot be passed to the 'mutates' parameter 's'; change the value itself
error E3901: specs/argument-overlap/error.an-element-lent-by-a-view-is-no-place-to-change-or-move.maxon:17:21: 'get' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into parameter 's'; copy it with '.clone()', or take it out with remove, swapRemove, pop or drain, or keep it in a Slots and take it
```

<!-- test: error.a-receiver-passed-mutates-beside-a-value-holding-a-view-of-its-field -->
A method that mutates self, given a value that holds a view of a field of self.
```maxon
typealias Names = Array with String

type Holder
	export var v as ArrayView with String
	export var name as String

	static function make(v ArrayView with String, consumes name String) returns Holder
		return Holder{v: v, name: name}
	end 'make'
end 'Holder'

type Bag
	export var items as Names

	static function make() returns Bag
		var items = Names.create(0)
		items.push("the first long string of the bag")
		return Bag{items: items}
	end 'make'

	function addHolder(mutates self, consumes h Holder) returns String
		for i in 0 upto 50 'each'
			self.items.push("grown long string number {i}")
		end 'each'
		return "{try h.v.get(0) otherwise "none"} {h.name}"
	end 'addHolder'

	function go(mutates self) returns String
		return self.addHolder(Holder.make(self.items, name: "name of the holder {1}"))
	end 'go'
end 'Bag'

function main() returns ExitCode
	var b = Bag.make()
	print("{b.go()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/argument-overlap/error.a-receiver-passed-mutates-beside-a-value-holding-a-view-of-its-field.maxon:30:32: 'self' is passed mutates to this call, and 'self' is borrowed by the argument 'Holder.make(self.items, name: "name of the holder {1}")' of this call, which overlaps it, so the callee would reach one place through two names; build the argument from a copy of 'self' made before the call, or pass separate values
```

<!-- test: error.a-record-may-not-hold-a-view-of-its-own-field -->
A record that holds a view of a field of itself, passed mutates: the callee grows the field and reads the view.
```maxon
typealias Names = Array with String

type Selfish
	export var items as Names
	export var v as ArrayView with String

	static function make(v ArrayView with String) returns Selfish
		var items = Names.create(0)
		items.push("the first long string of the record")
		return Selfish{items: items, v: v}
	end 'make'
end 'Selfish'

function grow(mutates s Selfish) returns String
	for i in 0 upto 50 'each'
		s.items.push("grown long string number {i}")
	end 'each'
	return (try s.v.get(0) otherwise "none").clone()
end 'grow'

function main() returns ExitCode
	var other = Names.create(0)
	other.push("another long string of another array")
	var s = Selfish.make(other)
	if 1 <= s.items.count() 'some'
		s.v = s.items.slice(0, endIndex: 1)
	end 'some'
	print("{grow(s)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/argument-overlap/error.a-record-may-not-hold-a-view-of-its-own-field.maxon:27:3: this stores in 's' a value that borrows 's' itself, so a change of 's' could free what it points into; keep the value in a local beside 's'
```

<!-- test: error.a-record-of-views-lends-no-place-to-change -->
A method of a record that holds only views lends an element of the array a view borrows; the element is passed mutates beside the array passed let. The callee frees the element the other parameter lends.
```maxon
typealias Names = Array with String

type Pair
	export var a as ArrayView with String
	export var b as ArrayView with String

	static function make(a ArrayView with String, b ArrayView with String) returns Pair
		return Pair{a: a, b: b}
	end 'make'

	function firstMut(mutates self) returns borrowed String
		return try self.a.get(0) otherwise panic("empty")
	end 'firstMut'

	function first() returns borrowed String
		return try self.a.get(0) otherwise panic("empty")
	end 'first'
end 'Pair'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'each'
		xs.push("churn and churn again {i}")
	end 'each'
	return xs.count()
end 'churn'

function swapIn(mutates s String, other Names) returns String
	let e = try other.get(0) otherwise panic("none")
	s = "a replaced string long enough for the heap {1}"
	if churn() == 0 then panic("no churn")
	return e.clone()
end 'swapIn'

function main() returns ExitCode
	var long = Names.create(0)
	long.push("the first long string of the array")
	var p = Pair.make(long, b: long)
	print("{swapIn(p.firstMut(), other: long)}\n")
	print("{swapIn(p.first(), other: long)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/argument-overlap/error.a-record-of-views-lends-no-place-to-change.maxon:13:10: 'firstMut' lends a place to be changed, and 'get' lends this one only to be read; lend a place in 'self', or one that a method lends to be changed
error E2013: specs/argument-overlap/error.a-record-of-views-lends-no-place-to-change.maxon:41:19: 'first' returns a borrowed place to be read, so what it gives cannot be passed to the 'mutates' parameter 's'; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = first(...).clone()'
```

<!-- test: error.a-frozen-field-lends-no-place-to-change -->
A `mutates self` method that returns a place in a frozen field through a call that lends it is refused at the field, which
is part of a frozen value, rather than at the call that lends it only to be read.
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
end 'Box'

function setN(mutates p Point)
	p.n = 9
end 'setN'

function main() returns ExitCode
	var b = Box.make()
	setN(b.slot())
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/argument-overlap/error.a-frozen-field-lends-no-place-to-change.maxon:24:14: 'slot' lends a place to be changed, and 'self.pts' is part of a frozen value, which nothing changes; return a place outside it, or take 'self' as a let to lend it to be read
```

<!-- test: a-nested-record-of-views-passed-consumes-beside-the-array-it-views-passed-let -->
Values passed consumes that hold views of `long` (an array of views, a record nested in a record), beside `long` read: accepted, and the values still read `long` intact.
```maxon
typealias Names = Array with String

type Pair
	export var a as ArrayView with String
	export var b as ArrayView with String

	static function make(a ArrayView with String, b ArrayView with String) returns Pair
		return Pair{a: a, b: b}
	end 'make'
end 'Pair'

type Deep
	export var p as Pair
	export var tag as String

	static function make(consumes p Pair, consumes tag String) returns Deep
		return Deep{p: p, tag: tag}
	end 'make'
end 'Deep'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'each'
		xs.push("churn and churn again {i}")
	end 'each'
	return xs.count()
end 'churn'

function useDeep(consumes d Deep, other Names) returns String
	if churn() == 0 then panic("no churn")
	return "{try d.p.b.get(0) otherwise "none"} {d.tag} {try other.get(1) otherwise "none"}"
end 'useDeep'

function main() returns ExitCode
	var long = Names.create(0)
	long.push("the first long string of the array")
	long.push("the second long string of the array")
	print("{useDeep(Deep.make(Pair.make(long.slice(0, endIndex: 1), b: long.slice(1, endIndex: 2)), tag: "a tag long enough for the heap {4}"), other: long)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
the second long string of the array a tag long enough for the heap 4 the second long string of the array
```

<!-- test: error.a-record-of-views-passed-beside-the-array-it-views-passed-consumes -->
A value that holds a view of `long`, passed consumes beside `long` passed consumes: the callee frees `long` while the view lies in it.
```maxon
typealias Names = Array with String

type Pair
	export var a as ArrayView with String
	export var b as ArrayView with String

	static function make(a ArrayView with String, b ArrayView with String) returns Pair
		return Pair{a: a, b: b}
	end 'make'
end 'Pair'

type Deep
	export var p as Pair
	export var tag as String

	static function make(consumes p Pair, consumes tag String) returns Deep
		return Deep{p: p, tag: tag}
	end 'make'
end 'Deep'

function useBoth(consumes d Deep, consumes other Names) returns String
	var o = other
	o.clear()
	return "{try d.p.b.get(0) otherwise "none"} {d.tag}"
end 'useBoth'

function main() returns ExitCode
	var long = Names.create(0)
	long.push("the first long string of the array")
	long.push("the second long string of the array")
	print("{useBoth(Deep.make(Pair.make(long.slice(0, endIndex: 1), b: long.slice(1, endIndex: 2)), tag: "t{4}"), other: long)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/argument-overlap/error.a-record-of-views-passed-beside-the-array-it-views-passed-consumes.maxon:32:119: 'long' is passed consumes to this call, and 'long' is borrowed by the argument 'Deep.make(Pair.make(long.slice(0, endIndex: 1), b: long.slice(1, endIndex: 2)), tag: "t{4}")' of this call, which overlaps it, so the callee would reach one place through two names; build the argument from a copy of 'long' made before the call, or pass separate values
```

<!-- test: error.a-closure-that-changes-an-array-beside-a-value-holding-a-view-of-it -->
A closure that changes `long` passed beside a value that holds a view of `long`, in both orders.
```maxon
typealias Names = Array with String

typealias Grow = function() mutates captures

type Holder
	export var v as ArrayView with String
	export var name as String

	static function make(v ArrayView with String, consumes name String) returns Holder
		return Holder{v: v, name: name}
	end 'make'
end 'Holder'

function runFirst(mutates f Grow, consumes h Holder) returns String
	f()
	return "{try h.v.get(0) otherwise "none"} {h.name}"
end 'runFirst'

function runLast(consumes h Holder, mutates f Grow) returns String
	f()
	return "{try h.v.get(0) otherwise "none"} {h.name}"
end 'runLast'

function main() returns ExitCode
	var long = Names.create(0)
	long.push("the first long string of the array")
	print("{runLast(Holder.make(long, name: "n{1}"), f: function() gives long.clear())}\n")
	print("{runFirst(function() gives long.clear(), h: Holder.make(long, name: "n{2}"))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/argument-overlap/error.a-closure-that-changes-an-array-beside-a-value-holding-a-view-of-it.maxon:28:71: 'long' is borrowed by the argument 'long', which the enclosing call holds while this runs; compute this first into a variable
error E3186: specs/argument-overlap/error.a-closure-that-changes-an-array-beside-a-value-holding-a-view-of-it.maxon:29:65: 'long' is borrowed to be changed by the closure passed to this call, a mutating closure that lives until its scope ends, so it cannot be used here; use it after that, or pass the closure to the call that runs it where it is made
```

<!-- test: error.a-closure-that-reads-the-variable-of-a-for-mutates-beside-its-change -->
A closure reads the element that a `for mutates` lends its variable, and an argument, a call in one, or a statement while
the closure lives replaces that element.
```maxon
typealias Label = function() returns String

type Port
	export var name as String

	static function create(name String) returns Self
		return Self{name: "{name} which is long enough for the heap"}
	end 'create'

	function label() returns String
		return "{self.name}"
	end 'label'
end 'Port'

function replaced(f Label, mutates p Port) returns String
	p = Port.create("another")
	return f()
end 'replaced'

function renew(mutates p Port) returns String
	p = Port.create("another")
	return "renewed"
end 'renew'

function both(f Label, s String) returns String
	return "{f()} {s}"
end 'both'

function main() returns ExitCode
	var ports = [Port.create("a"), Port.create("b")]
	for mutates p in ports 'arguments'
		print("{replaced(function() gives p.label(), p: p)}\n")
		print("{both(function() gives p.label(), s: renew(p))}\n")
	end 'arguments'
	for mutates p in ports 'bound'
		let read = function() gives p.label()
		p = Port.create("another")
		print("{read()}\n")
	end 'bound'
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/argument-overlap/error.a-closure-that-reads-the-variable-of-a-for-mutates-beside-its-change.maxon:33:51: 'p' is borrowed by the closure passed to this call, a function value that reads it when it is called, so it cannot be replaced while that lives; change its fields instead, or replace it after the function value's scope ends
error E3186: specs/argument-overlap/error.a-closure-that-reads-the-variable-of-a-for-mutates-beside-its-change.maxon:34:53: 'p' is borrowed by the closure passed to this call, a function value that reads it when it is called, so it cannot be replaced while that lives; change its fields instead, or replace it after the function value's scope ends
error E3186: specs/argument-overlap/error.a-closure-that-reads-the-variable-of-a-for-mutates-beside-its-change.maxon:38:3: 'p' is borrowed by 'read', a function value that reads it when it is called, so it cannot be replaced while that lives; change its fields instead, or replace it after the function value's scope ends
```

<!-- test: a-closure-that-reads-the-variable-of-a-for-mutates-beside-its-reads -->
The closure may lie beside reads of the variable, and the variable is changed once the closure's call is over.
```maxon
typealias Label = function() returns String

type Port
	export var name as String

	static function create(name String) returns Self
		return Self{name: "{name}"}
	end 'create'

	function label() returns String
		return "{self.name}"
	end 'label'
end 'Port'

function both(f Label, s String) returns String
	return "{f()} {s}"
end 'both'

function main() returns ExitCode
	var ports = [Port.create("a"), Port.create("b")]
	for mutates p in ports 'ports'
		print("{both(function() gives p.label(), s: p.label())}\n")
		p = Port.create("{p.name}+")
	end 'ports'
	for p in ports 'after'
		print("{p.name}\n")
	end 'after'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a a
b b
a+
b+
```

<!-- test: error.self-used-beside-a-mutating-closure-that-changes-it -->
A mutating closure that lives changes `self` whenever it is called, so nothing else uses `self`, whole or a part of it,
written out or by a bare field: an argument, a place that a call lends, the subject of a `match`, what a `for` walks, or
what another closure reads.
```maxon
typealias Turns = int(0 to 1000)

typealias Change = function() returns Turns mutates captures

typealias Ports = Array with Port

typealias Label = function() returns String

type Port
	export var name as String

	static function create(name String) returns Self
		return Self{name: "{name} which is long enough for the heap"}
	end 'create'
end 'Port'

function show(mutates change Change, p Port) returns Turns
	let n = change()
	print("{p.name}\n")
	return n
end 'show'

function showHost(mutates change Change, host Host) returns Turns
	return show(change, p: host.port)
end 'showHost'

function readAfter(mutates change Change, label Label) returns Turns
	let n = change()
	print("{label()}\n")
	return n
end 'readAfter'

union Slot
	held(p Port)
	empty
end 'Slot'

type Host
	export var port as Port
	export var slot as Slot
	export var ports as Ports

	static function create() returns Self
		return Self{port: Port.create("first"), slot: Slot.held(Port.create("slot")), ports: [Port.create("element")]}
	end 'create'

	function renew(mutates self) returns Turns
		self.port = Port.create("second")
		self.slot = Slot.empty
		self.ports = [Port.create("another")]
		return 1
	end 'renew'

	function lend() returns borrowed Port
		return self.port
	end 'lend'

	function part(mutates self) returns Turns
		return show(function() gives self.renew(), p: self.port)
	end 'part'

	function bare(mutates self) returns Turns
		return show(function() gives self.renew(), p: port)
	end 'bare'

	function whole(mutates self) returns Turns
		return showHost(function() gives self.renew(), host: self)
	end 'whole'

	function bound(mutates self) returns Turns
		var change = (function() gives self.renew()) as Change
		return show(change, p: self.port)
	end 'bound'

	function lent(mutates self) returns Turns
		return show(function() gives self.renew(), p: self.lend())
	end 'lent'

	function matched(mutates self) returns Turns
		var change = (function() gives self.renew()) as Change
		return match self.slot 'm'
			held(p) gives show(change, p: p)
			empty gives 0
		end 'm'
	end 'matched'

	function walked(mutates self) returns Turns
		var change = (function() gives self.renew()) as Change
		var sum = 0 as Turns
		for p in self.ports 'ports'
			sum = show(change, p: p)
		end 'ports'
		return sum
	end 'walked'

	function nested(mutates self) returns Turns
		return readAfter(function() gives self.renew(), label: function() gives "{self.port.name}")
	end 'nested'
end 'Host'

function main() returns ExitCode
	var host = Host.create()
	print("{host.part()} {host.bare()} {host.whole()} {host.bound()}\n")
	print("{host.lent()} {host.matched()} {host.walked()} {host.nested()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/argument-overlap/error.self-used-beside-a-mutating-closure-that-changes-it.maxon:60:49: 'self' is borrowed to be changed by the closure passed to this call, a mutating closure that lives until its scope ends, so it cannot be used here; use it after that, or pass the closure to the call that runs it where it is made
error E3186: specs/argument-overlap/error.self-used-beside-a-mutating-closure-that-changes-it.maxon:64:49: 'self' is borrowed to be changed by the closure passed to this call, a mutating closure that lives until its scope ends, so it cannot be used here; use it after that, or pass the closure to the call that runs it where it is made
error E3186: specs/argument-overlap/error.self-used-beside-a-mutating-closure-that-changes-it.maxon:68:56: 'self' is borrowed to be changed by the closure passed to this call, a mutating closure that lives until its scope ends, so it cannot be used here; use it after that, or pass the closure to the call that runs it where it is made
error E3186: specs/argument-overlap/error.self-used-beside-a-mutating-closure-that-changes-it.maxon:73:26: 'self' is borrowed to be changed by 'change', a mutating closure that lives until its scope ends, so it cannot be used here; use it after that, or pass the closure to the call that runs it where it is made
error E3186: specs/argument-overlap/error.self-used-beside-a-mutating-closure-that-changes-it.maxon:77:49: 'self' is borrowed to be changed by the closure passed to this call, a mutating closure that lives until its scope ends, so it cannot be used here; use it after that, or pass the closure to the call that runs it where it is made
error E3186: specs/argument-overlap/error.self-used-beside-a-mutating-closure-that-changes-it.maxon:82:16: 'self' is borrowed to be changed by 'change', a mutating closure that lives until its scope ends, so it cannot be used here; use it after that, or pass the closure to the call that runs it where it is made
error E3186: specs/argument-overlap/error.self-used-beside-a-mutating-closure-that-changes-it.maxon:91:12: 'self' is borrowed to be changed by 'change', a mutating closure that lives until its scope ends, so it cannot be used here; use it after that, or pass the closure to the call that runs it where it is made
error E3186: specs/argument-overlap/error.self-used-beside-a-mutating-closure-that-changes-it.maxon:92:15: 'p' is passed let to this call, and 'change' changes 'self', which overlaps it, so the callee would reach one place through two names; pass separate values
error E3186: specs/argument-overlap/error.self-used-beside-a-mutating-closure-that-changes-it.maxon:98:77: 'self' is borrowed to be changed by the closure passed to this call, a mutating closure that lives until its scope ends, so it cannot be used here; use it after that, or pass the closure to the call that runs it where it is made
```

<!-- test: self-used-beside-a-closure-that-reads-it -->
A closure that only reads `self` lies beside any other read of it, and `self` is free again once a mutating closure's call
is over.
```maxon
typealias Turns = int(0 to 1000)

typealias Change = function() returns Turns mutates captures

typealias Label = function() returns String

type Port
	export var name as String

	static function create(name String) returns Self
		return Self{name: "{name}"}
	end 'create'
end 'Port'

function reads(label Label, p Port) returns String
	return "{label()} {p.name}"
end 'reads'

function readsBoth(label Label, other Label) returns String
	return "{label()} {other()}"
end 'readsBoth'

function run(mutates change Change) returns Turns
	return change()
end 'run'

type Host
	export var port as Port

	static function create() returns Self
		return Self{port: Port.create("first")}
	end 'create'

	function renew(mutates self) returns Turns
		self.port = Port.create("second")
		return 1
	end 'renew'

	function label() returns String
		return "{self.port.name}"
	end 'label'

	function read(mutates self) returns String
		let bound = function() gives self.label()
		return "{bound()} {self.port.name} {reads(bound, p: port)} {reads(function() gives port.name.clone(), p: self.port)}"
	end 'read'

	function both(mutates self) returns String
		return readsBoth(function() gives self.label(), other: function() gives self.port.name.clone())
	end 'both'

	function after(mutates self) returns String
		let n = run(function() gives self.renew())
		return "{n} {self.port.name}"
	end 'after'
end 'Host'

function main() returns ExitCode
	var host = Host.create()
	print("{host.read()}\n{host.both()}\n{host.after()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
first first first first first first
first first
1 second
```

<!-- test: error.a-view-that-any-form-chooses-is-held-beside-the-array-passed-mutates -->
A conditional, a match, a cast and a `try` of views each hold what every view they may give does, so none is passed beside one of those arrays passed `mutates`.
```maxon
typealias Integer = int(i64.min to i64.max)
typealias Ints = Array with Integer
typealias IntView = ArrayView with Integer

function first(from Ints) returns IntView
	return try from.slice(0, endIndex: 2) otherwise panic("short")
end 'first'

function pick(from Ints) returns IntView throws ArrayError
	return try from.slice(0, endIndex: 2)
end 'pick'

function take(v IntView, mutates xs Ints)
	xs.push(9)
	print("{v.count()}")
end 'take'

function byConditional(mutates xs Ints, ys Ints, c bool)
	take(first(xs) if c else first(ys), xs: xs)
end 'byConditional'

function byMatch(mutates xs Ints, ys Ints, c bool)
	take(match c 'm'
		true gives first(xs)
		false gives first(ys)
	end 'm', xs: xs)
end 'byMatch'

function byCast(mutates xs Ints, ys Ints, c bool)
	take((first(xs) if c else first(ys)) as IntView, xs: xs)
end 'byCast'

function byTry(mutates xs Ints, ys Ints)
	take(try pick(xs) otherwise first(ys), xs: xs)
end 'byTry'

function main() returns ExitCode
	var xs = Ints from [1, 2, 3]
	let ys = Ints from [4, 5]
	byConditional(xs, ys: ys, c: true)
	byMatch(xs, ys: ys, c: true)
	byCast(xs, ys: ys, c: true)
	byTry(xs, ys: ys)
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/argument-overlap/error.a-view-that-any-form-chooses-is-held-beside-the-array-passed-mutates.maxon:20:42: 'xs' is passed mutates to this call, and 'xs' is borrowed by the argument 'first(xs) if c else first(ys)' of this call, which overlaps it, so the callee would reach one place through two names; build the argument from a copy of 'xs' made before the call, or pass separate values
error E3186: specs/argument-overlap/error.a-view-that-any-form-chooses-is-held-beside-the-array-passed-mutates.maxon:27:15: 'xs' is passed mutates to this call, and 'xs' is borrowed by the argument 'match c 'm'
		true gives first(xs)
		false gives first(ys)
	end 'm'' of this call, which overlaps it, so the callee would reach one place through two names; build the argument from a copy of 'xs' made before the call, or pass separate values
error E3186: specs/argument-overlap/error.a-view-that-any-form-chooses-is-held-beside-the-array-passed-mutates.maxon:31:55: 'xs' is passed mutates to this call, and 'xs' is borrowed by the argument '(first(xs) if c else first(ys)) as IntView' of this call, which overlaps it, so the callee would reach one place through two names; build the argument from a copy of 'xs' made before the call, or pass separate values
error E3186: specs/argument-overlap/error.a-view-that-any-form-chooses-is-held-beside-the-array-passed-mutates.maxon:35:45: 'xs' is passed mutates to this call, and 'xs' is borrowed by the argument 'try pick(xs) otherwise first(ys)' of this call, which overlaps it, so the callee would reach one place through two names; build the argument from a copy of 'xs' made before the call, or pass separate values
```

<!-- test: error.a-function-value-chosen-by-a-conditional-or-a-cast-stands-at-its-place -->
A conditional of function values, and a cast of one, copy the reference to a closure that its place keeps alive, so neither is passed beside that place passed `mutates`.
```maxon
typealias Integer = int(i64.min to i64.max)
typealias Read = function() returns Integer

function seven() returns Integer
	return 7
end 'seven'

function take(op Read, mutates slot Read) returns Integer
	slot = seven
	return op()
end 'take'

function byConditional(c bool) returns Integer
	let bump = 20
	var f = function() gives bump
	return take(f if c else seven, slot: f)
end 'byConditional'

function byCast(c bool) returns Integer
	let bump = 20
	var f = function() gives bump
	return take((f if c else seven) as Read, slot: f)
end 'byCast'

function main() returns ExitCode
	print("{byConditional(true)} {byCast(true)}")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/argument-overlap/error.a-function-value-chosen-by-a-conditional-or-a-cast-stands-at-its-place.maxon:17:39: 'f' is passed mutates to this call, and 'f' is borrowed by the argument 'f if c else seven' of this call, which overlaps it, so the callee would reach one place through two names; build the argument from a copy of 'f' made before the call, or pass separate values
error E3186: specs/argument-overlap/error.a-function-value-chosen-by-a-conditional-or-a-cast-stands-at-its-place.maxon:23:49: 'f' is passed mutates to this call, and 'f' is borrowed by the argument '(f if c else seven) as Read' of this call, which overlaps it, so the callee would reach one place through two names; build the argument from a copy of 'f' made before the call, or pass separate values
```

<!-- test: a-function-value-that-a-match-or-a-try-gives-is-a-share-of-its-own -->
A match of function values, a cast of one and a `try` that gives a value on a failure each give a counted share of their own, so the place of the closure may be given another while the callee calls it.
```maxon
typealias Integer = int(i64.min to i64.max)
typealias Read = function() returns Integer

enum Missing implements Error
	gone
end 'Missing'

function seven() returns Integer
	return 7
end 'seven'

function pick(f Read) returns Read throws Missing
	throw Missing.gone
end 'pick'

function take(op Read, mutates slot Read) returns Integer
	slot = seven
	return op()
end 'take'

function byMatch(bump Integer, c bool) returns Integer
	var f = function() gives bump
	return take(match c 'm'
		true gives f
		false gives seven
	end 'm', slot: f)
end 'byMatch'

function byCastOfMatch(bump Integer, c bool) returns Integer
	var f = function() gives bump
	return take((match c 'm'
		true gives f
		false gives seven
	end 'm') as Read, slot: f)
end 'byCastOfMatch'

function byTry(bump Integer) returns Integer
	var f = function() gives bump
	return take(try pick(f) otherwise f, slot: f)
end 'byTry'

function main() returns ExitCode
	print("{byMatch(20, c: true)} {byCastOfMatch(30, c: true)} {byTry(40)}")
	return 0
end 'main'
```
```stdout
20 30 40
```
