---
feature: borrow-liveness
status: selfhosted
keywords: [borrow, counted, reference, liveness, for-in, mutation, safety]
category: memory
---
# Borrow liveness — a value read out of storage outlives every write to that storage

## Documentation

A value read out of storage holds its own reference to what it read: `arr.get(i)`, `arr.first()`, a
read of a managed field, the element of a `for … in`, and a cursor's `current()` all count. A write to
the storage — `clear`, `push`, `truncate`, a rebind, a field store, or a call to a function or method
that does any of these — releases only the storage's own reference, so a value read before the write
stays alive and unchanged, and the program reads exactly what it read.

A `for … in` over an array holds a reference to the array it started on and reads its live count on
every step: a `push` in the body extends the iteration, a `clear` ends it, and rebinding the variable
leaves the loop walking the array it started on.

An argument read out of storage is counted like any other read, so a call may hand a function storage
it writes together with another view of that storage, and the view still names what it was read as. Only
a parameter the callee takes as `mutable` may not overlap another argument; that
is E3186, pinned in `specs/argument-overlap.md`.

⚠ **A RUNTIME-BUILT STRING IS WHAT MAKES THESE CASES EVIDENCE.** A literal is an immortal record that no
write can free, so a program reading one prints the right answer whether or not the read is counted.
The strings these cases read are built at run time, and each case prints what it read AFTER the write.

## Tests

<!-- test: rebind-keeps-the-value-read-out-of-the-old-record -->
### Rebinding the source leaves an element read out of it alive
`arr = <fresh>` releases the array's reference to the old record; `s` holds its own.
```maxon
typealias StringArray = Array with String

function main() returns ExitCode
	var arr = ["hello world this is a long string for heap allocation {40 + 2}"]
	let s = (try arr.get(0) otherwise "").clone()
	arr = StringArray.create(0)
	print("[{s}] {arr.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[hello world this is a long string for heap allocation 42] 0
```

<!-- test: a-value-read-before-a-loop-survives-a-clear-on-every-trip -->
`first` is bound before the loop and read at the top of its body, so the read on the second trip follows
the first trip's `clear()` and `push`. It reads the element it was bound to.
```maxon
function main() returns ExitCode
	var arr = StringArray.create(0)
	arr.push("first {3} long enough for the heap")
	arr.push("second {4} long enough for the heap")
	let first = (arr.get(0)).clone()
	var i = 0 as Count
	while i < 2 'loop'
		print("{first}\n")
		arr.clear()
		arr.push("third {5} long enough for the heap")
		i = i + 1
	end 'loop'
	print("{arr.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
first 3 long enough for the heap
first 3 long enough for the heap
1
```

<!-- test: field-chain-source -->
### An element read through a field chain survives a clear of that field
`b.items.get(0)` counts the element, so `b.items.clear()` releases only the array's reference.
```maxon
typealias StringArray = Array with String

type Bag
	export var items as StringArray

	static function create() returns Self
		return Self{items: ["hello world this is a long string for heap allocation {40 + 2}"]}
	end 'create'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	let s = (try b.items.get(0) otherwise "").clone()
	b.items.clear()
	print("[{s}] {b.items.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[hello world this is a long string for heap allocation 42] 0
```

<!-- test: self-field-alias-source -->
### The bare self-field spelling counts the same
`items` inside a method of `Bag` names the field.
```maxon
typealias StringArray = Array with String

type Bag
	export var items as StringArray

	static function create() returns Self
		return Self{items: ["hello world this is a long string for heap allocation {40 + 2}"]}
	end 'create'

	function peek(mutates self) returns ExitCode
		let s = (try items.get(0) otherwise "").clone()
		items.clear()
		print("[{s}] {items.count()}\n")
		return 0
	end 'peek'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	return b.peek()
end 'main'
```
```exitcode
0
```
```stdout
[hello world this is a long string for heap allocation 42] 0
```

<!-- test: self-field-rebind -->
### Rebinding a self-field leaves an element read out of it alive
`items = <fresh>` and `self.items = <fresh>` are one self-field store; it releases the field's reference
to the old array and nothing else.
```maxon
typealias StringArray = Array with String

type Bag
	export var items as StringArray

	static function create() returns Self
		return Self{items: ["hello world this is a long string for heap allocation {40 + 2}"]}
	end 'create'

	function peek(mutates self) returns ExitCode
		let s = (try items.get(0) otherwise "").clone()
		items = StringArray.create(0)
		print("[{s}] {items.count()}\n")
		return 0
	end 'peek'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	return b.peek()
end 'main'
```
```exitcode
0
```
```stdout
[hello world this is a long string for heap allocation 42] 0
```

<!-- test: parameter-source -->
### An element read out of a PARAMETER survives a clear through that parameter
The clear reaches the caller's record; the element keeps its own reference.
```maxon
typealias StringArray = Array with String

function look(mutates arr StringArray) returns ExitCode
	let s = (try arr.get(0) otherwise "").clone()
	arr.clear()
	print("[{s}] {arr.count()}\n")
	return 0
end 'look'

function main() returns ExitCode
	var a = ["hello world this is a long string for heap allocation {40 + 2}"]
	return look(a)
end 'main'
```
```exitcode
0
```
```stdout
[hello world this is a long string for heap allocation 42] 0
```

<!-- test: mutating-callee-argument -->
### Handing the source to a callee that clears it
The callee empties the caller's array; the element `s` read before the call is still its own.
```maxon
typealias StringArray = Array with String

function grow(mutates dest StringArray)
	dest.clear()
end 'grow'

function main() returns ExitCode
	var arr = ["hello world this is a long string for heap allocation {40 + 2}"]
	let s = (try arr.get(0) otherwise "").clone()
	grow(arr)
	print("[{s}] {arr.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[hello world this is a long string for heap allocation 42] 0
```

<!-- test: mutating-callee-labelled-argument -->
### … and the same through a labelled argument out of declaration order
`grow(1, dest: arr, other: spare)` clears parameter 2 while `arr` is source argument 1.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias StringArray = Array with String

function grow(n Integer, other StringArray, mutates dest StringArray) returns Integer
	dest.clear()
	return try n + (other.count() as Integer) otherwise panic("out of range")
end 'grow'

function main() returns ExitCode
	var arr = ["hello world this is a long string for heap allocation {40 + 2}"]
	let spare = StringArray.create(0)
	let s = (try arr.get(0) otherwise "").clone()
	let k = grow(1, dest: arr, other: spare)
	print("[{s}] {k} {arr.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[hello world this is a long string for heap allocation 42] 1 0
```

<!-- test: non-mutating-callee-argument -->
### A callee that only READS the source
The element and the array are both intact after the call.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias StringArray = Array with String

function peek(src StringArray) returns Integer
	return src.count()
end 'peek'

function main() returns ExitCode
	let arr = ["hello world this is a long string for heap allocation"]
	let s = try arr.get(0) otherwise ""
	let n = peek(arr)
	print("[{s}] {n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[hello world this is a long string for heap allocation] 1
```

<!-- test: shadowed-source-is-writable -->
### A block that SHADOWS the source's name writes a different array
The inner `arr` is a different binding, so writing it leaves the outer array and its element untouched.
```maxon
typealias StringArray = Array with String

function main() returns ExitCode
	let arr = ["hello world this is a long string for heap allocation"]
	let s = try arr.get(0) otherwise ""
	if s.byteLength() > 0 'inner'
		var arr = StringArray.create(0)
		arr.push("a wholly different array that shares only the name")
		print("{arr.count()}\n")
	end 'inner'
	print("[{s}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
[hello world this is a long string for heap allocation]
```

<!-- test: first-counts-like-get -->
### `first()` counts exactly as `get()` does
The pushes reallocate the array's buffer; `s` holds the element itself, not a slot of the buffer.
```maxon
function main() returns ExitCode
	var arr = ["hello world this is a long string for heap allocation {40 + 2}"]
	let s = (try arr.first() otherwise "").clone()
	for i in 0 upto 40 'grow'
		arr.push("another long string for the heap allocation path {i}")
	end 'grow'
	arr.clear()
	print("[{s}] {arr.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[hello world this is a long string for heap allocation 42] 0
```

<!-- test: pop-moves-the-element-out -->
### `pop()` MOVES the element out of the array
The caller owns the element `pop()` returns outright.
```maxon
function main() returns ExitCode
	var arr = ["hello world this is a long string for heap allocation", "second long string for the heap allocation path"]
	let s = try arr.pop() otherwise ""
	arr.clear()
	print("[{s}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[second long string for the heap allocation path]
```

<!-- test: remove-moves-the-element-out -->
### `remove()` moves out too
```maxon
function main() returns ExitCode
	var arr = ["hello world this is a long string for heap allocation", "second long string for the heap allocation path"]
	let s = try arr.remove(0) otherwise ""
	arr.clear()
	print("[{s}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[hello world this is a long string for heap allocation]
```

<!-- test: a-value-read-and-consumed-inside-a-block -->
### A value read and consumed inside a block
The element is read and measured inside `inner`; the `clear()` after the block writes the array alone.
```maxon
typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	var arr = ["hello world this is a long string for heap allocation"]
	var n = 0 as Integer
	if n == 0 'inner'
		let s = try arr.get(0) otherwise ""
		n = s.byteLength() as Integer
	end 'inner'
	arr.clear()
	print("{n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
53
```

<!-- test: mutation-in-otherwise-handler -->
### The source is mutable inside the `otherwise` handler
On the handler's path the get FAILED and `s` was never bound; the handler writes the array and returns.
```maxon
typealias StringArray = Array with String

function main() returns ExitCode
	var arr = StringArray.create(0)
	let s = try arr.get(0) otherwise 'empty'
		arr.push("a replacement long string for the heap allocation path")
		return 7
	end 'empty'
	print("[{s}]\n")
	return 0
end 'main'
```
```exitcode
7
```

<!-- test: forin-element-survives-a-callee-clearing-the-source -->
<!-- skip: language difference: a loop holds the collection it walks (docs/DIFFERENCES.md: `for` loops) -->
### A `for … in` element survives a callee clearing the array, and the clear ends the loop
The element is counted, so the body reads it intact after `wipe`; the next step reads the live count,
which is 0, so the second element is never reached.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias StringArray = Array with String

type Bag
	export var items as StringArray

	static function create() returns Self
		return Self{items: ["hello world this is a long string for heap allocation {40 + 2}", "second string long enough for heap allocation {40 + 2}"]}
	end 'create'
end 'Bag'

function wipe(dest StringArray)
	dest.clear()
end 'wipe'

function main() returns ExitCode
	let b = Bag.create()
	var total = 0 as Integer
	for it in b.items 'scan'
		wipe(b.items)
		print("[{it}]\n")
		total = total + (it.byteLength() as Integer)
	end 'scan'
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[hello world this is a long string for heap allocation 42]
56
```

<!-- test: a-clear-at-the-end-of-a-for-body-ends-the-iteration -->
<!-- skip: language difference: a loop holds the collection it walks (docs/DIFFERENCES.md: `for` loops) -->
### A clear as the body's last statement ends the iteration at the next step
The loop reads the array's live count on every step, not the count it started with.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias StringArray = Array with String

type Bag
	export var items as StringArray

	static function create() returns Self
		return Self{items: ["hello world this is a long string for heap allocation {40 + 2}", "second string long enough for heap allocation {40 + 2}"]}
	end 'create'
end 'Bag'

function wipe(dest StringArray)
	dest.clear()
end 'wipe'

function main() returns ExitCode
	let b = Bag.create()
	var total = 0 as Integer
	for it in b.items 'scan'
		total = total + (it.byteLength() as Integer)
		wipe(b.items)
	end 'scan'
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
56
```

<!-- test: forin-mutation-after-loop -->
### A write after the loop
The loop walks the whole array; the clear after its `end` writes an array no loop is reading.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias StringArray = Array with String

type Bag
	export var items as StringArray

	static function create() returns Self
		return Self{items: ["hello world this is a long string for heap allocation"]}
	end 'create'
end 'Bag'

function wipe(mutates dest StringArray)
	dest.clear()
end 'wipe'

function main() returns ExitCode
	var b = Bag.create()
	var total = 0 as Integer
	for it in b.items 'scan'
		total = try total + (it.byteLength() as Integer) otherwise panic("out of range")
	end 'scan'
	wipe(b.items)
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
53
```

<!-- test: forin-discard-binds-no-element -->
<!-- skip: language difference: a loop holds the collection it walks (docs/DIFFERENCES.md: `for` loops) -->
### `for _ in` reads the live count too
The discard binds no element, and the loop still reads the array's live count each step, so the clear
in the first trip ends it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias StringArray = Array with String

type Bag
	export var items as StringArray

	static function create() returns Self
		return Self{items: ["hello world this is a long string for heap allocation", "second string long enough for heap allocation"]}
	end 'create'
end 'Bag'

function wipe(dest StringArray)
	dest.clear()
end 'wipe'

function main() returns ExitCode
	let b = Bag.create()
	var total = 0 as Integer
	for _ in b.items 'scan'
		wipe(b.items)
		total = total + 1
	end 'scan'
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: forin-over-a-fresh-clone-walks-the-clone -->
### A loop over a fresh clone of a field walks the clone, not the field
The iterated container is a new array the loop owns, so pushing onto the field inside the body does not
extend the iteration.
```maxon
typealias Strings = Array with String

typealias Tally = int(0 to u64.max)

type Paths
	var items as Strings

	static function create() returns Self
		return Self{items: ["first path", "second path"]}
	end 'create'

	function doubled(mutates self)
		for p in self.items.clone() 'each'
			self.items.push(p.clone())
		end 'each'
	end 'doubled'

	function size() returns Tally
		return self.items.count()
	end 'size'
end 'Paths'

function main() returns ExitCode
	var paths = Paths.create()
	paths.doubled()
	print("{paths.size()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4
```

<!-- test: otherwise-return-keeps-the-element-counted -->
### A diverging `otherwise` binds a counted element on the success path
`try arr.get(0) otherwise return 1` binds `s` to the element it read, which outlives the `clear()`.
```maxon
function main() returns ExitCode
	var arr = ["hello world this is a long string for heap allocation {40 + 2}"]
	let s = (try arr.get(0) otherwise return 1).clone()
	arr.clear()
	print("[{s}] {arr.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[hello world this is a long string for heap allocation 42] 0
```

<!-- test: otherwise-block-keeps-the-element-counted -->
### … and so does a diverging `otherwise` BLOCK
```maxon
function main() returns ExitCode
	var arr = ["hello world this is a long string for heap allocation {40 + 2}"]
	let s = try arr.get(0).clone() otherwise 'empty'
		return 7
	end 'empty'
	arr.clear()
	print("[{s}] {arr.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[hello world this is a long string for heap allocation 42] 0
```

<!-- test: a-value-computed-from-an-element-survives-a-clear -->
### A value computed from the element
`n` is an integer computed FROM the element, and the clear after it leaves `n` as it was.
```maxon
typealias Integer = int(i64.min to i64.max)

function sizeOf(s String) returns Integer
	return s.byteLength()
end 'sizeOf'

function main() returns ExitCode
	var arr = ["hello world this is a long string for heap allocation"]
	let n = sizeOf(try arr.get(0) otherwise "")
	arr.clear()
	print("{n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
53
```

<!-- test: range-loop-counter-is-an-index-not-an-element -->
### A counted range's loop variable is the index, not an element
The range's bound is evaluated once, before the loop, so the clear in the body changes nothing the loop
reads.
```maxon
typealias Integer = int(i64.min to i64.max)

function sizeOf(s String) returns Integer
	return s.byteLength()
end 'sizeOf'

function main() returns ExitCode
	var arr = ["hello world this is a long string for heap allocation"]
	var total = 0 as Integer
	for i in 0 upto sizeOf(try arr.get(0) otherwise "") 'l'
		arr.clear()
		total = try total + i otherwise panic("out of range")
	end 'l'
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1378
```

<!-- test: a-sibling-field-clear-leaves-the-element-intact -->
### Clearing a SIBLING field of the same base
`b.other.clear()` empties a different array; the element read out of `b.items` and `b.items` itself are
untouched.
```maxon
typealias StringArray = Array with String

type Bag
	export var items as StringArray
	export var other as StringArray

	static function create() returns Self
		return Self{items: ["hello world this is a long string for heap allocation {40 + 2}"], other: ["a second array entirely, sharing only its base binding"]}
	end 'create'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	let s = try b.items.get(0) otherwise ""
	b.other.clear()
	print("[{s}] {b.items.count()} {b.other.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[hello world this is a long string for heap allocation 42] 1 0
```

<!-- test: ternary-merge-keeps-the-element-counted -->
### An element chosen by a TERNARY survives a clear of its array
The merge carries the counted element, not a slot of the array.
```maxon
typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	var arr = ["hello world this is a long string for heap allocation {40 + 2}"]
	let n = 0 as Integer
	let s = ((try arr.get(0) otherwise "").clone()) if n == 0 else "a fallback string long enough for the heap"
	arr.clear()
	print("[{s}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[hello world this is a long string for heap allocation 42]
```

<!-- test: match-gives-keeps-the-element-counted -->
### … and one chosen by a `match … gives`
```maxon
enum Mode
	first
	other
end 'Mode'

function main() returns ExitCode
	var arr = ["hello world this is a long string for heap allocation {40 + 2}"]
	let m = Mode.first
	let s = match m 'pick'
		first gives (try arr.get(0) otherwise "").clone()
		other gives "a fallback string long enough for the heap here"
	end 'pick'
	arr.clear()
	print("[{s}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[hello world this is a long string for heap allocation 42]
```

<!-- test: match-gives-over-two-arrays-survives-clearing-both -->
### … whichever array the chosen arm read from
`s` may come out of either array, and clearing both leaves it intact.
```maxon
enum Mode
	first
	second
end 'Mode'

function main() returns ExitCode
	var a = ["alpha string long enough for the heap allocation path {40 + 2}"]
	var b = ["beta string long enough for the heap allocation path {40 + 2}"]
	let m = Mode.first
	let s = match m 'pick'
		first gives (try a.get(0) otherwise "").clone()
		second gives (try b.get(0) otherwise "").clone()
	end 'pick'
	a.clear()
	b.clear()
	print("[{s}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[alpha string long enough for the heap allocation path 42]
```

<!-- test: propagating-try-keeps-the-element-counted -->
### A PROPAGATING `try` binds the counted element
```maxon
typealias StringArray = Array with String

function look(mutates arr StringArray) returns ExitCode throws ArrayError
	let s = try arr.get(0).clone()
	arr.clear()
	print("[{s}] {arr.count()}\n")
	return 0
end 'look'

function main() returns ExitCode
	var a = ["hello world this is a long string for heap allocation {40 + 2}"]
	return try look(a) otherwise 9
end 'main'
```
```exitcode
0
```
```stdout
[hello world this is a long string for heap allocation 42] 0
```

<!-- test: var-reassigned-from-an-element-copies-it -->
### Assigning an element into a `var`
`s` owns the value it was assigned, so clearing the array leaves it intact.
```maxon
function main() returns ExitCode
	var arr = ["hello world this is a long string for heap allocation"]
	var s = "an initial string long enough for the heap allocation"
	s = (try arr.get(0) otherwise "").clone()
	arr.clear()
	print("[{s}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[hello world this is a long string for heap allocation]
```

<!-- test: loop-carried-var-holds-a-copy -->
### A `var` assigned on every trip of a loop keeps the last element it was assigned
```maxon
typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	var arr = ["hello world this is a long string for heap allocation", "second long string for the heap allocation path"]
	var s = "an initial string long enough for the heap allocation"
	var i = 0 as Integer
	while i < 2 'scan'
		s = (try arr.get(i as ElementIndex) otherwise "").clone()
		i = i + 1
	end 'scan'
	arr.clear()
	print("[{s}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[second long string for the heap allocation path]
```

<!-- test: receiver-method-writing-its-own-field -->
### A method that clears its OWN field leaves an element the caller read intact
`b.wipe()` empties the array exactly as `wipe(b.items)` does, with the array arriving as the receiver.
```maxon
typealias StringArray = Array with String

type Bag
	export var items as StringArray

	static function create() returns Self
		return Self{items: StringArray.create(0)}
	end 'create'

	function wipe(mutates self)
		items.clear()
	end 'wipe'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.items.push("alpha string long enough for heap allocation {40 + 2}")
	let s = (b.items.get(0)).clone()
	b.wipe()
	print("{s.byteLength()} [{s}] {b.items.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
47 [alpha string long enough for heap allocation 42] 0
```

<!-- test: receiver-method-explicit-self-spelling -->
### … and the `self.items.clear()` spelling is the same write
```maxon
typealias StringArray = Array with String

type Bag
	export var items as StringArray

	static function create() returns Self
		return Self{items: StringArray.create(0)}
	end 'create'

	function wipe(mutates self)
		self.items.clear()
	end 'wipe'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.items.push("alpha string long enough for heap allocation {40 + 2}")
	let s = (b.items.get(0)).clone()
	b.wipe()
	print("{s.byteLength()} [{s}] {b.items.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
47 [alpha string long enough for heap allocation 42] 0
```

<!-- test: receiver-method-rebinding-its-own-field -->
### … and so does a method that REBINDS the field
`items = <fresh>` inside the method releases the field's reference to the old array and nothing else.
```maxon
typealias StringArray = Array with String

type Bag
	export var items as StringArray

	static function create() returns Self
		return Self{items: StringArray.create(0)}
	end 'create'

	function wipe(mutates self)
		items = StringArray.create(0)
	end 'wipe'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.items.push("alpha string long enough for heap allocation {40 + 2}")
	let s = (b.items.get(0)).clone()
	b.wipe()
	print("{s.byteLength()} [{s}] {b.items.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
47 [alpha string long enough for heap allocation 42] 0
```

<!-- test: receiver-method-inside-a-for-loop -->
<!-- skip: language difference: a loop holds the collection it walks (docs/DIFFERENCES.md: `for` loops) -->
### … and inside a `for … in` over the field it clears
The loop element survives the clear, and the clear ends the loop: the second element is never reached.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias StringArray = Array with String

type Bag
	export var items as StringArray

	static function create() returns Self
		return Self{items: StringArray.create(0)}
	end 'create'

	function wipe()
		items.clear()
	end 'wipe'
end 'Bag'

function main() returns ExitCode
	let b = Bag.create()
	b.items.push("alpha string long enough for heap allocation {40 + 2}")
	b.items.push("beta string long enough for heap allocation {40 + 2}")
	var total = 0 as Integer
	for it in b.items 'scan'
		b.wipe()
		print("[{it}]\n")
		total = total + (it.byteLength() as Integer)
	end 'scan'
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[alpha string long enough for heap allocation 42]
47
```

<!-- test: receiver-method-writes-transitively -->
### … and through a method that CALLS one that clears the field
```maxon
typealias StringArray = Array with String

type Bag
	export var items as StringArray

	static function create() returns Self
		return Self{items: StringArray.create(0)}
	end 'create'

	function reset(mutates self)
		items.clear()
	end 'reset'

	function wipe(mutates self)
		self.reset()
	end 'wipe'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.items.push("alpha string long enough for heap allocation {40 + 2}")
	let s = (b.items.get(0)).clone()
	b.wipe()
	print("{s.byteLength()} [{s}] {b.items.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
47 [alpha string long enough for heap allocation 42] 0
```

<!-- test: receiver-method-writing-its-own-field-through-a-corpus-member -->
### … and through `truncate`, an `Array` member declared in `stdlib/Array.maxon`
```maxon
typealias StringArray = Array with String

type Bag
	export var items as StringArray

	static function create() returns Self
		return Self{items: StringArray.create(0)}
	end 'create'

	function wipe(mutates self)
		items.truncate(0)
	end 'wipe'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.items.push("alpha string long enough for heap allocation {40 + 2}")
	let s = (b.items.get(0)).clone()
	b.wipe()
	print("{s.byteLength()} [{s}] {b.items.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
47 [alpha string long enough for heap allocation 42] 0
```

<!-- test: a-free-callee-writing-a-field-of-its-parameter -->
### … and through a FREE callee that truncates a field of its parameter
```maxon
typealias StringArray = Array with String

type Bag
	export var items as StringArray

	static function create() returns Self
		return Self{items: StringArray.create(0)}
	end 'create'
end 'Bag'

function wipe(mutates bag Bag)
	bag.items.truncate(0)
end 'wipe'

function main() returns ExitCode
	var b = Bag.create()
	b.items.push("alpha string long enough for heap allocation {40 + 2}")
	let s = (b.items.get(0)).clone()
	wipe(b)
	print("{s.byteLength()} [{s}] {b.items.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
47 [alpha string long enough for heap allocation 42] 0
```

<!-- test: a-corpus-served-read-only-member-leaves-an-element-read-intact -->
### A method calling a read-only `stdlib/Array.maxon` member
```maxon
typealias Integer = int(i64.min to i64.max)

typealias StringArray = Array with String

type Bag
	export var items as StringArray

	static function create() returns Self
		return Self{items: StringArray.create(0)}
	end 'create'

	function room() returns Integer
		return items.capacity()
	end 'room'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.items.push("alpha string long enough for heap allocation")
	let s = b.items.get(0)
	let n = b.room()
	print("{s.byteLength()} {n > 0}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
44 true
```

<!-- test: receiver-method-that-writes-nothing -->
### A method that does NOT write the field
```maxon
typealias Integer = int(i64.min to i64.max)

typealias StringArray = Array with String

type Bag
	export var items as StringArray

	static function create() returns Self
		return Self{items: StringArray.create(0)}
	end 'create'

	function size() returns Integer
		return items.count()
	end 'size'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.items.push("alpha string long enough for heap allocation")
	let s = b.items.get(0)
	let n = b.size()
	print("{s.byteLength()} {n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
44 1
```

<!-- test: let-receiver-takes-mutating-methods -->
### A `let` receiver takes a method that writes its own fields
A `let` is only a name that is never reassigned, so a type's own methods that write `self` run on it, and the record it names reads the writes.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias StringArray = Array with String

type Bag
	export var items as StringArray
	export var total as Integer

	static function create() returns Self
		return Self{items: StringArray.create(0), total: 0}
	end 'create'

	function wipe(mutates self)
		items.clear()
	end 'wipe'

	function add(mutates self, v Integer)
		total = try total + v otherwise panic("out of range")
	end 'add'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.add(42)
	b.wipe()
	print("{b.total} {b.items.count()}\n")
	return 0
end 'main'
```
```stdout
42 0
```
```exitcode
0
```

<!-- test: var-receiver-takes-mutating-methods -->
### A `var` receiver takes a method that writes its own fields
The same program on a `var` runs, and each write is visible to the read after it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias StringArray = Array with String

type Bag
	export var items as StringArray
	export var total as Integer

	static function create() returns Self
		return Self{items: StringArray.create(0), total: 0}
	end 'create'

	function wipe(mutates self)
		items.clear()
	end 'wipe'

	function add(mutates self, v Integer)
		total = try total + v otherwise panic("out of range")
	end 'add'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.items.push("alpha string long enough for heap allocation")
	b.add(42)
	b.wipe()
	print("{b.total} {b.items.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42 0
```

<!-- test: sibling-call-on-the-enclosing-self -->
### A sibling call INSIDE the type that clears the field the method read from
`reset()` clears `items` after `s` was read out of it, one level in from `b.wipe()`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias StringArray = Array with String

type Bag
	export var items as StringArray

	static function create() returns Self
		return Self{items: StringArray.create(0)}
	end 'create'

	function reset(mutates self)
		items.clear()
	end 'reset'

	function measure(mutates self) returns Integer
		let s = (try items.get(0) otherwise "").clone()
		reset()
		print("[{s}]\n")
		return s.byteLength()
	end 'measure'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.items.push("alpha string long enough for heap allocation {40 + 2}")
	print("{b.measure()} {b.items.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[alpha string long enough for heap allocation 42]
47 0
```

<!-- test: sibling-call-explicit-self-spelling -->
### … and `self.reset()` is the same call
```maxon
typealias Integer = int(i64.min to i64.max)

typealias StringArray = Array with String

type Bag
	export var items as StringArray

	static function create() returns Self
		return Self{items: StringArray.create(0)}
	end 'create'

	function reset(mutates self)
		items.clear()
	end 'reset'

	function measure(mutates self) returns Integer
		let s = (try items.get(0) otherwise "").clone()
		self.reset()
		print("[{s}]\n")
		return s.byteLength()
	end 'measure'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.items.push("alpha string long enough for heap allocation {40 + 2}")
	print("{b.measure()} {b.items.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[alpha string long enough for heap allocation 42]
47 0
```

<!-- test: sibling-call-that-writes-nothing -->
### A read-only sibling call
```maxon
typealias Integer = int(i64.min to i64.max)

typealias StringArray = Array with String

type Bag
	export var items as StringArray

	static function create() returns Self
		return Self{items: StringArray.create(0)}
	end 'create'

	function size() returns Integer
		return items.count()
	end 'size'

	function ok() returns Integer
		let s = try items.get(0) otherwise ""
		let n = self.size()
		return try (s.byteLength() as Integer) + n otherwise panic("out of range")
	end 'ok'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.items.push("alpha string long enough for heap allocation")
	print("{b.ok()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
45
```

<!-- test: a-method-writing-a-non-array-field-leaves-an-element-read-intact -->
### A method that writes a NON-ARRAY field of the receiver
```maxon
typealias Integer = int(i64.min to i64.max)

typealias StringArray = Array with String

type Bag
	export var items as StringArray
	export var total as Integer

	static function create() returns Self
		return Self{items: StringArray.create(0), total: 0}
	end 'create'

	function add(mutates self, v Integer)
		total = try total + v otherwise panic("out of range")
	end 'add'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.items.push("alpha string long enough for heap allocation")
	let s = (b.items.get(0)).clone()
	b.add(42)
	print("{s.byteLength()} {b.total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
44 42
```

<!-- test: a-method-writing-a-string-or-set-field-leaves-an-element-read-intact -->
### A method that writes a `String` or a `Set` field of the receiver
```maxon
typealias Integer = int(i64.min to i64.max)

typealias StringArray = Array with String

typealias IntSet = Set with Integer

type Bag
	export var items as StringArray
	export var name as String
	export var seen as IntSet

	static function create() returns Self
		return Self{items: StringArray.create(0), name: "tag", seen: IntSet.create()}
	end 'create'

	function mark(mutates self)
		name = "{name}!"
	end 'mark'

	function note(mutates self, v Integer)
		seen.insert(v)
	end 'note'

	function seenCount() returns Integer
		return try seen.count() as Integer otherwise panic("out of range")
	end 'seenCount'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.items.push("alpha string long enough for heap allocation")
	let s = (b.items.get(0)).clone()
	b.mark()
	b.note(7)
	print("{s.byteLength()} {b.name} {b.seenCount()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
44 tag! 1
```

<!-- test: a-field-store-in-a-callee-freeing-its-parameters-array -->
### A callee that STORES an array field of its parameter
The store through the parameter replaces the caller's field and releases the old array; the element the
caller read is still its own.
```maxon
typealias StringArray = Array with String

type Bag
	export var items as StringArray

	static function create() returns Self
		return Self{items: StringArray.create(0)}
	end 'create'
end 'Bag'

function wipe(mutates b Bag)
	b.items = StringArray.create(0)
end 'wipe'

function main() returns ExitCode
	var b = Bag.create()
	b.items.push("alpha string long enough for heap allocation {40 + 2}")
	let s = (b.items.get(0)).clone()
	wipe(b)
	print("{s.byteLength()} [{s}] {b.items.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
47 [alpha string long enough for heap allocation 42] 0
```

<!-- test: a-scalar-field-store-leaves-an-element-read-intact -->
### Storing a SCALAR field of the same base
```maxon
typealias Integer = int(i64.min to i64.max)

typealias StringArray = Array with String

type Bag
	export var items as StringArray
	export var n as Integer

	static function create() returns Self
		return Self{items: StringArray.create(0), n: 0}
	end 'create'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.items.push("hello")
	let s = b.items.get(0)
	b.n = 5
	print("{s} {b.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hello 5
```

<!-- test: a-value-read-through-a-cursor-survives-a-clear-of-its-source -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (docs/DIFFERENCES.md: No two names reach one place in a call) -->
### A value read through a cursor survives a clear of the cursor's source
`c.current()` counts the element it returns, and the cursor counts its source.
```maxon
function main() returns ExitCode
	let xs = ["hello world this is a long string for heap allocation {40 + 2}"]
	let c = try xs.cursor() otherwise return 1
	let s = c.current()
	xs.clear()
	print("[{s}] {xs.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[hello world this is a long string for heap allocation 42] 0
```

<!-- test: a-value-read-through-a-cursor-printed-before-the-clear -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (docs/DIFFERENCES.md: No two names reach one place in a call) -->
### A value read through a cursor, printed before the clear
```maxon
function main() returns ExitCode
	let xs = ["hello world this is a long string for heap allocation {40 + 2}"]
	let c = try xs.cursor() otherwise return 1
	let s = c.current()
	print("[{s}]\n")
	xs.clear()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[hello world this is a long string for heap allocation 42]
```

<!-- test: a-value-read-out-of-an-element-survives-a-clear-of-that-element-s-field -->
### A value read out of an element's field survives a clear of that field
`p` is an element read out of `arr`, and `s` an element read out of `p.items`; `p.items.clear()`
releases only the array's reference to `s`.
```maxon
typealias StringArray = Array with String

type Holder
	export var items as StringArray

	static function create() returns Self
		return Self{items: ["alpha string long enough for heap allocation {40 + 2}"]}
	end 'create'
end 'Holder'

typealias HolderArray = Array with Holder

function main() returns ExitCode
	var arr = HolderArray.create(0)
	arr.push(Holder.create())
	var p = (arr.get(0)).clone()
	let s = (try p.items.get(0) otherwise "").clone()
	p.items.clear()
	print("[{s}] {p.items.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[alpha string long enough for heap allocation 42] 0
```

<!-- test: a-callee-clearing-a-managed-list-leaves-a-node-handle-alive -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (docs/DIFFERENCES.md: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
### A callee that clears a `__ManagedList` does NOT free the node a handle still names

⚖ **USER RULING — NODES ARE REFCOUNTED AND A HANDLE IS A SECOND OWNER.** `clear` drops the CHAIN's
reference and nothing else; a node a handle still holds walks out of the walk alive, still carrying its
element, and dies with its last owner, so a `clear` in a callee frees nothing a caller's handle names.

⭐ `managed-list-node-handle-lifetime.md:a-returned-handle-survives-a-clear` is its twin with the mint
in another function.
```maxon
typealias StringChain = __ManagedList with String

function wipe(chain StringChain)
	chain.clear()
end 'wipe'

function main() returns ExitCode
	let chain = StringChain.create()
	let node = chain.insertLast("alpha string long enough for heap allocation {40 + 2}")
	wipe(chain)
	print("[{node.value()}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[alpha string long enough for heap allocation 42]
```

<!-- test: a-callee-inserting-into-a-managed-list-keeps-every-handle -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (docs/DIFFERENCES.md: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
### An INSERTION in a callee disturbs no handle the caller holds
A chain's nodes are individually allocated and never move, so an insertion rewrites two link words
and dangles nothing. This case pins that a **cross-function** insertion leaves every outstanding handle
readable, which is the normal way a program builds a list it holds handles into
(`specs/managed-list.md:core.insert-first-multiple` is its same-body twin) — a *composition* case: a
callee mutating a chain the caller holds handles into.

⚠ The exit code is pinned, not just the output: a node read back out of freed memory is a wrong answer,
and a stdout-only case never checks that the run succeeded.
```maxon
typealias StringChain = __ManagedList with String

function grow(chain StringChain)
	_ = chain.insertLast("beta string long enough for heap allocation")
end 'grow'

function main() returns ExitCode
	let chain = StringChain.create()
	let node = chain.insertLast("alpha string long enough for heap allocation {40 + 2}")
	grow(chain)
	print("[{node.value()}] {chain.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[alpha string long enough for heap allocation 42] 2
```

<!-- test: a-method-rebinding-a-list-field-leaves-an-element-read-out-of-it-alive -->
### A method that REBINDS a `List` field does not free the element a caller holds
`first()` counts the element it returns, so the store releases the list and `s` keeps its own reference.
```maxon
typealias StringList = List with String

type Bag
	export var items as StringList

	static function create() returns Self
		return Self{items: StringList.create()}
	end 'create'

	function reset(mutates self)
		items = StringList.create()
	end 'reset'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.items.append("alpha string long enough for heap allocation {40 + 2}")
	let s = (try b.items.first() otherwise "none").clone()
	b.reset()
	print("[{s}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[alpha string long enough for heap allocation 42]
```

<!-- test: a-field-store-in-a-callee-freeing-its-parameters-list -->
### … and the same store one indirection out, through a parameter
`b.items = <fresh>` through a parameter, where the case above stores `items = <fresh>` inside a method.
```maxon
typealias StringList = List with String

type Bag
	export var items as StringList

	static function create() returns Self
		return Self{items: StringList.create()}
	end 'create'
end 'Bag'

function wipe(mutates b Bag)
	b.items = StringList.create()
end 'wipe'

function main() returns ExitCode
	var b = Bag.create()
	b.items.append("alpha string long enough for heap allocation {40 + 2}")
	let s = (try b.items.first() otherwise "none").clone()
	wipe(b)
	print("[{s}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[alpha string long enough for heap allocation 42]
```

<!-- test: a-method-rebinding-a-nested-struct-field-keeps-an-element-read-out-of-it -->
### Rebinding a nested STRUCT field drops the record and its array, and the element read out of it survives
Dropping `inner` releases the `Array` that struct owns; `s` holds its own reference to the element.
```maxon
typealias StringArray = Array with String

type Inner
	export var items as StringArray

	static function create() returns Self
		return Self{items: StringArray.create(0)}
	end 'create'
end 'Inner'

type Bag
	export var inner as Inner

	static function create() returns Self
		return Self{inner: Inner.create()}
	end 'create'

	function reset(mutates self)
		inner = Inner.create()
	end 'reset'
end 'Bag'

function main() returns ExitCode
	var b = Bag.create()
	b.inner.items.push("alpha string long enough for heap allocation {40 + 2}")
	let s = (b.inner.items.get(0)).clone()
	b.reset()
	print("[{s}] {b.inner.items.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[alpha string long enough for heap allocation 42] 0
```

<!-- test: a-string-field-store-leaves-an-element-read-intact -->
### Storing a `String` field of the same receiver
`retag` is the self-field spelling, `rename` the field-chain one through a parameter.
```maxon
typealias StringArray = Array with String

type Bag
	export var items as StringArray
	export var name as String

	static function create() returns Self
		return Self{items: StringArray.create(0), name: "tag"}
	end 'create'

	function retag(mutates self)
		name = "another tag entirely"
	end 'retag'
end 'Bag'

function rename(mutates b Bag)
	b.name = "a third tag entirely"
end 'rename'

function main() returns ExitCode
	var b = Bag.create()
	b.items.push("alpha string long enough for heap allocation")
	let s = (b.items.get(0)).clone()
	b.retag()
	rename(b)
	print("{s.byteLength()} {b.name}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
44 a third tag entirely
```

<!-- test: a-managed-field-handed-to-the-method-that-writes-its-owner -->
### The receiver and one of its fields, handed to a method that replaces the field
`replace` stores over `self.s`, the field its argument was read out of. The argument holds its own
reference, so the store releases only the field's, and `other` still names the bytes `fill` built.
```maxon
typealias Count = int(0 to 1000)

type Cell
	export var s as String

	static function create() returns Cell
		return Cell{s: ""}
	end 'create'

	function fill(mutates self, n Count)
		var t = ""
		for _ in 0 upto n 'grow'
			t = "{t}x"
		end 'grow'
		self.s = t
	end 'fill'

	function replace(mutates self, other String) returns String
		self.s = "replaced"
		return "[{other}]"
	end 'replace'
end 'Cell'

function main() returns ExitCode
	var a = Cell.create()
	a.fill(10)
	let out = a.replace(a.s.clone())
	print("{out} {a.s}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[xxxxxxxxxx] replaced
```

<!-- test: a-managed-field-handed-to-a-free-callee-beside-its-owner -->
### The free-function spelling: the owner and its field, in two argument columns
`clobber` is handed `b` for `c` together with `b.s`, and stores over `c.s`; `borrowed` holds its own
reference to the record the store replaces.
```maxon
typealias Count = int(0 to 1000)

type Cell
	export var s as String

	static function create() returns Cell
		return Cell{s: ""}
	end 'create'

	function fill(mutates self, n Count)
		var t = ""
		for _ in 0 upto n 'grow'
			t = "{t}x"
		end 'grow'
		self.s = t
	end 'fill'
end 'Cell'

function clobber(mutates c Cell, borrowed String) returns String
	c.s = "clobbered"
	return "[{borrowed}]"
end 'clobber'

function main() returns ExitCode
	var b = Cell.create()
	b.fill(10)
	let out = clobber(b, borrowed: b.s.clone())
	print("{out} {b.s}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[xxxxxxxxxx] clobbered
```

<!-- test: an-array-element-handed-to-a-callee-that-clears-the-array -->
### The ARRAY-ELEMENT analogue: an array and one of its elements, to a callee that clears the array
An element read inline as an argument is counted like the bound spelling — `let s = try arr.get(0) …`
then `grow(arr)` in `mutating-callee-argument` — so `clear` releases only the array's reference and
`borrowed` still names the element.
```maxon
typealias Count = int(0 to 1000)

typealias StringArray = Array with String

function clobber(mutates a StringArray, borrowed String) returns String
	a.clear()
	return "[{borrowed}]"
end 'clobber'

function build(n Count) returns String
	var t = ""
	for _ in 0 upto n 'grow'
		t = "{t}x"
	end 'grow'
	return t
end 'build'

function main() returns ExitCode
	var a = StringArray.create(0)
	a.push(build(10))
	let out = clobber(a, borrowed: (a.get(0)).clone())
	print("{out} {a.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[xxxxxxxxxx] 0
```

<!-- test: a-field-handed-to-a-callee-that-cannot-reach-it -->
### A callee handed only the VALUE of a field, with the owner nowhere in reach
`measure` is handed `b.s` and nothing else: it cannot name the cell, the cell is not module storage, and no other
argument denotes it, so nothing it can do frees the record the field holds. The program runs and prints the string
the field held.
```maxon
typealias Count = int(0 to 1000)

type Cell
	export var s as String

	static function create() returns Cell
		return Cell{s: ""}
	end 'create'

	function fill(mutates self, n Count)
		var t = ""
		for _ in 0 upto n 'grow'
			t = "{t}x"
		end 'grow'
		self.s = t
	end 'fill'
end 'Cell'

function measure(borrowed String) returns String
	return "[{borrowed}]"
end 'measure'

function main() returns ExitCode
	var b = Cell.create()
	b.fill(10)
	print("{measure(b.s)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[xxxxxxxxxx]
```

<!-- test: a-merged-borrow-carries-every-arms-storage-to-the-call -->
<!-- skip: a block inside brackets is not supported in minimaxon: bind the block's value on a line of its own -->
### A value MERGED from two arms, handed beside the array one arm read from
The `match` produces a new value — the element its chosen arm read, counted — rather than a view of
either array's storage, so the call hands `clobber` one view of `b` and the clear leaves `borrowed`
intact.
```maxon
typealias Count = int(0 to 1000)

typealias StringArray = Array with String

enum Mode
	first
	second
end 'Mode'

function clobber(target StringArray, borrowed String) returns String
	target.clear()
	return "[{borrowed}]"
end 'clobber'

function build(n Count) returns String
	var t = ""
	for _ in 0 upto n 'grow'
		t = "{t}x"
	end 'grow'
	return t
end 'build'

function main() returns ExitCode
	let a = StringArray.create(0)
	let b = StringArray.create(0)
	a.push(build(4))
	b.push(build(10))
	let m = Mode.second
	// TODO: a block inside brackets is not supported in minimaxon: bind the block's value on a line of its own
	let out = clobber(b, borrowed: match m 'pick'
		first gives try a.get(0) otherwise ""
		second gives try b.get(0) otherwise ""
	end 'pick')
	print("{out}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[xxxxxxxxxx]
```

<!-- test: iterating-a-conditional-of-two-fields-survives-a-call-that-rebinds-one -->
A `for` over a conditional of two field chains holds its own reference to the array it walks, so the body
rebinding `self.holder.items` through `weigh` leaves the loop walking that array to its end.
```maxon
typealias Tally = int(0 to i64.max)

type Decl
	export let name as String
	export let weight as Tally

	static function create(name String, weight Tally) returns Decl
		return Decl{name: name.clone(), weight: weight}
	end 'create'
end 'Decl'

typealias DeclArray = Array with Decl

type Holder
	export var items = DeclArray.create(0)

	static function create() returns Holder
		return Holder{}
	end 'create'
end 'Holder'

type Driver
	var holder as Holder
	var other as Holder
	var flag = true

	static function create() returns Driver
		return Driver{holder: Holder.create(), other: Holder.create()}
	end 'create'

	function fill(mutates self)
		self.holder.items.push(Decl.create("first {self.holder.items.count()}", weight: 1))
		self.holder.items.push(Decl.create("second {self.holder.items.count()}", weight: 2))
	end 'fill'

	function churn()
		var junk = DeclArray.create(0)
		for i in 0 upto 50 'each'
			junk.push(Decl.create("garbage-garbage-garbage {i}", weight: 99))
		end 'each'
		print("{junk.count()}\n")
	end 'churn'

	function weigh(mutates self, w Tally) returns Tally
		return self.deeper(w)
	end 'weigh'

	function deeper(mutates self, w Tally) returns Tally
		self.holder.items = DeclArray.create(0)
		self.churn()
		return try w + 1 otherwise panic("out of range")
	end 'deeper'

	function run(mutates self) returns Tally
		var total = 0 as Tally
		for candidate in self.holder.items.clone() if self.flag else self.other.items.clone() 'eachCandidate'
			let w = self.weigh(candidate.weight)
			print("{candidate.name} {w}\n")
			total = try total + w otherwise panic("out of range")
		end 'eachCandidate'
		return total
	end 'run'
end 'Driver'

function main() returns ExitCode
	var d = Driver.create()
	d.fill()
	let t = d.run()
	print("total {t}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
50
first 0 2
50
second 1 3
total 5
```

<!-- test: iterating-a-field-of-a-call-result-survives-a-rebind-of-that-field -->
The loop holds its own reference to the array it walks, so the body rebinding `self.holder.items` frees nothing the loop still reads.
```maxon
typealias Tally = int(0 to i64.max)

type Decl
	export let name as String
	export let weight as Tally

	static function create(name String, weight Tally) returns Decl
		return Decl{name: name.clone(), weight: weight}
	end 'create'
end 'Decl'

typealias DeclArray = Array with Decl

type Holder
	export var items = DeclArray.create(0)

	static function create() returns Holder
		return Holder{}
	end 'create'
end 'Holder'

type Driver
	var holder as Holder

	static function create() returns Driver
		return Driver{holder: Holder.create()}
	end 'create'

	function fill(mutates self)
		self.holder.items.push(Decl.create("first {self.holder.items.count()}", weight: 1))
		self.holder.items.push(Decl.create("second {self.holder.items.count()}", weight: 2))
	end 'fill'

	function theHolder() returns Holder
		return self.holder.clone()
	end 'theHolder'

	function churn()
		var junk = DeclArray.create(0)
		for i in 0 upto 50 'each'
			junk.push(Decl.create("garbage-garbage-garbage {i}", weight: 99))
		end 'each'
		print("{junk.count()}\n")
	end 'churn'

	function weigh(mutates self, w Tally) returns Tally
		return self.deeper(w)
	end 'weigh'

	function deeper(mutates self, w Tally) returns Tally
		self.holder.items = DeclArray.create(0)
		self.churn()
		return try w + 1 otherwise panic("out of range")
	end 'deeper'

	function run(mutates self) returns Tally
		var total = 0 as Tally
		for candidate in self.theHolder().items 'eachCandidate'
			let w = self.weigh(candidate.weight)
			print("{candidate.name} {w}\n")
			total = try total + w otherwise panic("out of range")
		end 'eachCandidate'
		return total
	end 'run'
end 'Driver'

function main() returns ExitCode
	var d = Driver.create()
	d.fill()
	let t = d.run()
	print("total {t}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
50
first 0 2
50
second 1 3
total 5
```

<!-- test: a-borrowed-field-survives-its-root-handed-to-a-consuming-constructor -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### A consuming argument co-owns the root, so a field read out of it stays alive
`Holder.create(b)` stores `b` and takes a reference of its own; `b` keeps its own, so `inner` names a live record.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var label as String

	static function create(n Integer) returns Self
		return Self{label: "an inner label padded long enough to heap allocate {n}"}
	end 'create'
end 'Inner'

type Outer
	export let inner as Inner

	static function create(n Integer) returns Self
		return Self{inner: Inner.create(n)}
	end 'create'
end 'Outer'

type Holder
	export var box as Outer

	static function create(box Outer) returns Self
		return Self{box: box}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let b = Outer.create(1)
	let inner = b.inner
	let h = Holder.create(b)
	print("{inner.label.byteLength()} {h.box.inner.label.byteLength()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
52 52
```

<!-- test: a-borrowed-field-survives-the-co-owner-of-its-root-letting-go -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### The record a consuming constructor co-owns outlives that co-owner
Replacing `h.box` releases the holder's reference; `b`'s own still keeps the record and the field `inner` names.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var label as String

	static function create(n Integer) returns Self
		return Self{label: "an inner label padded long enough to heap allocate {n}"}
	end 'create'
end 'Inner'

type Outer
	export let inner as Inner

	static function create(n Integer) returns Self
		return Self{inner: Inner.create(n)}
	end 'create'
end 'Outer'

type Holder
	export var box as Outer

	static function create(box Outer) returns Self
		return Self{box: box}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let b = Outer.create(1)
	let inner = b.inner
	let h = Holder.create(b)
	h.box = Outer.create(5)
	print("{inner.label.byteLength()} {h.box.inner.label.byteLength()} {b.inner.label.byteLength()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
52 52 52
```

<!-- test: a-borrowed-field-survives-the-field-its-root-was-stored-into-being-replaced -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### A field store co-owns the root, so replacing that field frees nothing a field read names
`h.box = b` takes a reference of its own, so replacing `h.box` again releases only that one.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var label as String

	static function create(n Integer) returns Self
		return Self{label: "an inner label padded long enough to heap allocate {n}"}
	end 'create'
end 'Inner'

type Outer
	export let inner as Inner

	static function create(n Integer) returns Self
		return Self{inner: Inner.create(n)}
	end 'create'
end 'Outer'

type Holder
	export var box as Outer

	static function create(box Outer) returns Self
		return Self{box: box}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let b = Outer.create(1)
	let inner = b.inner
	let h = Holder.create(Outer.create(0))
	h.box = b
	h.box = Outer.create(5)
	print("{inner.label.byteLength()} {b.inner.label.byteLength()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
52 52
```

<!-- test: a-borrowed-field-survives-its-root-pushed-into-a-cleared-container -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### A container store co-owns the root, so clearing the container frees nothing a field read names
`xs.push(b)` takes a reference of its own, so clearing `xs` releases only that one.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var label as String

	static function create(n Integer) returns Self
		return Self{label: "an inner label padded long enough to heap allocate {n}"}
	end 'create'
end 'Inner'

type Outer
	export let inner as Inner

	static function create(n Integer) returns Self
		return Self{inner: Inner.create(n)}
	end 'create'
end 'Outer'

typealias Outers = Array with Outer

function main() returns ExitCode
	let b = Outer.create(1)
	let inner = b.inner
	let xs = Outers.create(0)
	xs.push(b)
	xs.clear()
	print("{inner.label.byteLength()} {xs.count()} {b.inner.label.byteLength()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
52 0 52
```

<!-- test: a-captured-borrowed-field-survives-the-co-owner-of-its-root-letting-go -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### A closure holding a field read out of the root still reads a live record after the root's co-owner lets go
The closure reads `inner` after the holder lets go of its reference to `b`'s record, which `b` still keeps.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var label as String

	static function create(n Integer) returns Self
		return Self{label: "an inner label padded long enough to heap allocate {n}"}
	end 'create'
end 'Inner'

type Outer
	export let inner as Inner

	static function create(n Integer) returns Self
		return Self{inner: Inner.create(n)}
	end 'create'
end 'Outer'

type Holder
	export var box as Outer

	static function create(box Outer) returns Self
		return Self{box: box}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let b = Outer.create(1)
	let inner = b.inner
	let peek = function() gives inner.label.byteLength()
	let h = Holder.create(b)
	h.box = Outer.create(5)
	print("{peek()} {h.box.inner.label.byteLength()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
52 52
```

<!-- test: a-field-read-survives-a-move-of-its-root-into-a-nested-block -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### The binding a root moves into is dropped at its block's end, and a field read out of the root survives
`let r = b` moves the record into `r`, which is dropped at the end of `nested`; `inner` holds its own reference.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var label as String

	static function create(n Integer) returns Self
		return Self{label: "an inner label padded long enough to heap allocate {n}"}
	end 'create'
end 'Inner'

type Outer
	export let inner as Inner

	static function create(n Integer) returns Self
		return Self{inner: Inner.create(n)}
	end 'create'
end 'Outer'

function main() returns ExitCode
	let b = Outer.create(1)
	let inner = b.inner
	if inner.label.byteLength() > 0 'nested'
		let r = b
		print("[{r.inner.label}]\n")
	end 'nested'
	print("[{inner.label}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[an inner label padded long enough to heap allocate 1]
[an inner label padded long enough to heap allocate 1]
```

<!-- test: a-field-read-survives-a-match-give-of-its-root -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### A match arm that gives the root away, to a binding then rebound
The `first` arm moves `b` into the match's result, which `r = Outer.create(3)` then releases; `inner` holds its own reference.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var label as String

	static function create(n Integer) returns Self
		return Self{label: "an inner label padded long enough to heap allocate {n}"}
	end 'create'
end 'Inner'

type Outer
	export let inner as Inner

	static function create(n Integer) returns Self
		return Self{inner: Inner.create(n)}
	end 'create'
end 'Outer'

enum Pick
	first
	second
end 'Pick'

function choose(n Integer) returns Pick
	return Pick.first if n > 0 else Pick.second
end 'choose'

function main() returns ExitCode
	let b = Outer.create(1)
	let inner = b.inner
	var r = match choose(1) 'pick'
		first gives b
		second gives Outer.create(2)
	end 'pick'
	r = Outer.create(3)
	print("[{inner.label}] [{r.inner.label}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[an inner label padded long enough to heap allocate 1] [an inner label padded long enough to heap allocate 3]
```

<!-- test: a-field-read-survives-a-rebind-of-its-root -->
### Rebinding the root leaves a field read out of it alive
Rebinding `b` releases `b`'s reference to the record; `inner` holds its own.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var label as String

	static function create(n Integer) returns Self
		return Self{label: "an inner label padded long enough to heap allocate {n}"}
	end 'create'
end 'Inner'

type Outer
	export let inner as Inner

	static function create(n Integer) returns Self
		return Self{inner: Inner.create(n)}
	end 'create'
end 'Outer'

function main() returns ExitCode
	var b = Outer.create(1)
	let inner = b.inner
	b = Outer.create(2)
	print("[{inner.label}] [{b.inner.label}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[an inner label padded long enough to heap allocate 1] [an inner label padded long enough to heap allocate 2]
```

<!-- test: a-field-read-survives-a-rebind-of-the-binding-its-root-moved-into -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### A reassignment that moves the root, then a rebind of the binding it moved into
`c = b` moves the record into `c`, and rebinding `c` releases that reference; `inner` holds its own.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var label as String

	static function create(n Integer) returns Self
		return Self{label: "an inner label padded long enough to heap allocate {n}"}
	end 'create'
end 'Inner'

type Outer
	export let inner as Inner

	static function create(n Integer) returns Self
		return Self{inner: Inner.create(n)}
	end 'create'
end 'Outer'

function main() returns ExitCode
	let b = Outer.create(1)
	let inner = b.inner
	var c = Outer.create(2)
	c = b
	c = Outer.create(3)
	print("[{inner.label}] [{c.inner.label}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[an inner label padded long enough to heap allocate 1] [an inner label padded long enough to heap allocate 3]
```

<!-- test: an-element-survives-a-move-of-its-array-into-a-nested-block -->
### The binding an array moves into is dropped at its block's end, and an element read out of it survives
`let r = xs` moves the array into `r`, which is dropped at the end of `nested`; `s` holds its own reference.
```maxon
typealias Words = Array with String

function main() returns ExitCode
	var xs = Words.create(0)
	xs.push("a word padded out long enough to heap allocate {1}")
	let s = (xs.get(0)).clone()
	if s.byteLength() > 0 'nested'
		let r = xs
		print("{r.count()}\n")
	end 'nested'
	print("{s.byteLength()} [{s}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
48 [a word padded out long enough to heap allocate 1]
```

<!-- test: an-element-survives-a-match-give-of-its-array -->
### A match arm that gives an array away, to a binding then cleared
The `first` arm moves `xs` into the match's result, which `r.clear()` then empties; `s` holds its own reference.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Words = Array with String

enum Pick
	first
	second
end 'Pick'

function choose(n Integer) returns Pick
	return Pick.first if n > 0 else Pick.second
end 'choose'

function main() returns ExitCode
	var xs = Words.create(0)
	xs.push("a word padded out long enough to heap allocate {1}")
	let s = (xs.get(0)).clone()
	var r = match choose(1) 'pick'
		first gives xs
		second gives Words.create(0)
	end 'pick'
	r.clear()
	print("{s.byteLength()} {r.count()} [{s}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
48 0 [a word padded out long enough to heap allocate 1]
```

<!-- test: an-element-survives-a-clear-of-the-binding-its-array-moved-into -->
### A reassignment that moves an array, then a clear of the binding it moved into
`c = xs` moves the array into `c`, and clearing `c` releases the array's reference to the element; `s`
holds its own.
```maxon
typealias Words = Array with String

function main() returns ExitCode
	var xs = Words.create(0)
	xs.push("a word padded out long enough to heap allocate {1}")
	let s = (xs.get(0)).clone()
	var c = Words.create(0)
	c = xs
	c.clear()
	print("{s.byteLength()} {c.count()} [{s}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
48 0 [a word padded out long enough to heap allocate 1]
```

<!-- test: a-closure-capturing-a-borrowed-field-is-copied-into-an-outer-binding -->
### A closure capturing a field read holds a reference of its own
`g` outlives `nested` and the rebind of `b`; the closure's environment keeps `inner` alive.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var label as String

	static function create(n Integer) returns Self
		return Self{label: "an inner label padded long enough to heap allocate {n}"}
	end 'create'
end 'Inner'

type Outer
	export let inner as Inner

	static function create(n Integer) returns Self
		return Self{inner: Inner.create(n)}
	end 'create'
end 'Outer'

function main() returns ExitCode
	var b = Outer.create(1)
	let inner = b.inner
	var g = function() gives Inner.create(0).label.byteLength()
	if inner.label.byteLength() > 0 'nested'
		let peek = function() gives inner.label.byteLength()
		g = peek
	end 'nested'
	b = Outer.create(22)
	print("{g()} {b.inner.label.byteLength()}\n")
	return 0
end 'main'
```
```stdout
52 53
```

<!-- test: a-closure-capturing-a-borrowed-field-is-returned -->
### A closure capturing a field read of a local can be returned
`b` is released when `reader` returns; the closure's environment still holds `inner`.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var label as String

	static function create(n Integer) returns Self
		return Self{label: "an inner label padded long enough to heap allocate {n}"}
	end 'create'
end 'Inner'

type Outer
	export let inner as Inner

	static function create(n Integer) returns Self
		return Self{inner: Inner.create(n)}
	end 'create'
end 'Outer'

typealias Reader = function() returns Integer

function reader() returns Reader
	let b = Outer.create(1)
	let inner = b.inner
	return function() gives inner.label.byteLength() as Integer
end 'reader'

function main() returns ExitCode
	let r = reader()
	print("{r()}\n")
	return 0
end 'main'
```
```stdout
52
```

<!-- test: a-closure-capturing-a-borrowed-field-is-stored-in-a-field -->
### A closure capturing a field read of a local can be stored in a record
`b` is released when `fill` returns; the stored closure still holds `inner`.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var label as String

	static function create(n Integer) returns Self
		return Self{label: "an inner label padded long enough to heap allocate {n}"}
	end 'create'
end 'Inner'

type Outer
	export let inner as Inner

	static function create(n Integer) returns Self
		return Self{inner: Inner.create(n)}
	end 'create'
end 'Outer'

typealias Reader = function() returns Integer

type Slot
	export var read as Reader

	static function create(consumes read Reader) returns Self
		return Self{read: read}
	end 'create'
end 'Slot'

function fill(mutates slot Slot)
	let b = Outer.create(1)
	let inner = b.inner
	slot.read = function() gives inner.label.byteLength() as Integer
end 'fill'

function zero() returns Integer
	return 0
end 'zero'

function main() returns ExitCode
	var s = Slot.create(zero)
	fill(s)
	print("{s.read()}\n")
	return 0
end 'main'
```
```stdout
52
```

<!-- test: a-closure-capturing-a-borrowed-field-is-handed-to-a-function-that-keeps-it -->
### A closure capturing a field read of a local can be handed to a callee that stores it
`Slot.create` keeps the closure past `build`, which releases `b`.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var label as String

	static function create(n Integer) returns Self
		return Self{label: "an inner label padded long enough to heap allocate {n}"}
	end 'create'
end 'Inner'

type Outer
	export let inner as Inner

	static function create(n Integer) returns Self
		return Self{inner: Inner.create(n)}
	end 'create'
end 'Outer'

typealias Reader = function() returns Integer

type Slot
	export var read as Reader

	static function create(consumes read Reader) returns Self
		return Self{read: read}
	end 'create'
end 'Slot'

function build() returns Slot
	let b = Outer.create(1)
	let inner = b.inner
	return Slot.create(function() gives inner.label.byteLength() as Integer)
end 'build'

function main() returns ExitCode
	let s = build()
	print("{s.read()}\n")
	return 0
end 'main'
```
```stdout
52
```

<!-- test: a-closure-capturing-a-borrowed-field-is-run-by-a-coroutine-after-its-block -->
<!-- skip: language difference: an async call lends its coroutine what it passes instead of sharing it, so it takes a local by reference, no temporary at a let parameter and a promise only at a consumes parameter, and its promise is tied to what it lent (docs/DIFFERENCES.md: An async call lends its coroutine what it passes, instead of sharing it) -->
### A coroutine runs a closure capturing a field read after the closure's block
The coroutine owns the closure, whose environment holds `inner` past the rebind of `b`.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var label as String

	static function create(n Integer) returns Self
		return Self{label: "an inner label padded long enough to heap allocate {n}"}
	end 'create'
end 'Inner'

type Outer
	export let inner as Inner

	static function create(n Integer) returns Self
		return Self{inner: Inner.create(n)}
	end 'create'
end 'Outer'

typealias Reader = function() returns Integer

function later(read Reader) returns Integer
	Scheduler.yield()
	return read()
end 'later'

function nothing() returns Integer
	Scheduler.yield()
	return 0
end 'nothing'

function main() returns ExitCode
	var b = Outer.create(1)
	let inner = b.inner
	var p = async nothing()
	if inner.label.byteLength() > 0 'nested'
		let peek = function() gives inner.label.byteLength() as Integer
		p.cancel()
		p = async later(peek)
	end 'nested'
	b = Outer.create(22)
	print("{await p} {b.inner.label.byteLength()}\n")
	return 0
end 'main'
```
```stdout
52 53
```

<!-- test: a-borrowed-field-follows-its-root-into-a-binding-of-the-same-block -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### A move of the root into a binding of the same block
`r` owns the record from `let r = b` until the end of `main`, which outlives every read of `inner`.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var label as String

	static function create(n Integer) returns Self
		return Self{label: "an inner label padded long enough to heap allocate {n}"}
	end 'create'
end 'Inner'

type Outer
	export let inner as Inner

	static function create(n Integer) returns Self
		return Self{inner: Inner.create(n)}
	end 'create'
end 'Outer'

function main() returns ExitCode
	let b = Outer.create(1)
	let inner = b.inner
	let r = b
	print("{inner.label.byteLength()} {r.inner.label.byteLength()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
52 52
```

<!-- test: a-closure-argument-holds-a-borrowed-field-only-to-the-end-of-its-block -->
### A closure handed to a call inside a block, then a rebind of the root after it
`apply` calls the closure inside `nested`, and the root is rebound after the block has ended.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var label as String

	static function create(n Integer) returns Self
		return Self{label: "an inner label padded long enough to heap allocate {n}"}
	end 'create'
end 'Inner'

type Outer
	export let inner as Inner

	static function create(n Integer) returns Self
		return Self{inner: Inner.create(n)}
	end 'create'
end 'Outer'

typealias Reader = function() returns Integer

function apply(read Reader) returns Integer
	return read()
end 'apply'

function main() returns ExitCode
	var b = Outer.create(1)
	let inner = b.inner
	if inner.label.byteLength() > 0 'nested'
		print("{apply(function() gives inner.label.byteLength() as Integer)}\n")
	end 'nested'
	b = Outer.create(22)
	print("{b.inner.label.byteLength()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
52
53
```

<!-- test: an-element-survives-a-clear-through-a-second-binding-of-its-array -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### An element survives a clear reached through a SECOND binding of the same array
`Holder.create(x)` stores the record `x` names, so `h.items` and `x` are one array. The clear through
`h.items` empties `x` too, and `s` keeps the element it read.
```maxon
typealias StringArray = Array with String

type Holder
	export var items as StringArray

	static function create(items StringArray) returns Holder
		return Holder{items: items}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let x = StringArray.create(0)
	x.push("hello {40 + 2} world, long enough for the heap")
	let h = Holder.create(x)
	let s = try x.get(0) otherwise ""
	h.items.clear()
	print("[{s}] {x.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[hello 42 world, long enough for the heap] 0
```

<!-- test: an-element-survives-a-holder-growing-and-clearing-the-shared-array -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### … and a method of the second holder that grows the array past many reallocations, then clears it
The element was read before the holder existed; it is neither a slot of the buffer the pushes
reallocate nor released by the clear.
```maxon
typealias Words = Array with String

type Holder
	var items as Words

	static function create(items Words) returns Self
		return Self{items: items}
	end 'create'

	function grow()
		for i in 0 upto 300 'g'
			items.push("holder-filler-{i}-pppppppppppppppp")
		end 'g'
		items.clear()
	end 'grow'
end 'Holder'

function main() returns ExitCode
	let arr = ["first {1} padded out long enough for the heap", "second {2} padded out long enough for the heap"]
	let s = try arr.get(0) otherwise "none"
	let h = Holder.create(arr)
	h.grow()
	print("[{s}] {s.byteLength()} {arr.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[first 1 padded out long enough for the heap] 43 0
```

<!-- test: an-interpolated-field-read-survives-a-later-part-reassigning-the-field -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (docs/DIFFERENCES.md: No two names reach one place in a call) -->
### A field read as an interpolation part survives a later part that reassigns the field
`{self.name}` is read before `self.rename()` runs; the part holds its own reference, so the
reassignment's release of the old name leaves the text being built intact.
```maxon
type Person
	var name as String

	static function create(name String) returns Self
		return Self{name: name}
	end 'create'

	function current() returns String
		return name
	end 'current'

	function rename() returns String
		self.name = "renamed {40 + 2} value long enough for a heap record"
		return "done"
	end 'rename'

	function describe() returns String
		return "{self.name} {self.rename()}"
	end 'describe'
end 'Person'

function main() returns ExitCode
	let p = Person.create("original {40 + 2} value long enough for a heap record")
	let text = p.describe()
	print("[{text}]\n")
	print("[{p.current()}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[original 42 value long enough for a heap record done]
[renamed 42 value long enough for a heap record]
```

<!-- test: a-field-read-as-a-left-operand-survives-the-right-operand-reassigning-the-field -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (docs/DIFFERENCES.md: No two names reach one place in a call) -->
### A field read as a comparison's LEFT operand survives a right operand that reassigns the field
`self.name` is read before `self.swapName()` runs; the comparison sees the original name, which
equals the text `swapName` returns.
```maxon
type Person
	var name as String

	static function create(name String) returns Self
		return Self{name: name}
	end 'create'

	function current() returns String
		return name
	end 'current'

	function swapName() returns String
		self.name = "swapped {40 + 2} value long enough for a heap record"
		return "original {40 + 2} value long enough for a heap record"
	end 'swapName'

	function keptOriginal() returns bool
		return self.name == self.swapName()
	end 'keptOriginal'
end 'Person'

function main() returns ExitCode
	let p = Person.create("original {40 + 2} value long enough for a heap record")
	print("{p.keptOriginal()}\n")
	print("[{p.current()}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
[swapped 42 value long enough for a heap record]
```

<!-- test: an-element-read-after-an-indirect-call-survives-a-set-of-its-slot -->
### An element read after a call through a function value survives a `set` of the slot it came from
`cb()` may do anything, so it ends what a caller can know about `items`; the reads after it are counted
just the same. `set` releases the slot's reference to the record `e` read, and `e` keeps its own; the
`filler` allocated after the write would take over a freed record.
```maxon
type Box
	export var label as String

	static function create(label String) returns Self
		return Self{label: label.clone()}
	end 'create'
end 'Box'

typealias Boxes = Array with Box

typealias Hook = function()

function announce()
	print("hook\n")
end 'announce'

function replaceFirst(mutates items Boxes, cb Hook)
	cb()
	let e = (try items.get(0) otherwise panic("the caller pushed one")).clone()
	try items.set(0, value: Box.create("replacement {7} padded out long enough for the heap")) otherwise panic("the caller pushed one")
	let filler = Box.create("filler {9} padded out long enough for the heap")
	let now = try items.get(0) otherwise panic("the caller pushed one")
	print("[{e.label}] [{now.label}] [{filler.label}]\n")
end 'replaceFirst'

function main() returns ExitCode
	var xs = Boxes.create(0)
	xs.push(Box.create("original {40 + 2} padded out long enough for the heap"))
	replaceFirst(xs, cb: announce)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hook
[original 42 padded out long enough for the heap] [replacement 7 padded out long enough for the heap] [filler 9 padded out long enough for the heap]
```

<!-- test: a-raw-cursor-current-survives-a-clear-of-its-buffer -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (docs/DIFFERENCES.md: No two names reach one place in a call) -->
<!-- tier: stdlib -->
### A value read through a raw buffer cursor survives a `clear` of the buffer
The raw cursor's `current()` is an element read like `get`: it counts what it returns, so the buffer's
`clear` releases only the buffer's reference.
```maxon
function main() returns ExitCode
	let xs = ["alpha {40 + 2} value long enough for a heap record"]
	let c = try xs.managed.createCursor() otherwise return 1
	let s = c.current()
	xs.managed.clear()
	let filler = "filler {9} padded out long enough for the heap"
	print("[{s}] {xs.count()} [{filler}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[alpha 42 value long enough for a heap record] 0 [filler 9 padded out long enough for the heap]
```

<!-- test: a-field-read-through-a-var-field-of-self-survives-a-rebind-of-that-field -->
### A value read through a `var` field of `self` survives the method rebinding that field
`self.inner.name` passes through `inner`, a `var` field the method then replaces; `n` holds its own
reference to the name, so the store releases only the old `Inner`'s.
```maxon
type Inner
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Inner'

type Outer
	export var inner as Inner

	static function create(name String) returns Self
		return Self{inner: Inner.create(name)}
	end 'create'

	function nameAfterRebind(mutates self) returns String
		let n = self.inner.name.clone()
		self.inner = Inner.create("replacement {7} padded out long enough for the heap")
		let filler = "filler {1} padded out long enough for the heap"
		return "[{n}] [{self.inner.name}] [{filler}]"
	end 'nameAfterRebind'
end 'Outer'

function main() returns ExitCode
	var a = Outer.create("first {40 + 2} padded out long enough for the heap")
	print("{a.nameAfterRebind()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[first 42 padded out long enough for the heap] [replacement 7 padded out long enough for the heap] [filler 1 padded out long enough for the heap]
```

<!-- test: a-field-read-through-a-var-field-of-a-parameter-survives-a-rebind-of-that-field -->
### … and through a `var` field of a parameter
```maxon
type Inner
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Inner'

type Outer
	export var inner as Inner

	static function create(name String) returns Self
		return Self{inner: Inner.create(name)}
	end 'create'
end 'Outer'

function nameAfterRebind(mutates o Outer) returns String
	let n = o.inner.name.clone()
	o.inner = Inner.create("replacement {8} padded out long enough for the heap")
	let filler = "filler {2} padded out long enough for the heap"
	return "[{n}] [{o.inner.name}] [{filler}]"
end 'nameAfterRebind'

function main() returns ExitCode
	var b = Outer.create("second {40 + 3} padded out long enough for the heap")
	print("{nameAfterRebind(b)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[second 43 padded out long enough for the heap] [replacement 8 padded out long enough for the heap] [filler 2 padded out long enough for the heap]
```

<!-- test: an-argument-read-through-a-var-field-survives-the-callee-rebinding-that-field -->
### … and as an argument, beside the record the callee rebinds the field of
`c.inner.name` is read through the `var` field `inner` and handed to `clobber` beside `c`; `clobber`
replaces `o.inner`, and `name` still holds its own reference.
```maxon
type Inner
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Inner'

type Outer
	export var inner as Inner

	static function create(name String) returns Self
		return Self{inner: Inner.create(name)}
	end 'create'
end 'Outer'

function clobber(mutates o Outer, name String) returns String
	o.inner = Inner.create("replacement {9} padded out long enough for the heap")
	let filler = "filler {3} padded out long enough for the heap"
	return "[{name}] [{o.inner.name}] [{filler}]"
end 'clobber'

function main() returns ExitCode
	var c = Outer.create("third {40 + 4} padded out long enough for the heap")
	print("{clobber(c, name: c.inner.name.clone())}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[third 44 padded out long enough for the heap] [replacement 9 padded out long enough for the heap] [filler 3 padded out long enough for the heap]
```

<!-- test: a-field-write-resolves-its-target-after-the-right-hand-side-rebinds-the-chain -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (docs/DIFFERENCES.md: No two names reach one place in a call) -->
### A field write resolves its target after the right-hand side, which may rebind the record it writes into
The right-hand side runs first and the target path is resolved afterwards: `x.dropInner()` replaces
`x.inner`, then `x.inner` names the new `Inner` and the store lands in it, so the new `x.inner` holds the
stored text.
```maxon
type Inner
	export var name as String

	static function create(name String) returns Self
		return Self{name: name}
	end 'create'
end 'Inner'

type Outer
	export var inner as Inner

	static function create(name String) returns Self
		return Self{inner: Inner.create(name)}
	end 'create'

	function dropInner() returns String
		self.inner = Inner.create("replacement {7} padded out long enough for the heap")
		return "stored {5} padded out long enough for the heap"
	end 'dropInner'
end 'Outer'

function main() returns ExitCode
	let x = Outer.create("original {40 + 2} padded out long enough for the heap")
	x.inner.name = x.dropInner()
	let filler = Inner.create("filler {1} padded out long enough for the heap")
	let filler2 = Inner.create("filler {2} padded out long enough for the heap")
	print("[{x.inner.name}] [{filler.name}] [{filler2.name}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[stored 5 padded out long enough for the heap] [filler 1 padded out long enough for the heap] [filler 2 padded out long enough for the heap]
```

<!-- test: a-two-hop-field-write-resolves-its-target-after-the-right-hand-side-rebinds-the-middle-hop -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (docs/DIFFERENCES.md: No two names reach one place in a call) -->
### … and through two hops, when the right-hand side rebinds the middle one
`x.dropLeaf()` replaces `x.middle.leaf` first; `x.middle.leaf.name` is resolved afterwards, so the store
lands in the new `Leaf`.
```maxon
type Leaf
	export var name as String

	static function create(name String) returns Self
		return Self{name: name}
	end 'create'
end 'Leaf'

type Middle
	export var leaf as Leaf

	static function create(name String) returns Self
		return Self{leaf: Leaf.create(name)}
	end 'create'
end 'Middle'

type Outer
	export var middle as Middle

	static function create(name String) returns Self
		return Self{middle: Middle.create(name)}
	end 'create'

	function dropLeaf() returns String
		self.middle.leaf = Leaf.create("replacement {7} padded out long enough for the heap")
		return "stored {5} padded out long enough for the heap"
	end 'dropLeaf'
end 'Outer'

function main() returns ExitCode
	let x = Outer.create("original {40 + 2} padded out long enough for the heap")
	x.middle.leaf.name = x.dropLeaf()
	let filler = Leaf.create("filler {1} padded out long enough for the heap")
	let filler2 = Leaf.create("filler {2} padded out long enough for the heap")
	print("[{x.middle.leaf.name}] [{filler.name}] [{filler2.name}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[stored 5 padded out long enough for the heap] [filler 1 padded out long enough for the heap] [filler 2 padded out long enough for the heap]
```

<!-- test: a-union-payload-read-survives-a-later-payload-reassigning-the-field -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### A field read as a union payload survives a later payload that reassigns the field
`x.label` is read before `x.reset()` runs; the payload holds its own reference, so the reassignment's
release of the old label leaves the case's first payload intact.
```maxon
union Pair
	both(first String, second String)
	none
end 'Pair'

type Holder
	export var label as String

	static function create(label String) returns Self
		return Self{label: label}
	end 'create'

	function reset() returns String
		self.label = "replacement {7} padded out long enough for the heap"
		return "second {5} padded out long enough for the heap"
	end 'reset'
end 'Holder'

function describe(p Pair) returns String
	return match p 'm'
		both(first, second) gives "[{first}] [{second}]"
		none gives "none"
	end 'm'
end 'describe'

function main() returns ExitCode
	let x = Holder.create("original {40 + 2} padded out long enough for the heap")
	let p = Pair.both(x.label, second: x.reset())
	let filler = "filler {1} padded out long enough for the heap"
	print("{describe(p)} [{x.label}] [{filler}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[original 42 padded out long enough for the heap] [second 5 padded out long enough for the heap] [replacement 7 padded out long enough for the heap] [filler 1 padded out long enough for the heap]
```

<!-- test: a-struct-literal-field-read-survives-a-later-field-reassigning-it -->
### … as a struct literal's field, beside a later field that reassigns it
```maxon
type Holder
	var first as String
	var second as String

	static function create(label String) returns Self
		return Self{first: label.clone(), second: "unset"}
	end 'create'

	function reset(mutates self) returns String
		self.first = "replacement {7} padded out long enough for the heap"
		return "second {5} padded out long enough for the heap"
	end 'reset'

	function snapshot(mutates self) returns Self
		return Self{first: self.first.clone(), second: self.reset()}
	end 'snapshot'

	function describe() returns String
		return "[{self.first}] [{self.second}]"
	end 'describe'
end 'Holder'

function main() returns ExitCode
	var x = Holder.create("original {40 + 2} padded out long enough for the heap")
	let copy = x.snapshot()
	let filler = "filler {1} padded out long enough for the heap"
	print("{copy.describe()} {x.describe()} [{filler}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[original 42 padded out long enough for the heap] [second 5 padded out long enough for the heap] [replacement 7 padded out long enough for the heap] [unset] [filler 1 padded out long enough for the heap]
```

<!-- test: a-tuple-element-read-survives-a-later-element-reassigning-the-field -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### … as a tuple element, beside a later element that reassigns it
```maxon
type Holder
	export var label as String

	static function create(label String) returns Self
		return Self{label: label}
	end 'create'

	function reset() returns String
		self.label = "replacement {7} padded out long enough for the heap"
		return "second {5} padded out long enough for the heap"
	end 'reset'
end 'Holder'

function main() returns ExitCode
	let x = Holder.create("original {40 + 2} padded out long enough for the heap")
	let pair = (x.label, x.reset())
	let filler = "filler {1} padded out long enough for the heap"
	print("[{pair.0}] [{pair.1}] [{x.label}] [{filler}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[original 42 padded out long enough for the heap] [second 5 padded out long enough for the heap] [replacement 7 padded out long enough for the heap] [filler 1 padded out long enough for the heap]
```

<!-- test: an-indirect-call-argument-read-survives-a-later-argument-reassigning-the-field -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (docs/DIFFERENCES.md: No two names reach one place in a call) -->
### … as an argument of a call through a function value, beside a later argument that reassigns it
```maxon
typealias Joiner = function(String, String) returns String

type Holder
	export var label as String

	static function create(label String) returns Self
		return Self{label: label}
	end 'create'

	function reset() returns String
		self.label = "replacement {7} padded out long enough for the heap"
		return "second {5} padded out long enough for the heap"
	end 'reset'
end 'Holder'

function join(first String, second String) returns String
	let filler = "filler {1} padded out long enough for the heap"
	return "[{first}] [{second}] [{filler}]"
end 'join'

function combine(x Holder, f Joiner) returns String
	return f(x.label, x.reset())
end 'combine'

function main() returns ExitCode
	let x = Holder.create("original {40 + 2} padded out long enough for the heap")
	print("{combine(x, f: join)} [{x.label}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[original 42 padded out long enough for the heap] [second 5 padded out long enough for the heap] [filler 1 padded out long enough for the heap] [replacement 7 padded out long enough for the heap]
```

<!-- test: an-async-argument-read-survives-a-later-argument-reassigning-the-field -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (docs/DIFFERENCES.md: No two names reach one place in a call) -->
### … as an argument of an `async` call, beside a later argument that reassigns it
```maxon
type Holder
	export var label as String

	static function create(label String) returns Self
		return Self{label: label}
	end 'create'

	function reset() returns String
		self.label = "replacement {7} padded out long enough for the heap"
		return "second {5} padded out long enough for the heap"
	end 'reset'
end 'Holder'

function join(first String, second String) returns String
	let filler = "filler {1} padded out long enough for the heap"
	return "[{first}] [{second}] [{filler}]"
end 'join'

function main() returns ExitCode
	let x = Holder.create("original {40 + 2} padded out long enough for the heap")
	let p = async join(x.label, second: x.reset())
	let text = await p
	print("{text} [{x.label}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[original 42 padded out long enough for the heap] [second 5 padded out long enough for the heap] [filler 1 padded out long enough for the heap] [replacement 7 padded out long enough for the heap]
```

<!-- test: a-service-send-argument-read-survives-a-later-argument-reassigning-the-field -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### … as an argument of a message to a service, beside a later argument that reassigns it
```maxon
type Holder
	export var label as String

	static function create(label String) returns Self
		return Self{label: label}
	end 'create'

	function reset() returns String
		self.label = "replacement {7} padded out long enough for the heap"
		return "second {5} padded out long enough for the heap"
	end 'reset'
end 'Holder'

service Joiner
	var seen as String

	static function create() returns Self
		return Self{seen: "none"}
	end 'create'

	export function take(first String, second String) returns String
		let filler = "filler {1} padded out long enough for the heap"
		return "[{first}] [{second}] [{filler}]"
	end 'take'
end 'Joiner'

function main() returns ExitCode
	let h = spawn Joiner.create()
	let x = Holder.create("original {40 + 2} padded out long enough for the heap")
	let text = try await h.take(x.label, second: x.reset()) otherwise "failed"
	print("{text} [{x.label}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[original 42 padded out long enough for the heap] [second 5 padded out long enough for the heap] [filler 1 padded out long enough for the heap] [replacement 7 padded out long enough for the heap]
```

<!-- test: a-field-read-as-an-equals-receiver-survives-its-argument-reassigning-the-field -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (docs/DIFFERENCES.md: No two names reach one place in a call) -->
### A field read as the receiver of `equals` survives an argument that reassigns the field
`self.name` is read before `self.swapName()` runs; the comparison sees the original name, which differs
from the text `swapName` returns.
```maxon
type Person
	var name as String

	static function create(name String) returns Self
		return Self{name: name}
	end 'create'

	function current() returns String
		return name
	end 'current'

	function swapName() returns String
		self.name = "swapped {40 + 2} value long enough for a heap record"
		return "returned {40 + 2} value long enough for a heap record"
	end 'swapName'

	function keptOriginal() returns bool
		return self.name.equals(self.swapName())
	end 'keptOriginal'
end 'Person'

function main() returns ExitCode
	let p = Person.create("original {40 + 2} value long enough for a heap record")
	print("{p.keptOriginal()}\n")
	let filler = "filler {1} value long enough for a heap record"
	print("[{p.current()}] [{filler}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
false
[swapped 42 value long enough for a heap record] [filler 1 value long enough for a heap record]
```

<!-- test: an-indirect-call-last-argument-read-survives-the-callee-reassigning-the-field -->
### A field read as the last argument of a call through a function value survives the callee reassigning the field
`x.label` is the last argument, so no later argument frees it; the callee does, by resetting
`h.label` before it reads `s`. The argument holds its own reference, so `s` is still the original label.
```maxon
typealias Reader = function(mutates Holder, String) returns String

type Holder
	export var label as String

	static function create(label String) returns Self
		return Self{label: label.clone()}
	end 'create'

	function reset(mutates self)
		self.label = "replacement {7} padded out long enough for the heap"
	end 'reset'
end 'Holder'

function clobberThenRead(mutates h Holder, s String) returns String
	h.reset()
	let filler = "filler {1} padded out long enough for the heap"
	return "[{s}] [{filler}]"
end 'clobberThenRead'

function readThrough(mutates x Holder, f Reader) returns String
	return f(x, x.label.clone())
end 'readThrough'

function main() returns ExitCode
	var x = Holder.create("original {40 + 2} padded out long enough for the heap")
	print("{readThrough(x, f: clobberThenRead)} [{x.label}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[original 42 padded out long enough for the heap] [filler 1 padded out long enough for the heap] [replacement 7 padded out long enough for the heap]
```

<!-- test: a-generic-field-read-as-a-tuple-element-survives-a-later-element-reassigning-it -->
### A field of an opaque type read as a tuple element survives a later element that reassigns it
`self.item` is a `T`, instantiated here at `String`; it is read before `self.store` replaces it, and the
tuple keeps the original.
```maxon
type Box uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function store(mutates self, replacement T) returns bool where T implements Copyable
		self.item = replacement.clone()
		return true
	end 'store'

	function snapshot(mutates self, replacement T) returns (T, bool) where T implements Copyable
		return (self.item.clone(), self.store(replacement))
	end 'snapshot'

	function current() returns T where T implements Copyable
		return self.item.clone()
	end 'current'
end 'Box'

typealias StringBox = Box with String

function main() returns ExitCode
	var b = StringBox.create("original {40 + 2} padded out long enough for the heap")
	let pair = b.snapshot("replacement {7} padded out long enough for the heap")
	let filler = "filler {1} padded out long enough for the heap"
	print("[{pair.0}] [{pair.1}] [{b.current()}] [{filler}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[original 42 padded out long enough for the heap] [true] [replacement 7 padded out long enough for the heap] [filler 1 padded out long enough for the heap]
```

<!-- test: a-map-literal-key-read-survives-its-value-reassigning-the-field -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### A field read as a map literal's key survives its value reassigning the field
```maxon
type Holder
	export var label as String

	static function create(label String) returns Self
		return Self{label: label}
	end 'create'

	function reset() returns String
		self.label = "replacement {7} padded out long enough for the heap"
		return "second {5} padded out long enough for the heap"
	end 'reset'
end 'Holder'

function main() returns ExitCode
	let x = Holder.create("original {40 + 2} padded out long enough for the heap")
	let m = [x.label: x.reset()]
	let filler = "filler {1} padded out long enough for the heap"
	let found = try m.get("original {40 + 2} padded out long enough for the heap") otherwise "missing"
	print("[{found}] [{x.label}] [{filler}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[second 5 padded out long enough for the heap] [replacement 7 padded out long enough for the heap] [filler 1 padded out long enough for the heap]
```

<!-- test: an-array-push-resolves-its-receiver-after-its-argument-reassigns-the-field -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (docs/DIFFERENCES.md: No two names reach one place in a call) -->
### A call resolves its receiver path after its arguments, so `push` goes to the array an argument installed
`x.reset()` runs first and installs a fresh array in `x.items`; `x.items` is resolved afterwards, so the
pushed text lands in the new array beside the one `reset` put there.
```maxon
typealias StringArray = Array with String

type Holder
	export var items as StringArray

	static function create() returns Self
		let items = StringArray.create(0)
		items.push("original {40 + 2} padded out long enough for the heap")
		return Self{items: items}
	end 'create'

	function reset() returns String
		let fresh = StringArray.create(0)
		fresh.push("replacement {7} padded out long enough for the heap")
		self.items = fresh
		return "pushed {5} padded out long enough for the heap"
	end 'reset'
end 'Holder'

function main() returns ExitCode
	let x = Holder.create()
	x.items.push(x.reset())
	let filler = StringArray.create(0)
	filler.push("filler {1} padded out long enough for the heap")
	filler.push("filler {2} padded out long enough for the heap")
	print("{x.items.count()} [{try x.items.get(0) otherwise "none"}] [{try filler.get(0) otherwise "none"}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 [replacement 7 padded out long enough for the heap] [filler 1 padded out long enough for the heap]
```

<!-- test: a-user-method-called-on-a-field-path-resolves-its-receiver-after-its-argument-replaces-the-field -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (docs/DIFFERENCES.md: No two names reach one place in a call) -->
### … and a method the program declares, called on a field path, goes to the record an argument installed
`x.dropInner()` runs first and replaces `x.inner`; `x.inner` is resolved afterwards, so `rename` is called
on the new `Inner` and the new `x.inner` holds the text it was given.
```maxon
type Inner
	export var name as String

	static function create(name String) returns Self
		return Self{name: name}
	end 'create'

	function rename(text String)
		self.name = text
	end 'rename'
end 'Inner'

type Outer
	export var inner as Inner

	static function create(name String) returns Self
		return Self{inner: Inner.create(name)}
	end 'create'

	function dropInner() returns String
		self.inner = Inner.create("replacement {7} padded out long enough for the heap")
		return "stored {5} padded out long enough for the heap"
	end 'dropInner'
end 'Outer'

function main() returns ExitCode
	let x = Outer.create("original {40 + 2} padded out long enough for the heap")
	x.inner.rename(x.dropInner())
	let filler = Inner.create("filler {1} padded out long enough for the heap")
	let filler2 = Inner.create("filler {2} padded out long enough for the heap")
	print("[{x.inner.name}] [{filler.name}] [{filler2.name}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[stored 5 padded out long enough for the heap] [filler 1 padded out long enough for the heap] [filler 2 padded out long enough for the heap]
```

<!-- test: an-interface-field-read-as-a-struct-literal-field-survives-a-later-field-reassigning-it -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### An interface-typed field read as a struct literal's field survives a later field that reassigns it
```maxon
interface Named
	function name() returns String
end 'Named'

type Tag
	export var text as String

	static function create(text String) returns Self
		return Self{text: text}
	end 'create'
end 'Tag'

extension Tag implements Named
	function name() returns String
		return self.text
	end 'name'
end 'Tag'

type Holder
	var shown as Named
	var note as String

	static function create(text String) returns Self
		return Self{shown: Tag.create(text), note: "unset"}
	end 'create'

	function reset() returns String
		self.shown = Tag.create("replacement {7} padded out long enough for the heap")
		return "second {5} padded out long enough for the heap"
	end 'reset'

	function snapshot() returns Self
		return Self{shown: self.shown, note: self.reset()}
	end 'snapshot'

	function describe() returns String
		return "[{self.shown.name()}] [{self.note}]"
	end 'describe'
end 'Holder'

function main() returns ExitCode
	let x = Holder.create("original {40 + 2} padded out long enough for the heap")
	let copy = x.snapshot()
	let filler = Tag.create("filler {1} padded out long enough for the heap")
	print("{copy.describe()} {x.describe()} [{filler.name()}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[original 42 padded out long enough for the heap] [second 5 padded out long enough for the heap] [replacement 7 padded out long enough for the heap] [unset] [filler 1 padded out long enough for the heap]
```

<!-- test: a-service-send-interface-let-field-read-through-a-var-field-survives-a-later-argument-rebinding-it -->
<!-- skip: language difference: a frozen value has the type `frozen with T`, so arms, assignments and results that join frozen and fresh data have different types, where maxon gives the joined value the read-only side (docs/DIFFERENCES.md: Frozen and fresh data are different types) -->
### An interface-typed `let` field read through a `var` field as a service message's argument survives a later argument that rebinds the `var` field
```maxon
interface Named
	function name() returns String
end 'Named'

type Tag
	let text as String

	static function create(text String) returns Self
		return Self{text: text}
	end 'create'
end 'Tag'

extension Tag implements Named
	function name() returns String
		return self.text
	end 'name'
end 'Tag'

type Inner
	export let shape as Named

	static function create(text String) returns Self
		return Self{shape: Tag.create(text)}
	end 'create'
end 'Inner'

type Holder
	export var inner as frozen with Inner

	static function create(text String) returns Self
		return Self{inner: freeze(Inner.create(text))}
	end 'create'

	function reset() returns String
		self.inner = freeze(Inner.create("replacement {7} padded out long enough for the heap"))
		return "second {5} padded out long enough for the heap"
	end 'reset'
end 'Holder'

service Joiner
	var seen as String

	static function create() returns Self
		return Self{seen: "none"}
	end 'create'

	export function take(first frozen with Named, second String) returns String
		let filler = Tag.create("filler {1} padded out long enough for the heap")
		return "[{first.name()}] [{second}] [{filler.name()}]"
	end 'take'
end 'Joiner'

function main() returns ExitCode
	let h = spawn Joiner.create()
	let x = Holder.create("original {40 + 2} padded out long enough for the heap")
	let text = try await h.take(x.inner.shape, second: x.reset()) otherwise "failed"
	print("{text} [{x.inner.shape.name()}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[original 42 padded out long enough for the heap] [second 5 padded out long enough for the heap] [filler 1 padded out long enough for the heap] [replacement 7 padded out long enough for the heap]
```

<!-- test: a-bound-read-only-interface-field-is-shared-with-a-service-as-its-struct-twin-is -->
<!-- skip: language difference: a frozen value has the type `frozen with T`, so arms, assignments and results that join frozen and fresh data have different types, where maxon gives the joined value the read-only side (docs/DIFFERENCES.md: Frozen and fresh data are different types) -->
### A `let` interface field bound through a `var` root is shared with a service, as the struct-typed twin below is
```maxon
interface Named
	function name() returns String
end 'Named'

type Tag
	let text as String

	static function create(text String) returns Self
		return Self{text: text}
	end 'create'
end 'Tag'

extension Tag implements Named
	function name() returns String
		return self.text
	end 'name'
end 'Tag'

type Inner
	export let shape as Named

	static function create(text String) returns Self
		return Self{shape: Tag.create(text)}
	end 'create'
end 'Inner'

type Holder
	export var inner as frozen with Inner

	static function create(text String) returns Self
		return Self{inner: freeze(Inner.create(text))}
	end 'create'

	function reset() returns String
		self.inner = freeze(Inner.create("replacement {7} padded out long enough for the heap"))
		return "second {5} padded out long enough for the heap"
	end 'reset'
end 'Holder'

service Joiner
	var seen as String

	static function create() returns Self
		return Self{seen: "none"}
	end 'create'

	export function take(first frozen with Named, second String) returns String
		return "[{first.name()}] [{second}]"
	end 'take'
end 'Joiner'

function main() returns ExitCode
	let h = spawn Joiner.create()
	let x = Holder.create("original {40 + 2} padded out long enough for the heap")
	let v = x.inner.shape
	let text = try await h.take(v, second: x.reset()) otherwise "failed"
	print("{text} [{x.inner.shape.name()}]\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[original 42 padded out long enough for the heap] [second 5 padded out long enough for the heap] [replacement 7 padded out long enough for the heap]
```

<!-- test: a-bound-read-only-struct-field-is-shared-with-a-service -->
### … the struct-typed twin
```maxon
type Tag
	let text as String

	static function create(text String) returns Self
		return Self{text: text.clone()}
	end 'create'

	function name() returns String
		return self.text.clone()
	end 'name'
end 'Tag'

type Inner
	export let shape as Tag

	static function create(text String) returns Self
		return Self{shape: Tag.create(text)}
	end 'create'
end 'Inner'

type Holder
	export var inner as frozen with Inner

	static function create(text String) returns Self
		return Self{inner: freeze(Inner.create(text))}
	end 'create'

	function reset(mutates self) returns String
		self.inner = freeze(Inner.create("replacement {7} padded out long enough for the heap"))
		return "second {5} padded out long enough for the heap"
	end 'reset'
end 'Holder'

service Joiner
	var seen as String

	static function create() returns Self
		return Self{seen: "none"}
	end 'create'

	export function take(first frozen with Tag, second String) returns String
		return "[{first.name()}] [{second}]"
	end 'take'
end 'Joiner'

function main() returns ExitCode
	let h = spawn Joiner.create()
	var x = Holder.create("original {40 + 2} padded out long enough for the heap")
	let v = x.inner.shape.clone()
	let text = try await h.take(freeze(v), second: x.reset()) otherwise "failed"
	print("{text} [{x.inner.shape.name()}]\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[original 42 padded out long enough for the heap] [second 5 padded out long enough for the heap] [replacement 7 padded out long enough for the heap]
```

<!-- test: a-merged-tuple-copy-of-a-let-field-is-writable -->
### A trivial tuple read out of a `let` field and copied at a merge is a fresh, writable record
```maxon
typealias Num = int(i64.min to i64.max)

type Pairing
	export let pair as (Num, Num)

	static function create() returns Self
		return Self{pair: (1, 2)}
	end 'create'
end 'Pairing'

function fallback() returns (Num, Num)
	return (7, 8)
end 'fallback'

function pick(p Pairing, c bool) returns Num
	var t = p.pair.clone() if c else fallback()
	t.1 = 99
	return t.1
end 'pick'

function main() returns ExitCode
	let p = Pairing.create()
	let n = pick(p, c: true)
	print("t.1={n} p.1={p.pair.1}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
t.1=99 p.1=2
```

<!-- test: a-let-field-array-through-a-merge-into-a-writing-callee-is-written -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### A `let` field's array handed through a merge to a callee that writes it is written, as the bare read is

```maxon
typealias Count = int(0 to 1000)

typealias CountArray = Array with Count

type Holder
	export let items as CountArray

	static function create() returns Self
		return Self{items: [1]}
	end 'create'
end 'Holder'

function grow(a CountArray)
	a.push(2)
end 'grow'

function main() returns ExitCode
	let h = Holder.create()
	let other = CountArray.create(0)
	let c = h.items.count() == 1
	grow(h.items if c else other)
	print("{h.items.count()}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: a-let-fields-record-merged-into-a-var-is-writable -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### A `let` field's record merged into a `var` is a writable name for it

```maxon
typealias Num = int(i64.min to i64.max)

type Inner
	export var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Inner'

type Outer
	export let inner as Inner

	static function create() returns Self
		return Self{inner: Inner.create(1)}
	end 'create'
end 'Outer'

function fresh() returns Inner
	return Inner.create(7)
end 'fresh'

function main() returns ExitCode
	let h = Outer.create()
	let c = h.inner.n == 1
	let t = h.inner if c else fresh()
	t.n = 5
	print("{h.inner.n}\n")
	return 0
end 'main'
```
```stdout
5
```
```exitcode
0
```

<!-- test: a-let-fields-record-returned-through-a-merge-is-writable-by-the-caller -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### A `let` field's record returned through a merge is writable by the caller

```maxon
typealias Num = int(i64.min to i64.max)

type Inner
	export var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Inner'

type Outer
	export let inner as Inner

	static function create() returns Self
		return Self{inner: Inner.create(1)}
	end 'create'
end 'Outer'

function fresh() returns Inner
	return Inner.create(7)
end 'fresh'

function pick(h Outer, c bool) returns Inner
	return h.inner if c else fresh()
end 'pick'

function main() returns ExitCode
	let h = Outer.create()
	let r = pick(h, c: true)
	r.n = 5
	print("{h.inner.n}\n")
	return 0
end 'main'
```
```stdout
5
```
```exitcode
0
```

<!-- test: a-let-fields-record-held-as-a-struct-literal-field-into-a-var-field-is-accepted -->
### A `let` field's record held across a struct literal and stored into a `var` field is accepted, as the bare store is

```maxon
typealias Num = int(i64.min to i64.max)

type Inner
	export var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Inner'

type Outer
	export let inner as Inner

	static function create() returns Self
		return Self{inner: Inner.create(1)}
	end 'create'
end 'Outer'

function label() returns String
	return "x"
end 'label'

type Pair
	export var first as Inner
	export var label as String

	static function from(h Outer) returns Self
		return Self{first: h.inner.clone(), label: label()}
	end 'from'
end 'Pair'

function main() returns ExitCode
	let h = Outer.create()
	let p = Pair.from(h)
	print("{p.first.n} {h.inner.n}\n")
	return 0
end 'main'
```
```stdout
1 1
```
```exitcode
0
```

<!-- test: a-let-fields-string-merged-into-a-var-is-a-writable-copy -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### A `let` field's `String` merged into a `var` is a copy the `var` may grow
```maxon
type Holder
	export let text as String

	static function create(text String) returns Self
		return Self{text: text}
	end 'create'
end 'Holder'

function fresh() returns String
	return "fresh {7}"
end 'fresh'

function pick(h Holder, c bool) returns String
	return h.text if c else fresh()
end 'pick'

function main() returns ExitCode
	let h = Holder.create("original {42}")
	let c = h.text.byteLength() > 0
	var s = h.text if c else fresh()
	s.append("!")
	var r = pick(h, c: c)
	r.append("?")
	print("{s} {r} {h.text}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
original 42! original 42? original 42
```

<!-- test: let-field-string-rebound-into-a-by-reference-var-may-grow -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### a `let` field's `String` rebound into a by-reference `var` is a copy the `var` may grow
```maxon
type Holder
	export let text as String

	static function create(text String) returns Self
		return Self{text: text}
	end 'create'
end 'Holder'

function replace(mutates s String)
	s = "{s}+"
end 'replace'

function main() returns ExitCode
	let h = Holder.create("original {42}")
	var s = "start {0}"
	replace(s)
	s = h.text
	s.append("!")
	replace(s)
	print("{s} {h.text}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
original 42!+ original 42
```

<!-- test: let-field-string-in-one-arm-of-a-by-reference-var-grown-by-a-callee -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### a `let` field's `String` stored into a by-reference `var` on the LATER arm is a copy a callee may grow
```maxon
type Holder
	export let text as String

	static function create(text String) returns Self
		return Self{text: text}
	end 'create'
end 'Holder'

function grow(mutates s String)
	s.append("+")
end 'grow'

function main() returns ExitCode
	let h = Holder.create("original {42} padded out long enough for the heap")
	let c = h.text.byteLength() == 0
	var s = "start {0}"
	grow(s)
	if c 'fresh'
		s = "fresh {7}"
	end 'fresh' else 'shared'
		s = h.text
	end 'shared'
	grow(s)
	print("{s} | {h.text}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
original 42 padded out long enough for the heap+ | original 42 padded out long enough for the heap
```

<!-- test: let-field-string-in-the-earlier-arm-of-a-by-reference-var-grown-by-a-callee -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### … and on the EARLIER arm, with a clean store after it
```maxon
type Holder
	export let text as String

	static function create(text String) returns Self
		return Self{text: text}
	end 'create'
end 'Holder'

function grow(mutates s String)
	s.append("+")
end 'grow'

function main() returns ExitCode
	let h = Holder.create("original {42} padded out long enough for the heap")
	let c = h.text.byteLength() > 0
	var s = "start {0}"
	grow(s)
	if c 'shared'
		s = h.text
	end 'shared' else 'fresh'
		s = "fresh {7}"
	end 'fresh'
	grow(s)
	print("{s} | {h.text}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
original 42 padded out long enough for the heap+ | original 42 padded out long enough for the heap
```

<!-- test: control-two-fresh-records-merged-into-a-var-then-a-field-bound-survives-the-var-rebinding -->
### control — two fresh records merged into a `var`, a bound field survives the `var` being rebound
```maxon
type Item
	export let text as String

	static function create(text String) returns Self
		return Self{text: text.clone()}
	end 'create'
end 'Item'

type Wrap
	export let item as Item

	static function create(text String) returns Self
		return Self{item: Item.create(text)}
	end 'create'
end 'Wrap'

function main() returns ExitCode
	let probe = Wrap.create("origin")
	let c = probe.item.text.byteLength() == 99
	var w = Wrap.create("other {1} padded out long enough for the heap") if c else Wrap.create("fresh {7} padded out long enough for the heap")
	let e = w.item
	w = Wrap.create("replacement {8} padded out long enough for the heap")
	print("{e.text} {w.item.text}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
fresh 7 padded out long enough for the heap replacement 8 padded out long enough for the heap
```

<!-- test: let-payload-record-into-a-plain-var-then-written -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
### a `let` field's union payload record assigned to a plain `var` in a `match` arm, then written through the `var`
```maxon
typealias Num = int(i64.min to i64.max)

type Point
	export var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Point'

union Slot
	full(point Point)
	empty
end 'Slot'

type Holder
	export let slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(Point.create(1))}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create()
	var q = Point.create(0)
	match h.slot 'slot'
		full(point) then q = point
		empty then q = Point.create(2)
	end 'slot'
	q.n = 9
	match h.slot 'after'
		full(point) then print("{q.n} {point.n}\n")
		empty then print("empty\n")
	end 'after'
	return 0
end 'main'
```
```stdout
9 9
```
```exitcode
0
```

<!-- test: an-array-extension-returning-its-argument-on-a-let-of-read-only-elements-into-a-var-runs -->
`echo` returns `Element`, but what it returns is its argument, a record `main` built, so the `var` that takes
it may write it even though the array's elements are read-only.
```maxon
typealias Num = int(i64.min to i64.max)

type Point
	export var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Point'

extension Array
	function echo(v Element) returns Element where Element implements Copyable
		return v.clone()
	end 'echo'
end 'Array'

typealias Points = Array with Point

function main() returns ExitCode
	let ps = Points.create(0)
	var q = ps.echo(Point.create(2))
	q.n = 9
	print("{q.n}\n")
	return 0
end 'main'
```
```stdout
9
```

<!-- test: a-read-only-list-element-returned-through-a-cursor-into-a-var-then-written-is-refused -->
`pick` hands back an element of a list whose elements are read-only, reached through the list's cursor, so
the binding that takes it may not write it.
```maxon
typealias Num = int(i64.min to i64.max)

type Point
	export var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Point'

typealias Points = List with Point

function pick(ps Points, fallback frozen with Point) returns frozen with Point
	for p in ps 'each'
		return freeze(p.clone())
	end 'each'
	return fallback.clone()
end 'pick'

function main() returns ExitCode
	let ps = Points.create()
	ps.append(freeze(Point.create(1)))
	let q = pick(ps, fallback: freeze(Point.create(2)))
	q.n = 9
	print("{q.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/borrow-liveness/a-read-only-list-element-returned-through-a-cursor-into-a-var-then-written-is-refused.maxon:23:12: the consumes parameter 'value' of '(List with Element).append' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: an-array-extension-element-of-read-only-elements-into-a-var-then-written-is-refused -->
<!-- skip: language difference: a frozen value is a type, frozen with T, and thaw gives a fresh one, where maxon recovers immutability from facts about a value's history, so a value that went through freeze and thaw is not read-only here (docs/DIFFERENCES.md: region capabilities) -->
`head` hands back the array's stored element, and the array's elements are read-only, so the binding
that takes it may not write it, whoever declared the member.
```maxon
typealias Num = int(i64.min to i64.max)

type Point
	export var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Point'

extension Array
	function head() returns Element throws ArrayError
		return try self.get(0)
	end 'head'
end 'Array'

typealias Points = Array with Point

function main() returns ExitCode
	let ps = Points.create(0)
	ps.push(freeze(Point.create(1)))
	let q = try ps.head() otherwise panic("one point")
	q.n = 9
	print("{q.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:24:2: cannot write 'n' through 'q', which is immutable
```

<!-- test: an-array-extension-forwarding-a-stored-element-of-read-only-elements-is-not-written-through -->
<!-- skip: language difference: a frozen value is a type, frozen with T, and thaw gives a fresh one, where maxon recovers immutability from facts about a value's history, so a value that went through freeze and thaw is not read-only here (docs/DIFFERENCES.md: region capabilities) -->
`front` returns what `head` returns, an element of the array whose elements are read-only, so no binding that takes it may write it.
```maxon
typealias Num = int(i64.min to i64.max)

type Point
	export var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Point'

extension Array
	function head() returns Element throws ArrayError
		return try self.get(0)
	end 'head'

	function front() returns Element throws ArrayError
		return try self.head()
	end 'front'
end 'Array'

typealias Points = Array with Point

function main() returns ExitCode
	let ps = Points.create(0)
	ps.push(freeze(Point.create(1)))
	let q = try ps.front() otherwise panic("one point")
	q.n = 9
	print("{q.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:28:2: cannot write 'n' through 'q', which is immutable
```

<!-- test: an-argument-read-out-of-a-union-field-survives-the-callee-overwriting-the-field -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (docs/DIFFERENCES.md: No two names reach one place in a call) -->
`go` hands `use` the union in `slot` together with `self.reset()`, whose store replaces the field. The argument is a
read of the box the field holds, so it is counted: the store frees the old box, and the payload `use` binds out of
its parameter is still the string it read. `reuse` allocates over the freed record before it reads the length, so the
answer is `68064` and not the poisoned bytes the record became.
```maxon
typealias Integer = int(i64.min to i64.max)

union LSlot
	lfilled(s String)
	lempty(n Integer)
end 'LSlot'

type VarHolder
	export var slot as LSlot

	static function create(slot LSlot) returns Self
		return Self{slot: slot}
	end 'create'

	function reset() returns Integer
		slot = LSlot.lempty(1)
		return 1
	end 'reset'

	function go() returns Integer
		return use(slot, k: self.reset())
	end 'go'
end 'VarHolder'

function text(n Integer) returns String
	return "payload {n} built at runtime, long enough to be a real heap allocation"
end 'text'

function reuse(borrowed String) returns Integer
	let refill = "r{borrowed.byteLength()} a fresh allocation of its own, reusing the freed record, yes"
	let again = "q{refill.byteLength()} another allocation of its own, reusing the freed record, ok"
	return (borrowed.byteLength() * 1000 + again.byteLength()) as Integer
end 'reuse'

function use(u LSlot, k Integer) returns Integer
	return match u 'm'
		lfilled(s) gives reuse(s) + k
		lempty(n) gives n
	end 'm'
end 'use'

function main() returns ExitCode
	let vh = VarHolder.create(LSlot.lfilled(text(5)))
	let d = vh.go()
	print("d={d}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
d=68064
```

<!-- test: an-argument-read-out-of-a-struct-field-survives-the-callee-overwriting-the-field -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (docs/DIFFERENCES.md: No two names reach one place in a call) -->
`go` hands `use` the record in `inner` together with `self.reset()`, whose store replaces the field with a record of
its own. The argument is counted, so `use` still reads the label of the record it was handed, and the answer is
`68064`.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export let label as String

	static function create(label String) returns Self
		return Self{label: label}
	end 'create'
end 'Inner'

type Holder
	export var inner as Inner

	static function create(inner Inner) returns Self
		return Self{inner: inner}
	end 'create'

	function reset() returns Integer
		inner = Inner.create("short")
		return 1
	end 'reset'

	function go() returns Integer
		return use(inner, k: self.reset())
	end 'go'
end 'Holder'

function text(n Integer) returns String
	return "payload {n} built at runtime, long enough to be a real heap allocation"
end 'text'

function churn(n Integer) returns Integer
	let a = "r{n} a fresh allocation of its own, reusing the freed record, yes"
	let b = "q{a.byteLength()} another allocation of its own, reusing the freed record, ok"
	return b.byteLength() as Integer
end 'churn'

function use(i Inner, k Integer) returns Integer
	let len = i.label.byteLength() as Integer
	let c = churn(len)
	return len * 1000 + c + k
end 'use'

function main() returns ExitCode
	let h = Holder.create(Inner.create(text(5)))
	let d = h.go()
	print("d={d}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
d=68064
```

<!-- test: an-argument-read-out-of-a-tuple-field-survives-the-callee-overwriting-the-field -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (docs/DIFFERENCES.md: No two names reach one place in a call) -->
`go` hands `use` the tuple in `pair` together with `self.reset()`, whose store replaces the field. The argument is
counted, so `use` still reads the first element of the tuple it was handed, and the answer is `68064`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Pair = (String, Integer)

type Holder
	export var pair as Pair

	static function create(pair Pair) returns Self
		return Self{pair: pair}
	end 'create'

	function reset() returns Integer
		pair = ("short", 1)
		return 1
	end 'reset'

	function go() returns Integer
		return use(pair, k: self.reset())
	end 'go'
end 'Holder'

function text(n Integer) returns String
	return "payload {n} built at runtime, long enough to be a real heap allocation"
end 'text'

function churn(n Integer) returns Integer
	let a = "r{n} a fresh allocation of its own, reusing the freed record, yes"
	let b = "q{a.byteLength()} another allocation of its own, reusing the freed record, ok"
	return b.byteLength() as Integer
end 'churn'

function use(p Pair, k Integer) returns Integer
	let len = p.0.byteLength() as Integer
	let c = churn(len)
	return len * 1000 + c + k
end 'use'

function main() returns ExitCode
	let h = Holder.create((text(5), 2))
	let d = h.go()
	print("d={d}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
d=68064
```

<!-- test: an-argument-read-out-of-a-function-field-survives-the-callee-overwriting-the-field -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (docs/DIFFERENCES.md: No two names reach one place in a call) -->
`go` hands `use` the closure in `op` together with `self.reset()`, whose store replaces the field. The argument is
counted, so the environment holding the captured string outlives the store, and `use` calls the closure it was handed:
the answer is `68064`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Op = function(Integer) returns Integer

type Holder
	export var op as Op

	static function create(op Op) returns Self
		return Self{op: op}
	end 'create'

	function reset() returns Integer
		op = function(n) gives n
		return 1
	end 'reset'

	function go() returns Integer
		return use(op, k: self.reset())
	end 'go'
end 'Holder'

function text(n Integer) returns String
	return "payload {n} built at runtime, long enough to be a real heap allocation"
end 'text'

function churn(n Integer) returns Integer
	let a = "r{n} a fresh allocation of its own, reusing the freed record, yes"
	let b = "q{a.byteLength()} another allocation of its own, reusing the freed record, ok"
	return b.byteLength() as Integer
end 'churn'

function makeOp() returns Op
	let captured = text(5)
	return function(n) gives n + (captured.byteLength() as Integer)
end 'makeOp'

function use(f Op, k Integer) returns Integer
	let c = churn(7)
	return f(0) * 1000 + c + k
end 'use'

function main() returns ExitCode
	let h = Holder.create(makeOp())
	let d = h.go()
	print("d={d}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
d=68064
```

<!-- test: an-argument-read-out-of-an-interface-field-survives-the-callee-overwriting-the-field -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (docs/DIFFERENCES.md: No two names reach one place in a call) -->
`go` hands `use` the value in the interface-typed field `item` together with `self.reset()`, whose store replaces
it. The argument is counted, so `use` still asks the value it was handed for its label, and the answer is `68064`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Labeled
	function label() returns String
end 'Labeled'

type Tag implements Labeled
	export let text as String

	static function create(text String) returns Self
		return Self{text: text}
	end 'create'

	function label() returns String
		return self.text
	end 'label'
end 'Tag'

type Holder
	export var item as Labeled

	static function create(item Labeled) returns Self
		return Self{item: item}
	end 'create'

	function reset() returns Integer
		item = Tag.create("short")
		return 1
	end 'reset'

	function go() returns Integer
		return use(item, k: self.reset())
	end 'go'
end 'Holder'

function text(n Integer) returns String
	return "payload {n} built at runtime, long enough to be a real heap allocation"
end 'text'

function churn(n Integer) returns Integer
	let a = "r{n} a fresh allocation of its own, reusing the freed record, yes"
	let b = "q{a.byteLength()} another allocation of its own, reusing the freed record, ok"
	return b.byteLength() as Integer
end 'churn'

function use(i Labeled, k Integer) returns Integer
	let c = churn(7)
	let len = i.label().byteLength() as Integer
	return len * 1000 + c + k
end 'use'

function main() returns ExitCode
	let h = Holder.create(Tag.create(text(5)))
	let d = h.go()
	print("d={d}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
d=68064
```

<!-- test: an-argument-read-out-of-an-interface-field-survives-its-replacement-by-an-inline-conformer -->
<!-- skip: language difference: a place passed mutates, consumes or sets overlaps nothing else the call or the statement holds, where maxon shares the place by a reference count (docs/DIFFERENCES.md: No two names reach one place in a call) -->
`go` hands `use` the value in the interface-typed field `item` together with `self.reset()`, whose store replaces a
heap `Tag` conformer with a `Plain`, a conformer small enough to pack into one word. What the store writes owns no
heap, and the field is stored as two plain words, but the slot it overwrites held a record: the argument is counted
all the same, so `use` still asks the `Tag` it was handed for its label, and the answer is `68064`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Small = int(0 to 255)

interface Labeled
	function label() returns String
end 'Labeled'

type Tag implements Labeled
	export let text as String

	static function create(text String) returns Self
		return Self{text: text}
	end 'create'

	function label() returns String
		return self.text
	end 'label'
end 'Tag'

type Plain implements Labeled
	export let n as Small

	static function create(n Small) returns Self
		return Self{n: n}
	end 'create'

	function label() returns String
		return "plain"
	end 'label'
end 'Plain'

type Holder
	export var item as Labeled

	static function create(item Labeled) returns Self
		return Self{item: item}
	end 'create'

	function reset() returns Integer
		item = Plain.create(1)
		return 1
	end 'reset'

	function go() returns Integer
		return use(item, k: self.reset())
	end 'go'
end 'Holder'

function text(n Integer) returns String
	return "payload {n} built at runtime, long enough to be a real heap allocation"
end 'text'

function churn(n Integer) returns Integer
	let a = "r{n} a fresh allocation of its own, reusing the freed record, yes"
	let b = "q{a.byteLength()} another allocation of its own, reusing the freed record, ok"
	return b.byteLength() as Integer
end 'churn'

function use(i Labeled, k Integer) returns Integer
	let c = churn(7)
	let len = i.label().byteLength() as Integer
	return len * 1000 + c + k
end 'use'

function main() returns ExitCode
	let h = Holder.create(Tag.create(text(5)))
	let d = h.go()
	print("d={d}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
d=68064
```

<!-- test: error.a-for-over-a-frozen-list-writes-its-element-is-refused -->
<!-- skip: language difference: ownership is refused by another rule (docs/DIFFERENCES.md: A value has one owner) -->
A `for` over a frozen `List` hands out the element records the list holds, so writing one is a write through frozen data.
```maxon
typealias Num = int(i64.min to i64.max)

type Point
	export var n as Num
	export var m as Num

	static function create(n Num) returns Self
		return Self{n: n, m: n}
	end 'create'
end 'Point'

typealias Points = List with Point

function main() returns ExitCode
	let frozen = freeze(Points.create())
	for p in frozen 'each'
		p.n = 9
	end 'each'
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:19:3: cannot write 'n' through 'p', which is immutable
```

<!-- test: error.a-module-let-built-by-a-factory-call-is-refused -->
<!-- skip: language difference: a constant may call a literal factory, and E3220 names what it may call (docs/DIFFERENCES.md: Raw values) -->
### A module `let` whose initializer calls a factory is refused
Module-level data is built by literals only, so no record reachable from a module `let` is ever the result of a call: a function's result is built where it is used.
```maxon
typealias Num = int(i64.min to i64.max)

type Point
	export var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Point'

let Origin = Point.create(1)

function main() returns ExitCode
	print("{Origin.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3220: <fragment>:12:14: the initializer of 'Origin' calls 'Point.create': a module-level or static `let` initializer calls nothing, so write a literal, or build the value where it is used
```

<!-- test: error.a-module-let-array-literal-holding-a-factory-call-is-refused -->
<!-- skip: language difference: a constant may call a literal factory, and E3220 names what it may call (docs/DIFFERENCES.md: Raw values) -->
### A module `let` array literal whose element is a factory call is refused
The literal is not a call, but its element is.
```maxon
typealias Num = int(i64.min to i64.max)

type Point
	export var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Point'

let Origins = [Point.create(1)]

function main() returns ExitCode
	print("{Origins.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3220: <fragment>:12:15: the initializer of 'Origins' calls 'Point.create': a module-level or static `let` initializer calls nothing, so write a literal, or build the value where it is used
```

<!-- test: error.a-view-argument-lends-its-array-to-a-borrowed-result -->
`firstOf` returns a place that lies in the view it was given, and the view sees `b`. `t` holds that place, so `b` cannot be cleared or pushed to while `t` is still read, as it cannot when `t` is bound from a `let` of the view.
```maxon
typealias Names = Array with String

function firstOf(v ArrayView with String) returns borrowed String
	return try v.get(0) otherwise panic("empty")
end 'firstOf'

function main() returns ExitCode
	var b = Names.create(0)
	b.push("world{1}")
	let t = firstOf(b.slice(0, endIndex: 1))
	b.clear()
	b.push("other{2}")
	print("{t}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:12:2: 'b' is lent to 't', which is still used at line 14, so 'b' cannot be changed or moved here; copy what 't' is bound to with '.clone()', or change it after the last use of 't'
```

<!-- test: error.a-borrowed-result-of-a-view-of-a-local-array-cannot-be-returned -->
`bad` returns what `firstOf` lends from `v`, a view of the local array `local`, which ends when `bad` returns. It is refused as returning `local.get(0)` itself is.
```maxon
typealias Names = Array with String

function firstOf(v ArrayView with String) returns borrowed String
	return try v.get(0) otherwise panic("empty")
end 'firstOf'

function bad(a Names) returns borrowed String
	var local = Names.create(0)
	local.push("local{a.count()}")
	let v = local.slice(0, endIndex: 1)
	return firstOf(v)
end 'bad'

function main() returns ExitCode
	var b = Names.create(0)
	b.push("world{1}")
	let t = bad(b)
	print("{t}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/borrow-liveness/error.a-borrowed-result-of-a-view-of-a-local-array-cannot-be-returned.maxon:12:9: 'local' lies in the local 'local', which ends when 'bad' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.a-var-bound-to-a-borrowed-result-is-not-rebound-to-one-lent-from-a-view-of-another-array -->
`t` is bound to what `b.get(0)` lends and holds `b` alone. `firstOf` lends from a view of `c`, which `t` could outlive, so `t` cannot be given it, as it cannot be given `c.get(0)`.
```maxon
typealias Names = Array with String

function firstOf(v ArrayView with String) returns borrowed String
	return try v.get(0) otherwise panic("empty")
end 'firstOf'

function main() returns ExitCode
	var b = Names.create(0)
	b.push("world{1}")
	var c = Names.create(0)
	c.push("cee{1}")
	var t = b.get(0)
	print("{t}\n")
	t = firstOf(c.slice(0, endIndex: 1))
	c.clear()
	c.push("again{2}")
	print("{t}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/borrow-liveness/error.a-var-bound-to-a-borrowed-result-is-not-rebound-to-one-lent-from-a-view-of-another-array.maxon:15:6: 't' holds only what it was bound to lends from, so it cannot be given what 'firstOf' lends from 'c', which it could outlive; bind 't' to a copy with '.clone()', or lend from what 't' holds or from 't' itself
```

<!-- test: error.a-view-of-a-block-local-array-stored-through-a-lent-method-result-is-refused -->
`h.view()` lends the place `h.v` to `setView`, which stores a view of `short` there. `short` dies at the end of the block, and `h` is read after it.
```maxon
typealias Names = Array with String

type Holder
	export var v as ArrayView with String
	export var tag as Count

	static function make(v ArrayView with String) returns Holder
		return Holder{v: v, tag: 1}
	end 'make'

	function view() returns borrowed ArrayView with String
		return v
	end 'view'
end 'Holder'

function setView(mutates v ArrayView with String, to ArrayView with String)
	v = to
end 'setView'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function main() returns ExitCode
	var long = Names.create(0)
	long.push("long{1}")
	var h = Holder.make(long)
	if long.count() > 0 'blk'
		var short = Names.create(0)
		short.push("short{1}")
		setView(h.view(), to: short.slice(0, endIndex: 1))
	end 'blk'
	print("{churn()}\n")
	print("{try h.v.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/borrow-liveness/error.a-view-of-a-block-local-array-stored-through-a-lent-method-result-is-refused.maxon:36:3: this stores a value that borrows 'short' in 'h', which does not borrow it already and could outlive it; declare a new variable with the value, in the scope of 'short'
```

<!-- test: error.a-view-of-a-block-local-array-stored-into-a-field-of-a-lent-place-is-refused -->
`o.inner()` lends the place `o.h`, and a view of `short` is assigned to its field `v`. `short` dies at the end of its block, and `o` is read after it.
```maxon
typealias Names = Array with String

type Holder
	export var v as ArrayView with String

	static function make(v ArrayView with String) returns Holder
		return Holder{v: v}
	end 'make'
end 'Holder'

type Outer
	export var h as Holder

	static function make(consumes h Holder) returns Outer
		return Outer{h: h}
	end 'make'

	function inner() returns borrowed Holder
		return h
	end 'inner'
end 'Outer'

function setView(mutates v ArrayView with String, to ArrayView with String)
	v = to
end 'setView'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function main() returns ExitCode
	var long = Names.create(0)
	long.push("long{1}")
	var o = Outer.make(Holder.make(long))
	if long.count() > 0 'blk'
		var short = Names.create(0)
		short.push("short{1}")
		o.inner().v = short.slice(0, endIndex: 1)
	end 'blk'
	print("{churn()}\n")
	print("{try o.h.v.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: <fragment>:43:3: this stores a value that borrows 'short' in 'o', which does not borrow it already and could outlive it; declare a new variable with the value, in the scope of 'short'
```

<!-- test: error.a-view-of-a-block-local-array-passed-to-be-stored-in-a-field-of-a-lent-place-is-refused -->
`o.inner()` lends the place `o.h`, and `setView` stores a view of `short` in its field `v`. `short` dies at the end of its block, and `o` is read after it.
```maxon
typealias Names = Array with String

type Holder
	export var v as ArrayView with String

	static function make(v ArrayView with String) returns Holder
		return Holder{v: v}
	end 'make'
end 'Holder'

type Outer
	export var h as Holder

	static function make(consumes h Holder) returns Outer
		return Outer{h: h}
	end 'make'

	function inner() returns borrowed Holder
		return h
	end 'inner'
end 'Outer'

function setView(mutates v ArrayView with String, to ArrayView with String)
	v = to
end 'setView'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function main() returns ExitCode
	var long = Names.create(0)
	long.push("long{1}")
	var o = Outer.make(Holder.make(long))
	if long.count() > 0 'blk'
		var short = Names.create(0)
		short.push("short{1}")
		setView(o.inner().v, to: short.slice(0, endIndex: 1))
	end 'blk'
	print("{churn()}\n")
	print("{try o.h.v.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: <fragment>:43:3: this stores a value that borrows 'short' in 'o', which does not borrow it already and could outlive it; declare a new variable with the value, in the scope of 'short'
```

<!-- test: a-view-of-a-borrowed-result-holds-what-the-result-is-lent-from -->
`h.items()` lends `h.names`, and a view of it borrows `h`, which outlives the view, so the view may be bound and read.
```maxon
typealias Names = Array with String

type Shelf
	var names as Names

	static function make() returns Shelf
		var n = Names.create(0)
		n.push("shelf{1}-lives-on-the-heap")
		return Shelf{names: n}
	end 'make'

	function items() returns borrowed Names
		return names
	end 'items'
end 'Shelf'

function main() returns ExitCode
	var h = Shelf.make()
	let v = try h.items().slice(0, endIndex: 1) otherwise panic("short")
	print("{try v.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```stdout
shelf1-lives-on-the-heap
```

<!-- test: error.a-view-of-a-borrowed-result-holds-what-the-result-is-lent-from -->
The view of `h.items()` borrows `h` for its scope, so `wipe(h)` cannot replace `h` while the view lives.
```maxon
typealias Names = Array with String

type Shelf
	var names as Names

	static function make() returns Shelf
		var n = Names.create(0)
		n.push("shelf{1}")
		return Shelf{names: n}
	end 'make'

	function items() returns borrowed Names
		return names
	end 'items'
end 'Shelf'

function wipe(mutates s Shelf) returns String
	s = Shelf.make()
	return "w"
end 'wipe'

function show(v ArrayView with String, w String) returns String
	return "{try v.get(0) otherwise "none"} {w}"
end 'show'

function main() returns ExitCode
	var h = Shelf.make()
	let v = try h.items().slice(0, endIndex: 1) otherwise panic("short")
	_ = wipe(h)
	print("{try v.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/borrow-liveness/error.a-view-of-a-borrowed-result-holds-what-the-result-is-lent-from.maxon:30:11: 'h' is borrowed by 'v', which holds a borrow of it until its scope ends, so 'h' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
```

<!-- test: error.a-view-a-try-falls-back-to-holds-the-fallback-array -->
`v` is a view of `a` on a success and of `fb` on a failure, so it borrows both, and `fb` cannot be replaced while `v` lives, as it cannot when `v` is `fb.slice(0, endIndex: 2)` alone.
```maxon
typealias Names = Array with String

function names(tag String) returns Names
	var n = Names.create(0)
	n.push("{tag}{1}")
	n.push("{tag}{2}")
	return n
end 'names'

function main() returns ExitCode
	let a = names("a")
	var fb = names("f")
	let v = try a.slice(0, endIndex: 5) otherwise (try fb.slice(0, endIndex: 2) otherwise panic("short"))
	fb = names("g")
	print("{try v.get(1) otherwise "none"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/borrow-liveness/error.a-view-a-try-falls-back-to-holds-the-fallback-array.maxon:15:2: 'fb' is borrowed by 'v', which holds a borrow of it until its scope ends, so 'fb' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
```

<!-- test: error.a-view-a-try-falls-back-to-is-not-stored-past-the-fallback-array -->
The view assigned to `out` sees `short` when the slice of `long` fails, and `short` ends with its block while `out` is read after it.
```maxon
typealias Names = Array with String

function names(tag String) returns Names
	var n = Names.create(0)
	n.push("{tag}{1}")
	n.push("{tag}{2}")
	return n
end 'names'

function main() returns ExitCode
	let long = names("l")
	var out = try long.slice(0, endIndex: 2) otherwise panic("short")
	if long.count() > 0 'blk'
		let short = names("s")
		out = try long.slice(0, endIndex: 9) otherwise (try short.slice(0, endIndex: 2) otherwise panic("short"))
	end 'blk'
	print("{try out.get(1) otherwise "none"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/borrow-liveness/error.a-view-a-try-falls-back-to-is-not-stored-past-the-fallback-array.maxon:16:3: this stores a value that borrows 'short' in 'out', which does not borrow it already and could outlive it; declare a new variable with the value, in the scope of 'short'
```

<!-- test: error.a-borrowed-result-of-a-view-a-try-falls-back-to-cannot-be-returned-past-a-local-array -->
`second` lends from the view it is given, which sees the local array `local` when the slice of `a` fails, so `bad` would return a place in `local`.
```maxon
typealias Names = Array with String

function names(tag String) returns Names
	var n = Names.create(0)
	n.push("{tag}{1}")
	n.push("{tag}{2}")
	return n
end 'names'

function second(v ArrayView with String) returns borrowed String
	return try v.get(1) otherwise panic("short")
end 'second'

function bad(a Names) returns borrowed String
	let local = names("l")
	return second(try a.slice(0, endIndex: 5) otherwise (try local.slice(0, endIndex: 2) otherwise panic("short")))
end 'bad'

function main() returns ExitCode
	let a = names("a")
	print("{bad(a)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/borrow-liveness/error.a-borrowed-result-of-a-view-a-try-falls-back-to-cannot-be-returned-past-a-local-array.maxon:17:9: 'local' lies in the local 'local', which ends when 'bad' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.an-async-call-holds-the-array-a-view-it-is-given-falls-back-to -->
The coroutine reads a view that sees `fb` when the slice of `a` fails, so `fb` cannot be replaced before the promise is awaited.
```maxon
typealias Names = Array with String

function names(tag String) returns Names
	var n = Names.create(0)
	n.push("{tag}{1}")
	n.push("{tag}{2}")
	return n
end 'names'

function count2(v ArrayView with String) returns Count
	return v.count()
end 'count2'

function main() returns ExitCode
	let a = names("a")
	var fb = names("f")
	let pr = async count2(try a.slice(0, endIndex: 5) otherwise (try fb.slice(0, endIndex: 2) otherwise panic("short")))
	fb = names("g")
	print("{await pr}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3943: specs/borrow-liveness/error.an-async-call-holds-the-array-a-view-it-is-given-falls-back-to.maxon:19:2: 'fb' is lent to the coroutine of the `async` call at 18:11, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the await, or pass the coroutine a copy
```

<!-- test: a-lent-view-falls-back-to-a-view-a-nested-try-makes -->
`h.view(0)` fails, so `x` is the view of `short` that the nested `try` makes, which lives as long as `short`.
```maxon
typealias Names = Array with String

function names(tag String) returns Names
	var n = Names.create(0)
	n.push("{tag}{1}-lives-on-the-heap")
	n.push("{tag}{2}-lives-on-the-heap")
	return n
end 'names'

type Holder
	var v as ArrayView with String

	static function make(v ArrayView with String) returns Holder
		return Holder{v: v}
	end 'make'

	function view(k Count) returns borrowed ArrayView with String throws ArrayError
		if k == 0 then throw ArrayError.indexOutOfBounds
		return v
	end 'view'
end 'Holder'

function main() returns ExitCode
	let long = names("l")
	let short = names("s")
	let h = Holder.make(long)
	let x = try h.view(0) otherwise (try short.slice(0, endIndex: 2) otherwise panic("short"))
	print("{try x.get(1) otherwise "none"}\n")
	return 0
end 'main'
```
```stdout
s2-lives-on-the-heap
```

<!-- test: a-lent-array-falls-back-to-an-array-a-nested-try-makes -->
`h.find("x")` fails, so `x` is the array that the nested `try` makes, which the enclosing block owns.
```maxon
typealias Names = Array with String

function names(tag String) returns Names
	var n = Names.create(0)
	n.push("{tag}{1}-lives-on-the-heap")
	n.push("{tag}{2}-lives-on-the-heap")
	return n
end 'names'

function made(k Count) returns Names throws ArrayError
	if k == 0 then throw ArrayError.indexOutOfBounds
	return names("m")
end 'made'

type Holder
	var list as Names

	static function make(consumes list Names) returns Holder
		return Holder{list: list}
	end 'make'

	function find(key String) returns borrowed Names throws ArrayError
		if key == "x" then throw ArrayError.indexOutOfBounds
		return list
	end 'find'
end 'Holder'

function main() returns ExitCode
	let h = Holder.make(names("h"))
	let x = try h.find("x") otherwise (try made(1) otherwise panic("short"))
	print("{try x.get(1) otherwise "none"}\n")
	return 0
end 'main'
```
```stdout
m2-lives-on-the-heap
```

<!-- test: error.a-lent-tuple-cannot-give-a-view-of-a-local-array -->
The view in the tuple `pair` returns sees `local`, which ends when `pair` returns.
```maxon
typealias Names = Array with String

function names(tag String) returns Names
	var n = Names.create(0)
	n.push("{tag}{1}")
	n.push("{tag}{2}")
	return n
end 'names'

function pair(a Names) returns borrowed (String, ArrayView with String)
	let local = names("l")
	return (try a.get(0) otherwise panic("e"), try local.slice(0, endIndex: 2) otherwise panic("short"))
end 'pair'

function main() returns ExitCode
	let a = names("a")
	let t = pair(a)
	print("{t.0} {try t.1.get(1) otherwise "none"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/borrow-liveness/error.a-lent-tuple-cannot-give-a-view-of-a-local-array.maxon:13:45: this value borrows 'local', which ends when the function returns, so it cannot be returned: it would outlive what it borrows; make it from a parameter the caller lends, or use it where 'local' lives
```

<!-- test: error.a-generic-borrowed-result-lent-from-a-view-holds-the-array -->
`firstOf` returns a place in what its view sees, for a `T` that is `String` as for `String` itself, so `b` cannot be cleared while `t` is read.
```maxon
typealias Names = Array with String

function firstOf(v ArrayView with T) uses T returns borrowed T
	return try v.get(0) otherwise panic("empty")
end 'firstOf'

function main() returns ExitCode
	var b = Names.create(0)
	b.push("world{1}")
	let t = firstOf(try b.slice(0, endIndex: 1) otherwise panic("short"))
	b.clear()
	b.push("other{2}")
	print("{t}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/borrow-liveness/error.a-generic-borrowed-result-lent-from-a-view-holds-the-array.maxon:12:2: 'b' is lent to 't', which is still used at line 14, so 'b' cannot be changed or moved here; copy what 't' is bound to with '.clone()', or change it after the last use of 't'
```

<!-- test: error.a-for-over-a-view-of-a-borrowed-result-holds-what-the-result-is-lent-from -->
The loop walks a view of what `h.list()` lends, which lies in `h`, so the body cannot replace `h.names`.
```maxon
typealias Names = Array with String

type Holder
	var names as Names

	static function make(consumes names Names) returns Holder
		return Holder{names: names}
	end 'make'

	function list() returns borrowed Names
		return names
	end 'list'

	function reset(mutates self)
		names = Names.create(0)
		names.push("z{9}")
	end 'reset'
end 'Holder'

function main() returns ExitCode
	var n = Names.create(0)
	n.push("a{1}")
	n.push("b{2}")
	var h = Holder.make(n)
	for s in try h.list().slice(0, endIndex: 2) otherwise panic("short") 'l'
		h.reset()
		print("{s}\n")
	end 'l'
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/borrow-liveness/error.a-for-over-a-view-of-a-borrowed-result-holds-what-the-result-is-lent-from.maxon:27:3: 'h' is borrowed by the view this loop walks, which holds a borrow of it until its scope ends, so 'h' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
```

<!-- test: error.an-async-call-holds-what-a-view-of-a-borrowed-result-it-is-given-is-lent-from -->
The coroutine reads a view of what `h.list()` lends, which lies in `h`, so `h` cannot be changed before the promise is awaited.
```maxon
typealias Names = Array with String

type Holder
	var names as Names

	static function make(consumes names Names) returns Holder
		return Holder{names: names}
	end 'make'

	function list() returns borrowed Names
		return names
	end 'list'

	function reset(mutates self)
		names = Names.create(0)
		names.push("z{9}")
	end 'reset'
end 'Holder'

function count2(v ArrayView with String) returns Count
	return v.count()
end 'count2'

function main() returns ExitCode
	var n = Names.create(0)
	n.push("a{1}")
	n.push("b{2}")
	var h = Holder.make(n)
	let pr = async count2(try h.list().slice(0, endIndex: 2) otherwise panic("short"))
	h.reset()
	print("{await pr}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3943: specs/borrow-liveness/error.an-async-call-holds-what-a-view-of-a-borrowed-result-it-is-given-is-lent-from.maxon:31:2: 'h' is lent to the coroutine of the `async` call at 30:11, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the await, or pass the coroutine a copy
```

<!-- test: error.a-lent-try-cannot-return-a-local-array-it-falls-back-to -->
`pick` returns the place `h.find("x")` lends on a success and `local` on a failure, and `local` ends when `pick` returns.
```maxon
typealias Names = Array with String

function names(tag String) returns Names
	var n = Names.create(0)
	n.push("{tag}{1}")
	n.push("{tag}{2}")
	return n
end 'names'

type Holder
	var list as Names

	static function make(consumes list Names) returns Holder
		return Holder{list: list}
	end 'make'

	function find(key String) returns borrowed Names throws ArrayError
		if key == "x" then throw ArrayError.indexOutOfBounds
		return list
	end 'find'
end 'Holder'

function pick(h Holder) returns borrowed Names
	let local = names("l")
	return try h.find("x") otherwise local
end 'pick'

function main() returns ExitCode
	let h = Holder.make(names("h"))
	print("{try pick(h).get(1) otherwise "none"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/borrow-liveness/error.a-lent-try-cannot-return-a-local-array-it-falls-back-to.maxon:26:35: 'local' lies in the local 'local', which ends when 'pick' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.a-lent-view-holds-the-array-a-view-it-falls-back-to-sees -->
`x` is the view `h.view(0)` lends, or on a failure the view of `short` that the nested `try` makes, so `short` cannot be replaced while `x` lives.
```maxon
typealias Names = Array with String

function names(tag String) returns Names
	var n = Names.create(0)
	n.push("{tag}{1}")
	n.push("{tag}{2}")
	return n
end 'names'

type Holder
	var v as ArrayView with String

	static function make(v ArrayView with String) returns Holder
		return Holder{v: v}
	end 'make'

	function view(k Count) returns borrowed ArrayView with String throws ArrayError
		if k == 0 then throw ArrayError.indexOutOfBounds
		return v
	end 'view'
end 'Holder'

function main() returns ExitCode
	let long = names("l")
	var short = names("s")
	let h = Holder.make(long)
	let x = try h.view(0) otherwise (try short.slice(0, endIndex: 2) otherwise panic("short"))
	short = names("t")
	print("{try x.get(1) otherwise "none"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/borrow-liveness/error.a-lent-view-holds-the-array-a-view-it-falls-back-to-sees.maxon:29:2: 'short' is borrowed by 'x', which holds a borrow of it until its scope ends, so 'short' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
```

<!-- test: a-lent-array-falls-back-to-the-place-a-nested-lent-try-lends -->
A fallback that is itself a lent `try` is a place, lent as it stands: `x` is `fb`, where both calls fail, and `y` is the array of `g`.
```maxon
typealias Names = Array with String

function names(tag String) returns Names
	var n = Names.create(0)
	n.push("{tag}{1}-lives-on-the-heap")
	n.push("{tag}{2}-lives-on-the-heap")
	return n
end 'names'

type Holder
	var list as Names

	static function make(consumes list Names) returns Holder
		return Holder{list: list}
	end 'make'

	function find(key String) returns borrowed Names throws ArrayError
		if key == "x" then throw ArrayError.indexOutOfBounds
		return list
	end 'find'
end 'Holder'

function main() returns ExitCode
	let h = Holder.make(names("h"))
	let g = Holder.make(names("g"))
	let fb = names("f")
	let x = try h.find("x") otherwise (try g.find("x") otherwise fb)
	print("{try x.get(1) otherwise "none"}\n")
	let y = try h.find("x") otherwise (try g.find("y") otherwise fb)
	print("{try y.get(1) otherwise "none"}\n")
	return 0
end 'main'
```
```stdout
f2-lives-on-the-heap
g2-lives-on-the-heap
```

<!-- test: a-lent-try-in-a-while-condition-drops-its-fallback-on-every-pass -->
The condition makes a fallback on each pass that `a.get(i)` fails, and each ends with that evaluation of the condition, so none is left when the loop ends.
```maxon
typealias Names = Array with String

function main() returns ExitCode
	var a = Names.create(0)
	a.push("a{1}-lives-on-the-heap")
	var i = 0 as Count
	while (try a.get(i) otherwise "a fallback long enough to be on the heap {i}").byteLength() > 0 and i < 4 'w'
		i = i + 1
	end 'w'
	print("{i}\n")
	return 0
end 'main'
```
```stdout
4
```
```exitcode
0
```

<!-- test: a-lent-try-in-an-inner-while-condition-drops-its-fallback-on-every-pass -->
The inner loop's condition is evaluated several times in one pass of the outer loop's body, and each fallback it makes ends with that evaluation.
```maxon
typealias Names = Array with String

function main() returns ExitCode
	var a = Names.create(0)
	a.push("x-lives-on-the-heap")
	var j = 0 as Count
	while j < 3 'outer'
		while (try a.get(j) otherwise "an inner fallback long enough to be on the heap {j}").byteLength() > 0 and j < 3 'inner'
			j = j + 1
		end 'inner'
	end 'outer'
	print("{j}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: error.a-view-of-what-a-lent-try-falls-back-to-in-a-value-the-statement-makes-is-refused -->
The fallback `Holder.make("u").names` is a field of a value the statement makes and drops at its end, so `v`, a view of what the try lends, would outlive it, as it would were the value the receiver of `find`.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}")
		n.push("{tag}{2}")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 4 or key == 6 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'

end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function main() returns ExitCode
	let h = Holder.make("h")
	let v = try (try h.find(0) otherwise Holder.make("u").names).slice(0, endIndex: 1) otherwise panic("s")
	print("{churn()} {try v.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: <fragment>:32:10: 'v' holds a borrow of a value that ends with this statement, or of one the compiler cannot follow here; bind what it borrows to a variable first, and make the value from that variable
```

<!-- test: error.a-view-of-what-a-nested-lent-try-falls-back-to-in-a-value-the-statement-makes-is-refused -->
The nested try lends from `Holder.make("u")`, a value the statement makes and drops at its end, so `v`, a view of what the outer try lends, would outlive it.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}")
		n.push("{tag}{2}")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 4 or key == 6 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'

end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function main() returns ExitCode
	let h = Holder.make("h")
	let v = try (try h.find(0) otherwise (try Holder.make("u").find(1) otherwise panic("u"))).slice(0, endIndex: 1) otherwise panic("s")
	print("{churn()} {try v.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: <fragment>:32:10: 'v' holds a borrow of a value that ends with this statement, or of one the compiler cannot follow here; bind what it borrows to a variable first, and make the value from that variable
```

<!-- test: error.a-record-is-not-made-from-a-view-of-what-a-lent-try-falls-back-to-in-a-value-the-statement-makes -->
`w` keeps a view of the fallback `Holder.make("u").names`, which the statement drops at its end.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}")
		n.push("{tag}{2}")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 4 or key == 6 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'

end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

type Wrap
	export var v as ArrayView with String

	static function make(v ArrayView with String) returns Wrap
		return Wrap{v: v}
	end 'make'
end 'Wrap'

function main() returns ExitCode
	let h = Holder.make("h")
	let w = Wrap.make(try (try h.find(0) otherwise Holder.make("u").names).slice(0, endIndex: 1) otherwise panic("s"))
	print("{churn()} {try w.v.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: <fragment>:40:15: 'w' holds a borrow of a value that ends with this statement, or of one the compiler cannot follow here; bind what it borrows to a variable first, and make the value from that variable
```

<!-- test: error.an-async-call-is-not-given-a-view-of-what-a-lent-try-falls-back-to-in-a-value-the-statement-makes -->
The coroutine reads the view until `p` is awaited, and the fallback it may see is a field of a value the statement drops at its end.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}")
		n.push("{tag}{2}")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 4 or key == 6 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'

end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function later(v ArrayView with String) returns String
	_ = File.exists(FilePath from "noyield.txt")
	return (try v.get(0) otherwise "none").clone()
end 'later'

function main() returns ExitCode
	let h = Holder.make("h")
	let p = async later(try (try h.find(0) otherwise Holder.make("u").names).slice(0, endIndex: 1) otherwise panic("s"))
	print("{churn()} {await p}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: <fragment>:37:22: the coroutine of this `async` call reads this argument until the promise is awaited, and it holds a borrow of a value that ends with this statement, or of one the compiler cannot follow here; bind what it borrows to a variable first, and make the argument from that variable
```

<!-- test: error.a-lent-try-holds-the-owner-a-nested-lent-try-lends-from -->
`x` is the array of `h`, of `g` or of the made fallback, so `g` cannot be changed while `x` is read.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}")
		n.push("{tag}{2}")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 4 or key == 6 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'

	function reset(mutates self)
		names = Names.create(0)
		names.push("z{9}")
	end 'reset'
end 'Holder'

function makeNames(tag Step) returns Names
	var n = Names.create(0)
	n.push("m{tag}")
	n.push("n{tag}")
	return n
end 'makeNames'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function main() returns ExitCode
	let h = Holder.make("h")
	var g = Holder.make("g")
	let x = try h.find(0) otherwise (try g.find(1) otherwise makeNames(3))
	g.reset()
	print("{churn()} {try x.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/borrow-liveness/error.a-lent-try-holds-the-owner-a-nested-lent-try-lends-from.maxon:45:2: 'g' is lent to 'x', which is still used at line 46, so 'g' cannot be changed or moved here; change it after the last use of 'x', or copy what 'x' is bound to with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-lent-try-cannot-return-an-array-a-nested-lent-try-falls-back-to-making -->
Where both calls fail, `pick` would return the array `makeNames` made, which nothing owns once it returns.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}")
		n.push("{tag}{2}")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 4 or key == 6 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'

end 'Holder'

function makeNames(tag Step) returns Names
	var n = Names.create(0)
	n.push("m{tag}")
	n.push("n{tag}")
	return n
end 'makeNames'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function pick(h Holder, g Holder, k Step) returns borrowed Names
	return try h.find(k) otherwise (try g.find(k) otherwise makeNames(k))
end 'pick'

function main() returns ExitCode
	let h = Holder.make("h")
	let g = Holder.make("g")
	let x = pick(h, g: g, k: 0)
	print("{churn()} {try x.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: <fragment>:38:58: 'pick' returns a borrowed place, and this is a value made here, which nothing owns once it returns; return a parameter, or a field or an element of one, or declare 'returns T' to give a value
```

<!-- test: error.a-lent-view-holds-both-arrays-of-a-conditional-it-falls-back-to -->
The innermost fallback is a view of `b` or of `c`, so `x` holds both, and `b` cannot be changed while `x` is read.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

function makeNames(tag Step) returns Names
	var n = Names.create(0)
	n.push("m{tag}")
	n.push("n{tag}")
	return n
end 'makeNames'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

type Wrap
	export var v as ArrayView with String

	static function make(v ArrayView with String) returns Wrap
		return Wrap{v: v}
	end 'make'

	function view(k Step) returns borrowed ArrayView with String throws ArrayError
		if k == 0 then throw ArrayError.indexOutOfBounds
		return v
	end 'view'
end 'Wrap'

function main() returns ExitCode
	let long = makeNames(1)
	let w = Wrap.make(long)
	var b = makeNames(2)
	let c = makeNames(3)
	let flag = long.count() > 1
	let x = try w.view(0) otherwise (try w.view(0) otherwise ((try b.slice(0, endIndex: 1) otherwise panic("b")) if flag else (try c.slice(0, endIndex: 1) otherwise panic("c"))))
	b.clear()
	b.push("q{1}")
	print("{churn()} {try x.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:40:2: 'b' is borrowed by 'x', which holds a borrow of it until its scope ends, so 'b' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
error E3186: <fragment>:41:2: 'b' is borrowed by 'x', which holds a borrow of it until its scope ends, so 'b' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
```

<!-- test: error.a-lent-view-cannot-fall-back-to-a-view-of-an-array-the-statement-makes -->
The fallback views the array `makeNames(4)` makes, which the statement drops at its end, so `x` would outlive it.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

function makeNames(tag Step) returns Names
	var n = Names.create(0)
	n.push("m{tag}")
	n.push("n{tag}")
	return n
end 'makeNames'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

type Wrap
	export var v as ArrayView with String

	static function make(v ArrayView with String) returns Wrap
		return Wrap{v: v}
	end 'make'

	function view(k Step) returns borrowed ArrayView with String throws ArrayError
		if k == 0 then throw ArrayError.indexOutOfBounds
		return v
	end 'view'
end 'Wrap'

function main() returns ExitCode
	let long = makeNames(1)
	let w = Wrap.make(long)
	let x = try w.view(0) otherwise (try makeNames(4).slice(0, endIndex: 1) otherwise panic("s"))
	print("{churn()} {try x.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: <fragment>:36:10: 'x' holds a borrow of a value that ends with this statement, or of one the compiler cannot follow here; bind what it borrows to a variable first, and make the value from that variable
```

<!-- test: error.an-async-call-holds-the-array-a-nested-lent-view-falls-back-to -->
The coroutine reads the view, which may be one of `b`, until `p` is awaited, so `b` cannot be changed before.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

function makeNames(tag Step) returns Names
	var n = Names.create(0)
	n.push("m{tag}")
	n.push("n{tag}")
	return n
end 'makeNames'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

type Wrap
	export var v as ArrayView with String

	static function make(v ArrayView with String) returns Wrap
		return Wrap{v: v}
	end 'make'

	function view(k Step) returns borrowed ArrayView with String throws ArrayError
		if k == 0 then throw ArrayError.indexOutOfBounds
		return v
	end 'view'
end 'Wrap'

function later(v ArrayView with String) returns String
	_ = File.exists(FilePath from "noyield.txt")
	return (try v.get(0) otherwise "none").clone()
end 'later'

function main() returns ExitCode
	let long = makeNames(1)
	let w = Wrap.make(long)
	var b = makeNames(2)
	let p = async later(try w.view(0) otherwise (try w.view(0) otherwise (try b.slice(0, endIndex: 1) otherwise panic("s"))))
	b.clear()
	b.push("q{1}")
	print("{churn()} {await p}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3943: <fragment>:43:2: 'b' is lent to the coroutine of the `async` call at 42:10, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the await, or pass the coroutine a copy
```

<!-- test: a-lent-try-falls-back-through-two-lent-tries-in-a-loop -->
Each pass binds `z` to the array of `h`, of `g` or of a fallback made on that pass, which ends with the pass.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}-lives-on-the-heap")
		n.push("{tag}{2}-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 4 or key == 6 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'

end 'Holder'

function makeNames(tag Step) returns Names
	var n = Names.create(0)
	n.push("m{tag}-lives-on-the-heap")
	n.push("n{tag}-lives-on-the-heap")
	return n
end 'makeNames'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function main() returns ExitCode
	let h = Holder.make("h")
	let g = Holder.make("g")
	let x = try h.find(0) otherwise (try g.find(0) otherwise makeNames(3))
	print("{churn()} {try x.get(0) otherwise "none"}\n")
	let y = try h.find(0) otherwise (try g.find(1) otherwise makeNames(4))
	print("{try y.get(0) otherwise "none"}\n")
	for i in 0 upto 4 'l'
		let k = i as Step
		let z = try h.find(k) otherwise (try g.find(k) otherwise (try h.find(k) otherwise makeNames(k)))
		print("{try z.get(1) otherwise "none"} {churn()}\n")
	end 'l'
	return 0
end 'main'
```
```stdout
50 m3-lives-on-the-heap
g1-lives-on-the-heap
n0-lives-on-the-heap 50
h2-lives-on-the-heap 50
n2-lives-on-the-heap 50
h2-lives-on-the-heap 50
```

<!-- test: a-lent-try-in-a-condition-drops-its-fallback-on-every-way-out -->
A condition's fallback ends with that evaluation of the condition, however it is left: a failure passed on, a `return` or a `break` from a handler, a loop that never runs, and an `and` or an `or` that does not evaluate it.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}-lives-on-the-heap")
		n.push("{tag}{2}-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 4 or key == 6 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'

end 'Holder'

function makeNames(tag Step) returns Names
	var n = Names.create(0)
	n.push("m{tag}-lives-on-the-heap")
	n.push("n{tag}-lives-on-the-heap")
	return n
end 'makeNames'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function lim(k Step) returns Count throws ArrayError
	if k == 3 then throw ArrayError.indexOutOfBounds
	return 1
end 'lim'

function walk(h Holder, g Holder) returns Count throws ArrayError
	var i = 0 as Step
	while (try h.find(i) otherwise (try g.find(i) otherwise makeNames(i))).count() > try lim(i) 'l'
		i = try i + 1 otherwise panic("i")
	end 'l'
	return 0
end 'walk'

function walkBack(h Holder, g Holder) returns Count
	var i = 0 as Step
	while (try h.find(i) otherwise (try g.find(i) otherwise makeNames(i))).count() > (try lim(i) otherwise return 7) 'l'
		i = try i + 1 otherwise panic("i")
	end 'l'
	return 0
end 'walkBack'

function walkBreak(h Holder) returns Step
	var i = 0 as Step
	while i < 9 'l'
		if (try h.find(i) otherwise makeNames(i)).count() > (try lim(i) otherwise break) 'in'
			i = i + 1
			continue
		end 'in'
		i = i + 1
	end 'l'
	return i
end 'walkBreak'

function main() returns ExitCode
	let h = Holder.make("h")
	let g = Holder.make("g")
	let w = try walk(h, g: g) otherwise 5
	print("{w} {walkBack(h, g: g)} {walkBreak(h)} {churn()}\n")
	var j = 9 as Step
	while (try h.find(j) otherwise makeNames(j)).count() > 5 'never'
		j = 1
	end 'never'
	var flag = false
	for i in 0 upto 4 'f'
		let k = i as Step
		if flag and (try h.find(k) otherwise makeNames(k)).count() > 1 'a'
			print("and {k}\n")
		end 'a'
		if flag or (try h.find(k) otherwise makeNames(k)).count() > 5 'o'
			print("or {k}\n")
		end 'o'
		flag = not flag
	end 'f'
	return 0
end 'main'
```
```stdout
5 7 3 50
and 1
or 1
and 3
or 3
```

<!-- test: a-nested-lent-try-lends-from-a-value-the-statement-makes-for-the-statement -->
A nested try lends from `Holder.make("u")`, which lives to the end of the statement that reads it, in a call, an interpolation and a while condition.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}-lives-on-the-heap")
		n.push("{tag}{2}-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 4 or key == 6 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'

end 'Holder'

function makeNames(tag Step) returns Names
	var n = Names.create(0)
	n.push("m{tag}-lives-on-the-heap")
	n.push("n{tag}-lives-on-the-heap")
	return n
end 'makeNames'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function firstOf(n Names) returns String
	return (try n.get(0) otherwise "none").clone()
end 'firstOf'

function main() returns ExitCode
	let h = Holder.make("h")
	let b = makeNames(2)
	print("{firstOf(try h.find(0) otherwise (try Holder.make("u").find(1) otherwise b))} {churn()}\n")
	print("{(try h.find(0) otherwise (try Holder.make("u").find(0) otherwise makeNames(3))).count()}\n")
	var i = 0 as Step
	while firstOf(try h.find(0) otherwise (try Holder.make("u").find(i) otherwise makeNames(i))).byteLength() > 1 and i < 5 'l'
		print("{firstOf(try h.find(0) otherwise (try Holder.make("u").find(i) otherwise makeNames(i)))} {churn()}\n")
		i = i + 1
	end 'l'
	return 0
end 'main'
```
```stdout
u1-lives-on-the-heap 50
2
m0-lives-on-the-heap 50
u1-lives-on-the-heap 50
m2-lives-on-the-heap 50
u1-lives-on-the-heap 50
m4-lives-on-the-heap 50
```

<!-- test: a-var-given-a-place-a-fallback-lends-from-a-value-it-makes-keeps-that-value -->
`x` is given the array of `Holder.make("u{k}")` where `find` fails, and that value lives as long as `x` does, past the loop.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}-lives-on-the-heap")
		n.push("{tag}{2}-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 4 or key == 6 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'

end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	for i in 0 upto 3 'l'
		let k = i as Step
		if k > 0 'b'
			x = try h.find(k) otherwise (try Holder.make("u{k}").find(1) otherwise panic("u"))
		end 'b'
		print("{churn()} {try x.get(0) otherwise "none"}\n")
	end 'l'
	print("{churn()} {try x.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```stdout
50 h1-lives-on-the-heap
50 h1-lives-on-the-heap
50 u21-lives-on-the-heap
50 u21-lives-on-the-heap
```

<!-- test: error.a-function-cannot-return-a-field-of-what-a-lent-try-falls-back-to-making -->
`pick` returns the field `names` of what the try gives, which on a failure is the value `Holder.make("u")`, made in `pick` and dropped when it returns.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}")
		n.push("{tag}{2}")
		return Holder{names: n}
	end 'make'
end 'Holder'

type Box
	export var h as Holder

	static function make(consumes h Holder) returns Box
		return Box{h: h}
	end 'make'

	function holder(key Step) returns borrowed Holder throws ArrayError
		if key == 0 then throw ArrayError.indexOutOfBounds
		return h
	end 'holder'
end 'Box'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function pick(b Box) returns borrowed Names
	return (try b.holder(0) otherwise Holder.make("u")).names
end 'pick'

function main() returns ExitCode
	let b = Box.make(Holder.make("b"))
	let v = pick(b)
	print("{churn()} {try v.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/borrow-liveness/error.a-function-cannot-return-a-field-of-what-a-lent-try-falls-back-to-making.maxon:38:43: 'pick' returns a borrowed place, and this is a value made here, which nothing owns once it returns; return a parameter, or a field or an element of one, or declare 'returns T' to give a value
```

<!-- test: error.a-function-cannot-return-a-field-of-a-local-a-lent-try-falls-back-to -->
`pick` returns the field `names` of what the try gives, which on a failure is the local `g`, which ends when `pick` returns.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}")
		n.push("{tag}{2}")
		return Holder{names: n}
	end 'make'
end 'Holder'

type Box
	export var h as Holder

	static function make(consumes h Holder) returns Box
		return Box{h: h}
	end 'make'

	function holder(key Step) returns borrowed Holder throws ArrayError
		if key == 0 then throw ArrayError.indexOutOfBounds
		return h
	end 'holder'
end 'Box'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function pick(b Box) returns borrowed Names
	let g = Holder.make("g")
	return (try b.holder(0) otherwise g).names
end 'pick'

function main() returns ExitCode
	let b = Box.make(Holder.make("b"))
	let v = pick(b)
	print("{churn()} {try v.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/borrow-liveness/error.a-function-cannot-return-a-field-of-a-local-a-lent-try-falls-back-to.maxon:39:36: 'g' lies in the local 'g', which ends when 'pick' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.a-view-of-a-field-of-a-lent-try-that-falls-back-to-a-part-of-a-value-the-statement-makes-is-refused -->
On a failure the try gives `Box.make(Holder.make("u")).h`, a part of a value the statement makes and drops at its end, so `v`, a view of its field `names`, would outlive it.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}")
		n.push("{tag}{2}")
		return Holder{names: n}
	end 'make'
end 'Holder'

type Box
	export var h as Holder

	static function make(consumes h Holder) returns Box
		return Box{h: h}
	end 'make'

	function holder(key Step) returns borrowed Holder throws ArrayError
		if key == 0 then throw ArrayError.indexOutOfBounds
		return h
	end 'holder'
end 'Box'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function main() returns ExitCode
	let b = Box.make(Holder.make("b"))
	let v = try (try b.holder(0) otherwise Box.make(Holder.make("u")).h).names.slice(0, endIndex: 1) otherwise panic("s")
	print("{churn()} {try v.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/borrow-liveness/error.a-view-of-a-field-of-a-lent-try-that-falls-back-to-a-part-of-a-value-the-statement-makes-is-refused.maxon:39:10: 'v' holds a borrow of a value that ends with this statement, or of one the compiler cannot follow here; bind what it borrows to a variable first, and make the value from that variable
```

<!-- test: error.a-field-of-a-lent-try-holds-the-local-it-falls-back-to-beside-a-mutates-argument -->
The first argument is the field `names` of `b`'s holder or of `g`, so passing `g` to be changed beside it reaches one place through two names.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}")
		n.push("{tag}{2}")
		return Holder{names: n}
	end 'make'

	function reset(mutates self)
		names = Names.create(0)
		names.push("z{9}")
	end 'reset'
end 'Holder'

type Box
	export var h as Holder

	static function make(consumes h Holder) returns Box
		return Box{h: h}
	end 'make'

	function holder(key Step) returns borrowed Holder throws ArrayError
		if key == 0 then throw ArrayError.indexOutOfBounds
		return h
	end 'holder'
end 'Box'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function useBoth(n Names, mutates h Holder) returns String
	h.reset()
	return "{churn()} {try n.get(0) otherwise "none"}"
end 'useBoth'

function main() returns ExitCode
	let b = Box.make(Holder.make("b"))
	var g = Holder.make("g")
	print("{useBoth((try b.holder(0) otherwise g).names, h: g)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/borrow-liveness/error.a-field-of-a-lent-try-holds-the-local-it-falls-back-to-beside-a-mutates-argument.maxon:50:58: 'g' and 'g' overlap, and 'g' is passed mutates, so the callee would reach one place through two names; pass separate values, or pass a copy of the borrowed one: 'g.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-borrowed-result-of-a-view-of-what-a-lent-try-falls-back-to-lives-as-long-as-the-binding -->
The view that `firstOf` is lent sees the fallback `Holder.make("u").names`, a value the statement makes; a binding to a borrowed result keeps every value its statement makes for as long as it lives, as `t`, lent the fallback without a view, is kept, so `s` and `r` read what the fallback holds.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}-lives-on-the-heap")
		n.push("{tag}{2}-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 4 or key == 6 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'

end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function firstOf(v ArrayView with String) returns borrowed String
	return try v.get(0) otherwise panic("empty")
end 'firstOf'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function main() returns ExitCode
	let h = Holder.make("h")
	let s = firstOf(try (try h.find(0) otherwise Holder.make("u").names).slice(0, endIndex: 1) otherwise panic("s"))
	let t = firstName(try h.find(0) otherwise Holder.make("v").names)
	print("{churn()} {s} {t}\n")
	var r = firstOf(try (try h.find(1) otherwise panic("r")).slice(0, endIndex: 1) otherwise panic("s"))
	for i in 0 upto 5 'l'
		r = firstOf(try (try h.find(i) otherwise Holder.make("w{i}").names).slice(0, endIndex: 1) otherwise panic("s"))
		print("{churn()} {r}\n")
	end 'l'
	print("{churn()} {r}\n")
	return 0
end 'main'
```
```stdout
50 u1-lives-on-the-heap v1-lives-on-the-heap
50 w01-lives-on-the-heap
50 h1-lives-on-the-heap
50 w21-lives-on-the-heap
50 h1-lives-on-the-heap
50 w41-lives-on-the-heap
50 w41-lives-on-the-heap
```

<!-- test: a-tuple-a-lent-try-gives-is-taken-apart-into-borrows-of-what-it-lends -->
A destructuring of a tuple that a lent try gives binds each element as a borrow of the place the try lends, or of the fallback it holds, which lives as long as the names: so `a`, `b`, `f` and `g` read what `tw` and the fallback hold.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function makeNames(tag Step) returns Names
	var n = Names.create(0)
	n.push("m{tag}-lives-on-the-heap")
	n.push("n{tag}-lives-on-the-heap")
	return n
end 'makeNames'

type Twin
	export var p as (Names, String)

	static function make(tag Step) returns Twin
		return Twin{p: (makeNames(tag), "t{tag}-lives-on-the-heap")}
	end 'make'

	function pair(k Step) returns borrowed (Names, String) throws ArrayError
		if k == 0 then throw ArrayError.indexOutOfBounds
		return p
	end 'pair'
end 'Twin'

function main() returns ExitCode
	let tw = Twin.make(1)
	let (a, b) = try tw.pair(1) otherwise panic("ab")
	print("{churn()} {try a.get(0) otherwise "none"} {b}\n")
	for i in 0 upto 3 'l'
		let (f, g) = try tw.pair(i) otherwise (makeNames(9), "u{i}-lives-on-the-heap")
		print("{churn()} {try f.get(0) otherwise "none"} {g}\n")
	end 'l'
	return 0
end 'main'
```
```stdout
50 m1-lives-on-the-heap t1-lives-on-the-heap
50 m9-lives-on-the-heap u0-lives-on-the-heap
50 m1-lives-on-the-heap t1-lives-on-the-heap
50 m1-lives-on-the-heap t1-lives-on-the-heap
```

<!-- test: a-tuple-lent-from-a-temporary-is-named-by-the-names-it-is-taken-apart-into -->
The tuple that `pair` lends lies in `Twin.make(3)`, which ends with the statement, so its elements cannot be bound to it; the message names the tuple by the names it is taken apart into.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

function makeNames(tag Step) returns Names
	var n = Names.create(0)
	n.push("m{tag}")
	return n
end 'makeNames'

type Twin
	export var p as (Names, String)

	static function make(tag Step) returns Twin
		return Twin{p: (makeNames(tag), "t{tag}")}
	end 'make'

	function pair(k Step) returns borrowed (Names, String) throws ArrayError
		if k == 0 then throw ArrayError.indexOutOfBounds
		return p
	end 'pair'
end 'Twin'

function main() returns ExitCode
	let (c, d) = try Twin.make(3).pair(1) otherwise panic("cd")
	print("{try c.get(0) otherwise "none"} {d}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/borrow-liveness/a-tuple-lent-from-a-temporary-is-named-by-the-names-it-is-taken-apart-into.maxon:25:24: '(c, d)' is bound to what 'pair' lends from this value, which ends with the statement, so '(c, d)' would outlive it; copy what '(c, d)' is bound to with '.clone()', or bind the value to a variable first
```

<!-- test: a-view-var-is-given-a-lent-try-whose-held-fallback-ends-with-its-block -->
`x` and the local that holds the fallback `makeNames(3)` end with the same block, so `x` may be given what the try lends.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}-lives-on-the-heap")
		n.push("{tag}{2}-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'

end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function makeNames(tag Step) returns Names
	var n = Names.create(0)
	n.push("m{tag}-lives-on-the-heap")
	return n
end 'makeNames'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	print("{churn()} {try x.get(0) otherwise "none"}\n")
	x = try h.find(0) otherwise makeNames(3)
	print("{churn()} {try x.get(0) otherwise "none"}\n")
	x = try h.find(1) otherwise makeNames(4)
	print("{churn()} {try x.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```stdout
50 h1-lives-on-the-heap
50 m3-lives-on-the-heap
50 h1-lives-on-the-heap
```

<!-- test: a-view-var-outlives-a-held-fallback-of-an-inner-block-named-as-written -->
In the loop the local that holds the fallback ends with each pass, before `x`, so `x` cannot be given what the try lends; the message names the fallback as the program writes it.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'

end 'Holder'

function makeNames(tag Step) returns Names
	var n = Names.create(0)
	n.push("m{tag}")
	return n
end 'makeNames'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	for i in 0 upto 2 'l'
		x = try h.find(i) otherwise makeNames(3)
	end 'l'
	print("{try x.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/borrow-liveness/a-view-var-outlives-a-held-fallback-of-an-inner-block-named-as-written.maxon:31:7: 'x' holds only what it was bound to lends from, so it cannot be given what 'find' lends from 'makeNames(3)', which it could outlive; lend from what 'x' holds or from 'x' itself, or bind 'x' to a copy with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-view-given-a-borrow-of-an-inner-var-that-keeps-a-fallback-temporary-cannot-outlive-it -->
On a failure `x` keeps `Holder.make("z{i}")`, which its fallback lends from, until `x` ends with the pass; `y` outlives the pass, so it cannot be given what `firstName` lends from `x`.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}-a-name-long-enough-to-live-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'

end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function main() returns ExitCode
	let h = Holder.make("h")
	var y = firstOf(try (try h.find(1) otherwise panic("y")).slice(0, endIndex: 1) otherwise panic("s"))
	for i in 0 upto 3 'l'
		var x = try h.find(1) otherwise panic("x")
		x = try h.find(i) otherwise (try Holder.make("z{i}").find(1) otherwise panic("z"))
		y = firstName(x)
	end 'l'
	print("{churn()} {y}\n")
	return 0
end 'main'

function firstOf(v ArrayView with String) returns borrowed String
	return try v.get(0) otherwise panic("empty")
end 'firstOf'
```
```maxoncstderr
error E3927: specs/borrow-liveness/a-view-given-a-borrow-of-an-inner-var-that-keeps-a-fallback-temporary-cannot-outlive-it.maxon:39:7: 'y' holds only what it was bound to lends from, so it cannot be given what 'firstName' lends from 'Holder.make("z{i}")', which it could outlive; bind 'y' to a copy with '.clone()', or lend from what 'y' holds or from 'y' itself
```

<!-- test: a-view-given-a-borrow-of-an-inner-let-that-keeps-a-fallback-temporary-cannot-outlive-it -->
On a failure `x` keeps `Holder.make("z")`, which its fallback lends from, until `x` ends with the block; `y` outlives the block, so it cannot be given what `firstName` lends from `x`.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}-a-name-long-enough-to-live-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'

end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function main() returns ExitCode
	let h = Holder.make("h")
	var y = firstName(try h.find(1) otherwise panic("y"))
	let k = 0 as Step
	if k == 0 'b'
		let x = try h.find(k) otherwise (try Holder.make("z").find(1) otherwise panic("z"))
		y = firstName(x)
	end 'b'
	print("{churn()} {y}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/borrow-liveness/a-view-given-a-borrow-of-an-inner-let-that-keeps-a-fallback-temporary-cannot-outlive-it.maxon:39:7: 'y' holds only what it was bound to lends from, so it cannot be given what 'firstName' lends from 'Holder.make("z")', which it could outlive; bind 'y' to a copy with '.clone()', or lend from what 'y' holds or from 'y' itself
```

<!-- test: a-view-given-a-borrow-of-a-var-cannot-outlive-the-fallback-temporary-its-next-assignment-drops -->
`x` keeps `Holder.make("z{i}")`, which its fallback lends from, only until it is given another value on a later pass; `y`, given what `firstName` lends from `x` on the first pass, is still used after that, so the statement that ends the value is refused.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}-a-name-long-enough-to-live-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'

end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	var y = firstName(x)
	for i in 0 upto 3 'l'
		x = try h.find(i) otherwise (try Holder.make("z{i}").find(1) otherwise panic("z"))
		if i == 0 then y = firstName(x)
	end 'l'
	print("{churn()} {y}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/borrow-liveness/a-view-given-a-borrow-of-a-var-cannot-outlive-the-fallback-temporary-its-next-assignment-drops.maxon:38:3: 'Holder.make("z{i}")' is lent to 'y', which is still used at line 41, so 'Holder.make("z{i}")' cannot be changed or moved here; change it after the last use of 'y'
```

<!-- test: a-var-tuple-taken-apart-from-a-lent-try-is-refused-by-the-names-it-binds -->
The tuple that `pair` lends is borrowed, so a `var` cannot own its elements; the message names each element by the name the program gives it, never by a tuple the program did not write.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}-a-name-long-enough-to-live-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'

end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function makeNames(tag Step) returns Names
	var n = Names.create(0)
	n.push("m{tag}")
	return n
end 'makeNames'

type Twin
	export var p as (Names, String)

	static function make(tag Step) returns Twin
		return Twin{p: (makeNames(tag), "t{tag}")}
	end 'make'

	function pair(k Step) returns borrowed (Names, String) throws ArrayError
		if k == 0 then throw ArrayError.indexOutOfBounds
		return p
	end 'pair'
end 'Twin'

function main() returns ExitCode
	let tw = Twin.make(1)
	var (a, b) = try tw.pair(1) otherwise panic("ab")
	a.push("more")
	print("{a.count()} {b}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/borrow-liveness/a-var-tuple-taken-apart-from-a-lent-try-is-refused-by-the-names-it-binds.maxon:54:7: 'a' is bound to an element of what 'pair' lends, which is borrowed, not owned, so a var cannot own it; declare the names with 'let' to borrow it, or copy the tuple with '.clone()'
error E3900: specs/borrow-liveness/a-var-tuple-taken-apart-from-a-lent-try-is-refused-by-the-names-it-binds.maxon:54:10: 'b' is bound to an element of what 'pair' lends, which is borrowed, not owned, so a var cannot own it; declare the names with 'let' to borrow it, or copy the tuple with '.clone()'
```

<!-- test: a-tuple-assignment-from-a-lent-try-is-refused-by-the-names-it-assigns -->
The tuple that `pair` lends is borrowed, so `a` cannot own its element; the message names the target as the program writes it, never by a tuple the program did not write.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}-a-name-long-enough-to-live-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'

end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function makeNames(tag Step) returns Names
	var n = Names.create(0)
	n.push("m{tag}")
	return n
end 'makeNames'

type Twin
	export var p as (Names, String)

	static function make(tag Step) returns Twin
		return Twin{p: (makeNames(tag), "t{tag}")}
	end 'make'

	function pair(k Step) returns borrowed (Names, String) throws ArrayError
		if k == 0 then throw ArrayError.indexOutOfBounds
		return p
	end 'pair'
end 'Twin'

function main() returns ExitCode
	let tw = Twin.make(1)
	var a = makeNames(0)
	var b = "s"
	(a, b) = try tw.pair(1) otherwise panic("ab")
	a.push("more")
	print("{a.count()} {b}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/borrow-liveness/a-tuple-assignment-from-a-lent-try-is-refused-by-the-names-it-assigns.maxon:56:3: 'a' is given an element of what 'pair' lends, which is borrowed, not owned, so 'a' cannot own it; copy the tuple with '.clone()'
```

<!-- test: a-fallback-written-across-lines-is-named-on-one-line -->
A message names the fallback as the program writes it, on one line.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}-a-name-long-enough-to-live-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'

end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}")
	end 'e'
	return xs.count()
end 'churn'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function makeNames(tag Step) returns Names
	var n = Names.create(0)
	n.push("m{tag}")
	return n
end 'makeNames'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	for i in 0 upto 2 'l'
		x = try h.find(i) otherwise makeNames(
			i)
	end 'l'
	print("{try x.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/borrow-liveness/a-fallback-written-across-lines-is-named-on-one-line.maxon:43:7: 'x' holds only what it was bound to lends from, so it cannot be given what 'find' lends from 'makeNames( i)', which it could outlive; lend from what 'x' holds or from 'x' itself, or bind 'x' to a copy with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-var-reads-what-its-statement-kept-before-while-its-new-value-is-made -->
Each pass gives `x` a place in `Holder.make("z{i}")`, which its statement keeps, and reads what `x` held on the pass before, which lies in the value the statement kept then, after the new one is made: the old value lives until the new one is bound, so `shown` reads it whole.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}-lives-on-the-heap")
		n.push("{tag}{2}-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 4 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function shown(other Names) returns Count
	print("{churn()} other {try other.get(0) otherwise "none"}\n")
	return other.count()
end 'shown'

function pick(a Names, seen Count) returns borrowed Names
	if seen == 0 then panic("nothing seen")
	return a
end 'pick'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	for i in 0 upto 3 'l'
		x = pick(try h.find(0) otherwise (try Holder.make("z{i}").find(1) otherwise panic("q")), seen: shown(x))
	end 'l'
	print("{churn()} {try x.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```stdout
50 other h1-lives-on-the-heap
50 other z01-lives-on-the-heap
50 other z11-lives-on-the-heap
50 z21-lives-on-the-heap
```

<!-- test: a-borrow-of-a-var-that-keeps-a-fallback-temporary-lives-within-the-var-s-block -->
`x` keeps the value its statement makes for its fallback until it is given another value or its block ends, so a `let` lent from `x` in the same pass, or from a `let` that keeps one in its own block, reads it whole.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}-lives-on-the-heap")
		n.push("{tag}{2}-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 4 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	for i in 0 upto 4 'l'
		x = try h.find(i) otherwise (try Holder.make("z{i}").find(1) otherwise panic("q"))
		let y = firstName(x)
		x = try h.find(0) otherwise (try Holder.make("w{i}").find(1) otherwise panic("q"))
		print("{churn()} {y} {try x.get(0) otherwise "none"}\n")
	end 'l'
	print("{churn()} {try x.get(0) otherwise "none"}\n")
	if true 'b'
		let z = try h.find(0) otherwise (try Holder.make("k").find(1) otherwise panic("q"))
		let w = firstName(z)
		print("{churn()} {w}\n")
	end 'b'
	return 0
end 'main'
```
```stdout
50 z01-lives-on-the-heap w01-lives-on-the-heap
50 h1-lives-on-the-heap w11-lives-on-the-heap
50 z21-lives-on-the-heap w21-lives-on-the-heap
50 h1-lives-on-the-heap w31-lives-on-the-heap
50 w31-lives-on-the-heap
50 k1-lives-on-the-heap
```

<!-- test: a-view-given-a-borrow-of-an-inner-var-that-holds-a-fallback-cannot-outlive-the-block -->
`x` is given a place in `makeNames(i)`, a fallback its try holds until the loop's block ends, as `x` does; `y` outlives that block, so it cannot be given what `firstName` lends from `x`.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function makeNames(tag Step) returns Names
	var n = Names.create(0)
	n.push("m{tag}-lives-on-the-heap")
	return n
end 'makeNames'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function main() returns ExitCode
	let h = Holder.make("h")
	var y = firstName(try h.find(1) otherwise panic("y"))
	for i in 0 upto 3 'l'
		var x = try h.find(1) otherwise panic("x")
		x = try h.find(i) otherwise makeNames(i)
		y = firstName(x)
	end 'l'
	print("{y}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/borrow-liveness/a-view-given-a-borrow-of-an-inner-var-that-holds-a-fallback-cannot-outlive-the-block.maxon:36:7: 'y' holds only what it was bound to lends from, so it cannot be given what 'firstName' lends from 'makeNames(i)', which it could outlive; bind 'y' to a copy with '.clone()', or lend from what 'y' holds or from 'y' itself
```

<!-- test: a-var-given-what-a-constant-built-where-it-is-read-lends-keeps-that-value -->
`table` is a map, built where it is read, so each read is a value its statement makes; `x` keeps the one each assignment reads until it is given another value or its block ends, as it keeps a fallback's.
```maxon
typealias Names = Array with String

let table = [b"a": "alpha-lives-on-the-heap", b"b": "beta-lives-on-the-heap"]

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function main() returns ExitCode
	let fixed = "fixed-lives-on-the-heap"
	var x = try table.get(b"a") otherwise fixed
	print("{churn()} {x}\n")
	for i in 0 upto 3 'l'
		x = try table.get(b"b" if i == 1 else b"a") otherwise fixed
		print("{churn()} {x}\n")
	end 'l'
	print("{churn()} {x}\n")
	return 0
end 'main'
```
```stdout
50 alpha-lives-on-the-heap
50 alpha-lives-on-the-heap
50 beta-lives-on-the-heap
50 alpha-lives-on-the-heap
50 alpha-lives-on-the-heap
```

<!-- test: a-var-given-back-what-it-held-in-the-value-its-statement-kept-before-cannot-outlive-it -->
On the second pass `pickAlt` gives `x` back the place it held, which lies in `Holder.make("z{i}")` as the statement made it on the pass before; the statement ends that value once its new one is made, so `x` would be left on a dropped value.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}-lives-on-the-heap")
		n.push("{tag}{2}-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 4 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function pickAlt(a Names, other Names, takeA bool) returns borrowed Names
	if takeA then return a
	return other
end 'pickAlt'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	for i in 0 upto 4 'l'
		x = pickAlt(try h.find(0) otherwise (try Holder.make("z{i}").find(1) otherwise panic("q")), other: x, takeA: i == 0 or i == 2)
		print("{churn()} {try x.get(0) otherwise "none"}\n")
	end 'l'
	print("{churn()} {try x.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/borrow-liveness/a-var-given-back-what-it-held-in-the-value-its-statement-kept-before-cannot-outlive-it.maxon:38:7: 'x' holds only what it was bound to lends from, so it cannot be given what 'pickAlt' lends from 'Holder.make("z{i}")', which it could outlive; lend from what 'x' holds or from 'x' itself, or bind 'x' to a copy with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-var-of-an-outer-loop-given-back-what-it-held-in-the-value-its-statement-kept-before-cannot-outlive-it -->
The same in an inner loop, with `x` declared in the outer one: on the inner loop's second pass `x` is given back a place in the value the statement made on the pass before, which the statement ends once its new value is made.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}-lives-on-the-heap")
		n.push("{tag}{2}-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 4 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function pickAlt(a Names, other Names, takeA bool) returns borrowed Names
	if takeA then return a
	return other
end 'pickAlt'

function main() returns ExitCode
	let h = Holder.make("h")
	for i in 0 upto 4 'l'
		var x = try h.find(1) otherwise panic("x")
		for j in 0 upto 3 'j'
			x = pickAlt(try h.find(0) otherwise (try Holder.make("z{i}{j}").find(1) otherwise panic("q")), other: x, takeA: j == 0)
		end 'j'
		print("{churn()} {try x.get(0) otherwise "none"}\n")
	end 'l'
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/borrow-liveness/a-var-of-an-outer-loop-given-back-what-it-held-in-the-value-its-statement-kept-before-cannot-outlive-it.maxon:39:8: 'x' holds only what it was bound to lends from, so it cannot be given what 'pickAlt' lends from 'Holder.make("z{i}{j}")', which it could outlive; lend from what 'x' holds or from 'x' itself, or bind 'x' to a copy with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-borrow-of-a-var-that-keeps-a-fallback-temporary-is-given-again-after-each-run-of-the-var-s-statement -->
`y` is lent from what `x`'s statement keeps, read on the next pass before that statement runs again, and given a new borrow right after it runs, so it never reads a value the statement has ended.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}-lives-on-the-heap")
		n.push("{tag}{2}-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 4 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	var y = firstName(x)
	for i in 0 upto 4 'l'
		print("{churn()} {y}\n")
		x = try h.find(i) otherwise (try Holder.make("z{i}").find(1) otherwise panic("z"))
		y = firstName(x)
	end 'l'
	print("{churn()} {y}\n")
	return 0
end 'main'
```
```stdout
50 h1-lives-on-the-heap
50 z01-lives-on-the-heap
50 h1-lives-on-the-heap
50 z21-lives-on-the-heap
50 h1-lives-on-the-heap
```

<!-- test: a-tuple-taken-apart-from-a-lent-try-keeps-the-value-a-nested-fallback-makes -->
On a failure the names `f` and `g` lie in `Twin.make(9)`, which the nested try's fallback makes; the destructuring keeps it for the pass, so both read it whole.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function makeNames(tag Step) returns Names
	var n = Names.create(0)
	n.push("m{tag}-lives-on-the-heap")
	return n
end 'makeNames'

type Twin
	export var p as (Names, String)

	static function make(tag Step) returns Twin
		return Twin{p: (makeNames(tag), "t{tag}-lives-on-the-heap")}
	end 'make'

	function pair(k Step) returns borrowed (Names, String) throws ArrayError
		if k == 0 or k == 2 then throw ArrayError.indexOutOfBounds
		return p
	end 'pair'
end 'Twin'

function main() returns ExitCode
	let tw = Twin.make(1)
	for i in 0 upto 3 'l'
		let (f, g) = try tw.pair(i) otherwise (try Twin.make(9).pair(1) otherwise panic("p"))
		print("{churn()} {try f.get(0) otherwise "none"} {g}\n")
	end 'l'
	return 0
end 'main'
```
```stdout
50 m9-lives-on-the-heap t9-lives-on-the-heap
50 m1-lives-on-the-heap t1-lives-on-the-heap
50 m9-lives-on-the-heap t9-lives-on-the-heap
```

<!-- test: a-let-lent-from-a-var-is-not-read-after-the-var-s-statement-ends-what-it-kept -->
`n` is lent from what `x` keeps, and the inner loop runs `x`'s statement again, which ends that value, before `n` is read.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}-lives-on-the-heap")
		n.push("{tag}{2}-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 4 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	for i in 0 upto 2 'l'
		let n = firstName(x)
		for j in 0 upto 3 'j'
			x = try h.find(j) otherwise (try Holder.make("z{j}").find(1) otherwise panic("z"))
		end 'j'
		print("{churn()} {n}\n")
	end 'l'
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/borrow-liveness/a-let-lent-from-a-var-is-not-read-after-the-var-s-statement-ends-what-it-kept.maxon:39:4: 'Holder.make("z{j}")' is lent to 'n', which is still used at line 41, so 'Holder.make("z{j}")' cannot be changed or moved here; copy what 'n' is bound to with '.clone()', or change it after the last use of 'n'
```

<!-- test: a-kept-value-survives-a-continue-out-of-the-fallback-after-it-is-made -->
On the pass where `i` is 2 the statement makes `Holder.make("z2")` and then leaves the pass through `continue`, before `x` is given anything: `x` still reads what the statement kept before, and every value is ended once.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}-lives-on-the-heap")
		n.push("{tag}{2}-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 4 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function key(i Step) returns Step
	if i == 2 then return 2
	return 1
end 'key'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	for i in 0 upto 6 'l'
		x = try h.find(i) otherwise (try Holder.make("z{i}").find(key(i)) otherwise continue 'l')
		print("{churn()} {try x.get(0) otherwise "none"}\n")
	end 'l'
	print("{churn()} {try x.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```stdout
50 z01-lives-on-the-heap
50 h1-lives-on-the-heap
50 h1-lives-on-the-heap
50 z41-lives-on-the-heap
50 h1-lives-on-the-heap
50 h1-lives-on-the-heap
```

<!-- test: a-var-keeps-the-argument-an-unheld-fallback-lends-from -->
The fallback `ident(...)` is a borrowed result, so the try holds no local for it, and what it lends lies in the String the statement builds; `x` keeps that String until it is given another value.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}-lives-on-the-heap")
		n.push("{tag}{2}-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 4 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function ident(s String) returns borrowed String
	return s
end 'ident'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = firstName(h.names)
	for i in 0 upto 4 'l'
		x = try h.names.get(i) otherwise ident("q{i}-interpolated-on-the-heap")
		print("{churn()} {x}\n")
	end 'l'
	print("{churn()} {x}\n")
	return 0
end 'main'
```
```stdout
50 h1-lives-on-the-heap
50 h2-lives-on-the-heap
50 q2-interpolated-on-the-heap
50 q3-interpolated-on-the-heap
50 q3-interpolated-on-the-heap
```

<!-- test: a-binding-keeps-a-conditional-a-nested-fallback-lends-from -->
What `x` and `y` are lent on a failure lies in whichever `Holder` the conditional makes; each binding keeps it.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}-lives-on-the-heap")
		n.push("{tag}{2}-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 4 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	for i in 0 upto 4 'l'
		x = try h.find(i) otherwise (try (Holder.make("a{i}") if i == 0 else Holder.make("b{i}")).find(1) otherwise panic("z"))
		print("{churn()} {try x.get(0) otherwise "none"}\n")
	end 'l'
	print("{churn()} {try x.get(0) otherwise "none"}\n")
	if true 'b'
		let y = try h.find(0) otherwise (try (Holder.make("c") if x.count() == 2 else Holder.make("d")).find(1) otherwise panic("z"))
		print("{churn()} {try y.get(0) otherwise "none"}\n")
	end 'b'
	return 0
end 'main'
```
```stdout
50 a01-lives-on-the-heap
50 h1-lives-on-the-heap
50 b21-lives-on-the-heap
50 h1-lives-on-the-heap
50 h1-lives-on-the-heap
50 c1-lives-on-the-heap
```

<!-- test: a-var-keeps-the-value-of-a-try-a-nested-fallback-lends-from -->
What `x` is lent on a failure lies in the `Holder` that a try gives, made by `maybe` or by its own fallback; `x` keeps it.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}-lives-on-the-heap")
		n.push("{tag}{2}-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 4 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function maybe(k Step) returns Holder throws ArrayError
	if k == 0 then throw ArrayError.indexOutOfBounds
	return Holder.make("y{k}")
end 'maybe'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	for i in 0 upto 4 'l'
		x = try h.find(i) otherwise (try (try maybe(i) otherwise Holder.make("q{i}")).find(1) otherwise panic("z"))
		print("{churn()} {try x.get(0) otherwise "none"}\n")
	end 'l'
	print("{churn()} {try x.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```stdout
50 q01-lives-on-the-heap
50 h1-lives-on-the-heap
50 y21-lives-on-the-heap
50 h1-lives-on-the-heap
50 h1-lives-on-the-heap
```

<!-- test: a-for-walks-a-lent-try-whose-nested-fallback-lends-from-a-value-the-statement-makes -->
The array the `for` walks lies, on a failure, in `Holder.make("z{i}")`, which lives as long as the loop.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}-lives-on-the-heap")
		n.push("{tag}{2}-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 4 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function main() returns ExitCode
	let h = Holder.make("h")
	for i in 0 upto 3 'l'
		for s in (try h.find(i) otherwise (try Holder.make("z{i}").find(1) otherwise panic("z"))) 'e'
			print("{churn()} {s}\n")
		end 'e'
	end 'l'
	return 0
end 'main'
```
```stdout
50 z01-lives-on-the-heap
50 z02-lives-on-the-heap
50 h1-lives-on-the-heap
50 h2-lives-on-the-heap
50 z21-lives-on-the-heap
50 z22-lives-on-the-heap
```

<!-- test: a-function-cannot-return-a-borrow-of-a-let-that-keeps-a-fallback-temporary -->
`x` keeps `Holder.make("z")` only until `pickFrom` returns, so a borrow of `x` cannot be its result.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}{1}-lives-on-the-heap")
		n.push("{tag}{2}-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 4 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function pickFrom(h Holder, k Step) returns borrowed String
	let x = try h.find(k) otherwise (try Holder.make("z").find(1) otherwise panic("z"))
	return firstName(x)
end 'pickFrom'

function main() returns ExitCode
	let h = Holder.make("h")
	let s = pickFrom(h, k: 0)
	print("{churn()} {s}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/borrow-liveness/a-function-cannot-return-a-borrow-of-a-let-that-keeps-a-fallback-temporary.maxon:35:19: 'x' lies in the local 'x', which ends when 'pickFrom' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: a-view-given-a-borrow-of-an-inner-var-that-keeps-a-built-constant-cannot-outlive-it -->
`x` keeps the map that each read of `table` builds until `x` ends with the pass; `y` outlives the pass, so it cannot be given what `ident` lends from `x`.
```maxon
typealias Names = Array with String

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

let table = [b"a": "alpha-lives-on-the-heap", b"b": "beta-lives-on-the-heap"]

function ident(s String) returns borrowed String
	return s
end 'ident'

function main() returns ExitCode
	var y = ident("start")
	for i in 0 upto 3 'l'
		var x = try table.get(b"a") otherwise panic("t")
		y = ident(x)
	end 'l'
	print("{churn()} {y}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/borrow-liveness/a-view-given-a-borrow-of-an-inner-var-that-keeps-a-built-constant-cannot-outlive-it.maxon:22:7: 'y' holds only what it was bound to lends from, so it cannot be given what 'ident' lends from 'table', which it could outlive; bind 'y' to a copy with '.clone()', or lend from what 'y' holds or from 'y' itself
```

<!-- test: a-var-of-an-outer-block-cannot-be-given-what-an-inner-var-s-statement-keeps -->
`x` keeps `Holder.make("z")`, which its fallback lends from, until its block ends; `y` is declared in the block around it and outlives that, so it cannot be given what `firstName` lends from `x`.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}1-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function main() returns ExitCode
	let h = Holder.make("h")
	var y = firstName(try h.find(1) otherwise panic("y"))
	if churn() == 50 'inner'
		var x = try h.find(1) otherwise panic("x")
		x = try h.find(0) otherwise (try Holder.make("z").find(1) otherwise panic("z"))
		y = firstName(x)
	end 'inner'
	print("{churn()} {y}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/borrow-liveness/a-var-of-an-outer-block-cannot-be-given-what-an-inner-var-s-statement-keeps.maxon:38:7: 'y' holds only what it was bound to lends from, so it cannot be given what 'firstName' lends from 'Holder.make("z")', which it could outlive; bind 'y' to a copy with '.clone()', or lend from what 'y' holds or from 'y' itself
```

<!-- test: a-var-of-an-inner-block-is-given-what-an-outer-var-s-statement-keeps -->
`x` keeps `Holder.make("z")`, which its fallback lends from, until its block ends or its statement runs again; `y` is declared in a block inside that one, so it may hold the value: it ends first.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}1-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	if churn() == 50 'inner'
		var y = firstName(try h.find(1) otherwise panic("y"))
		x = try h.find(0) otherwise (try Holder.make("z").find(1) otherwise panic("z"))
		y = firstName(x)
		print("{churn()} {y}\n")
	end 'inner'
	return 0
end 'main'
```
```stdout
50 z1-lives-on-the-heap
```

<!-- test: a-kept-value-retired-on-a-pass-that-continues-is-dropped-when-the-next-pass-retires-another -->
On the passes where `i` is 2 and 3 the statement makes `Holder.make("z{i}")`, which ends what it kept before, and leaves the pass through `continue` before `x` is given anything; the next pass ends a value again, so every value the statement made must be dropped once, the one `x` still lies in included.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}1-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 3 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function key(i Step) returns Step
	if i == 2 or i == 3 then return 2
	return 1
end 'key'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	for i in 0 upto 5 'l'
		x = try h.find(0) otherwise (try Holder.make("z{i}").find(key(i)) otherwise continue 'l')
		print("{churn()} {try x.get(0) otherwise "none"}\n")
	end 'l'
	print("{churn()} {try x.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```stdout
50 z01-lives-on-the-heap
50 z11-lives-on-the-heap
50 z41-lives-on-the-heap
50 z41-lives-on-the-heap
```

<!-- test: a-kept-value-made-on-a-pass-that-breaks-out-of-the-inner-loop-is-dropped-when-the-outer-loop-runs-the-statement-again -->
The statement leaves the inner loop through `break` on the pass where `i` is 2, after it made `Holder.make("z{j}2")` and before `x` is given anything, so `x` still lies in what the pass before kept; the next pass of the outer loop runs the statement again, and every value it made must be dropped once.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}1-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 3 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function key(i Step) returns Step
	if i == 2 or i == 3 then return 2
	return 1
end 'key'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	for j in 0 upto 2 'o'
		for i in 0 upto 5 'l'
			x = try h.find(0) otherwise (try Holder.make("z{j}{i}").find(key(i)) otherwise break 'l')
			print("{churn()} {try x.get(0) otherwise "none"}\n")
		end 'l'
	end 'o'
	print("{churn()} {try x.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```stdout
50 z001-lives-on-the-heap
50 z011-lives-on-the-heap
50 z101-lives-on-the-heap
50 z111-lives-on-the-heap
50 z111-lives-on-the-heap
```

<!-- test: a-kept-value-made-on-a-pass-whose-fallback-throws-to-a-try-block-is-dropped-when-the-next-pass-keeps-another -->
On the passes where `i` is 2 and 3 the fallback's call throws to the try block around the statement after it made `Holder.make("z{i}")`, so `x` is given nothing and still lies in what the pass before kept; the next pass that keeps a value ends it, and every value the statement made must be dropped once.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}1-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 3 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function key(i Step) returns Step
	if i == 2 or i == 3 then return 2
	return 1
end 'key'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	for i in 0 upto 5 'l'
		try 't'
			x = try h.find(0) otherwise (Holder.make("z{i}").find(key(i)))
			print("{churn()} {try x.get(0) otherwise "none"}\n")
		end 't' otherwise 'caught'
			print("caught\n")
		end 'caught'
	end 'l'
	print("{churn()} {try x.get(0) otherwise "none"}\n")
	return 0
end 'main'
```
```stdout
50 z01-lives-on-the-heap
50 z11-lives-on-the-heap
caught
caught
50 z41-lives-on-the-heap
50 z41-lives-on-the-heap
```

<!-- test: a-kept-value-made-on-a-pass-that-returns-from-the-fallback-is-dropped-with-the-function -->
The fallback leaves `run` through `return` after it made `Holder.make("{tag}2")`, so the value it made and the one `x` still lies in are both dropped as the function ends.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}1-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 3 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function key(i Step) returns Step
	if i == 2 or i == 3 then return 2
	return 1
end 'key'

function run(h Holder, tag String) returns Step
	var x = try h.find(1) otherwise panic("x")
	for i in 0 upto 5 'l'
		x = try h.find(0) otherwise (try Holder.make("{tag}{i}").find(key(i)) otherwise return i)
		print("{churn()} {try x.get(0) otherwise "none"}\n")
	end 'l'
	return 9
end 'run'

function main() returns ExitCode
	let h = Holder.make("h")
	print("{run(h, tag: "a")}\n")
	print("{run(h, tag: "b")}\n")
	return 0
end 'main'
```
```stdout
50 a01-lives-on-the-heap
50 a11-lives-on-the-heap
2
50 b01-lives-on-the-heap
50 b11-lives-on-the-heap
2
```

<!-- test: a-kept-value-made-on-a-pass-whose-fallback-throws-out-of-the-function-is-dropped-with-it -->
The fallback's call throws out of `run` after it made `Holder.make("{tag}2")`, so the value it made and the one `x` still lies in are both dropped as the function ends.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}1-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 or key == 2 or key == 3 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function key(i Step) returns Step
	if i == 2 or i == 3 then return 2
	return 1
end 'key'

function run(h Holder, tag String) returns Step throws ArrayError
	var x = try h.find(1) otherwise panic("x")
	for i in 0 upto 5 'l'
		x = try h.find(0) otherwise (try Holder.make("{tag}{i}").find(key(i)))
		print("{churn()} {try x.get(0) otherwise "none"}\n")
	end 'l'
	return 9
end 'run'

function main() returns ExitCode
	let h = Holder.make("h")
	print("{try run(h, tag: "a") otherwise 7}\n")
	print("{try run(h, tag: "b") otherwise 7}\n")
	return 0
end 'main'
```
```stdout
50 a01-lives-on-the-heap
50 a11-lives-on-the-heap
7
50 b01-lives-on-the-heap
50 b11-lives-on-the-heap
7
```

<!-- test: a-loop-over-a-var-given-a-kept-value-cannot-run-the-statement-that-ends-it -->
`y` is given what `x`'s statement keeps, and the next pass walks `y` while that statement runs again and ends the value `y` lies in.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}1-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function ident(a Names) returns borrowed Names
	return a
end 'ident'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	var y = ident(try h.find(1) otherwise panic("y"))
	for i in 0 upto 3 'l'
		for s in y 'w'
			x = try h.find(0) otherwise (try Holder.make("z{i}").find(1) otherwise panic("z"))
			print("{churn()} {s}\n")
		end 'w'
		y = ident(x)
	end 'l'
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/borrow-liveness/a-loop-over-a-var-given-a-kept-value-cannot-run-the-statement-that-ends-it.maxon:38:4: 'Holder.make("z{i}")' is lent to 'y', and an enclosing loop walks 'y', so 'Holder.make("z{i}")' cannot be changed or moved here; change it after the last use of 'y'
```

<!-- test: a-closure-of-a-var-given-a-kept-value-cannot-be-called-after-the-statement-ends-it -->
`peek` captures `y`, which is given what `x`'s statement keeps; the statement runs again before `peek` is called, so `peek` would read a dropped value.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}1-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function ident(a Names) returns borrowed Names
	return a
end 'ident'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	var y = ident(try h.find(1) otherwise panic("y"))
	for i in 0 upto 3 'l'
		y = ident(x)
		let peek = function() gives firstName(y).byteLength()
		x = try h.find(0) otherwise (try Holder.make("z{i}").find(1) otherwise panic("z"))
		print("{churn()} {peek()}\n")
	end 'l'
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/borrow-liveness/a-closure-of-a-var-given-a-kept-value-cannot-be-called-after-the-statement-ends-it.maxon:43:3: 'Holder.make("z{i}")' is lent to 'y', and 'y' is borrowed by 'peek', which lives until its scope ends, so 'Holder.make("z{i}")' cannot be changed or moved here; change it after the last use of 'y'
```

<!-- test: a-promise-of-a-var-given-a-kept-value-is-awaited-before-the-statement-ends-it -->
The coroutine of `countOf(y)` reads `y`, which lies in what `x`'s statement kept the pass before; the statement ends that value before the promise is awaited.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}1-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function ident(a Names) returns borrowed Names
	return a
end 'ident'

function countOf(a Names) returns Count
	Scheduler.yield()
	print("{churn()} {try a.get(0) otherwise "none"}\n")
	return a.count()
end 'countOf'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	var y = ident(try h.find(1) otherwise panic("y"))
	for i in 0 upto 3 'l'
		y = ident(x)
		let pr = async countOf(y)
		x = try h.find(0) otherwise (try Holder.make("z{i}").find(1) otherwise panic("z"))
		print("{await pr}\n")
	end 'l'
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/borrow-liveness/a-promise-of-a-var-given-a-kept-value-is-awaited-before-the-statement-ends-it.maxon:45:3: 'Holder.make("z{i}")' is lent to 'y', and 'y' is lent to the coroutine of an `async` call until its promise is awaited, so 'Holder.make("z{i}")' cannot be changed or moved here; change it after the last use of 'y'
```

<!-- test: a-record-cannot-be-given-a-view-of-a-var-given-a-kept-value -->
`b` holds a view, and `y` lies in what `x`'s statement keeps; `b` outlives the pass, so it cannot be given a slice of `y`.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}1-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

type Box
	export var v as ArrayView with String

	static function make(v ArrayView with String) returns Box
		return Box{v: v}
	end 'make'
end 'Box'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function ident(a Names) returns borrowed Names
	return a
end 'ident'

function firstOf(v ArrayView with String) returns borrowed String
	return try v.get(0) otherwise panic("empty")
end 'firstOf'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	var y = ident(try h.find(1) otherwise panic("y"))
	var b = Box.make(try (try h.find(1) otherwise panic("b")).slice(0, endIndex: 1) otherwise panic("s"))
	for i in 0 upto 3 'l'
		x = try h.find(0) otherwise (try Holder.make("z{i}").find(1) otherwise panic("z"))
		print("{churn()} {firstOf(b.v)}\n")
		y = ident(x)
		b = Box.make(try y.slice(0, endIndex: 1) otherwise panic("s"))
	end 'l'
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/borrow-liveness/a-record-cannot-be-given-a-view-of-a-var-given-a-kept-value.maxon:53:3: this stores a value that borrows 'y' in 'b', which does not borrow it already and could outlive it; declare a new variable with the value, in the scope of 'y'
```

<!-- test: a-view-var-cannot-be-given-a-slice-of-a-var-given-a-kept-value -->
`v` is a view of the block around the loop, and `y` lies in what `x`'s statement keeps, which the next pass ends; `v` cannot be given a slice of `y`.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}1-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function ident(a Names) returns borrowed Names
	return a
end 'ident'

function firstOf(v ArrayView with String) returns borrowed String
	return try v.get(0) otherwise panic("empty")
end 'firstOf'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	var y = ident(try h.find(1) otherwise panic("y"))
	var v = try (try h.find(1) otherwise panic("v")).slice(0, endIndex: 1) otherwise panic("s")
	for i in 0 upto 3 'l'
		x = try h.find(0) otherwise (try Holder.make("z{i}").find(1) otherwise panic("z"))
		print("{churn()} {firstOf(v)}\n")
		y = ident(x)
		v = try y.slice(0, endIndex: 1) otherwise panic("s")
	end 'l'
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/borrow-liveness/a-view-var-cannot-be-given-a-slice-of-a-var-given-a-kept-value.maxon:45:3: this stores a value that borrows 'y' in 'v', which does not borrow it already and could outlive it; declare a new variable with the value, in the scope of 'y'
```

<!-- test: a-var-given-a-kept-value-in-one-branch-is-stale-once-the-statement-ends-it -->
`y` is given what `x`'s statement keeps on one branch only; the statement runs again before `y` is read, so the read is refused for the branch that gave it.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}1-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function ident(a Names) returns borrowed Names
	return a
end 'ident'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	var y = ident(try h.find(1) otherwise panic("y"))
	for i in 0 upto 4 'l'
		x = try h.find(0) otherwise (try Holder.make("z{i}").find(1) otherwise panic("z"))
		print("{churn()} {firstName(y)}\n")
		if i == 0 or i == 2 'even'
			y = ident(x)
		end 'even' else 'odd'
			y = ident(try h.find(1) otherwise panic("h"))
		end 'odd'
	end 'l'
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/borrow-liveness/a-var-given-a-kept-value-in-one-branch-is-stale-once-the-statement-ends-it.maxon:41:3: 'Holder.make("z{i}")' is lent to 'y', which is still used at line 42, so 'Holder.make("z{i}")' cannot be changed or moved here; change it after the last use of 'y'
```

<!-- test: a-var-of-a-block-around-the-keeper-cannot-be-given-a-kept-value-through-an-inner-var -->
`y` of the innermost block may hold what `x`'s statement keeps, but `z` is declared outside `x`'s block and outlives the value, so it cannot be given what `ident` lends from `y`.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}1-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function ident(a Names) returns borrowed Names
	return a
end 'ident'

function main() returns ExitCode
	let h = Holder.make("h")
	var z = ident(try h.find(1) otherwise panic("z"))
	if churn() == 50 'b'
		var x = try h.find(1) otherwise panic("x")
		for j in 0 upto 2 'j'
			x = try h.find(0) otherwise (try Holder.make("z{j}").find(1) otherwise panic("q"))
			if churn() == 50 'inner'
				var y = ident(try h.find(1) otherwise panic("y"))
				y = ident(x)
				z = ident(y)
			end 'inner'
		end 'j'
	end 'b'
	print("{churn()} {firstName(z)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/borrow-liveness/a-var-of-a-block-around-the-keeper-cannot-be-given-a-kept-value-through-an-inner-var.maxon:46:9: 'z' holds only what it was bound to lends from, so it cannot be given what 'ident' lends from 'Holder.make("z{j}")', which it could outlive; lend from what 'z' holds or from 'z' itself, or bind 'z' to a copy with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-var-of-an-inner-block-given-a-kept-value-is-stale-once-a-loop-of-its-block-ends-it -->
`y` is declared in a block inside `x`'s, so it may hold what `x`'s statement keeps; the loop of `y`'s block runs that statement again before `y` is read.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}1-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function ident(a Names) returns borrowed Names
	return a
end 'ident'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	if churn() == 50 'b'
		var y = ident(try h.find(1) otherwise panic("y"))
		for j in 0 upto 3 'j'
			x = try h.find(0) otherwise (try Holder.make("z{j}").find(1) otherwise panic("q"))
			print("{churn()} {firstName(y)}\n")
			y = ident(x)
		end 'j'
	end 'b'
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/borrow-liveness/a-var-of-an-inner-block-given-a-kept-value-is-stale-once-a-loop-of-its-block-ends-it.maxon:42:4: 'Holder.make("z{j}")' is lent to 'y', which is still used at line 43, so 'Holder.make("z{j}")' cannot be changed or moved here; change it after the last use of 'y'
```

<!-- test: a-var-given-what-two-statements-keep-is-stale-once-either-ends-it -->
`y` is given what the statement of `x` or that of `w` keeps; the statement of `x` runs again before `y` is read.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}1-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function ident(a Names) returns borrowed Names
	return a
end 'ident'

function pickAlt(a Names, other Names, takeA bool) returns borrowed Names
	if takeA then return a
	return other
end 'pickAlt'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	var w = try h.find(1) otherwise panic("w")
	var y = ident(try h.find(1) otherwise panic("y"))
	for i in 0 upto 4 'l'
		x = try h.find(0) otherwise (try Holder.make("a{i}").find(1) otherwise panic("a"))
		print("{churn()} {firstName(y)}\n")
		w = try h.find(0) otherwise (try Holder.make("b{i}").find(1) otherwise panic("b"))
		y = pickAlt(x, other: w, takeA: i == 0 or i == 2)
	end 'l'
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/borrow-liveness/a-var-given-what-two-statements-keep-is-stale-once-either-ends-it.maxon:47:3: 'Holder.make("a{i}")' is lent to 'y', which is still used at line 48, so 'Holder.make("a{i}")' cannot be changed or moved here; change it after the last use of 'y'
```

<!-- test: a-var-given-a-kept-value-reads-it-after-a-break-leaves-the-statement-that-would-end-it -->
On the pass where `i` is 2 the statement makes `Holder.make("z2")`, which ends what it kept before, and leaves the loop through `break` before `x` is given anything: `x` and `y` still lie in the value it kept before, which lives until the block ends.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}1-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function ident(a Names) returns borrowed Names
	return a
end 'ident'

function key(i Step) returns Step
	if i == 2 then return 0
	return 1
end 'key'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	var y = ident(try h.find(1) otherwise panic("y"))
	for i in 0 upto 4 'l'
		print("{churn()} {firstName(y)}\n")
		x = try h.find(0) otherwise (try Holder.make("z{i}").find(key(i)) otherwise break 'l')
		y = ident(x)
	end 'l'
	print("{churn()} {firstName(x)} {firstName(y)}\n")
	return 0
end 'main'
```
```stdout
50 h1-lives-on-the-heap
50 z01-lives-on-the-heap
50 z11-lives-on-the-heap
50 z11-lives-on-the-heap z11-lives-on-the-heap
```

<!-- test: a-var-given-what-two-statements-keep-is-read-before-either-runs-again -->
`y` is given what the statement of `x` or that of `w` keeps, and read on the next pass before either runs again.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}1-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function ident(a Names) returns borrowed Names
	return a
end 'ident'

function pickAlt(a Names, other Names, takeA bool) returns borrowed Names
	if takeA then return a
	return other
end 'pickAlt'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	var w = try h.find(1) otherwise panic("w")
	var y = ident(try h.find(1) otherwise panic("y"))
	for i in 0 upto 4 'l'
		print("{churn()} {firstName(y)}\n")
		x = try h.find(0) otherwise (try Holder.make("a{i}").find(1) otherwise panic("a"))
		w = try h.find(0) otherwise (try Holder.make("b{i}").find(1) otherwise panic("b"))
		y = pickAlt(x, other: w, takeA: i == 0 or i == 2)
	end 'l'
	print("{churn()} {firstName(y)}\n")
	return 0
end 'main'
```
```stdout
50 h1-lives-on-the-heap
50 a01-lives-on-the-heap
50 b11-lives-on-the-heap
50 a21-lives-on-the-heap
50 b31-lives-on-the-heap
```

<!-- test: a-var-of-a-loop-body-holds-what-a-var-of-that-body-keeps -->
`x` and `y` are declared in the loop's body, and `x`'s statement runs once for each: `y` may hold what it keeps, which the body's end drops.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}1-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function ident(a Names) returns borrowed Names
	return a
end 'ident'

function main() returns ExitCode
	let h = Holder.make("h")
	for i in 0 upto 4 'l'
		var x = try h.find(1) otherwise panic("x")
		var y = ident(try h.find(1) otherwise panic("y"))
		x = try h.find(0) otherwise (try Holder.make("z{i}").find(1) otherwise panic("z"))
		y = ident(x)
		print("{churn()} {firstName(y)}\n")
	end 'l'
	return 0
end 'main'
```
```stdout
50 z01-lives-on-the-heap
50 z11-lives-on-the-heap
50 z21-lives-on-the-heap
50 z31-lives-on-the-heap
```

<!-- test: a-var-holds-the-string-another-var-s-statement-keeps-until-that-statement-runs-again -->
`x` keeps the String its fallback builds, `y` is given what `same` lends from `x`, and `y` is read only before the statement of `x` runs again.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}1-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function same(s String) returns borrowed String
	return s
end 'same'

function nameAt(a Names, key Step) returns borrowed String throws ArrayError
	if key == 0 then throw ArrayError.indexOutOfBounds
	return try a.get(0) otherwise panic("empty")
end 'nameAt'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try nameAt(h.names, key: 1) otherwise panic("x")
	var y = same(x)
	for i in 0 upto 4 'l'
		print("{churn()} {y}\n")
		x = try nameAt(h.names, key: 0) otherwise same("z{i}-lives-on-the-heap")
		y = same(x)
	end 'l'
	print("{churn()} {y}\n")
	return 0
end 'main'
```
```stdout
50 h1-lives-on-the-heap
50 z0-lives-on-the-heap
50 z1-lives-on-the-heap
50 z2-lives-on-the-heap
50 z3-lives-on-the-heap
```

<!-- test: a-var-keeps-a-tuple-its-statement-makes-on-each-pass -->
`t` keeps `Twin.make(i)`, which its fallback lends from, until it is given another value; each pass ends what the pass before kept.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function makeNames(tag Step) returns Names
	var n = Names.create(0)
	n.push("m{tag}-lives-on-the-heap")
	return n
end 'makeNames'

type Twin
	export var p as (Names, String)

	static function make(tag Step) returns Twin
		return Twin{p: (makeNames(tag), "t{tag}-lives-on-the-heap")}
	end 'make'

	function pair(k Step) returns borrowed (Names, String) throws ArrayError
		if k == 0 then throw ArrayError.indexOutOfBounds
		return p
	end 'pair'
end 'Twin'

function main() returns ExitCode
	let tw = Twin.make(1)
	var t = try tw.pair(1) otherwise panic("t")
	for i in 0 upto 4 'l'
		t = try tw.pair(0) otherwise (try Twin.make(i).pair(1) otherwise panic("p"))
		print("{churn()} {t.1}\n")
	end 'l'
	print("{churn()} {t.1}\n")
	return 0
end 'main'
```
```stdout
50 t0-lives-on-the-heap
50 t1-lives-on-the-heap
50 t2-lives-on-the-heap
50 t3-lives-on-the-heap
50 t3-lives-on-the-heap
```

<!-- test: a-var-given-an-element-of-a-kept-value-is-stale-once-the-statement-ends-it -->
`s` is given an element of what `x`'s statement keeps, and read on the next pass after that statement ends the value.
```maxon
typealias Names = Array with String
typealias Step = int(0 to 100)

type Holder
	export var names as Names

	static function make(tag String) returns Holder
		var n = Names.create(0)
		n.push("{tag}1-lives-on-the-heap")
		return Holder{names: n}
	end 'make'

	function find(key Step) returns borrowed Names throws ArrayError
		if key == 0 then throw ArrayError.indexOutOfBounds
		return names
	end 'find'
end 'Holder'

function churn() returns Count
	var xs = Names.create(0)
	for i in 0 upto 50 'e'
		xs.push("churn{i}-lives-on-the-heap")
	end 'e'
	return xs.count()
end 'churn'

function firstName(a Names) returns borrowed String
	return try a.get(0) otherwise panic("empty")
end 'firstName'

function main() returns ExitCode
	let h = Holder.make("h")
	var x = try h.find(1) otherwise panic("x")
	var s = firstName(try h.find(1) otherwise panic("s"))
	for i in 0 upto 3 'l'
		x = try h.find(0) otherwise (try Holder.make("z{i}").find(1) otherwise panic("z"))
		print("{churn()} {s}\n")
		s = try x.get(0) otherwise panic("e")
	end 'l'
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/borrow-liveness/a-var-given-an-element-of-a-kept-value-is-stale-once-the-statement-ends-it.maxon:37:3: 'Holder.make("z{i}")' is lent to 's', which is still used at line 38, so 'Holder.make("z{i}")' cannot be changed or moved here; change it after the last use of 's'
```
