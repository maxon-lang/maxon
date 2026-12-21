---
feature: regions-modify
status: experimental
keywords: [freeze, exchange, lend, move, throw, return, frozen, async, E3900, E3901, E3102, E3005, E3197, E3943, E2013]
category: semantics
---

# A lent value stays with its owner, and an owned value leaves whole

## Documentation

A value built in a local is frozen with `freeze(builder)` and read through `frozen with T`, and a field is taken out whole
with `exchange(self.field, value: fresh)`, which leaves the fresh value in its place. `exchange` writes a place: a variable,
a field or an element of one, never the result of a call (E2013).

A value that is only lent to a function (a plain parameter, a field of one, an element `get` lends) stays with its owner:
it is not returned, put in the payload of a thrown error, bound as a local of its own or stored in a field (E3900, E3901);
`clone()` gives the copy that may leave. What a function owns, a local or a `consumes` parameter, leaves whole: a field of
it is thrown or returned, and the closure literal that names a local keeps it.

A local that moves into a field, an array, an array literal or another variable is not named again (E3102). A frozen
value is another type than the plain one: it is not assigned to a plain variable or field (E3005) and not pushed into an
array of plain records (E3197). An `async` call lends its arguments to the coroutine until the await, so the caller does
not change them before it (E3943).

## Tests

<!-- test: build-then-freeze-runs -->
The index is built in a local `builder`, frozen on return, and `lineOf` reads the frozen result.
```maxon
typealias LineNumber = int(1 to u32.max)

typealias DeclarationMap = Map with (String, Declaration)

typealias DeclarationArray = Array with Declaration

type Declaration
	export var name as String
	export var line as LineNumber

	static function create(consumes name String, line LineNumber) returns Self
		return Self{name: name, line: line}
	end 'create'
end 'Declaration'

type IndexBuilder
	var byName as DeclarationMap

	static function create() returns Self
		return Self{byName: DeclarationMap.create()}
	end 'create'

	function add(mutates self, consumes declaration Declaration)
		self.byName.upsert(declaration.name.clone(), value: declaration)
	end 'add'

	function lineOf(name String) returns LineNumber
		return (try self.byName.get(name) otherwise panic("lineOf: every name was added")).line
	end 'lineOf'
end 'IndexBuilder'

typealias SettledIndex = frozen with IndexBuilder

function buildIndex(declarations DeclarationArray) returns SettledIndex
	var builder = IndexBuilder.create()
	for declaration in declarations 'eachDeclaration'
		builder.add(declaration.clone())
	end 'eachDeclaration'
	return freeze(builder)
end 'buildIndex'

function main() returns ExitCode
	var declarations = DeclarationArray.create(0)
	declarations.push(Declaration.create("alpha", line: 3))
	declarations.push(Declaration.create("beta", line: 9))
	let index = buildIndex(declarations)
	let alpha = index.lineOf("alpha")
	let beta = index.lineOf("beta")
	print("{alpha} {beta}\n")
	return 0
end 'main'
```
```stdout
3 9
```
```exitcode
0
```

<!-- test: a-capability-typealias-over-a-generic-alias-resolves-through-the-alias -->
`frozen with` written over the name of a generic alias denotes the frozen instance of that alias, so a parameter of the alias takes the frozen array that `freeze(nodes)` makes.
```maxon
typealias Tally = int(0 to u64.max)

type Node
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Node'

typealias NodeArray = Array with Node

typealias FrozenNodes = frozen with NodeArray

function total(items FrozenNodes) returns Count
	return items.count()
end 'total'

function main() returns ExitCode
	var nodes = NodeArray.create(0)
	nodes.push(Node.create(1))
	nodes.push(Node.create(2))
	print("{total(freeze(nodes))}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: freeze-of-a-call-that-returns-its-temporary-argument-runs -->
The temporary the argument was built into is released before the freeze walks the result, so the result is the record's only owner.

```maxon
function pick(bytes ByteArray) returns ByteArray
	return bytes.clone()
end 'pick'

function main() returns ExitCode
	let frozen = freeze(pick(ByteArray.create(3)))
	print("{frozen.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: a-field-filled-by-methods-is-taken-out-whole-and-replaced-with-exchange -->
`addWords` and `addWord` fill the `index` field through `mutates self`, and `takeIndex` takes the whole field out with `exchange`, leaving an empty `WordIndex` in its place: `taken` has the three words counted, `again` is the empty replacement, and `files` counts the one batch.
```maxon
typealias Tally = int(0 to u64.max)

typealias WordCounts = Map with (String, Tally)

typealias WordArray = Array with String

type WordIndex
	var counts as WordCounts

	static function create() returns Self
		return Self{counts: WordCounts.create()}
	end 'create'

	function add(mutates self, word String)
		let seen = try self.counts.get(word) otherwise 0
		self.counts.upsert(word.clone(), value: try seen + 1 otherwise panic("out of range"))
	end 'add'

	function seen(word String) returns Tally
		return try self.counts.get(word) otherwise 0
	end 'seen'
end 'WordIndex'

type Indexer
	var index as WordIndex
	var filesSeen = 0 as Tally

	static function create() returns Self
		return Self{index: WordIndex.create()}
	end 'create'

	function addWords(mutates self, words WordArray)
		for word in words 'eachWord'
			self.index.add(word)
		end 'eachWord'
		self.filesSeen = try self.filesSeen + 1 otherwise panic("out of range")
	end 'addWords'

	function addWord(mutates self, word String)
		self.index.add(word)
	end 'addWord'

	function takeIndex(mutates self) returns WordIndex
		return exchange(self.index, value: WordIndex.create())
	end 'takeIndex'

	function files() returns Tally
		return self.filesSeen
	end 'files'
end 'Indexer'

function main() returns ExitCode
	var words = WordArray.create(0)
	words.push("a")
	words.push("b")
	words.push("a")
	var indexer = Indexer.create()
	indexer.addWords(words)
	indexer.addWord("a")
	let taken = indexer.takeIndex()
	let again = indexer.takeIndex()
	let a = taken.seen("a")
	let b = taken.seen("b")
	let fresh = again.seen("a")
	print("{a} {b} {fresh} {indexer.files()}\n")
	return 0
end 'main'
```
```stdout
3 1 0 1
```
```exitcode
0
```

<!-- test: an-element-that-get-lends-is-not-returned-from-a-function -->
`rows.get(0)` lends the element, a place the array holds, so `firstRow` cannot return it even though it takes the array `consumes` (E3901).
```maxon
typealias RowArray = Array with Row

type Row
	export var text as String

	static function create(consumes text String) returns Self
		return Self{text: text}
	end 'create'
end 'Row'

function firstRow(consumes rows RowArray) returns Row
	return try rows.get(0) otherwise panic("firstRow: rows is never empty")
end 'firstRow'

function main() returns ExitCode
	var rows = RowArray.create(0)
	rows.push(Row.create("a"))
	let first = firstRow(rows)
	print("{first.text}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3901: <fragment>:13:18: 'get' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-closure-literal-returned-from-a-function-keeps-the-local-it-names -->
The closure that `make` returns names the local array `batch`, and keeps it after `make` has returned: calling it counts the two elements.
```maxon
typealias Tally = int(0 to u64.max)
typealias LineArray = Array with String
typealias Thunk = function() returns Tally

function make() returns Thunk
	var batch = LineArray.create(0)
	batch.push("a")
	batch.push("b")
	return function() gives batch.count()
end 'make'

function main() returns ExitCode
	let t = make()
	print("{t()}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: a-field-of-a-lent-parameter-is-not-thrown-in-a-payload -->
`bag` is only lent to `run`, so the payload `named(bag.names)` cannot take the array out of it (E3900).
```maxon
typealias NameArray = Array with String
typealias Tally = int(0 to u64.max)

type Bag
	export var names as NameArray
	export var count as Tally

	static function create(consumes first String) returns Self
		var names = NameArray.create(0)
		names.push(first)
		return Self{names: names, count: 0}
	end 'create'
end 'Bag'

union BagFault implements Error
	named(names NameArray)
end 'BagFault'

function run(bag Bag) throws BagFault
	throw BagFault.named(bag.names)
end 'run'

function main() returns ExitCode
	let bag = Bag.create("alpha")
	try run(bag) otherwise (fault) 'failed'
		match fault 'which'
			named(names) then print("{names.count()}\n")
		end 'which'
	end 'failed'
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:21:27: 'bag.names' is borrowed, not owned, so it cannot be moved into field 'names'; use 'bag.names.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: an-element-that-get-lends-is-not-thrown-in-a-payload -->
`first` is the element `get` lends from `table`, so the payload `named(first)` cannot take it out (E3900).
```maxon
typealias RowArray = Array with Row

type Row
	export var text as String

	static function create(consumes text String) returns Self
		return Self{text: text}
	end 'create'
end 'Row'

type Table
	export var rows as RowArray

	static function create(consumes first String) returns Self
		var rows = RowArray.create(0)
		rows.push(Row.create(first))
		return Self{rows: rows}
	end 'create'
end 'Table'

union RowFault implements Error
	named(row Row)
	empty
end 'RowFault'

function run(table Table) throws RowFault
	let first = try table.rows.get(0) otherwise throw RowFault.empty
	throw RowFault.named(first)
end 'run'

function main() returns ExitCode
	let table = Table.create("alpha")
	try run(table) otherwise (fault) 'failed'
		match fault 'which'
			named(row) then print("{row.text}\n")
			empty then print("empty\n")
		end 'which'
	end 'failed'
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:29:23: 'first' is borrowed, not owned, so it cannot be moved into field 'row'; use 'first.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-copy-of-a-field-and-of-an-element-is-thrown-in-a-payload -->
A payload that holds a `clone` of the `String` field, or of the `String` element `get` lends, leaves the function with the error, and the handler prints it.
```maxon
typealias Tally = int(0 to u64.max)

typealias NameArray = Array with String

type Bag
	export var name as String
	export var names as NameArray
	export var count as Tally

	static function create(consumes name String) returns Self
		var names = NameArray.create(0)
		names.push(name.clone())
		return Self{name: name.clone(), names: names, count: 0}
	end 'create'

	export function bump(mutates self)
		self.count = try self.count + 1 otherwise panic("out of range")
	end 'bump'
end 'Bag'

union BagFault implements Error
	named(text String)
	empty
end 'BagFault'

function fromName(consumes held Bag) throws BagFault
	var bag = held
	bag.bump()
	throw BagFault.named(bag.name)
end 'fromName'

function fromElement(consumes held Bag) throws BagFault
	var bag = held
	bag.bump()
	let first = try bag.names.get(0) otherwise throw BagFault.empty
	throw BagFault.named(first.clone())
end 'fromElement'

function main() returns ExitCode
	let first = Bag.create("alpha") as Bag
	let second = Bag.create("alpha") as Bag
	try fromName(first) otherwise (fault) 'nameFailed'
		match fault 'nameWhich'
			named(text) then print("{text}\n")
			empty then print("empty\n")
		end 'nameWhich'
	end 'nameFailed'
	try fromElement(second) otherwise (fault) 'elementFailed'
		match fault 'elementWhich'
			named(text) then print("{text}\n")
			empty then print("empty\n")
		end 'elementWhich'
	end 'elementFailed'
	return 0
end 'main'
```
```stdout
alpha
alpha
```
```exitcode
0
```

<!-- test: a-field-moved-out-of-a-local-is-thrown-to-the-block-form-try-around-it -->
`names` moves out of the local `bag` into the thrown payload, and the handler of the block-form `try` prints its count and the `count` field that stayed in `bag`.
```maxon
typealias Tally = int(0 to u64.max)
typealias NameArray = Array with String

type Bag
	export var names as NameArray
	export var count as Tally

	static function create(consumes first String) returns Self
		var names = NameArray.create(0)
		names.push(first)
		return Self{names: names, count: 0}
	end 'create'
end 'Bag'

union BagFault implements Error
	named(names NameArray)
end 'BagFault'

function main() returns ExitCode
	var bag = Bag.create("alpha")
	bag.count = 1
	try 'guard'
		throw BagFault.named(bag.names)
	end 'guard' otherwise (fault) 'failed'
		match fault 'which'
			named(names) then print("{names.count()} {bag.count}\n")
		end 'which'
	end 'failed'
	return 0
end 'main'
```
```stdout
1 1
```
```exitcode
0
```

<!-- test: a-field-moved-out-of-a-consumed-parameter-is-thrown-and-caught-in-the-same-function -->
`run` takes `bag` whole, so `bag.names` moves into the payload, which the handler written inside `run` receives and prints.
```maxon
typealias Tally = int(0 to u64.max)

typealias NameArray = Array with String

type Bag
	export var names as NameArray
	export var count as Tally

	static function create(first String) returns Self
		var names = NameArray.create(0)
		names.push(first.clone())
		return Self{names: names, count: 0}
	end 'create'

	export function bump(mutates self)
		self.count = try self.count + 1 otherwise panic("out of range")
	end 'bump'
end 'Bag'

union BagFault implements Error
	named(names NameArray)
end 'BagFault'

function run(consumes held Bag)
	var bag = held
	bag.bump()
	try 'guard'
		throw BagFault.named(bag.names)
	end 'guard' otherwise (fault) 'failed'
		match fault 'which'
			named(names) then print("{names.count()}\n")
		end 'which'
	end 'failed'
end 'run'

function main() returns ExitCode
	let bag = Bag.create("alpha") as Bag
	run(bag)
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: a-field-of-a-field-of-a-lent-parameter-is-not-thrown-in-a-payload -->
`holder.page.lines` is two fields down a lent parameter, so the payload `named(holder.page.lines)` cannot take it out (E3900).
```maxon
typealias LineArray = Array with String

type Page
	export var lines as LineArray

	static function create() returns Self
		return Self{lines: LineArray.create(0)}
	end 'create'
end 'Page'

type Holder
	export var page as Page

	static function create() returns Self
		return Self{page: Page.create()}
	end 'create'
end 'Holder'

union PageFault implements Error
	named(lines LineArray)
end 'PageFault'

function check(holder Holder) throws PageFault
	throw PageFault.named(holder.page.lines)
end 'check'

function main() returns ExitCode
	let holder = Holder.create()
	try check(holder) otherwise (fault) 'failed'
		match fault 'which'
			named(lines) then print("{lines.count()}\n")
		end 'which'
	end 'failed'
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:25:36: 'holder.page.lines' is borrowed, not owned, so it cannot be moved into field 'lines'; use 'holder.page.lines.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-match-arm-binding-a-payload-writes-outer-data-and-reads-the-payload -->
The arms of a `match` that binds a payload write the local `b` declared before it and write `b` from the payload. `b` is no part of the matched value, so none of it is refused, and the program prints nothing.
```maxon
typealias Num = int(i64.min to i64.max)

union Sh
	none
	held(r Bk)
end 'Sh'

type Bk
	var code as Num

	static function create(code Num) returns Self
		return Self{code: code}
	end 'create'
end 'Bk'

type Bx
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

function main() returns ExitCode
	var b = Bx.create(0)
	let u = Sh.held(Bk.create(1))
	let v = Sh.none
	var total = 0 as Num
	match v 'x0'
		none then b.n = 5
		held then break
	end 'x0'
	match u 'x1'
		none then b.n = 5
		held(r) then b.n = r.code
	end 'x1'
	let w = Sh.held(Bk.create(2))
	match w 'x2'
		none then break
		held then total = total + b.n
	end 'x2'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-field-of-the-receiver-is-not-bound-to-a-local-by-let -->
`self.part` is a field of the lent receiver, so `let alias = self.part` cannot give it a name of its own (E3900).
```maxon
typealias Tally = int(0 to u64.max)

type Bag
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	function size() returns Tally
		return self.total
	end 'size'
end 'Bag'

type Holder
	var part as Bag

	static function create() returns Self
		return Self{part: Bag.create()}
	end 'create'

	function peek() returns Tally
		let alias = self.part
		return alias.size()
	end 'peek'
end 'Holder'

function main() returns ExitCode
	let holder = Holder.create()
	let n = holder.peek()
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:24:20: 'self.part' is borrowed, not owned, so it cannot be moved into variable 'alias'; use 'self.part.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: write-through-frozen-refused -->
A frozen record is never written again, so the write through `pinned` is refused.

```maxon
typealias FieldNumber = int(0 to 1024)

type Settings
	export var field as FieldNumber
	export var numeric as bool

	static function create(field FieldNumber, numeric bool) returns Self
		return Self{field: field, numeric: numeric}
	end 'create'
end 'Settings'

function main() returns ExitCode
	var pinned = freeze(Settings.create(7, numeric: false))
	pinned.numeric = true
	print("{pinned.field}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/regions-modify/write-through-frozen-refused.maxon:15:2: 'pinned.numeric' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: a-plain-record-is-not-stored-into-a-frozen-field -->
`row` is a plain `Row` and `pinned` holds `frozen with Row`: they are two types, so `replace` cannot store the one in the other (E3005).
```maxon
type Row
	export var text as String

	static function create(consumes text String) returns Self
		return Self{text: text}
	end 'create'
end 'Row'

type Holder
	var pinned as frozen with Row

	static function create() returns Self
		return Self{pinned: freeze(Row.create("a"))}
	end 'create'

	function replace(mutates self)
		var row = Row.create("b")
		row.text = "c"
		self.pinned = row
	end 'replace'

	function text() returns String
		return self.pinned.text.clone()
	end 'text'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.create()
	holder.replace()
	print("{holder.text()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:20:8: cannot assign a value of type 'Row' to field 'pinned' of 'Holder', which holds 'frozen with Row'
```

<!-- test: a-local-moved-into-a-field-of-a-record-from-another-file-is-not-read-afterwards -->
`holder.part = spare` in `b.maxon` moves `spare` into a field of a record that `a.maxon` declares, so the print after it names a value that has moved (E3102).
```maxon
// --- file: a.maxon
export type Bag
	export var text as String

	export static function create() returns Self
		return Self{text: "bag"}
	end 'create'
end 'Bag'

export type Holder
	export var part as Bag

	export static function create() returns Self
		return Self{part: Bag.create()}
	end 'create'
end 'Holder'

// --- file: b.maxon
function main() returns ExitCode
	var holder = Holder.create()
	var spare = Bag.create()
	print("{spare.text}\n")
	holder.part = spare
	print("{spare.text}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:25:10: use of moved value 'spare': its ownership moved to field 'part'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: declared-immutable-result-is-frozen-in-a-file-with-no-region-word -->
`frozenBag` declares `returns immutable Bag`, so its result passes to the `immutable` parameter of `describe` from a file that spells no region word.

```maxon
// --- file: a.maxon
type Bag
	var text as String

	static function create() returns Self
		return Self{text: "bag"}
	end 'create'
end 'Bag'

function frozenBag() returns frozen with Bag
	return freeze(Bag.create())
end 'frozenBag'

function describe(bag frozen with Bag) returns String
	return bag.text.clone()
end 'describe'

// --- file: b.maxon
function main() returns ExitCode
	let pinned = frozenBag()
	print("{describe(pinned)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
bag
```

<!-- test: a-local-moved-into-a-field-two-records-down-is-not-pushed-afterwards -->
`holder.page.lines = outer` moves `outer` into a field two records down, so the push after it uses a moved value (E3102).
```maxon
typealias LineArray = Array with String

type Page
	export var lines as LineArray

	static function create() returns Self
		return Self{lines: LineArray.create(0)}
	end 'create'
end 'Page'

type Holder
	export var page as Page

	static function create() returns Self
		return Self{page: Page.create()}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.create()
	var outer = LineArray.create(0)
	outer.push("a")
	holder.page.lines = outer
	outer.push("b")
	print("{outer.count()} {holder.page.lines.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:25:2: use of moved value 'outer': its ownership moved to field 'lines'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-field-two-records-down-moved-into-a-variable-is-not-read-through-the-holder -->
`var escaped = holder.page.lines` moves the array out of the holder, so reading `holder.page.lines` after it overlaps the part that moved (E3102).
```maxon
typealias LineArray = Array with String

type Page
	export var lines as LineArray

	static function create() returns Self
		return Self{lines: LineArray.create(0)}
	end 'create'
end 'Page'

type Holder
	export var page as Page

	static function create() returns Self
		return Self{page: Page.create()}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.create()
	var escaped = holder.page.lines
	escaped.push("a")
	print("{escaped.count()} {holder.page.lines.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-modify/a-field-two-records-down-moved-into-a-variable-is-not-read-through-the-holder.maxon:24:40: 'holder.page.lines' was moved into variable 'escaped' at line 22; assign 'holder.page.lines' again before using it
```

<!-- test: one-statement-open-takes-values-and-fresh-data -->
Inside the one-statement open a store takes a fresh call's result, a call on the opened path takes values, and a count leaves as a value.

```maxon
typealias LineArray = Array with String

type Page
	export var lines as LineArray

	static function create() returns Self
		return Self{lines: LineArray.create(0)}
	end 'create'
end 'Page'

type Holder
	export var page as Page

	static function create() returns Self
		return Self{page: Page.create()}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.create()
	holder.page.lines = LineArray.create(0)
	holder.page.lines.push("a")
	holder.page.lines.push("b")
	let n = holder.page.lines.count()
	print("{n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: one-statement-takes-two-one-call-opens-and-one-region-twice -->
Two one-call opens of different regions in one statement are accepted when only values leave, and one region read twice in a statement is one open.

```maxon
typealias Tally = int(0 to u64.max)

type Part
	export var n as Tally

	static function create() returns Self
		return Self{n: 1}
	end 'create'

	function twice() returns Tally
		return try self.n + self.n otherwise panic("out of range")
	end 'twice'
end 'Part'

type Pair
	export var part as Part

	static function create() returns Self
		return Self{part: Part.create()}
	end 'create'
end 'Pair'

function main() returns ExitCode
	let a = Pair.create()
	let b = Pair.create()
	let calls = try a.part.twice() + b.part.twice() otherwise panic("out of range")
	let reads = try a.part.n + a.part.n otherwise panic("out of range")
	let mixed = try a.part.twice() + a.part.n otherwise panic("out of range")
	print("{calls} {reads} {mixed}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 2 3
```

<!-- test: call-with-an-isolated-argument-takes-values-and-answers-a-value-runs -->
`weigh(iso, factor: 3)` opens `iso` for the call, takes a value beside it and answers a value, and `iso` is still there for the next call.

```maxon
typealias Tally = int(0 to u64.max)

type Bag
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Bag'

function weigh(bag Bag, factor Tally) returns Tally
	return try bag.n * factor otherwise panic("out of range")
end 'weigh'

function main() returns ExitCode
	let iso = Bag.create(7) as Bag
	let first = weigh(iso, factor: 3)
	let second = weigh(iso, factor: 2)
	print("{first} {second}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
21 14
```

<!-- test: call-with-an-isolated-field-as-an-argument-takes-values-and-answers-a-value-runs -->
`count(h.part)` opens the isolated field `part` for the call, takes nothing beside it and answers a value.

```maxon
typealias Tally = int(0 to u64.max)

type Part
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Part'

type Holder
	export var part as Part

	static function create(n Tally) returns Self
		return Self{part: Part.create(n)}
	end 'create'
end 'Holder'

function count(part Part) returns Tally
	return part.n
end 'count'

function main() returns ExitCode
	let h = Holder.create(4)
	let k = count(h.part)
	print("{k}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4
```

<!-- test: a-frozen-value-assigned-to-a-variable-in-a-loop-is-another-type -->
`h = pinned` hands the next lap a frozen holder where `h` is a plain `Holder`: the frozen holder is another type, so the assignment is refused (E3005).
```maxon
typealias Tally = int(0 to u64.max)

type Part
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Part'

type Holder
	export var part as Part

	static function create(n Tally) returns Self
		return Self{part: Part.create(n)}
	end 'create'
end 'Holder'

function edit(pinned frozen with Holder, rounds Tally)
	var h = Holder.create(0)
	var i = 0 as Tally
	while i < rounds 'again'
		let old = exchange(h.part, value: Part.create(1))
		h = pinned
		i = try i + old.n otherwise 0
	end 'again'
end 'edit'

function main() returns ExitCode
	let pinned = freeze(Holder.create(1))
	edit(pinned, rounds: 2)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:25:3: cannot assign a value of type 'frozen with Holder' to variable 'h', which holds 'Holder'
```

<!-- test: a-local-assigned-to-a-variable-is-not-written-afterwards -->
`e = spare` moves `spare` into `e`, which already took `a`, so the write to `spare` after it uses a moved value (E3102).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var a = Box.create(1)
	var spare = Box.create(2)
	var e = a
	e = spare
	spare.n = 50
	print("{e.n} {spare.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:17:2: use of moved value 'spare': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: a-local-assigned-over-a-variable-that-holds-a-record-is-not-written-afterwards -->
`e = a` moves `a` over the record `e` already holds, so the write to `a` after it uses a moved value (E3102).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var a = Box.create(1)
	var e = Box.create(0)
	e.n = 2
	e = a
	a.n = 77
	print("{e.n} {a.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:17:2: use of moved value 'a': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: a-frozen-value-is-not-pushed-into-an-array-of-plain-records -->
`push` takes its element `consumes`, so handing it a frozen value would let the array change what the freeze keeps unchanged (E3197).
```maxon
typealias Tally = int(0 to u64.max)
typealias BoxArray = Array with Box

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let pinned = freeze(Box.create(1))
	var boxes = BoxArray.create(0)
	boxes.push(pinned)
	print("{boxes.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:16:13: the consumes parameter 'value' of '(Array with Element).push' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-local-pushed-into-an-array-is-not-read-afterwards -->
`boxes.push(a)` moves `a` into the array, so the read of `a` after it uses a moved value (E3102).
```maxon
typealias Tally = int(0 to u64.max)
typealias BoxArray = Array with Box

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var a = Box.create(1)
	var boxes = BoxArray.create(0)
	boxes.push(a)
	print("{a.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:17:10: use of moved value 'a': its ownership moved to parameter 'value'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-local-placed-in-an-array-literal-is-not-read-afterwards -->
The array literal `[a]` takes `a` whole, so the read of `a` after it uses a moved value (E3102).
```maxon
typealias Tally = int(0 to u64.max)
typealias BoxArray = Array with Box

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var a = Box.create(1)
	var boxes = BoxArray from [a]
	print("{a.n} {boxes.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:16:10: use of moved value 'a': its ownership moved to an element of a literal
```

<!-- test: an-async-call-to-a-generic-callee-lends-the-field-it-is-given-until-the-await -->
`take` is generic, and the `async` call lends the coroutine the field of `a` until the await, so the write to that field before the await is refused (E3943).
```maxon
typealias Tally = int(0 to u64.max)

type Part
	export var n as Tally

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Part'

type Pair
	export var part as Part

	static function create() returns Self
		return Self{part: Part.create()}
	end 'create'
end 'Pair'

function take(_ T, part Part) uses T returns Tally
	sleep(1)
	return part.n
end 'take'

function main() returns ExitCode
	var a = Pair.create()
	let pending = async take(1, part: a.part)
	a.part.n = 5
	let n = await pending
	print("{n} {a.part.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3943: <fragment>:28:2: 'a' is lent to the coroutine of the `async` call at 27:16, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the await, or pass the coroutine a copy
```

<!-- test: an-exchange-through-the-result-of-a-call-is-refused -->
`exchange` writes a place, and the result of `either(x, b: y, flag: true)` is a value, not a variable, a field or an element of one (E2013).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Pair
	export var part as Box

	static function create() returns Self
		return Self{part: Box.create(0)}
	end 'create'
end 'Pair'

function either(consumes a Pair, consumes b Pair, flag bool) returns Pair
	return a if flag else b
end 'either'

function main() returns ExitCode
	var x = Pair.create()
	var y = Pair.create()
	let old = exchange(either(x, b: y, flag: true).part, value: Box.create(1))
	print("{old.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:27:49: the 'mutates' parameter 'place' changes its argument, so pass a variable, or a field or an element of one
```

<!-- test: a-conditional-of-two-lent-parameters-is-not-returned -->
`either` returns `a` or `b`, both only lent to it, so the conditional cannot move either of them into its result (E3900).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Pair
	export var part as Box

	static function create() returns Self
		return Self{part: Box.create(0)}
	end 'create'
end 'Pair'

function either(a Pair, b Pair, flag bool) returns Pair
	return a if flag else b
end 'either'

function main() returns ExitCode
	var x = Pair.create()
	let other = Pair.create()
	let picked = either(x, b: other, flag: true)
	print("{picked.part.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:21:9: 'a' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'a.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:21:24: 'b' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'b.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-local-moves-into-a-field-and-into-a-consuming-parameter -->
`moved` moves into the `spare` field of `shelf`, and `outer` moves into the `consumes` parameter of `adopt`; `inside` is a local that its own method changes before it is summed.
```maxon
typealias Code = int(0 to 999)

type Gauge
	var n as Code

	static function create(n Code) returns Self
		return Self{n: n}
	end 'create'

	function bump(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'bump'
end 'Gauge'

type Shelf
	var item as Gauge
	var spare as Gauge

	static function create() returns Self
		return Self{item: Gauge.create(1), spare: Gauge.create(2)}
	end 'create'
end 'Shelf'

function adopt(consumes g Gauge) returns Code
	return g.n
end 'adopt'

function main() returns ExitCode
	var shelf = Shelf.create() as Shelf
	let outer = Gauge.create(5) as Gauge
	let merged = Gauge.create(6) as Gauge
	var total = 0 as Code
	var inside = Gauge.create(7) as Gauge
	inside.bump()
	total = total + inside.n
	shelf.spare = merged
	total = try total + adopt(outer) otherwise panic("out of range")
	print("{total} {shelf.spare.n}\n")
	return 0
end 'main'
```
```stdout
13 6
```
```exitcode
0
```

<!-- test: a-swap-out-of-an-isolated-field-binds-with-let -->
A `swap` out of an `isolated` field whose union holds a unique payload binds with `let`, and the swapped-out value is used.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

type Holder
	var u as Slot

	static function create(consumes u Slot) returns Self
		return Self{u: u}
	end 'create'
end 'Holder'

function weigh(x Slot) returns Count
	return match x 'c'
		empty gives 0
		held(t) gives t.n
	end 'c'
end 'weigh'

function main() returns ExitCode
	var h = Holder.create(Slot.held(Token.create(4)))
	let x = exchange(h.u, value: Slot.empty)
	print("{weigh(x)} {weigh(h.u)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 0
```

<!-- test: a-swap-out-of-an-isolated-field-is-assigned -->
A `swap` out of an `isolated` field whose union holds a unique payload is assigned to a `var`, and the swapped-out value is used.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

type Holder
	var u as Slot

	static function create(consumes u Slot) returns Self
		return Self{u: u}
	end 'create'
end 'Holder'

function weigh(x Slot) returns Count
	return match x 'c'
		empty gives 0
		held(t) gives t.n
	end 'c'
end 'weigh'

function main() returns ExitCode
	var h = Holder.create(Slot.held(Token.create(5)))
	var x = Slot.empty as Slot
	x = exchange(h.u, value: Slot.empty)
	print("{weigh(x)} {weigh(h.u)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 0
```

<!-- test: a-swap-out-of-an-isolated-field-is-returned -->
A `swap` out of an `isolated` field whose union holds a unique payload is returned from a function, and the caller uses it.
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	held(t Token)
end 'Slot'

type Holder
	var u as Slot

	static function create(consumes u Slot) returns Self
		return Self{u: u}
	end 'create'
end 'Holder'

function weigh(x Slot) returns Count
	return match x 'c'
		empty gives 0
		held(t) gives t.n
	end 'c'
end 'weigh'

function drain(mutates h Holder) returns Slot
	return exchange(h.u, value: Slot.empty)
end 'drain'

function main() returns ExitCode
	var h = Holder.create(Slot.held(Token.create(6)))
	let x = drain(h)
	print("{weigh(x)} {weigh(h.u)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6 0
```
