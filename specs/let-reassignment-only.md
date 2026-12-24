---
feature: let-reassignment-only
status: experimental
keywords: [let, reassign, write through, alias, E2013, E3159, E3077, E3102, E3207]
category: semantics
---

# `let` forbids reassignment, not writing

## Documentation

A `let` is a name that is never reassigned, and a read-only place: assigning to it, storing into a field of it, calling a
mutating method such as `push` on it and handing it to a `mutates` parameter are refused, **E2013**. A record or a
container that is written through its name is held by a `var`.

A module `let` is no variable to write through (**E2013**), and neither is a binding that borrows what it names: a
payload bound by a `match`, a key a loop reads from a `Map`, an element of an array. A record whose fields are all
`let` is still not a frozen value, so passing it where a `frozen` value is taken is **E3005** until it is frozen.

Binding a `var` from a `let` local, or from a field of one, moves the record, and reading the `let` or the field
afterwards is **E3102**.

## Tests

<!-- test: a-let-field-array-grows-through-a-let-local -->
The plan's first sample: `columns` is a `let` field and `report` a `let` local, and both are written through.

```maxon
typealias Tally = int(0 to u64.max)

typealias Column = function(Counts) returns Tally

typealias ColumnArray = Array with Column

type Counts
	export var lines = 0 as Tally
	export var words = 0 as Tally

	static function create(lines Tally, words Tally) returns Self
		return Self{lines: lines, words: words}
	end 'create'
end 'Counts'

type Report
	var columns as ColumnArray

	static function create() returns Self
		return Self{columns: ColumnArray.create(0)}
	end 'create'

	function addColumn(mutates self, consumes column Column)
		self.columns.push(column)
	end 'addColumn'

	function render(counts Counts) returns String
		var row = ""
		for column in self.columns 'eachColumn'
			row = "{row}[{column(counts)}]"
		end 'eachColumn'
		return row
	end 'render'
end 'Report'

function main() returns ExitCode
	var report = Report.create()
	report.addColumn(function(counts Counts) gives counts.lines)
	report.addColumn(function(counts Counts) gives counts.words)
	print("{report.render(Counts.create(3, words: 12))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[3][12]
```

<!-- test: a-field-store-through-a-let-local -->
```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var p = Box.create(1)
	p.n = 2
	print("{p.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: a-let-array-is-pushed-set-and-read-in-loops -->
The `for` that reads `xs` holds an iterator over it; the writes before it are unaffected.

```maxon
typealias Count = int(0 to 1000)

typealias Counts = Array with Count

function main() returns ExitCode
	var xs = Counts.create(0)
	for i in 0 upto 3 'fill'
		xs.push(i)
	end 'fill'
	try xs.set(1, value: 5) otherwise return 1
	var total = 0 as Count
	for x in xs 'sum'
		total = try total + x otherwise panic("out of range")
	end 'sum'
	print("{xs.count()} {total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 7
```

<!-- test: a-for-variable-over-a-let-array-is-written-through -->
```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var boxes = Boxes.create(0)
	boxes.push(Box.create(1))
	boxes.push(Box.create(2))
	for mutates b in boxes 'bump'
		b.n = try b.n + 10 otherwise panic("out of range")
	end 'bump'
	var total = 0 as Count
	for b in boxes 'sum'
		total = try total + b.n otherwise panic("out of range")
	end 'sum'
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
23
```

<!-- test: error.a-match-binding-of-a-payload-is-not-written-through -->
The binding of a payload borrows the match subject, so a `push` through it is refused, E2013, and the fix is a copy in a var.

```maxon
union Holder
	held(items ByteArray)
	empty
end 'Holder'

function grow(holder Holder) returns ExitCode
	match holder 'write'
		held(items) then items.push(1)
		empty then return 1
	end 'write'
	return 0
end 'grow'

function size(holder Holder) returns ExitCode
	return match holder 'innerSize'
		held(items) gives try items.count() as ExitCode otherwise panic("out of range")
		empty gives 99
	end 'innerSize'
end 'size'

function main() returns ExitCode
	let holder = Holder.held(ByteArray.create(0))
	let status = grow(holder)
	print("{status} {size(holder)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:9:20: 'items' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = items.clone()', or change the subject itself instead of a binding of it
```

<!-- test: error.a-var-bound-from-a-field-of-a-let-moves-the-field -->
`c` binds the record the `let` holder's field holds, which moves the field out of `h`, so the later read of `h.box.n` is refused, E3102.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create() returns Self
		return Self{box: Box.create(5)}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create()
	var c = h.box
	c.n = 7
	print("{h.box.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:24:16: 'h.box.n' overlaps 'h.box', which was moved into variable 'c' at line 22; assign 'h.box' again before using it
```

<!-- test: error.a-let-bound-from-a-field-of-a-var-moves-the-field -->
`b` binds the record the `var` holder's field holds, which moves the field out of `h`, so the later write to `h.box.n` is refused, E3102.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create() returns Self
		return Self{box: Box.create(1)}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	let b = h.box
	h.box.n = 7
	print("{b.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:23:2: 'h.box.n' lies inside 'h.box', which was moved into variable 'b' at line 22; assign 'h.box' again first
```

<!-- test: error.a-parameter-is-not-bound-to-a-variable-that-writes-it -->
`a` would bind the record `p` lends, so `retarget` could write its parameter through another name: it is refused, E3900, and the fix is to write `p` itself or copy it with `p.clone()`.


```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function retarget(mutates p Box)
	var a = p
	a.n = 3
end 'retarget'

function main() returns ExitCode
	var b = Box.create(1)
	retarget(b)
	print("{b.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:13:10: 'p' is borrowed, not owned, so it cannot be moved into variable 'a'; use 'p.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-frozen-argument-is-refused-where-the-parameter-is-written -->
`retarget` writes `p`, so a frozen record, whose contents are immutable and shared, is refused at the call, E3197.


```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function retarget(mutates p Box)
	p.n = 3
end 'retarget'

function main() returns ExitCode
	let frozen = freeze(Box.create(1))
	retarget(frozen)
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/let-reassignment-only/error.a-frozen-argument-is-refused-where-the-parameter-is-written.maxon:18:11: the mutates parameter 'p' of 'retarget' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-let-is-passed-to-a-parameter-the-callee-writes -->
```maxon
typealias Count = int(0 to 1000)

typealias Counts = Array with Count

function fill(mutates xs Counts)
	xs.push(1)
	xs.push(2)
end 'fill'

function main() returns ExitCode
	var xs = Counts.create(0)
	fill(xs)
	print("{xs.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: error.a-let-stored-into-let-and-var-fields-and-an-array-is-moved-and-not-written-after -->
`a`, `b` and `c` are stored into a `let` field, a `var` field and an array: each store moves its record, so the write after it is refused, E3102.


```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Shelf
	export let kept as Box
	export var spare as Box
	export var all as Boxes

	static function create(consumes kept Box, consumes spare Box) returns Self
		return Self{kept: kept, spare: spare, all: Boxes.create(0)}
	end 'create'

	function stock(mutates self, consumes item Box)
		self.all.push(item)
	end 'stock'
end 'Shelf'

function main() returns ExitCode
	let a = Box.create(1)
	let b = Box.create(2)
	let c = Box.create(3)
	var shelf = Shelf.create(a, spare: b)
	shelf.stock(c)
	a.n = 10
	b.n = 20
	c.n = 30
	let third = try shelf.all.get(0) otherwise return 1
	print("{shelf.kept.n} {shelf.spare.n} {third.n} {a.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:34:2: use of moved value 'a': its ownership moved to parameter 'kept'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3102: <fragment>:35:2: use of moved value 'b': its ownership moved to parameter 'spare'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3102: <fragment>:36:2: use of moved value 'c': its ownership moved to parameter 'item'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-let-is-stored-into-an-array-literal -->
```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let a = Box.create(1)
	let b = Box.create(2)
	let pair = Boxes from [a, b]
	var first = (try pair.get(0) otherwise return 1).clone()
	first.n = try first.n + 1 otherwise panic("out of range")
	print("{first.n} {pair.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 2
```

<!-- test: error.reassigning-a-let-local -->
Reassigning is what a `let` refuses; "immutable" would now say too much.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let report = Box.create(1)
	report = Box.create(2)
	print("{report.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:14:2: 'report' is a let and cannot be reassigned
```

<!-- test: error.reassigning-a-for-variable -->
```maxon
function main() returns ExitCode
	let arr = [10, 20, 30]
	for item in arr 'loop'
		item = 99
	end 'loop'
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/let-reassignment-only/error.reassigning-a-for-variable.maxon:5:3: 'item' is a let and cannot be reassigned
```

<!-- test: error.reassigning-a-tuple-element-of-a-let -->
```maxon
typealias Integer = int(i64.min to i64.max)

function makePair(a Integer, b Integer) returns (Integer, Integer)
	return (a, b)
end 'makePair'

function main() returns ExitCode
	let x = 0
	let y = 0
	(x, y) = makePair(10, b: 32)
	return x + y
end 'main'
```
```maxoncstderr
error E2013: <fragment>:11:3: 'x' is a let and cannot be reassigned
```

<!-- test: error.reassigning-a-let-field-through-self -->
```maxon
typealias Count = int(0 to 1000)

type Config
	let version as Count

	static function create(version Count) returns Self
		return Self{version: version}
	end 'create'

	function bump()
		self.version = 2
	end 'bump'
end 'Config'

function main() returns ExitCode
	var c = Config.create(1)
	c.bump()
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:12:8: 'version' is a let field and cannot be reassigned
```

<!-- test: error.reassigning-a-let-field-through-a-variable -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Config
	export let version as Integer
	export var count as Integer

	static function create(version Integer, count Integer) returns Self
		return Self{version: version, count: count}
	end 'create'
end 'Config'

function main() returns ExitCode
	var c = Config.create(1, count: 0)
	c.version = 2
	return c.version
end 'main'
```
```maxoncstderr
error E2013: <fragment>:15:2: 'version' is a let field and cannot be reassigned
```

<!-- test: error.a-let-is-passed-to-a-mutable-parameter -->
`setTo99` reassigns the caller's variable, and a `let` has none to give.

```maxon
typealias Integer = int(i64.min to i64.max)

function setTo99(mutates x Integer)
	x = 99
end 'setTo99'

function main() returns ExitCode
	let n = 1 as Integer
	setTo99(n)
	return try n as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2013: specs/let-reassignment-only/error.a-let-is-passed-to-a-mutable-parameter.maxon:10:10: 'n' cannot be changed because 'n' is a let; declare it with 'var'
```

<!-- test: error.a-module-let-array-is-no-place-to-write -->
A `push` on a module-level `let` array is refused naming the `let`: the array is a constant that each use builds again, so the change would be lost.
```maxon
let fixed = [4, 5, 6]

function main() returns ExitCode
	fixed.push(5)
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/let-reassignment-only/error.a-module-let-array-is-no-place-to-write.maxon:5:2: 'fixed' is a module-level let, so the 'mutates' parameter 'self' cannot change it; bind a copy to a `var` and change that
```

<!-- test: error.a-stored-map-key-is-still-read-only -->
A key a loop reads from a `Map` is borrowed from the map, so a `push` through it is refused, E2013.

```maxon
typealias Count = int(0 to 1000)

typealias Counted = Map with (ByteArray, Count)

function main() returns ExitCode
	var m = Counted.create()
	var key = ByteArray.create(0)
	key.push(1)
	m.upsert(key, value: 1)
	for (k, _) in m 'each'
		k.push(2)
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:12:3: 'k' borrows part of what the call it is bound to lends from and cannot be changed; copy it into a var first: 'var x = k.clone()', or change the subject itself instead of a binding of it
```

<!-- test: error.a-let-bound-to-a-field-is-not-written-through -->
A `let` is a read-only place: the write through `v` is refused, E2013, and `v` moved `h.box` out of the holder, so the read of `h.box.n` is refused too, E3102.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create() returns Self
		return Self{box: Box.create(1)}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create()
	let v = h.box
	v.n = 9
	print("{h.box.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:23:2: 'v.n' cannot be changed because 'v' is a let; declare it with 'var'
error E3102: <fragment>:24:16: 'h.box.n' overlaps 'h.box', which was moved into variable 'v' at line 22; assign 'h.box' again before using it
```

<!-- test: error.reassigning-a-let-bound-to-a-record -->
```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let v = Box.create(1)
	v = Box.create(2)
	print("{v.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:14:2: 'v' is a let and cannot be reassigned
```

<!-- test: a-frozen-let-is-sent-to-a-service-twice -->
Sharing a frozen value rests on `freeze`, not on the `let` that names it.

```maxon
typealias Count = int(0 to 1000)

type Cfg
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Cfg'

service Sink has stopPolicy Drain
	var total as Count

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function take(mutates self, cfg frozen with Cfg) returns Count
		self.total = try self.total + cfg.n otherwise panic("out of range")
		return self.total
	end 'take'
end 'Sink'

function main() returns ExitCode
	let sink = spawn Sink.create()
	let cfg = freeze(Cfg.create(3))
	let first = try await sink.take(cfg.clone()) otherwise 0
	let second = try await sink.take(cfg.clone()) otherwise 0
	sink.stop()
	print("{first} {second} {cfg.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 6 3
```

<!-- test: a-let-bound-from-a-field-keeps-its-record-when-the-holder-is-reassigned -->
```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create(n Count) returns Self
		return Self{box: Box.create(n)}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create(1)
	let x = h.box
	h = Holder.create(2)
	print("{x.n} {h.box.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2
```

<!-- test: error.an-all-let-record-holding-an-array-is-not-frozen -->
Every field of `Bag` is a `let`, but `items` is an array: the record is not a frozen value, so it is not passed as `frozen` without `freeze`, E3005.


```maxon
typealias Count = int(0 to 1000)

typealias Counts = Array with Count

type Bag
	let items as Counts

	static function create() returns Self
		return Self{items: Counts.create(0)}
	end 'create'
end 'Bag'

service Sink has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function take(bag frozen with Bag) returns Count
		return 0
	end 'take'
end 'Sink'

function main() returns ExitCode
	let sink = spawn Sink.create()
	let bag = Bag.create()
	let n = try await sink.take(bag) otherwise 1
	sink.stop()
	return n
end 'main'
```
```maxoncstderr
error E3005: <fragment>:27:25: argument type mismatch for 'bag': expected 'frozen with Bag', got 'Bag'
```

<!-- test: an-all-let-record-of-values-is-still-immutable -->
```maxon
typealias Count = int(0 to 1000)

type Point
	export let x as Count
	export let y as Count

	static function create(x Count, y Count) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

service Sink has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function take(point frozen with Point) returns Count
		return try point.x + point.y otherwise panic("out of range")
	end 'take'
end 'Sink'

function main() returns ExitCode
	let sink = spawn Sink.create()
	let point = Point.create(1, y: 2)
	let n = try await sink.take(freeze(point)) otherwise 0
	sink.stop()
	print("{n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: error.a-var-bound-from-a-let-moves-it -->
`var b = a` moves the record out of the `let` `a`, so reading `a` afterwards is refused.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'
end 'Box'

function main() returns ExitCode
	let a = Box.create()
	var b = a
	b.n = 5
	print("{a.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/let-reassignment-only/error.a-var-bound-from-a-let-moves-it.maxon:16:10: use of moved value 'a': its ownership moved to another binding at an earlier bind or assignment; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```
