---
feature: regions-runtime
status: experimental
keywords: [freeze, shared counts, wasm, hold, may yield, sleep]
category: runtime
---

# Run-time behaviour of frozen graphs and of operands held across a yield

## Documentation

A frozen graph is read from any thread at once: every box in it is shared with atomic counts, so concurrent reads
neither lose a step nor free a live box. `freeze` of a nested graph reads back whole on `wasm32-wasi`, which has no
green threads, too. A frozen field read as an operand with `.clone()` is held across every later operand that may
yield, so a coroutine that replaces the field meanwhile does not free it; the same operand written without the clone
is refused (`E3186`) while a later operand changes its record. A sibling coroutine of the same green thread runs
while another sleeps.

## Tests

<!-- test: frozen-graph-shared-counts -->
<!-- procs: 4 -->
Two services read one frozen forest at the same time, three hundred passes each, so every read of a leaf and its label steps the counts of boxes both threads hold; a plain count would lose steps and either leak at exit or free a live box.

```maxon
typealias Tally = int(0 to u64.max)

typealias LeafArray = Array with Leaf

type Leaf
	export var label as String
	export var weight as Tally

	static function create(label String, weight Tally) returns Self
		return Self{label: label.clone(), weight: weight}
	end 'create'
end 'Leaf'

type Forest
	export var leaves as LeafArray

	static function create(size Tally) returns Self
		var leaves = LeafArray.create(0)
		for n in 1 to size 'build'
			leaves.push(Leaf.create("leaf {n}", weight: n))
		end 'build'
		return Self{leaves: leaves}
	end 'create'

	function total() returns Tally
		var sum = 0 as Tally
		for leaf in self.leaves 'eachLeaf'
			sum = try sum + leaf.weight + (leaf.label.byteLength() as Tally) otherwise panic("out of range")
		end 'eachLeaf'
		return sum
	end 'total'
end 'Forest'

service Reader
	static function create() returns Self
		return Self{}
	end 'create'

	export function passes(forest frozen with Forest, rounds Tally) returns Tally
		var sum = 0 as Tally
		for _ in 1 to rounds 'eachRound'
			sum = try sum + forest.total() otherwise panic("out of range")
		end 'eachRound'
		return sum
	end 'passes'
end 'Reader'

function main() returns ExitCode
	let forest = freeze(Forest.create(50))
	let one = spawn Reader.create()
	let two = spawn Reader.create()
	let first = try one.passes(forest.clone(), rounds: 300) otherwise panic("main: a fresh reader accepts its only request")
	let second = try two.passes(forest.clone(), rounds: 300) otherwise panic("main: a fresh reader accepts its only request")
	let a = await first
	let b = await second
	one.handle.shutdown()
	one.wait()
	two.handle.shutdown()
	two.wait()
	print("{a} {b} {forest.total()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
484800 484800 1616
```

<!-- test: freeze-on-wasm -->
`freeze` walks a nested graph, an array of records holding strings, and the frozen result reads back whole. The case carries no marker, so it runs on `wasm32-wasi` too.

```maxon
typealias Tally = int(0 to u64.max)

typealias LeafArray = Array with Leaf

type Leaf
	export var label as String
	export var weight as Tally

	static function create(label String, weight Tally) returns Self
		return Self{label: label.clone(), weight: weight}
	end 'create'
end 'Leaf'

type Forest
	export var leaves as LeafArray

	static function create(size Tally) returns Self
		var leaves = LeafArray.create(0)
		for n in 1 to size 'build'
			leaves.push(Leaf.create("leaf {n}", weight: n))
		end 'build'
		return Self{leaves: leaves}
	end 'create'

	function total() returns Tally
		var sum = 0 as Tally
		for leaf in self.leaves 'eachLeaf'
			sum = try sum + leaf.weight + (leaf.label.byteLength() as Tally) otherwise panic("out of range")
		end 'eachLeaf'
		return sum
	end 'total'
end 'Forest'

function main() returns ExitCode
	let forest = freeze(Forest.create(10))
	print("{forest.total()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
116
```

<!-- test: a-cloned-field-operand-is-held-across-a-call-that-awaits-a-coroutine-replacing-the-field -->
`describe` takes `shelf.cell.clone()` as its first operand, then `settle` awaits a coroutine that replaces the field with another frozen cell; the cloned operand is held across that call, so it still reads `old 7`, the field reads `new` afterwards and the leak gate is clean.

```maxon
typealias Tally = int(0 to u64.max)

type Cell
	export var text as String

	static function create(consumes text String) returns Self
		return Self{text: text}
	end 'create'
end 'Cell'

type Shelf
	export var cell as frozen with Cell

	static function create(label Tally) returns Self
		return Self{cell: freeze(Cell.create("old {label}"))}
	end 'create'
end 'Shelf'

function replace(mutates shelf Shelf) returns Tally
	shelf.cell = freeze(Cell.create("new"))
	return 1
end 'replace'

function settle(mutates shelf Shelf) returns Tally
	let pending = async replace(shelf)
	return await pending
end 'settle'

function describe(cell frozen with Cell, done Tally) returns String
	return "{cell.text} {done}"
end 'describe'

function main() returns ExitCode
	var shelf = Shelf.create(7)
	let line = describe(shelf.cell.clone(), done: settle(shelf))
	print("{line} {shelf.cell.text}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
old 7 1 new
```

<!-- test: error.a-field-operand-is-refused-while-a-later-operand-awaits-a-coroutine-that-replaces-it -->
`describe` reads `shelf.cell` as its first operand without a copy, and `settle` awaits a coroutine that replaces the field: the operand would be held while its field is replaced, so the call is refused at the later operand.

```maxon
typealias Tally = int(0 to u64.max)

type Cell
	export var text as String

	static function create(consumes text String) returns Self
		return Self{text: text}
	end 'create'
end 'Cell'

type Shelf
	export var cell as frozen with Cell

	static function create(label Tally) returns Self
		return Self{cell: freeze(Cell.create("old {label}"))}
	end 'create'
end 'Shelf'

function replace(mutates shelf Shelf) returns Tally
	shelf.cell = freeze(Cell.create("new"))
	return 1
end 'replace'

function settle(mutates shelf Shelf) returns Tally
	let pending = async replace(shelf)
	return await pending
end 'settle'

function describe(cell frozen with Cell, done Tally) returns String
	return "{cell.text} {done}"
end 'describe'

function main() returns ExitCode
	var shelf = Shelf.create(7)
	let line = describe(shelf.cell, done: settle(shelf))
	print("{line} {shelf.cell.text}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:36:47: 'shelf' is borrowed by the argument 'shelf.cell', which the enclosing call holds while this runs; pass a copy: 'shelf.cell.clone()', or compute this first into a variable
```

<!-- test: strand-guard-is-released-when-a-one-call-open-throws -->
`h.part.refuse()` throws into `otherwise 0`, and `editor` then sleeps 60 ms: `sibling` runs during that sleep and prints before `after 0`.

```maxon
typealias LineArray = Array with String

enum PartError implements Error
	failed
end 'PartError'

type Part
	export var lines as LineArray

	static function create() returns Self
		return Self{lines: LineArray.create(0)}
	end 'create'

	function refuse() returns Count throws PartError
		if self.lines.count() == 0 'empty'
			throw PartError.failed
		end 'empty'
		return 1
	end 'refuse'
end 'Part'

type Holder
	export var part as Part

	static function create() returns Self
		return Self{part: Part.create()}
	end 'create'
end 'Holder'

function sibling() returns Count
	sleep(10)
	print("sibling\n")
	return 1
end 'sibling'

function editor() returns Count
	print("before\n")
	let h = Holder.create()
	let n = try h.part.refuse() otherwise 0
	sleep(60)
	print("after {n}\n")
	return 2
end 'editor'

function main() returns ExitCode
	let ed = async editor()
	let sib = async sibling()
	_ = await ed
	_ = await sib
	return 0
end 'main'
```
```exitcode
0
```
```stdout
before
sibling
after 0
```
