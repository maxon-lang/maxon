---
feature: argument-overlap
status: stable
keywords: [argument, overlap, alias, exclusivity, parameter, mutable, by-reference, clone, E3186]
category: memory
---
# Argument overlap (E3186) — a `mutable` parameter may not overlap another argument

## Documentation

A parameter declared `mutable` (`function bump(n mutable Coord, h Holder)`) is passed by reference: it
names the caller's storage, not a value of its own. A local handed to a `mutable` parameter the callee
writes is lent to the call as a by-reference cell, and the call overwrites it right after its own operands
have run. E3186 refuses a statement in which another operand reads that local BEFORE the write: another
argument of the call, an earlier operand, the receiver, a ternary condition that wraps the call, or a
closure literal that captures it. A read that runs after the write sees the new value and is accepted.

The refusal is judged per root binding. It counts reads of the local the cell is rooted in and of that
local's field paths, so `bump(h.n, h: h)` and `bump(h, n: h.n)` are refused whichever order the two
arguments are written in. The fields of `self` share one root, and a module `var` or a `static var` is one
root. A receiver is never a `mutable` argument (a method cannot assign to `self`); it is still a read of
its record, and a receiver beside an argument the method takes as `mutable` is refused like any other. A
call result is a fresh counted value that reads nothing of the local, so `bump(h.n, h: Holder.create(7))`
is accepted. Another name for the same record, such as a `view`, a `var` that took the record by move or a
`let` alias of a parameter, is not that local, and the hold a read of it takes keeps the value alive across
the write. A call is judged against the declaration of the function it names.

The refusal is E3186, reported at the by-reference argument:

```text
error E3186: argument 'h.n' is read by another operand of this statement and passed by reference to 'bump' (parameter 'n') — a hold cannot protect a value its by-reference cell overwrites. Copy 'h' into a `let` in an earlier statement (`.clone()` a record, array or string) and use the copy for the other operand
```

A hold cannot protect a value its own cell overwrites, so the other operand must not read the local. Copy
it into a `let` in an earlier statement (`.clone()` a record, array or string) and use the copy; where the
other operand is itself a by-reference cell, copy the local into a `var`, pass the copy for that operand
and store it back after the call.

Only a parameter the callee writes lends its cell. A callee writes a `mutable` parameter when its body
does, or when it forwards the parameter to a `mutable` parameter that is written. A call through an
interface requirement or a function value counts every `mutable` position as written. A `mutable`
parameter the callee never writes reads like any other operand, and a parameter that is not `mutable` is a
counted value taken before the call, so a write through one parameter releases only the storage's own
reference and a value read out of the other still names what it read. Handing `x` twice to a `look` that
clears its second parameter, `readThenClear(r, log: r.ids)`, `assign(a, src: a)`, `a.absorb(a)`,
`s.append(s)` and `peek(h.n, h: h)` are legal, and a write is visible through both parameters because
they name one record.

## Tests

<!-- test: an-array-handed-twice-to-a-callee-that-clears-one-parameter -->
<!-- skip: language difference: a value has one owner, so where maxon's two names share one record by a reference count and each sees the other's writes, the converted program's .clone(), which fix writes where the names would overlap, is a copy that changes alone (docs/DIFFERENCES.md: A value has one owner) -->
`look` reads an element out of `a` and clears `b`, and both are `x`. The element is counted, so it
survives the clear, and both parameters and the caller see the one array emptied.
```maxon
typealias StringArray = Array with String

function look(a StringArray, b StringArray)
	let s = try a.get(0) otherwise ""
	b.clear()
	print("[{s}] {a.count()} {b.count()}\n")
end 'look'

function main() returns ExitCode
	let x = StringArray.create(0)
	x.push("hello {40 + 2} world, long enough for the heap")
	look(x, b: x)
	print("{x.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[hello 42 world, long enough for the heap] 0 0
0
```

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
<!-- skip: minimaxon has no identity operator -->
`areSame` writes neither parameter, so handing it `x` twice is legal.
```maxon
typealias StringArray = Array with String

function areSame(a StringArray, b StringArray) returns bool
	// TODO: minimaxon has no identity operator
	return a is b and a.count() == b.count()
end 'areSame'

function main() returns ExitCode
	let x = StringArray.create(0)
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
`append` writes its receiver, which is also its argument, and a callee that only writes may overlap: the argument is
a counted value taken before the call.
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
`bump` takes `n` as `mutable`, so `n` is the caller's `h.n`, and the record `h` handed beside it is a view of the
storage `bump` reassigns.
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
`peek` takes `n` by value, so the call to it is legal; `settle` takes `n` as `mutable`, and only the call to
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
A receiver is a view of its record, so a method that takes a field of the receiver as `mutable` is refused at the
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
`Holder.create(7)` is a fresh record, not a view of `h.n`'s storage, so it may travel beside the `mutable` field.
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
A value passed consumes that holds a view of `long`, beside a read of `long`: newly accepted, must run sound.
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
error E3186: specs/argument-overlap/error.an-element-lent-by-a-view-passed-consumes-beside-the-array-passed-mutates.maxon:15:53: 'long' and 'long' overlap, and 'long' is passed mutates, so the callee would reach one place through two names; pass a copy of the borrowed one: 'long.clone()', or pass separate values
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
error E3927: specs/argument-overlap/error.a-record-may-not-hold-a-view-of-its-own-field.maxon:27:3: this stores a value that borrows 's' in 's', which does not borrow it already and could outlive it; declare a new variable with the value, in the scope of 's'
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
error E3926: specs/argument-overlap/error.a-record-of-views-lends-no-place-to-change.maxon:13:10: 'firstMut' lends a place to be changed, and 'get' lends this one only to be read; lend a place in 'self', or one that a 'mutates self' method lends
error E2013: specs/argument-overlap/error.a-record-of-views-lends-no-place-to-change.maxon:41:19: 'first' returns a borrowed place to be read, so what it gives cannot be passed to the 'mutates' parameter 's'; change the place it borrows from instead, or change a copy: 'var x = first(...).clone()'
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
Values passed consumes that hold views of `long` (an array of views, a record nested in a record), beside `long` read: newly accepted, must run sound.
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
error E3186: specs/argument-overlap/error.a-closure-that-changes-an-array-beside-a-value-holding-a-view-of-it.maxon:28:54: 'long' is borrowed by the argument 'Holder.make(long, name: "n{1}")' of this call, and the closure passed after it borrows 'long', which overlaps it, so the callee would reach one place through two names; pass separate values
error E3186: specs/argument-overlap/error.a-closure-that-changes-an-array-beside-a-value-holding-a-view-of-it.maxon:28:71: 'long' is borrowed by the argument 'long', which the enclosing call holds while this runs; pass a copy: 'long.clone()', or compute this first into a variable
error E3186: specs/argument-overlap/error.a-closure-that-changes-an-array-beside-a-value-holding-a-view-of-it.maxon:29:65: 'long' is borrowed to be changed by the closure passed to this call, a mutating closure that lives until its scope ends, so it cannot be used here; use it after that, or pass the closure to the call that runs it where it is made
```
