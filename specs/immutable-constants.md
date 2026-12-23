---
feature: immutable-constants
status: experimental
keywords: [constant, let, module let, byte-string literal, ByteArray, frozen, freeze, thaw, Map key, Set element, E2013, E3197, E3900, E3102, E3005]
category: semantics
---

# A constant is built again at each use, and frozen data is a type of its own

## Documentation

A `let` of bytes, such as the module `let Name = b"abc"`, a `static let`, or a local `let` bound to a byte-string literal, and a
`b"…"` literal written inline, each build a fresh `ByteArray` where they are used. What one of them gave is written freely:
the `var` it was bound to, the field of the record it was stored into, the element it was pushed into and the result a
function returned are copies, and the constant reads as it was written, in every lap and for every thread.

A `let` is a read-only place: a `let` local, a `let` field, a `let` parameter and a payload that a `match` binds are not
written through (E2013), and the module `let` is no variable, so there is no place to write. A parameter that is written
is declared `mutates`, and one that is stored or returned whole is declared `consumes` (E3900).

Frozen data is a type of its own, `frozen with T`: `freeze(x)` turns an owned value into one, and nothing writes through it
(E3197), whether it is held by a `var`, a field, a parameter or a payload. A plain value is not accepted where a frozen
one is expected (E3005), so a frozen field or parameter is given `freeze(x)`. A slice is a view that owns nothing, so there
is nothing in it to freeze (E3910): the copy of it, `part.toArray()`, is what is frozen.

A `Map` key and a `Set` element are taken by the insertion, so the name that held one is not used afterwards (E3102). What a
`for` hands out, and a field read off a lent element or a borrowed parameter, is borrowed and is not moved into one (E3900):
write `.clone()`. A `Set` or `Map` of numbers is filled from the numbers of an array with no copy of the array.

## Tests

<!-- test: a-constant-module-let-stored-into-a-field-is-unchanged-by-a-write-through-the-field -->
A module `let` of bytes is built again at each use, so the `Tok` holds a copy of its own. Pushing through its `var` field changes that copy, and the constant, and a second `Tok` built from it, still hold three bytes.

```maxon
let Name = b"abc"

type Tok
	export var value as ByteArray

	static function named() returns Self
		return Self{value: Name}
	end 'named'
end 'Tok'

function main() returns ExitCode
	var t = Tok.named()
	t.value.push(100)
	let u = Tok.named()
	print("{t.value.count()} {Name.count()} {u.value.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 3 3
```

<!-- test: a-constant-module-let-passed-to-a-parameter-a-plain-field-keeps-is-read-only-for-the-caller -->
`create` only holds its parameter in the record it returns, so the constant `Name` is accepted and the `Tok` the caller gets is read-only: the caller reads it.

```maxon
let Name = b"abc"

type Tok
	export let value as ByteArray

	static function create(value ByteArray) returns Self
		return Self{value: value.clone()}
	end 'create'
end 'Tok'

function main() returns ExitCode
	let t = Tok.create(Name)
	print("{t.value.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: error.a-write-through-a-record-built-from-a-constant-module-let-is-refused -->
The `Tok` holds the bytes of `Name` in a `let` field, and a `let` field is not written through.

```maxon
let Name = b"abc"

type Tok
	export let value as ByteArray

	static function create(consumes value ByteArray) returns Self
		return Self{value: value}
	end 'create'
end 'Tok'

function main() returns ExitCode
	let t = Tok.create(Name)
	t.value.push(100)
	print("{t.value.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:14:4: 'value' is a let field and cannot be changed in place; declare it with 'var'
```

<!-- test: a-constant-local-let-passed-to-a-parameter-a-plain-field-keeps-is-read-only-for-the-caller -->
A `let` bound to a literal inside `main` is image data like a module `let`, and the `Tok` built from it is read-only for the caller.

```maxon
type Tok
	export let value as ByteArray

	static function create(value ByteArray) returns Self
		return Self{value: value.clone()}
	end 'create'
end 'Tok'

function main() returns ExitCode
	let name = b"abc"
	let t = Tok.create(name)
	print("{t.value.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: a-constant-static-let-passed-to-a-parameter-a-plain-field-keeps-is-read-only-for-the-caller -->
A `static let` bound to a literal is image data too, and the `Tok` built from it is read-only for the caller.

```maxon
type Tok
	export let value as ByteArray

	static function create(value ByteArray) returns Self
		return Self{value: value.clone()}
	end 'create'
end 'Tok'

type Names
	static let Alpha = b"abc"

	static function token() returns Tok
		return Tok.create(Names.Alpha)
	end 'token'
end 'Names'

function main() returns ExitCode
	let t = Names.token()
	print("{t.value.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: a-record-built-from-a-constant-static-let-is-written-without-changing-the-constant -->
A `static let` of bytes is built again at each use, so the `Tok` that `keep` pushes into the array holds a copy. Writing the `Tok` taken back out of the array leaves `Names.Alpha` at three bytes.

```maxon
typealias TokArray = Array with Tok

type Tok
	export var value as ByteArray

	static function create(consumes value ByteArray) returns Self
		return Self{value: value}
	end 'create'
end 'Tok'

type Names
	static let Alpha = b"abc"

	static function keep(mutates into TokArray)
		into.push(Tok.create(Names.Alpha))
	end 'keep'
end 'Names'

function main() returns ExitCode
	var toks = TokArray.create(0)
	Names.keep(toks)
	var t = try toks.remove(0) otherwise panic("keep pushed one token")
	t.value.push(100)
	print("{t.value.count()} {Names.Alpha.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 3
```

<!-- test: a-constant-module-let-is-stored-into-an-immutable-field -->
`value` is declared `immutable ByteArray`, and `create` takes its parameter with no word: storing it into an
`immutable` field is all `create` does, so the parameter takes immutable data.

```maxon
let Name = b"abc"

type Tok
	export let value as frozen with ByteArray

	static function create(value ByteArray) returns Self
		return Self{value: freeze(value.clone())}
	end 'create'
end 'Tok'

function main() returns ExitCode
	let t = Tok.create(Name)
	print("{t.value.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: a-constant-local-let-is-stored-into-an-immutable-field -->
```maxon
type Tok
	export let value as frozen with ByteArray

	static function create(value ByteArray) returns Self
		return Self{value: freeze(value.clone())}
	end 'create'
end 'Tok'

function main() returns ExitCode
	let name = b"abcd"
	let t = Tok.create(name)
	print("{t.value.count()} {name.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 4
```

<!-- test: constant-names-are-pushed-into-an-immutable-array-and-read-by-for -->
An array whose element is `immutable ByteArray` takes a module `let` and a local `let`, and `for` reads each name back.

```maxon
typealias NameArray = Array with ByteArray

let Alpha = b"alpha"

function main() returns ExitCode
	let beta = b"be"
	var names = NameArray.create(0)
	names.push(Alpha)
	names.push(beta)
	var total = 0 as Count
	for name in names 'eachName'
		total = try total + name.count() otherwise panic("out of range")
	end 'eachName'
	print("{names.count()} {total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 7
```

<!-- test: a-constant-module-let-pushed-into-an-array-is-unchanged-by-a-write-to-the-element -->
`names.push(Alpha)` stores a copy of the module `let`, so the element taken back out can be written and `Alpha` still reads `alpha`.

```maxon
typealias NameArray = Array with ByteArray

let Alpha = b"alpha"

function main() returns ExitCode
	var names = NameArray.create(0)
	names.push(Alpha)
	var e = names.remove(0)
	e.push(33)
	print("{e.count()} {Alpha.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6 5
```

<!-- test: error.a-write-through-a-constant-module-let-is-refused -->
A module `let` is not a variable, so `push` has no place to change.

```maxon
let Name = b"abc"

function main() returns ExitCode
	Name.push(100)
	print("{Name.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/immutable-constants/error.a-write-through-a-constant-module-let-is-refused.maxon:5:2: 'Name' is a module-level let, so the 'mutates' parameter 'self' cannot change it; bind a copy to a `var` and change that
```

<!-- test: error.a-write-through-a-frozen-field-built-from-a-constant-is-refused -->
`value` is `frozen with ByteArray`, so what it holds is not writable through any name that reads it.

```maxon
let Name = b"abc"

type Tok
	export let value as frozen with ByteArray

	static function create(consumes value frozen with ByteArray) returns Self
		return Self{value: value}
	end 'create'
end 'Tok'

function main() returns ExitCode
	let t = Tok.create(freeze(Name))
	t.value.push(100)
	print("{t.value.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:14:10: 'push' takes its receiver as mutates, and the contents of a frozen value are immutable and owned by it; call it on a copy: 'thaw(x).push(...)' gives an owned value
```

<!-- test: a-built-value-bound-by-let-is-not-constant -->
A `let` bound to a call is not image data: the buffer is written through its name and stored into a plain field.

```maxon
type Tok
	export let value as ByteArray

	static function create(value ByteArray) returns Self
		return Self{value: value.clone()}
	end 'create'
end 'Tok'

function main() returns ExitCode
	var buffer = ByteArray.create(0)
	buffer.push(1)
	buffer.push(2)
	let t = Tok.create(buffer)
	print("{t.value.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: a-fresh-frozen-name-is-stored-into-an-immutable-field -->
`freeze` turns the fresh buffer into `immutable` data where it enters the holder.

```maxon
type Tok
	export let value as frozen with ByteArray

	static function create(value ByteArray) returns Self
		return Self{value: freeze(value.clone())}
	end 'create'
end 'Tok'

function main() returns ExitCode
	let t = Tok.create(freeze(ByteArray.create(3)))
	print("{t.value.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: error.a-plain-value-is-refused-by-a-frozen-field-until-it-is-frozen -->
A frozen field takes a frozen value, and a `ByteArray` that is not frozen is a different type.

```maxon
type Tok
	export let value as frozen with ByteArray

	static function create(value ByteArray) returns Self
		return Self{value: value}
	end 'create'
end 'Tok'

function main() returns ExitCode
	let t = Tok.create(ByteArray.create(3))
	print("{t.value.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/immutable-constants/error.a-plain-value-is-refused-by-a-frozen-field-until-it-is-frozen.maxon:6:15: cannot assign a value of type 'ByteArray' to field 'value' of 'Tok', which holds 'frozen with ByteArray'
```

<!-- test: a-slice-of-a-frozen-source-is-copied-and-frozen-into-a-frozen-field -->
A slice is a view that owns nothing, so `head` copies the two bytes it takes from the frozen `src` with `toArray`, freezes the copy, and the `Tok` holds it.

```maxon
let Source = b"abcdef"

type Tok
	export let value as frozen with ByteArray

	static function create(consumes value frozen with ByteArray) returns Self
		return Self{value: value}
	end 'create'
end 'Tok'

function head(src frozen with ByteArray) returns Tok
	let part = try src.slice(0, endIndex: 2) otherwise panic("head: Source holds two bytes")
	return Tok.create(freeze(part.toArray()))
end 'head'

function main() returns ExitCode
	let t = head(freeze(Source))
	print("{t.value.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: error.a-slice-of-a-source-is-a-view-that-cannot-be-frozen -->
A slice is a plain view that owns nothing, so there is nothing in it to freeze: the copy of it is what `freeze` takes.

```maxon
type Tok
	export let value as frozen with ByteArray

	static function create(consumes value frozen with ByteArray) returns Self
		return Self{value: value}
	end 'create'
end 'Tok'

function head(src ByteArray) returns Tok
	let part = freeze(try src.slice(0, endIndex: 2) otherwise panic("head: the caller passes two bytes"))
	return Tok.create(part)
end 'head'

function main() returns ExitCode
	var bytes = ByteArray.create(4)
	let t = head(bytes)
	print("{t.value.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3910: <fragment>:11:20: 'ArrayView with Byte' is a plain value, which is immutable already and copied freely, so there is nothing to freeze: freeze a record, a union, a String or a collection
```

<!-- test: a-constant-module-let-is-read-by-a-reading-parameter-and-an-immutable-parameter -->
Neither parameter writes or keeps its argument, so both take image data.

```maxon
let Name = b"abc"

function reads(name ByteArray) returns Count
	return name.count()
end 'reads'

function needs(name frozen with ByteArray) returns Count
	return name.count()
end 'needs'

function main() returns ExitCode
	print("{reads(Name)} {needs(freeze(Name))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 3
```

<!-- test: error.a-parameter-the-callee-writes-is-refused-whatever-the-caller-passes -->
`grow` writes a parameter it does not take `mutates`, so the refusal is in `grow`, whatever the caller hands it.

```maxon
let Name = b"abc"

function grow(name ByteArray)
	name.push(100)
end 'grow'

function main() returns ExitCode
	grow(Name)
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:5:2: 'name' cannot be changed because 'name' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: a-result-built-from-a-constant-is-written-by-the-caller-without-changing-the-constant -->
A function that returns a module `let`, or a byte literal, hands its caller bytes of the caller's own, so the caller writes them and the next call still returns three.

```maxon
let Name = b"abc"

function nameOf() returns ByteArray
	return Name
end 'nameOf'

function literal() returns ByteArray
	return b"abc"
end 'literal'

function main() returns ExitCode
	var n = nameOf()
	n.push(100)
	var l = literal()
	l.push(100)
	print("{n.count()} {nameOf().count()} {l.count()} {literal().count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 3 4 3
```

<!-- test: an-immutable-result-returns-a-constant -->
```maxon
let Name = b"abc"

function nameOf() returns frozen with ByteArray
	return freeze(Name)
end 'nameOf'

type Tok
	export let value as frozen with ByteArray

	static function create(value ByteArray) returns Self
		return Self{value: freeze(value.clone())}
	end 'create'
end 'Tok'

function main() returns ExitCode
	let t = Tok.create(nameOf())
	print("{t.value.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: inline-byte-literal-is-immutable -->
An inline literal is image data like a constant `let`: it is stored into an `immutable` field and into an
`immutable` array element with no `freeze` and no copy.

```maxon
typealias NameArray = Array with ByteArray

type Tok
	export let value as frozen with ByteArray

	static function create(value ByteArray) returns Self
		return Self{value: freeze(value.clone())}
	end 'create'
end 'Tok'

function main() returns ExitCode
	let t = Tok.create(b"abc")
	var names = NameArray.create(0)
	names.push(b"de")
	print("{t.value.count()} {names.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 1
```

<!-- test: an-inline-byte-literal-passed-to-a-parameter-a-plain-field-keeps-is-read-only-for-the-caller -->
The `Tok` built from an inline byte literal is read-only for the caller, which reads it.

```maxon
type Tok
	export let value as ByteArray

	static function create(value ByteArray) returns Self
		return Self{value: value.clone()}
	end 'create'
end 'Tok'

function main() returns ExitCode
	let t = Tok.create(b"abc")
	print("{t.value.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: a-var-bound-to-a-byte-literal-and-written-leaves-the-next-evaluation-unchanged -->
A byte literal is built again each time it is evaluated, so the `var` of the second lap starts from three bytes again.

```maxon
function main() returns ExitCode
	for _ in 0 upto 2 'laps'
		var name = b"abc"
		name.push(100)
		print("{name.count()}\n")
	end 'laps'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4
4
```

<!-- test: a-clone-of-a-byte-literal-is-mutable -->
```maxon
function main() returns ExitCode
	var name = b"abc".clone()
	name.push(100)
	print("{name.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4
```

<!-- test: map-key-read-into-immutable-holder -->
A `Map` key slot is `immutable`: a literal is inserted as it is, and the key a `for` reads back is stored into an
`immutable` field with no copy.

```maxon
typealias CountMap = Map with (ByteArray, Count)

typealias CreditArray = Array with Credit

type Credit
	export let name as frozen with ByteArray

	static function create(name ByteArray) returns Self
		return Self{name: freeze(name.clone())}
	end 'create'
end 'Credit'

function main() returns ExitCode
	var counts = CountMap.create()
	counts.upsert(b"ab", value: 1)
	counts.upsert(b"cde", value: 2)
	var credits = CreditArray.create(0)
	for (name, _) in counts 'eachKey'
		credits.push(Credit.create(name))
	end 'eachKey'
	var total = 0 as Count
	for credit in credits 'eachCredit'
		total = try total + credit.name.count() otherwise panic("out of range")
	end 'eachCredit'
	print("{credits.count()} {total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 5
```

<!-- test: set-element-read-into-immutable-holder -->
A `Set` element slot is `immutable` as well: the element a `for` reads goes into an `immutable` field with no copy.

```maxon
typealias NameSet = Set with ByteArray

typealias CreditArray = Array with Credit

type Credit
	export let name as frozen with ByteArray

	static function create(name ByteArray) returns Self
		return Self{name: freeze(name.clone())}
	end 'create'
end 'Credit'

function main() returns ExitCode
	var names = NameSet.create()
	names.insert(b"ab")
	names.insert(b"cde")
	var credits = CreditArray.create(0)
	for name in names 'eachElement'
		credits.push(Credit.create(name))
	end 'eachElement'
	var total = 0 as Count
	for credit in credits 'eachCredit'
		total = try total + credit.name.count() otherwise panic("out of range")
	end 'eachCredit'
	print("{credits.count()} {total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 5
```

<!-- test: a-frozen-fresh-key-is-inserted-into-a-map-and-a-set -->
A name built at run time is frozen where it becomes a key or an element.

```maxon
typealias CountMap = Map with (ByteArray, Count)

typealias NameSet = Set with ByteArray

function main() returns ExitCode
	var counts = CountMap.create()
	counts.upsert(thaw(freeze(ByteArray.create(3))), value: 7)
	var names = NameSet.create()
	names.insert(thaw(freeze(ByteArray.create(2))))
	print("{counts.count()} {names.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 1
```

<!-- test: error.a-map-key-is-moved-in-so-the-name-is-not-written-after-the-insert -->
`upsert` takes its key, so the `var` that named it cannot be written afterwards to change a key the map holds.

```maxon
typealias CountMap = Map with (ByteArray, Count)

function main() returns ExitCode
	var counts = CountMap.create()
	var key = ByteArray.create(3)
	counts.upsert(key, value: 7)
	key.push(1)
	print("{counts.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:8:2: use of moved value 'key': its ownership moved to parameter 'key'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-set-element-is-moved-in-so-the-name-is-not-written-after-the-insert -->
`insert` takes its element, so the `var` that named it cannot be written afterwards to change an element the set holds.

```maxon
typealias NameSet = Set with ByteArray

function main() returns ExitCode
	var names = NameSet.create()
	var element = ByteArray.create(2)
	names.insert(element)
	element.push(9)
	print("{names.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:8:2: use of moved value 'element': its ownership moved to parameter 'element'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-map-literal-key-built-by-a-call-is-moved-in-so-the-name-is-not-written-after-it -->
`pick` hands back the array it was given, so the key of the literal is the array `buf` named, and `buf` cannot be written once the literal holds it.

```maxon
function pick(consumes a ByteArray) returns ByteArray
	return a
end 'pick'

function main() returns ExitCode
	var buf = ByteArray.create(3)
	let counts = [pick(buf): 1 as Count]
	buf.push(1)
	print("{counts.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:9:2: use of moved value 'buf': its ownership moved to parameter 'a'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-map-literal-key-is-accepted-once-it-is-frozen -->
```maxon
function main() returns ExitCode
	let counts = [freeze(ByteArray.create(3)): 1 as Count]
	print("{counts.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: error.a-union-holding-a-record-is-refused-by-a-frozen-parameter-until-it-is-frozen -->
A union with a payload is a different type from its frozen form, so a mutable `Slot` is refused by `keep`.

```maxon
type Box
	export var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'
end 'Box'

union Slot
	empty
	holding(box Box)
end 'Slot'

function keep(slot frozen with Slot) returns Count
	match slot 's'
		empty then return 0
		holding(box) then return box.n
	end 's'
end 'keep'

function main() returns ExitCode
	let slot = Slot.holding(Box.create())
	print("{keep(slot)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:24:10: argument type mismatch for 'slot': expected 'frozen with Slot', got 'Slot'
```

<!-- test: a-frozen-union-holding-a-record-is-accepted-by-an-immutable-parameter -->
```maxon
type Box
	export var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'
end 'Box'

union Slot
	empty
	holding(box Box)
end 'Slot'

function keep(slot frozen with Slot) returns Count
	match slot 's'
		empty then return 0
		holding(box) then return box.n
	end 's'
end 'keep'

function main() returns ExitCode
	let slot = freeze(Slot.holding(Box.create()))
	print("{keep(slot)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: a-scalar-key-and-element-need-no-freeze -->
A number carries no capability, so a `Map` key and a `Set` element of one is inserted as it is, in the program and in the library's generic bodies that insert type-parameter values.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyMap = Map with (Tally, Tally)

typealias TallySet = Set with Tally

function main() returns ExitCode
	var map = TallyMap.create()
	var seen = TallySet.create()
	let key = 4 as Tally
	map.upsert(key, value: 5)
	seen.insert(key)
	print("{map.count()} {seen.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 1
```

<!-- test: error.a-map-key-read-is-refused-by-a-field -->
The key a `for` reads is borrowed from the map, so a record that keeps it in a field is refused.

```maxon
typealias CountMap = Map with (ByteArray, Count)

typealias CreditArray = Array with Credit

type Credit
	export let name as ByteArray

	static function create(consumes name ByteArray) returns Self
		return Self{name: name}
	end 'create'
end 'Credit'

function main() returns ExitCode
	var counts = CountMap.create()
	counts.upsert(b"ab", value: 1)
	var credits = CreditArray.create(0)
	for (name, _) in counts 'eachKey'
		credits.push(Credit.create(name))
	end 'eachKey'
	print("{credits.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:19:30: 'name' is borrowed, not owned, so it cannot be moved into parameter 'name'; use 'name.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: immutable-names-share-across-a-service-send -->
A `Tok` holding a module `let` name is immutable already (every field is a `let` of an immutable type, so `freeze`
would be E3200), and a send hands the `Tok` over by move. Two `Tok`s built from the same name are sent to a service:
the name is image data, so the sends walk no counts and both read the same bytes.

```maxon
let Label = b"alpha"

type Tok
	export let value as frozen with ByteArray

	static function create(value ByteArray) returns Self
		return Self{value: freeze(value.clone())}
	end 'create'
end 'Tok'

service Sink
	var seen = 0 as Count

	static function create() returns Self
		return Self{}
	end 'create'

	export function keep(mutates self, tok frozen with Tok) returns Count
		self.seen = try self.seen + tok.value.count() otherwise panic("out of range")
		return self.seen
	end 'keep'
end 'Sink'

function main() returns ExitCode
	let sink = spawn Sink.create()
	let first = try await sink.keep(freeze(Tok.create(Label))) otherwise panic("main: a fresh sink answers keep")
	let second = try await sink.keep(freeze(Tok.create(Label))) otherwise panic("main: a fresh sink answers keep")
	sink.handle.shutdown()
	sink.wait()
	print("{first} {second} {Label.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 10 5
```

<!-- test: error.a-var-bound-to-frozen-data-and-written-is-refused -->
A `var` can be rebound, but what it holds is frozen, so it is not written through.

```maxon
function main() returns ExitCode
	var frozen = freeze(ByteArray.create(3))
	frozen.push(100)
	print("{frozen.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:4:9: 'push' takes its receiver as mutates, and the contents of a frozen value are immutable and owned by it; call it on a copy: 'thaw(x).push(...)' gives an owned value
```

<!-- test: error.a-write-through-a-frozen-field-of-a-var-is-refused -->
`data` is a frozen field, so no name that reads it writes it, whatever binds the holder.

```maxon
type Tok
	export var data as frozen with ByteArray

	static function create(consumes data frozen with ByteArray) returns Self
		return Self{data: data}
	end 'create'
end 'Tok'

function main() returns ExitCode
	var t = Tok.create(freeze(ByteArray.create(3)))
	t.data.push(100)
	print("{t.data.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:12:9: 'push' takes its receiver as mutates, and the contents of a frozen value are immutable and owned by it; call it on a copy: 'thaw(x).push(...)' gives an owned value
```

<!-- test: error.a-write-through-a-frozen-parameter-is-refused -->
```maxon
function grow(name frozen with ByteArray)
	name.push(100)
end 'grow'

function main() returns ExitCode
	grow(freeze(ByteArray.create(3)))
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:3:7: 'push' takes its receiver as mutates, and the contents of a frozen value are immutable and owned by it; call it on a copy: 'thaw(x).push(...)' gives an owned value
```

<!-- test: a-union-payload-declared-immutable-holds-a-constant-name -->
A union payload takes a capability word like a field: `named` holds image data, and the `match` reads it back as
`immutable`.

```maxon
let Alpha = b"alpha"

union Label
	named(text ByteArray)
	anonymous
end 'Label'

function describe(label Label) returns Count
	return match label 'which'
		named(text) gives text.count()
		anonymous gives 0
	end 'which'
end 'describe'

function main() returns ExitCode
	let label = Label.named(Alpha)
	let fresh = Label.named(thaw(freeze(ByteArray.create(4))))
	print("{describe(label)} {describe(fresh)} {describe(Label.anonymous)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 4 0
```

<!-- test: error.a-write-through-a-payload-bound-by-a-match-is-refused -->
A name a `match` binds to a payload is a read-only place, so the bytes the payload holds are not written through it.

```maxon
let Alpha = b"alpha"

union Label
	named(text ByteArray)
	anonymous
end 'Label'

function main() returns ExitCode
	let label = Label.named(Alpha)
	match label 'which'
		named(text) then text.push(1)
		anonymous then print("none\n")
	end 'which'
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:12:20: 'text' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = text.clone()', or change the subject itself instead of a binding of it
```

<!-- test: error.a-write-through-a-frozen-union-payload-is-refused -->
```maxon
union Label
	named(text frozen with ByteArray)
	anonymous
end 'Label'

function main() returns ExitCode
	let label = Label.named(freeze(ByteArray.create(4)))
	match label 'which'
		named(text) then text.push(1)
		anonymous then print("none\n")
	end 'which'
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:10:25: 'push' takes its receiver as mutates, and the contents of a frozen value are immutable and owned by it; call it on a copy: 'thaw(x).push(...)' gives an owned value
```

<!-- test: a-set-and-a-map-of-values-are-built-from-a-plain-mutable-array -->
A value type is copied freely, so a `Set` or `Map` of numbers takes each number of an array of them with no `freeze` and no copy, and the array stays writable.

```maxon
typealias Code = int(0 to 1000)

typealias CodeSet = Set with Code

typealias CodeMap = Map with (Code, Count)

function main() returns ExitCode
	var codes = [1 as Code, 2 as Code, 3 as Code].clone()
	var members = CodeSet.create()
	var byCode = CodeMap.create()
	for code in codes 'eachCode'
		members.insert(code)
		byCode.upsert(code, value: 1)
	end 'eachCode'
	codes.push(4 as Code)
	print("{members.count()} {byCode.count()} {codes.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 3 4
```

<!-- test: reads-of-an-immutable-slot-are-immutable -->
`get`, a `for` loop and a `Map` value all hand back `immutable` data when the slot is `immutable`, so each goes
straight into an `immutable` result or element.

```maxon
let Alpha = b"alpha"

typealias NameArray = Array with ByteArray

typealias NameMap = Map with (ByteArray, ByteArray)

function firstOf(names NameArray) returns frozen with ByteArray
	return freeze(try names.get(0).clone() otherwise panic("firstOf: the caller passes a name"))
end 'firstOf'

function lookup(byPath NameMap, path ByteArray) returns frozen with ByteArray
	return freeze(try byPath.get(path).clone() otherwise panic("lookup: the caller passes a stored path"))
end 'lookup'

function copyAll(names NameArray) returns NameArray
	var out = NameArray.create(0)
	for name in names 'eachName'
		out.push(name.clone())
	end 'eachName'
	return out
end 'copyAll'

function main() returns ExitCode
	var names = NameArray.create(0)
	names.push(Alpha)
	var byPath = NameMap.create()
	byPath.upsert(Alpha, value: Alpha)
	print("{firstOf(names).count()} {lookup(byPath, path: Alpha).count()} {copyAll(names).count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 5 1
```

<!-- test: a-map-get-result-takes-its-capability-from-the-value-slot-only -->
The key `Spelling` is immutable, and the value array `get` returns is the map's own, writable one: the result does not
join the key's capability.

```maxon
let Spelling = b"x"

let Declaring = b"decl"

typealias PathArray = Array with ByteArray

typealias PathMap = Map with (ByteArray, PathArray)

function main() returns ExitCode
	var byName = PathMap.create()
	byName.upsert(Spelling, value: PathArray.create(0))
	var sharers = (try byName.get(Spelling) otherwise panic("main: the key was just inserted")).clone()
	sharers.push(Declaring)
	print("{sharers.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-parameter-default-may-be-immutable-data-marked-or-not -->
A default value is checked against its parameter: an unmarked parameter only reads, so it accepts a constant and a
call that returns `immutable` data, and an `immutable` parameter takes them as well.

```maxon
let Preset = b"abc"

function standard() returns frozen with ByteArray
	return freeze(Preset)
end 'standard'

function lengthOf(name ByteArray = Preset) returns Count
	return name.count()
end 'lengthOf'

function lengthOfCall(name ByteArray = thaw(standard())) returns Count
	return name.count()
end 'lengthOfCall'

function lengthOfFrozen(name frozen with ByteArray = freeze(Preset)) returns Count
	return name.count()
end 'lengthOfFrozen'

function main() returns ExitCode
	print("{lengthOf()} {lengthOfCall()} {lengthOfFrozen()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 3 3
```

<!-- test: a-read-of-an-immutable-field-passed-to-an-immutable-parameter-does-not-freeze-its-holder -->
`label` is an `immutable` field, so `sigs.label` is frozen whoever holds it: `measure` hands it to a parameter that
needs frozen data and still writes `sigs`, and `sigs` stays a mutable parameter.

```maxon
type Sigs
	export var hits as Count
	export let label as frozen with ByteArray

	static function create() returns Self
		return Self{hits: 0, label: freeze(b"abc")}
	end 'create'
end 'Sigs'

function takes(name frozen with ByteArray) returns Count
	return name.count()
end 'takes'

function measure(mutates sigs Sigs) returns Count
	sigs.hits = try sigs.hits + 1 otherwise panic("out of range")
	return takes(sigs.label)
end 'measure'

function main() returns ExitCode
	var sigs = Sigs.create()
	let size = measure(sigs)
	print("{size} {sigs.hits}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 1
```

<!-- test: an-immutable-payload-read-through-a-result-does-not-freeze-the-record-the-result-came-from -->
`name` is the `immutable` payload of the union `memberOf` hands back out of `sigs`. `Chain.create` keeps it in an
`immutable` field, so it needs frozen data, and the payload already is: `sigs` is not asked to be frozen, and
`outer` writes it.

```maxon
export union Member
	one(name ByteArray)
	none
end 'Member'

type Sigs
	export var hits as Count
	export var last as Member

	static function create() returns Self
		return Self{hits: 0, last: Member.one(b"payload")}
	end 'create'

	export function memberOf(mutates self, qualified frozen with ByteArray) returns Member
		if qualified.isEmpty() 'empty'
			return self.last.clone()
		end 'empty'
		self.hits = try self.hits + 1 otherwise panic("out of range")
		return self.last.clone()
	end 'memberOf'
end 'Sigs'

type Chain
	export let name as frozen with ByteArray

	static function create(name frozen with ByteArray) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Chain'

function lookup(mutates sigs Sigs, written frozen with ByteArray) returns Chain
	match sigs.memberOf(written) 'claims'
		one(name) then return Chain.create(freeze(name.clone()))
		none then return Chain.create(written)
	end 'claims'
end 'lookup'

function outer(mutates sigs Sigs, written frozen with ByteArray) returns Chain
	sigs.hits = 5
	return lookup(sigs, written: written)
end 'outer'

function main() returns ExitCode
	var sigs = Sigs.create()
	let chain = outer(sigs, written: freeze(b"abc"))
	print("{chain.name.count()} {sigs.hits}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 6
```

<!-- test: a-call-declared-to-return-immutable-data-passed-to-a-frozen-need-does-not-freeze-the-receiver -->
`nameAt` is declared `returns immutable`, so its result is frozen however `table` is held: `reframe` writes `table` and
passes the result to `canon`, which needs frozen data, and `table` stays a mutable parameter.

```maxon
typealias NameList = Array with ByteArray

type Table
	export var names as NameList
	export var hits as Count

	static function create() returns Self
		return Self{names: NameList.create(0), hits: 0}
	end 'create'

	export function nameAt(index ElementIndex) returns frozen with ByteArray
		return freeze((try self.names.get(index) otherwise b"none").clone())
	end 'nameAt'

	export function intern(mutates self, name frozen with ByteArray)
		self.names.push(thaw(name))
		self.hits = try self.hits + 1 otherwise panic("out of range")
	end 'intern'
end 'Table'

function canon(name frozen with ByteArray) returns frozen with ByteArray
	return name.clone()
end 'canon'

function reframe(mutates table Table) returns frozen with ByteArray
	table.hits = try table.hits + 10 otherwise panic("out of range")
	return canon(table.nameAt(0))
end 'reframe'

function main() returns ExitCode
	var table = Table.create()
	table.intern(freeze(b"xy"))
	let name = reframe(table)
	print("{name.count()} {table.hits}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 11
```

<!-- test: a-method-returning-its-immutable-field-does-not-freeze-its-receiver -->
`labelOf` writes `self` and returns its `immutable` field: the result is frozen data whatever holds the receiver, so
`self` is not asked to be frozen, and `lookup` hands the result to a parameter that needs frozen data.

```maxon
type Sigs
	export var hits as Count
	export let label as frozen with ByteArray

	static function create() returns Self
		return Self{hits: 0, label: freeze(b"label")}
	end 'create'

	export function labelOf(mutates self) returns frozen with ByteArray
		self.hits = try self.hits + 1 otherwise panic("out of range")
		return self.label.clone()
	end 'labelOf'
end 'Sigs'

type Chain
	export let name as frozen with ByteArray

	static function create(name frozen with ByteArray) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Chain'

function lookup(mutates sigs Sigs) returns Chain
	return Chain.create(sigs.labelOf())
end 'lookup'

function main() returns ExitCode
	var sigs = Sigs.create()
	let chain = lookup(sigs)
	print("{chain.name.count()} {sigs.hits}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 1
```

<!-- test: error.a-mutable-field-read-passed-to-a-frozen-parameter-is-refused -->
`plain` is a plain field, so `sigs.plain` is not a frozen value, and `takes` refuses it whatever else `a3` does to `sigs`.

```maxon
type Sigs
	export var hits as Count
	export var plain as ByteArray

	static function create() returns Self
		return Self{hits: 0, plain: ByteArray.create(0)}
	end 'create'
end 'Sigs'

function takes(name frozen with ByteArray) returns Count
	return name.count()
end 'takes'

function a3(mutates sigs Sigs) returns Count
	sigs.hits = 1
	return takes(sigs.plain)
end 'a3'

function main() returns ExitCode
	var sigs = Sigs.create()
	let size = a3(sigs)
	print("{size}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/immutable-constants/error.a-mutable-field-read-passed-to-a-frozen-parameter-is-refused.maxon:17:9: argument type mismatch for 'name': expected 'frozen with ByteArray', got 'ByteArray'
```

<!-- test: an-immutable-element-fills-an-immutable-struct-field -->
An element of an `Array with immutable ByteArray` is frozen data, so it fills a field declared `immutable ByteArray`
with nothing copied.

```maxon
typealias NameList = Array with ByteArray

type Window
	export let label as frozen with ByteArray
	export let depth as Count

	static function create(label frozen with ByteArray, depth Count) returns Self
		return Self{label: label.clone(), depth: depth}
	end 'create'
end 'Window'

function main() returns ExitCode
	var names = NameList.create(0)
	names.push(b"outer")
	let first = names.get(0)
	let window = Window.create(freeze(first.clone()), depth: 1)
	print("{window.label.count()} {window.depth}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 1
```

<!-- test: an-immutable-element-fills-a-one-word-union-payload -->
A union whose only payload case holds one `immutable` word takes an element of an `Array with immutable ByteArray`
and is stored into a `var` field.

```maxon
typealias NameList = Array with ByteArray

union Source
	file
	body(name ByteArray)
end 'Source'

type Holder
	export var source as Source

	static function create() returns Self
		return Self{source: Source.file}
	end 'create'

	export function keep(mutates self, name frozen with ByteArray)
		self.source = Source.body(thaw(name))
	end 'keep'

	export function size() returns Count
		return match self.source 'which'
			file gives 0
			body(name) gives name.count()
		end 'which'
	end 'size'
end 'Holder'

function main() returns ExitCode
	var names = NameList.create(0)
	names.push(b"unit")
	let first = names.get(0)
	var holder = Holder.create()
	holder.keep(freeze(first.clone()))
	print("{holder.size()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4
```

<!-- test: an-immutable-element-fills-the-second-payload-case-of-a-boxed-union -->
A union with two payload cases is boxed, and its second case takes `immutable` elements of an
`Array with immutable ByteArray` as well.

```maxon
typealias NameList = Array with ByteArray

union Shape
	named(name ByteArray)
	pair(left ByteArray, right ByteArray)
end 'Shape'

function weigh(shape Shape) returns Count
	return match shape 'which'
		named(name) gives name.count()
		pair(left, right) gives left.count() + right.count()
	end 'which'
end 'weigh'

function main() returns ExitCode
	var names = NameList.create(0)
	names.push(b"ab")
	names.push(b"cde")
	let first = names.get(0)
	let second = names.get(1)
	let shape = Shape.pair(first.clone(), right: second.clone())
	print("{weigh(shape)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5
```

<!-- test: an-immutable-field-read-off-a-parameter-arrays-element-goes-into-a-set -->
`name` is an `immutable` field, so reading it off an element of an unmarked array parameter hands the set data nobody
else can write: no clone, no `freeze`.

```maxon
typealias NameSet = Set with ByteArray

typealias NameMap = Map with (ByteArray, Count)

typealias FuncArray = Array with Func

type Func
	let name as frozen with ByteArray

	static function create(name frozen with ByteArray) returns Func
		return Self{name: name.clone()}
	end 'create'

	static function namesOf(functions FuncArray) returns NameSet
		var names = NameSet.create()
		let func = try functions.get(0) otherwise panic("namesOf: the caller passes a function")
		names.insert(thaw(func.name))
		return names
	end 'namesOf'

	static function countsOf(functions FuncArray) returns NameMap
		var counts = NameMap.create()
		let func = try functions.get(0) otherwise panic("countsOf: the caller passes a function")
		counts.upsert(thaw(func.name), value: 1)
		return counts
	end 'countsOf'
end 'Func'

function main() returns ExitCode
	var functions = FuncArray.create(0)
	functions.push(Func.create(freeze(b"alpha")))
	print("{Func.namesOf(functions).count()} {Func.countsOf(functions).count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 1
```

<!-- test: error.a-field-read-off-a-parameter-arrays-element-is-refused-by-a-set -->
`name` is a field of an element that `functions` lends, so the element's name is not the set's to take.

```maxon
typealias NameSet = Set with ByteArray

typealias FuncArray = Array with Func

type Func
	let name as ByteArray

	static function create(consumes name ByteArray) returns Func
		return Self{name: name}
	end 'create'

	static function namesOf(functions FuncArray) returns NameSet
		var names = NameSet.create()
		let func = try functions.get(0) otherwise panic("namesOf: the caller passes a function")
		names.insert(func.name)
		return names
	end 'namesOf'
end 'Func'

function main() returns ExitCode
	var functions = FuncArray.create(0)
	functions.push(Func.create(b"alpha".clone()))
	print("{Func.namesOf(functions).count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:16:21: 'func.name' is borrowed, not owned, so it cannot be moved into parameter 'element'; use 'func.name.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-set-of-values-is-built-from-an-array-literal -->
```maxon
typealias Code = int(0 to 1000)

typealias CodeSet = Set with Code

function main() returns ExitCode
	let members = CodeSet from [1 as Code, 2 as Code, 2 as Code]
	print("{members.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: a-set-of-names-is-built-from-an-array-literal-of-names -->
```maxon
typealias NameSet = Set with ByteArray

function main() returns ExitCode
	let members = NameSet from [b"ab", b"cd", b"ab"]
	print("{members.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: error.a-for-element-is-refused-by-a-set-of-names -->
A set keeps what it is given, and the element a `for` reads is borrowed from the array that other names may write.

```maxon
typealias NameSet = Set with ByteArray

typealias NameArray = Array with ByteArray

function main() returns ExitCode
	var names = NameArray.create(0)
	names.push(b"ab".clone())
	var members = NameSet.create()
	for name in names 'each'
		members.insert(name)
	end 'each'
	names.push(b"cd".clone())
	print("{members.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:11:18: 'name' is borrowed, not owned, so it cannot be moved into parameter 'element'; use 'name.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-map-of-text-keys-is-built-from-a-dictionary-literal -->
```maxon
function main() returns ExitCode
	let ranks = ["ab": 1 as Count, "cd": 2 as Count]
	print("{ranks.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: a-map-of-values-is-built-from-a-dictionary-literal -->
```maxon
typealias Code = int(0 to 1000)

function main() returns ExitCode
	let ranks = [1 as Code: 1 as Count, 2 as Code: 2 as Count]
	print("{ranks.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: an-unmarked-parameter-passed-to-an-immutable-parameter-is-inferred-frozen -->
`wrap` marks nothing: passing `name` to the `immutable` parameter that keeps it makes `wrap` take frozen data, and
a frozen argument is all it needs.

```maxon
type Holder
	export let name as frozen with ByteArray

	static function create(name frozen with ByteArray) returns Holder
		return Self{name: name.clone()}
	end 'create'
end 'Holder'

function wrap(name ByteArray) returns Holder
	return Holder.create(freeze(name.clone()))
end 'wrap'

function main() returns ExitCode
	print("{wrap(b"abc").name.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: error.a-plain-parameter-is-refused-by-a-frozen-parameter -->
`wrap` takes a plain `ByteArray`, so handing it on where `Holder.create` takes a frozen one is refused inside `wrap`.

```maxon
type Holder
	export let name as frozen with ByteArray

	static function create(consumes name frozen with ByteArray) returns Holder
		return Self{name: name}
	end 'create'
end 'Holder'

function wrap(name ByteArray) returns Holder
	return Holder.create(name)
end 'wrap'

function main() returns ExitCode
	print("{wrap(b"abc".clone()).name.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/immutable-constants/error.a-plain-parameter-is-refused-by-a-frozen-parameter.maxon:11:16: argument type mismatch for 'name': expected 'frozen with ByteArray', got 'ByteArray'
```

<!-- test: a-match-expression-with-a-panic-arm-returns-a-declared-immutable-result -->
The arm that panics yields no value, so it does not make the merged result mutable.

```maxon
union Kind
	managed
	scalar
end 'Kind'

function constant() returns frozen with ByteArray
	return freeze(b"retain")
end 'constant'

function pick(kind Kind) returns frozen with ByteArray
	return match kind 'k'
		managed gives constant()
		scalar panic("pick: a scalar has no callee")
	end 'k'
end 'pick'

function main() returns ExitCode
	print("{pick(Kind.managed).count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6
```

<!-- test: an-all-let-record-read-from-an-element-is-stored-into-a-plain-payload -->
A record whose fields are all `let` values has no writer, so a read of it stores anywhere.

```maxon
typealias LocationArray = Array with Location

type Location
	export let path as String

	static function create(path String) returns Location
		return Self{path: path.clone()}
	end 'create'
end 'Location'

union Origin
	declaredIn(site Location)
end 'Origin'

function originOf(files LocationArray) returns Origin
	return Origin.declaredIn(try files.get(0).clone() otherwise panic("originOf: no files"))
end 'originOf'

function main() returns ExitCode
	var files = LocationArray.create(0)
	files.push(Location.create("a.maxon"))
	match originOf(files) 'origin'
		declaredIn(site) then print("{site.path}\n")
	end 'origin'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a.maxon
```

<!-- test: a-record-of-let-values-is-a-map-key-and-a-set-element-with-no-freeze -->
A record whose every field is a `let` value (`FilePath`) is itself a value: `immutable` over it means the type, so a
fresh one enters a `Map` key or a `Set` element with no `freeze`.

```maxon
typealias PathSet = Set with FilePath

typealias PathCounts = Map with (FilePath, Count)

function main() returns ExitCode
	var paths = PathSet.create()
	paths.insert(FilePath from "a.txt")
	var counts = PathCounts.create()
	counts.upsert(FilePath from "b.txt", value: 2)
	let again = FilePath from "a.txt"
	print("{paths.count()} {counts.count()} {paths.contains(again)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 1 true
```

<!-- test: a-constant-record-of-let-values-is-stored-in-a-plain-field -->
`LogLevel.info` is a constant of an all-`let` record, so a plain field holds it and nothing is pinned.

```maxon
type Holder
	export var level as LogLevel

	static function create(level LogLevel) returns Holder
		return Self{level: level.clone()}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let holder = Holder.create(LogLevel.info)
	print("{holder.level.rank}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: a-record-of-let-values-crosses-a-message-with-no-capability-word -->
`Reading` holds only `let` numbers, so it is a value on a message like a `String`.

```maxon
typealias Total = int(0 to 1000000)

type Reading
	export let label as String
	export let amount as Total

	static function create(label String, amount Total) returns Self
		return Self{label: label.clone(), amount: amount}
	end 'create'
end 'Reading'

service Meter
	var total as Total

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, reading Reading) returns Total
		self.total = try self.total + reading.amount otherwise panic("out of range")
		return self.total
	end 'add'
end 'Meter'

function main() returns ExitCode
	let meter = spawn Meter.create()
	let reading = Reading.create("five", amount: 5)
	let first = try await meter.add(reading) otherwise panic("main: a fresh meter answers add")
	let second = try await meter.add(Reading.create("seven", amount: 7)) otherwise panic("main: a fresh meter answers add")
	meter.handle.shutdown()
	meter.wait()
	print("{first} {second}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 12
```

<!-- test: a-lookup-with-an-immutable-key-and-a-fresh-fallback-is-written -->
The key is `immutable`, but the value the lookup answers is read from the map's value slot, so `lines` is writable.

```maxon
typealias CountArray = Array with Count

typealias LinesMap = Map with (ByteArray, CountArray)

typealias TokenArray = Array with Token

type Token
	export let value as frozen with ByteArray

	static function create(value frozen with ByteArray) returns Token
		return Self{value: value.clone()}
	end 'create'
end 'Token'

function collect(tokens TokenArray) returns LinesMap
	var built = LinesMap.create()
	for tok in tokens 'eachToken'
		var lines = (try built.get(tok.value) otherwise CountArray.create(0)).clone()
		lines.push(1)
		built.upsert(thaw(tok.value), value: lines.clone())
	end 'eachToken'
	return built
end 'collect'

function main() returns ExitCode
	var tokens = TokenArray.create(0)
	tokens.push(Token.create(freeze(b"a")))
	tokens.push(Token.create(freeze(b"a")))
	print("{collect(tokens).count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: an-arm-returns-an-immutable-result-beside-an-arm-that-panics-over-an-owned-payload -->
The arm that panics returns no value, so the one arm that returns decides the result.

```maxon
typealias CountArray = Array with Count

type Bag
	export let items as CountArray

	static function create() returns Bag
		return Self{items: CountArray.create(0)}
	end 'create'
end 'Bag'

union Lookup
	found(bag Bag)
	notFound
end 'Lookup'

function lookup(flag bool) returns Lookup
	return Lookup.found(Bag.create()) if flag else Lookup.notFound
end 'lookup'

function constant() returns frozen with ByteArray
	return freeze(b"abc")
end 'constant'

function viaMatch() returns frozen with ByteArray
	match lookup(true) 'resolve'
		notFound then panic("viaMatch: nothing")
		found(bag) then return constant() if bag.items.count() > 100 else constant()
	end 'resolve'
end 'viaMatch'

function main() returns ExitCode
	print("{viaMatch().count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: an-immutable-constant-is-returned-past-two-owned-locals -->
Every owned local is dropped on the way out, and the one return still carries the constant's class.

```maxon
typealias CountArray = Array with Count

type Bag
	export let items as CountArray

	static function create() returns Bag
		return Self{items: CountArray.create(0)}
	end 'create'
end 'Bag'

function pick() returns frozen with ByteArray
	let first = Bag.create()
	let second = Bag.create()
	print("{first.items.count() + second.items.count()}\n")
	return freeze(b"picked")
end 'pick'

function main() returns ExitCode
	print("{pick().count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
6
```

<!-- test: a-name-read-through-a-result-chain-keeps-its-immutable-element -->
An element of an array of `immutable` names stays `immutable` when the array is reached through a call result.

```maxon
typealias NameRoster = Array with ByteArray

type Frozen
	export let texts as NameRoster

	static function of(texts NameRoster) returns Frozen
		return Self{texts: texts.clone()}
	end 'of'
end 'Frozen'

union Base
	none
	over(frozen Frozen)
end 'Base'

type Holder
	let base as Base

	static function create(base Base) returns Holder
		return Self{base: base.clone()}
	end 'create'

	function names() returns Frozen
		return match self.base 'base'
			none panic("not an overlay")
			over(frozen) gives frozen.clone()
		end 'base'
	end 'names'

	function nameOf(id ElementIndex) returns frozen with ByteArray
		return freeze(try self.names().texts.get(id).clone() otherwise panic("oob"))
	end 'nameOf'
end 'Holder'

function main() returns ExitCode
	var texts = NameRoster.create(1, zeroed: false)
	texts.push(b"a")
	let h = Holder.create(Base.over(Frozen.of(texts)))
	let n = h.nameOf(0)
	print("{n.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-tuple-destructured-from-a-method-result-is-stored-and-written -->
A name bound by `var (a, b) = self.method()` is the method's data, so it is stored into a field and written there without reaching the copies the method kept.

```maxon
typealias Slot = int(0 to 100)

typealias BlockArray = Array with Block

type Block
	export let id as Slot
	export var heat as Slot

	static function create(id Slot, heat Slot) returns Block
		return Self{id: id, heat: heat}
	end 'create'
end 'Block'

type Walker
	export var current as Block
	export var blocks as BlockArray

	static function create() returns Walker
		var blocks = BlockArray.create(0)
		blocks.push(Block.create(0, heat: 0))
		return Self{current: Block.create(9, heat: 0), blocks: blocks}
	end 'create'

	function branch(mutates self, heat Slot) returns (Block, Block)
		let first = Block.create(1, heat: heat)
		let second = Block.create(2, heat: 0)
		self.blocks.push(first.clone())
		self.blocks.push(second.clone())
		return (first, second)
	end 'branch'

	function go(mutates self, heat Slot)
		var (refused, accepted) = self.branch(heat)
		refused.heat = try refused.heat + 1 otherwise 0
		self.current = accepted
		self.current = refused
	end 'go'
end 'Walker'

function main() returns ExitCode
	var walker = Walker.create()
	walker.go(3)
	let kept = try walker.blocks.get(1) otherwise panic("branch kept two blocks")
	print("{walker.current.id} {walker.current.heat} {kept.heat}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 4 3
```

<!-- test: a-constant-name-kept-by-a-field-an-element-and-a-map-key-is-frozen-into-an-array -->
A constant name stored in an `immutable` field, an `immutable` array element and a map key is the one image record, never a
copy. Reading it back out of each holder and freezing the arrays that hold it neither copies it nor aborts the freeze.

```maxon
typealias Names = Array with ByteArray

typealias Counts = Map with (ByteArray, ElementIndex)

type Token
	export let value as frozen with ByteArray

	static function create(value frozen with ByteArray) returns Token
		return Self{value: value.clone()}
	end 'create'
end 'Token'

typealias Tokens = Array with Token

function frozenCopyOf(names Names) returns frozen with Names
	var frozen = Names.create(names.count(), zeroed: false) as Names
	for name in names 'eachName'
		frozen.push(name.clone())
	end 'eachName'
	return freeze(frozen)
end 'frozenCopyOf'

function main() returns ExitCode
	var tokens = Tokens.create(0)
	tokens.push(Token.create(freeze(b"generateRung")))
	tokens.push(Token.create(freeze(b"abc")))
	var counts = Counts.create()
	counts.upsert(b"generateRung", value: 1)
	counts.upsert(b"abc", value: 2)
	var names = Names.create(0)
	for token in tokens 'eachToken'
		names.push(thaw(token.value))
	end 'eachToken'
	for (key, _) in counts 'eachKey'
		names.push(key.clone())
	end 'eachKey'
	let first = frozenCopyOf(names)
	let second = frozenCopyOf(names)
	print("{first.count()} {second.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 4
```

<!-- test: a-clone-of-a-record-holding-a-frozen-name-is-sent-to-an-async-worker -->
Cloning a record shares the frozen name it holds instead of copying it, so each clone moves to its async worker and every count is read.

```maxon
let Label = b"alpha"

type Tok
	export let value as frozen with ByteArray

	static function create(consumes value frozen with ByteArray) returns Self
		return Self{value: value}
	end 'create'
end 'Tok'

function measure(consumes tok Tok) returns Count
	return tok.value.count()
end 'measure'

function built() returns frozen with ByteArray
	var bytes = ByteArray.create(0) as ByteArray
	bytes.push(1)
	bytes.push(2)
	bytes.push(3)
	return freeze(bytes)
end 'built'

function main() returns ExitCode
	let tok = Tok.create(freeze(Label))
	let copy = tok.clone()
	let again = copy.clone()
	let first = async measure(copy)
	let second = async measure(again)
	let frozen = Tok.create(built())
	let third = async measure(frozen.clone())
	print("{await first} {await second} {await third} {tok.value.count()} {frozen.value.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 5 3 5 3
```

<!-- test: a-constant-name-stored-into-a-plain-union-payload-is-not-written-through-it -->
A union payload built from a constant name holds its own copy. The `match consumes` hands the payload to `bump`, which writes it, and the constant keeps its five bytes.

```maxon
let Alpha = b"alpha"

union Label
	named(text ByteArray)
	anonymous
end 'Label'

function bump(consumes text ByteArray)
	var owned = text
	owned.push(1)
	print("{owned.count()}\n")
end 'bump'

function main() returns ExitCode
	let label = Label.named(Alpha)
	match consumes label 'which'
		named(text) then bump(text)
		anonymous then print("none\n")
	end 'which'
	print("{Alpha.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6
5
```

<!-- test: a-record-built-from-an-inline-byte-literal-owns-its-own-bytes -->
A byte literal in a call is a fresh `ByteArray` each time it is evaluated, so the `Tok` built from one owns it. Writing the first `Tok` before it goes into the array leaves the second, built from the same literal, at three bytes.

```maxon
typealias TokArray = Array with Tok

type Tok
	export var value as ByteArray

	static function create(consumes value ByteArray) returns Self
		return Self{value: value}
	end 'create'
end 'Tok'

function main() returns ExitCode
	var toks = TokArray.create(0)
	var first = Tok.create(b"abc")
	first.value.push(1)
	toks.push(first)
	toks.push(Tok.create(b"abc"))
	let a = toks.get(0)
	let b = toks.get(1)
	print("{toks.count()} {a.value.count()} {b.value.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 4 3
```

<!-- test: a-constant-name-handed-through-a-plain-parameter-into-a-map-is-cloned-into-it -->
`record` takes its name and identity as plain parameters and files clones of them under a `Map` key and value, so the map owns its bytes while the constants stay as they were. The registry moves into a service, which reads the same two entries.

```maxon
typealias NominalMap = Map with (ByteArray, ByteArray)

let HashName = b"HashValue"
let OrderName = b"Ordering"

type Registry
	var nominals as NominalMap

	static function create() returns Registry
		return Self{nominals: NominalMap.create()}
	end 'create'

	function record(mutates self, name ByteArray, identity ByteArray)
		self.nominals.upsert(name.clone(), value: identity.clone())
	end 'record'

	function count() returns ElementIndex
		return self.nominals.count()
	end 'count'
end 'Registry'

function identityOf(name ByteArray) returns ByteArray
	return name.clone()
end 'identityOf'

service Shelf
	var registry as Registry

	static function create(consumes registry Registry) returns Self
		return Self{registry: registry}
	end 'create'

	export function size() returns ElementIndex
		return self.registry.count()
	end 'size'
end 'Shelf'

function main() returns ExitCode
	var registry = Registry.create()
	registry.record(HashName, identity: identityOf(HashName))
	registry.record(OrderName, identity: identityOf(OrderName))
	let before = registry.count()
	let shelf = spawn Shelf.create(registry)
	let after = try await shelf.size() otherwise 0
	print("{before} {after}\n")
	shelf.handle.shutdown()
	shelf.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 2
```

<!-- test: a-function-returning-an-inline-byte-literal-hands-back-a-fresh-array -->
A byte literal in a `return` is a fresh `ByteArray` each time it is evaluated, so the caller that writes the result changes only its own copy, and the next call returns three bytes again.

```maxon
function nameOf() returns ByteArray
	return b"abc"
end 'nameOf'

function main() returns ExitCode
	var name = nameOf()
	name.push(100)
	print("{name.count()} {nameOf().count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 3
```
