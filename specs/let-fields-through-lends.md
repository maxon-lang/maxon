---
feature: let-fields-through-lends
status: stable
keywords: [let, field, borrowed, lend, returns borrowed, mutates self, exchange, E2013, E3926]
category: memory
---
# A `let` field through a lend (E2013, E3926) — nothing changes it

## Documentation

A `let` field is read-only wherever it is reached, and so is every place inside it: a field of it at any depth, an
element of an array it holds, a member of a tuple it holds, or a union's payload. That holds for a path
the program writes and for a place a method lends, which gives its caller the access it would have to the place if it
named the place itself.

- A `mutates self` method lends a place to be changed, so it returns no place reached through a `let` field: **E3926**
  at the returned value. Declare the field `var`, or lend the place from a method with a `let` receiver where one would
  compile: it can call no `mutates self` method on `self`, and meets no `mutates self` requirement.
- A `let` field selected from a place that a call lends is a `let` field: **E2013** at the change, and **E3926** where a
  `mutates self` method returns it.
- A method with a `let` receiver that returns a place reached through a `let` field on any `return` lends what it
  returns only to be read, on whatever receiver it is called: a change through it is **E2013**.

Construction is no change through a path: a literal sets a `let` field, a `consumes self` method builds its type again,
and a value moved out of a `let` field is its new owner's to change.

## Tests

<!-- test: error.a-mutates-self-method-lends-no-let-field -->
### A `mutates self` method lends no `let` field
`createIterator` would lend the `let` field `word` to be changed.

```maxon
typealias Num = int(0 to 1000)

type Cursor implements Iterator with Num
	export var at as Num

	static function create() returns Self
		return Self{at: 1}
	end 'create'

	function current() returns Num
		return self.at
	end 'current'

	function advance(mutates self) throws IterationError
		if self.at >= 3 then throw IterationError.exhausted
		self.at = self.at + 1
	end 'advance'
end 'Cursor'

type Holder
	export let word as Cursor

	static function create() returns Self
		return Self{word: Cursor.create()}
	end 'create'

	function createIterator(mutates self) returns borrowed Cursor
		return self.word
	end 'createIterator'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.createIterator().at = 7
	print("{h.word.at}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/let-fields-through-lends/error.a-mutates-self-method-lends-no-let-field.maxon:29:15: 'createIterator' lends a place to be changed, and 'self.word' lies in the let field 'word', which nothing may change; declare it with 'var', or lend it from a method with a 'let' receiver, which lends it to be read
```

<!-- test: error.a-for-over-a-collection-moves-no-let-cursor -->
### A `for` moves no `let` cursor
A `for` over `h` would advance the cursor that `createIterator` lends, which is the `let` field `word`.

```maxon
typealias Num = int(0 to 1000)

type Cursor implements Iterator with Num
	export var at as Num

	static function create() returns Self
		return Self{at: 1}
	end 'create'

	function current() returns Num
		return self.at
	end 'current'

	function advance(mutates self) throws IterationError
		if self.at >= 3 then throw IterationError.exhausted
		self.at = self.at + 1
	end 'advance'
end 'Cursor'

type Holder
	export let word as Cursor

	static function create() returns Self
		return Self{word: Cursor.create()}
	end 'create'

	function createIterator(mutates self) returns borrowed Cursor throws IterationError
		return self.word
	end 'createIterator'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	for x in h 'walk'
		print("{x}\n")
	end 'walk'
	print("{h.word.at}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/let-fields-through-lends/error.a-for-over-a-collection-moves-no-let-cursor.maxon:29:15: 'createIterator' lends a place to be changed, and 'self.word' lies in the let field 'word', which nothing may change; declare it with 'var', or lend it from a method with a 'let' receiver, which lends it to be read
```

<!-- test: error.a-mutates-self-method-lends-no-place-inside-a-let-field -->
### No place inside a `let` field
`word` is a `var` field of the record that the `let` field `outer` holds.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

type Outer
	export var word as Word

	static function create() returns Self
		return Self{word: Word.create(1)}
	end 'create'
end 'Outer'

type Holder
	export let outer as Outer

	static function create() returns Self
		return Self{outer: Outer.create()}
	end 'create'

	function lend(mutates self) returns borrowed Word
		return self.outer.word
	end 'lend'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.lend().at = 7
	print("{h.outer.word.at}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/let-fields-through-lends/error.a-mutates-self-method-lends-no-place-inside-a-let-field.maxon:28:21: 'lend' lends a place to be changed, and 'self.outer.word' lies in the let field 'outer', which nothing may change; declare it with 'var', or lend it from a method with a 'let' receiver, which lends it to be read
```

<!-- test: error.a-mutates-self-method-lends-no-member-of-a-let-tuple -->
### No member of a `let` tuple
`pair.0` is a member of the tuple that the `let` field `pair` holds.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

type Holder
	export let pair as (Word, Num)

	static function create() returns Self
		return Self{pair: (Word.create(1), 1)}
	end 'create'

	function lend(mutates self) returns borrowed Word
		return self.pair.0
	end 'lend'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.lend().at = 7
	print("{h.pair.0.at}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/let-fields-through-lends/error.a-mutates-self-method-lends-no-member-of-a-let-tuple.maxon:20:20: 'lend' lends a place to be changed, and 'self.pair.0' lies in the let field 'pair', which nothing may change; declare it with 'var', or lend it from a method with a 'let' receiver, which lends it to be read
```

<!-- test: error.a-mutates-self-method-lends-no-let-union -->
### No `let` union
The caller would replace the union that the `let` field `shape` holds.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

union Shape
	box(w Word)
	empty
end 'Shape'

type Holder
	export let shape as Shape

	static function create() returns Self
		return Self{shape: Shape.box(Word.create(1))}
	end 'create'

	function lend(mutates self) returns borrowed Shape
		return self.shape
	end 'lend'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	_ = exchange(h.lend(), value: Shape.empty)
	let boxed = match h.shape 's'
		box(w) gives w.at
		empty gives 0
	end 's'
	print("{boxed}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/let-fields-through-lends/error.a-mutates-self-method-lends-no-let-union.maxon:25:15: 'lend' lends a place to be changed, and 'self.shape' lies in the let field 'shape', which nothing may change; declare it with 'var', or lend it from a method with a 'let' receiver, which lends it to be read
```

<!-- test: error.a-mutates-self-method-lends-no-let-option -->
### No `let` `Slot`
The caller would replace the `Slot` that the `let` field `maybe` holds.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

typealias WordSlot = Slot with Word

type Holder
	export let maybe as WordSlot

	static function create() returns Self
		return Self{maybe: WordSlot.held(Word.create(1))}
	end 'create'

	function lend(mutates self) returns borrowed WordSlot
		return self.maybe
	end 'lend'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	_ = exchange(h.lend(), value: WordSlot.free)
	let held = match h.maybe 'm'
		held(w) gives w.at
		free gives 0
	end 'm'
	print("{held}\n")
	return 0
end 'main'

union Slot uses T
	held(value T)
	free
end 'Slot'
```
```maxoncstderr
error E3926: specs/let-fields-through-lends/error.a-mutates-self-method-lends-no-let-option.maxon:22:15: 'lend' lends a place to be changed, and 'self.maybe' lies in the let field 'maybe', which nothing may change; declare it with 'var', or lend it from a method with a 'let' receiver, which lends it to be read
```

<!-- test: error.a-mutates-self-method-lends-no-let-array -->
### No `let` array
The callers would grow the array that the `let` field `words` holds, and change its elements.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

typealias Words = Array with Word

type Holder
	export let words as Words

	static function create() returns Self
		return Self{words: [Word.create(1)]}
	end 'create'

	function lend(mutates self) returns borrowed Words
		return self.words
	end 'lend'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.lend().push(Word.create(2))
	for mutates w in h.lend() 'each'
		w.at = 7
	end 'each'
	print("{h.words.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/let-fields-through-lends/error.a-mutates-self-method-lends-no-let-array.maxon:22:15: 'lend' lends a place to be changed, and 'self.words' lies in the let field 'words', which nothing may change; declare it with 'var', or lend it from a method with a 'let' receiver, which lends it to be read
```

<!-- test: error.a-mutates-self-method-lends-no-element-of-a-let-array -->
### No element of a `let` array
`get` lends with the access that the method has to `words`, which is read-only.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

typealias Words = Array with Word

type Holder
	export let words as Words

	static function create() returns Self
		return Self{words: [Word.create(1)]}
	end 'create'

	function lend(mutates self) returns borrowed Word
		return try self.words.get(0) otherwise panic("empty")
	end 'lend'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.lend().at = 7
	print("{h.words.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/let-fields-through-lends/error.a-mutates-self-method-lends-no-element-of-a-let-array.maxon:22:10: 'lend' lends a place to be changed, and 'self.words' lies in the let field 'words', which nothing may change; declare it with 'var', or lend it from a method with a 'let' receiver, which lends it to be read
```

<!-- test: error.a-mutates-self-method-lends-no-let-field-of-what-another-lends -->
### No `let` field of what another method lends
`first` lends `item` to be changed, and `letField` of it is still a `let` field.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

type Item
	export let letField as Word

	static function create() returns Self
		return Self{letField: Word.create(1)}
	end 'create'
end 'Item'

type Holder
	export var item as Item

	static function create() returns Self
		return Self{item: Item.create()}
	end 'create'

	function first(mutates self) returns borrowed Item
		return self.item
	end 'first'

	function inner(mutates self) returns borrowed Word
		return self.first().letField
	end 'inner'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.inner().at = 7
	print("{h.item.letField.at}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/let-fields-through-lends/error.a-mutates-self-method-lends-no-let-field-of-what-another-lends.maxon:32:23: 'inner' lends a place to be changed, and 'self.first().letField' lies in the let field 'letField', which nothing may change; declare it with 'var'
```

<!-- test: error.a-let-field-changed-where-a-place-is-returned-is-one-error -->
### A change of a `let` field in a returned value is one error
`me` takes its receiver `mutates`, which `word` may not be passed as; the place it would lend is judged no further.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'

	function me(mutates self) returns borrowed Self
		return self
	end 'me'
end 'Word'

type Holder
	export let word as Word

	static function create() returns Self
		return Self{word: Word.create(1)}
	end 'create'

	function lend(mutates self) returns borrowed Word
		return self.word.me()
	end 'lend'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.lend().at = 7
	print("{h.word.at}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/let-fields-through-lends/error.a-let-field-changed-where-a-place-is-returned-is-one-error.maxon:24:15: 'word' is a let field and cannot be changed in place; declare it with 'var'
```

<!-- test: error.a-let-field-is-named-where-it-makes-a-lend-read-only -->
### The `let` field that makes a lend read-only is named
`lend` of `Item` lends a `var` field, so `item` alone is why what it gives here is only to be read.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

type Item
	export var word as Word

	static function create() returns Self
		return Self{word: Word.create(1)}
	end 'create'

	export function lend() returns borrowed Word
		return self.word
	end 'lend'
end 'Item'

type Holder
	export let item as Item

	static function create() returns Self
		return Self{item: Item.create()}
	end 'create'

	function inner(mutates self) returns borrowed Word
		return self.item.lend()
	end 'inner'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.inner().at = 7
	print("{h.item.word.at}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/let-fields-through-lends/error.a-let-field-is-named-where-it-makes-a-lend-read-only.maxon:32:20: 'inner' lends a place to be changed, and 'self.item' lies in the let field 'item', which nothing may change; declare it with 'var', or lend it from a method with a 'let' receiver, which lends it to be read
```

<!-- test: error.a-requirement-that-lends-to-change-is-met-by-no-let-field -->
### A requirement that lends to be changed is met by no `let` field
`Source` promises a place to be changed, so the refusal is at the conformer's `return`. The callers, through an
interface value and through a bound, are held to the requirement's signature alone.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

interface Source
	function lend(mutates self) returns borrowed Word
end 'Source'

type Holder implements Source
	export let word as Word

	static function create() returns Self
		return Self{word: Word.create(1)}
	end 'create'

	function lend(mutates self) returns borrowed Word
		return self.word
	end 'lend'
end 'Holder'

function change(mutates s Source)
	s.lend().at = 7
end 'change'

function changeBound(mutates s S) uses S where S implements Source
	s.lend().at = 8
end 'changeBound'

function main() returns ExitCode
	var boxed = Holder.create() as Source
	change(boxed)
	var plain = Holder.create()
	changeBound(plain)
	print("{plain.word.at}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/let-fields-through-lends/error.a-requirement-that-lends-to-change-is-met-by-no-let-field.maxon:24:15: 'lend' lends a place to be changed, and 'self.word' lies in the let field 'word', which nothing may change; declare it with 'var'
```

<!-- test: error.an-extension-method-lends-no-let-field-to-be-changed -->
### An extension's method lends no `let` field to be changed
The lending method is one that an extension adds.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

type Holder
	export let word as Word

	static function create() returns Self
		return Self{word: Word.create(1)}
	end 'create'
end 'Holder'

extension Holder
	function lend(mutates self) returns borrowed Word
		return self.word
	end 'lend'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.lend().at = 7
	print("{h.word.at}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/let-fields-through-lends/error.an-extension-method-lends-no-let-field-to-be-changed.maxon:22:15: 'lend' lends a place to be changed, and 'self.word' lies in the let field 'word', which nothing may change; declare it with 'var', or lend it from a method with a 'let' receiver, which lends it to be read
```

<!-- test: error.a-generic-type-lends-no-let-field-to-be-changed -->
### A generic type lends no `let` field to be changed
`item` is a `let` field whose type is the type's parameter.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

type Box uses T
	export let item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'

	function lend(mutates self) returns borrowed T
		return self.item
	end 'lend'
end 'Box'

typealias WordBox = Box with Word

function main() returns ExitCode
	var b = WordBox.create(Word.create(1))
	b.lend().at = 7
	print("{b.item.at}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/let-fields-through-lends/error.a-generic-type-lends-no-let-field-to-be-changed.maxon:20:15: 'lend' lends a place to be changed, and 'self.item' lies in the let field 'item', which nothing may change; declare it with 'var', or lend it from a method with a 'let' receiver, which lends it to be read
```

<!-- test: error.a-let-field-of-a-place-lent-to-be-changed-is-not-reassigned -->
### A `let` field of a lent place is not reassigned
The assignment rebinds `letField` of what `first` lends.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

type Item
	export let letField as Word

	static function create() returns Self
		return Self{letField: Word.create(1)}
	end 'create'
end 'Item'

type Holder
	export var item as Item

	static function create() returns Self
		return Self{item: Item.create()}
	end 'create'

	function first(mutates self) returns borrowed Item
		return self.item
	end 'first'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.first().letField = Word.create(7)
	print("{h.item.letField.at}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/let-fields-through-lends/error.a-let-field-of-a-place-lent-to-be-changed-is-not-reassigned.maxon:34:2: 'letField' is a let field and cannot be reassigned
```

<!-- test: error.a-let-field-of-a-place-lent-to-be-changed-is-not-changed-in-place -->
### A `let` field of a lent place is not changed in place
An assignment into it, a `mutates self` method, a `mutates` argument, `exchange`, and a scalar `let` field handed
to a `mutates` parameter are each refused.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'

	function advance(mutates self)
		self.at = 7
	end 'advance'
end 'Word'

type Item
	export let letField as Word
	export let n as Num

	static function create() returns Self
		return Self{letField: Word.create(1), n: 1}
	end 'create'
end 'Item'

type Holder
	export var item as Item

	static function create() returns Self
		return Self{item: Item.create()}
	end 'create'

	function first(mutates self) returns borrowed Item
		return self.item
	end 'first'
end 'Holder'

function bump(mutates w Word)
	w.at = 7
end 'bump'

function setNum(mutates n Num)
	n = 7
end 'setNum'

function main() returns ExitCode
	var h = Holder.create()
	h.first().letField.at = 7
	h.first().letField.advance()
	bump(h.first().letField)
	_ = exchange(h.first().letField, value: Word.create(9))
	setNum(h.first().n)
	print("{h.item.letField.at} {h.item.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/let-fields-through-lends/error.a-let-field-of-a-place-lent-to-be-changed-is-not-changed-in-place.maxon:47:2: 'letField' is a let field and cannot be changed in place; declare it with 'var'
error E2013: specs/let-fields-through-lends/error.a-let-field-of-a-place-lent-to-be-changed-is-not-changed-in-place.maxon:48:12: 'letField' is a let field and cannot be changed in place; declare it with 'var'
error E2013: specs/let-fields-through-lends/error.a-let-field-of-a-place-lent-to-be-changed-is-not-changed-in-place.maxon:49:17: 'letField' is a let field and cannot be changed in place; declare it with 'var'
error E2013: specs/let-fields-through-lends/error.a-let-field-of-a-place-lent-to-be-changed-is-not-changed-in-place.maxon:50:25: 'letField' is a let field and cannot be changed in place; declare it with 'var'
error E2013: specs/let-fields-through-lends/error.a-let-field-of-a-place-lent-to-be-changed-is-not-changed-in-place.maxon:51:19: 'n' is a let field and cannot be changed in place; declare it with 'var'
```

<!-- test: error.a-let-field-of-an-element-lent-to-be-changed-is-not-changed -->
### A `let` field of a lent element is not changed
`get` lends an element of the `var` array `items` to be changed, and `letField` of it is a `let` field.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

type Item
	export let letField as Word

	static function create() returns Self
		return Self{letField: Word.create(1)}
	end 'create'
end 'Item'

typealias Items = Array with Item

type Holder
	export var items as Items

	static function create() returns Self
		return Self{items: [Item.create()]}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	(try h.items.get(0) otherwise panic("empty")).letField.at = 7
	print("{h.items.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/let-fields-through-lends/error.a-let-field-of-an-element-lent-to-be-changed-is-not-changed.maxon:32:2: 'letField' is a let field and cannot be changed in place; declare it with 'var'
```

<!-- test: error.a-let-array-of-a-lent-place-lends-its-element-only-to-be-read -->
### A `let` array of a lent place lends its element only to be read
`first` lends `item` to be changed, but `letArr` of it is a `let` field, so `get` has read access to it alone.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

typealias Words = Array with Word

type Item
	export let letArr as Words

	static function create() returns Self
		return Self{letArr: [Word.create(1)]}
	end 'create'
end 'Item'

type Holder
	export var item as Item

	static function create() returns Self
		return Self{item: Item.create()}
	end 'create'

	function first(mutates self) returns borrowed Item
		return self.item
	end 'first'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	(try h.first().letArr.get(0) otherwise panic("empty")).at = 7
	print("{h.item.letArr.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/let-fields-through-lends/error.a-let-array-of-a-lent-place-lends-its-element-only-to-be-read.maxon:36:2: 'get' lends with the access its caller has to 'h.first().letArr', which may only be read here, so what it gives cannot be assigned; call it on a 'var' or a 'mutates' parameter to change what it lends
```

<!-- test: error.a-let-receiver-method-lends-a-let-field-only-to-be-read -->
### A `let` receiver lends a `let` field only to be read
`h` is a `var`, and `peek` still lends `word` only to be read: an assignment, a `mutates self` method, a `mutates`
argument and `exchange` are each refused.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'

	function advance(mutates self)
		self.at = 7
	end 'advance'
end 'Word'

type Holder
	export let word as Word

	static function create() returns Self
		return Self{word: Word.create(1)}
	end 'create'

	function peek() returns borrowed Word
		return self.word
	end 'peek'
end 'Holder'

function bump(mutates w Word)
	w.at = 7
end 'bump'

function main() returns ExitCode
	var h = Holder.create()
	h.peek().at = 7
	h.peek().advance()
	bump(h.peek())
	_ = exchange(h.peek(), value: Word.create(9))
	print("{h.word.at}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/let-fields-through-lends/error.a-let-receiver-method-lends-a-let-field-only-to-be-read.maxon:34:2: 'peek' returns a borrowed place to be read, so what it gives cannot be assigned; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = peek(...).clone()'
error E2013: specs/let-fields-through-lends/error.a-let-receiver-method-lends-a-let-field-only-to-be-read.maxon:35:4: 'peek' returns a borrowed place to be read, so what it gives cannot be passed to the 'mutates' parameter 'self'; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = peek(...).clone()'
error E2013: specs/let-fields-through-lends/error.a-let-receiver-method-lends-a-let-field-only-to-be-read.maxon:36:9: 'peek' returns a borrowed place to be read, so what it gives cannot be passed to the 'mutates' parameter 'w'; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = peek(...).clone()'
error E2013: specs/let-fields-through-lends/error.a-let-receiver-method-lends-a-let-field-only-to-be-read.maxon:37:17: 'peek' returns a borrowed place to be read, so what it gives cannot be passed to the 'mutates' parameter 'place'; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = peek(...).clone()'
```

<!-- test: error.a-let-receiver-method-lends-through-a-let-field-only-to-be-read -->
### A lend through a `let` field is only to be read
Each method reaches its place through a `let` field: a field inside it, an element of it, its union, its `Slot`.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

typealias Words = Array with Word

union Shape
	box(w Word)
	empty
end 'Shape'

typealias WordSlot = Slot with Word

type Outer
	export var word as Word

	static function create() returns Self
		return Self{word: Word.create(1)}
	end 'create'
end 'Outer'

type Holder
	export let outer as Outer
	export let words as Words
	export let shape as Shape
	export let maybe as WordSlot

	static function create() returns Self
		return Self{outer: Outer.create(), words: [Word.create(1)], shape: Shape.box(Word.create(1)), maybe: WordSlot.held(Word.create(1))}
	end 'create'

	function outerWord() returns borrowed Word
		return self.outer.word
	end 'outerWord'

	function element() returns borrowed Word
		return try self.words.get(0) otherwise panic("empty")
	end 'element'

	function shapeRef() returns borrowed Shape
		return self.shape
	end 'shapeRef'

	function maybeRef() returns borrowed WordSlot
		return self.maybe
	end 'maybeRef'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.outerWord().at = 7
	h.element().at = 7
	_ = exchange(h.shapeRef(), value: Shape.empty)
	_ = exchange(h.maybeRef(), value: WordSlot.free)
	let boxed = match h.shape 's'
		box(w) gives w.at
		empty gives 0
	end 's'
	let held = match h.maybe 'm'
		held(w) gives w.at
		free gives 0
	end 'm'
	print("{h.outer.word.at} {h.words.count()} {boxed} {held}\n")
	return 0
end 'main'

union Slot uses T
	held(value T)
	free
end 'Slot'
```
```maxoncstderr
error E2013: specs/let-fields-through-lends/error.a-let-receiver-method-lends-through-a-let-field-only-to-be-read.maxon:58:2: 'outerWord' returns a borrowed place to be read, so what it gives cannot be assigned; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = outerWord(...).clone()'
error E2013: specs/let-fields-through-lends/error.a-let-receiver-method-lends-through-a-let-field-only-to-be-read.maxon:59:2: 'element' returns a borrowed place to be read, so what it gives cannot be assigned; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = element(...).clone()'
error E2013: specs/let-fields-through-lends/error.a-let-receiver-method-lends-through-a-let-field-only-to-be-read.maxon:60:17: 'shapeRef' returns a borrowed place to be read, so what it gives cannot be passed to the 'mutates' parameter 'place'; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = shapeRef(...).clone()'
error E2013: specs/let-fields-through-lends/error.a-let-receiver-method-lends-through-a-let-field-only-to-be-read.maxon:61:17: 'maybeRef' returns a borrowed place to be read, so what it gives cannot be passed to the 'mutates' parameter 'place'; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = maybeRef(...).clone()'
```

<!-- test: error.a-forwarded-lend-of-a-let-field-is-read-only -->
### A forwarded lend of a `let` field is read-only
`peek` lends the `let` field `fixed`. `outer` hands that on to be read, so the change through it is refused, and
`change` would lend it to be changed, so its `return` is refused.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

type Inner
	export let fixed as Word

	static function create() returns Self
		return Self{fixed: Word.create(1)}
	end 'create'

	function peek() returns borrowed Word
		return self.fixed
	end 'peek'
end 'Inner'

type Holder
	export var inner as Inner

	static function create() returns Self
		return Self{inner: Inner.create()}
	end 'create'

	function outer() returns borrowed Word
		return self.inner.peek()
	end 'outer'

	function change(mutates self) returns borrowed Word
		return self.inner.peek()
	end 'change'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.outer().at = 7
	h.change().at = 8
	print("{h.inner.fixed.at}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/let-fields-through-lends/error.a-forwarded-lend-of-a-let-field-is-read-only.maxon:36:21: 'change' lends a place to be changed, and 'peek' lends this one only to be read; lend a place in 'self', or one that a method lends to be changed
error E2013: specs/let-fields-through-lends/error.a-forwarded-lend-of-a-let-field-is-read-only.maxon:42:2: 'outer' returns a borrowed place to be read, so what it gives cannot be assigned; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = outer(...).clone()'
```

<!-- test: error.a-closure-changes-no-let-field-of-a-lent-place -->
### A closure changes no `let` field of a lent place
The body of the closure changes `letField` of what `first` lends.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'

	function step(mutates self) returns Num
		self.at = 7
		return self.at
	end 'step'
end 'Word'

type Item
	export let letField as Word

	static function create() returns Self
		return Self{letField: Word.create(1)}
	end 'create'
end 'Item'

type Holder
	export var item as Item

	static function create() returns Self
		return Self{item: Item.create()}
	end 'create'

	function first(mutates self) returns borrowed Item
		return self.item
	end 'first'
end 'Holder'

typealias Act = function() returns Num mutates captures

function run(mutates f Act) returns Num
	return f()
end 'run'

function main() returns ExitCode
	var h = Holder.create()
	print("{run(function() gives h.first().letField.step())}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/let-fields-through-lends/error.a-closure-changes-no-let-field-of-a-lent-place.maxon:45:41: 'letField' is a let field and cannot be changed in place; declare it with 'var'
```

<!-- test: error.an-interface-value-that-a-let-field-holds-is-not-changed -->
### An interface value that a `let` field holds is not changed
`step` takes `mutates self`, and `inner` holds the value it would change.

```maxon
typealias Num = int(0 to 1000)

interface Stepper
	function step(mutates self)
	function value() returns Num
end 'Stepper'

type Word implements Stepper
	var at as Num

	static function create() returns Self
		return Self{at: 1}
	end 'create'

	function step(mutates self)
		self.at = 7
	end 'step'

	function value() returns Num
		return self.at
	end 'value'
end 'Word'

type Holder
	export let inner as Stepper

	static function create() returns Self
		return Self{inner: Word.create()}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.inner.step()
	print("{h.inner.value()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/let-fields-through-lends/error.an-interface-value-that-a-let-field-holds-is-not-changed.maxon:35:4: 'inner' is a let field and cannot be changed in place; declare it with 'var'
```

<!-- test: error.a-cursor-that-a-let-field-holds-is-not-advanced -->
### A cursor that a `let` field holds is not advanced
`advance` would move the cursor over `items` that the `let` field `cursor` holds.

```maxon
typealias Num = int(0 to 1000)

typealias Nums = Array with Num

typealias NumCursor = ArrayIterator with Num

type Walk
	export let cursor as NumCursor

	static function create(consumes cursor NumCursor) returns Self
		return Self{cursor: cursor}
	end 'create'
end 'Walk'

function main() returns ExitCode
	let items = [1, 2, 3] as Nums
	var walk = Walk.create(try items.createIterator() otherwise panic("no item"))
	try walk.cursor.advance() otherwise panic("one item")
	print("{walk.cursor.current()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/let-fields-through-lends/error.a-cursor-that-a-let-field-holds-is-not-advanced.maxon:19:11: 'cursor' is a let field and cannot be changed in place; declare it with 'var'
```

<!-- test: error.a-generic-method-grows-no-let-array-of-its-type-parameter -->
### A generic method grows no `let` array of its type parameter
`add` pushes onto `items`, a `let` field, in every instance of `Stack`.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

type Stack uses T
	export let items as Array with T

	static function create(consumes first T) returns Self
		return Self{items: [first]}
	end 'create'

	function add(mutates self, consumes item T)
		self.items.push(item)
	end 'add'
end 'Stack'

typealias Words = Stack with Word

function main() returns ExitCode
	var words = Words.create(Word.create(1))
	words.add(Word.create(2))
	print("{words.items.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/let-fields-through-lends/error.a-generic-method-grows-no-let-array-of-its-type-parameter.maxon:20:8: 'items' is a let field and cannot be changed in place; declare it with 'var'
```

<!-- test: error.a-handler-changes-no-let-field-of-its-service -->
### A handler changes no `let` field of its service
The service's own message writes into `word`, a `let` field of its state.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

service Keeper has stopPolicy Drain
	let word as Word

	static function create() returns Self
		return Self{word: Word.create(1)}
	end 'create'

	export function bump(mutates self) returns Num
		self.word.at = 7
		return self.word.at
	end 'bump'
end 'Keeper'

function bumped() returns Num
	let keeper = spawn Keeper.create()
	let at = try await keeper.bump() otherwise panic("a running service answers")
	keeper.stop()
	return at
end 'bumped'

function main() returns ExitCode
	print("{bumped()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/let-fields-through-lends/error.a-handler-changes-no-let-field-of-its-service.maxon:20:3: 'word' is a let field and cannot be changed in place; declare it with 'var'
```

<!-- test: error.a-destructor-changes-no-let-field -->
### A destructor changes no `let` field
`finish` ends the value and writes into `word` on the way.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

type Last
	export let word as Word

	static function create() returns Self
		return Self{word: Word.create(1)}
	end 'create'

	function finish(destructs self) returns Num
		self.word.at = 7
		return self.word.at
	end 'finish'
end 'Last'

function main() returns ExitCode
	print("{Last.create().finish()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/let-fields-through-lends/error.a-destructor-changes-no-let-field.maxon:20:3: 'word' is a let field and cannot be changed in place; declare it with 'var'
```

<!-- test: error.a-coroutine-is-lent-no-let-field-to-change -->
### A coroutine is lent no `let` field to change
`bump` would write into `word` after it waits, and the `await` gives the coroutine the time.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

type Holder
	export let word as Word

	static function create() returns Self
		return Self{word: Word.create(1)}
	end 'create'
end 'Holder'

function bump(mutates w Word)
	sleep(1)
	w.at = 7
end 'bump'

function main() returns ExitCode
	var h = Holder.create()
	await async bump(h.word)
	print("{h.word.at}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/let-fields-through-lends/error.a-coroutine-is-lent-no-let-field-to-change.maxon:27:21: 'word' is a let field and cannot be changed in place; declare it with 'var'
```

<!-- test: error.a-parallel-loop-changes-no-element-of-a-let-array -->
### A parallel loop changes no element of a `let` array
The loop assigns each element of `cells`, a `let` field.

```maxon
typealias Num = int(0 to 1000)

typealias Nums = Array with Num

type Row
	export let cells as Nums

	static function create() returns Self
		return Self{cells: [1, 2, 3, 4]}
	end 'create'

	function fill(mutates self)
		parallel (_, c) in self.cells.enumerated() 'each'
			c = 5
		end 'each'
	end 'fill'
end 'Row'

function main() returns ExitCode
	var row = Row.create()
	row.fill()
	print("{row.cells.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/let-fields-through-lends/error.a-parallel-loop-changes-no-element-of-a-let-array.maxon:15:4: 'cells' is a let field and cannot be changed in place; declare it with 'var'
```

<!-- test: error.a-value-in-a-let-map-is-not-changed -->
### A value in a `let` map is not changed
`get` lends the value where it lies, inside the map that `words` holds.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

typealias Words = Map with (Num, Word)

type Index
	export let words as Words

	static function create() returns Self
		var words = Words.create()
		words.upsert(1, value: Word.create(1))
		return Self{words: words}
	end 'create'
end 'Index'

function main() returns ExitCode
	var index = Index.create()
	(try index.words.get(1) otherwise panic("missing")).at = 7
	print("{index.words.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/let-fields-through-lends/error.a-value-in-a-let-map-is-not-changed.maxon:26:2: 'get' lends with the access its caller has to 'index.words', which may only be read here, so what it gives cannot be assigned; call it on a 'var' or a 'mutates' parameter to change what it lends
```

<!-- test: error.a-let-field-of-a-record-held-in-an-array-is-not-reassigned -->
### A `let` field of a record that lies in an array is not reassigned
A `Point` lies in the array itself, and its `x` is a `let` field there too.

```maxon
typealias Num = int(0 to 1000)

type Point
	export let x as Num
	export let y as Num

	static function create(x Num, y Num) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

typealias Points = Array with Point

function main() returns ExitCode
	var points = [Point.create(1, y: 2), Point.create(3, y: 4)] as Points
	(try points.get(1) otherwise panic("two points")).x = 7
	print("{points.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/let-fields-through-lends/error.a-let-field-of-a-record-held-in-an-array-is-not-reassigned.maxon:17:2: 'x' is a let field and cannot be reassigned
```

<!-- test: error.a-match-arm-changes-no-payload-of-a-let-union -->
### A match arm changes no payload of a `let` union
Each arm would change what the `let` field `shape` holds: a record's field, and a scalar payload itself.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

union Shape
	box(w Word)
	count(n Num)
end 'Shape'

type Holder
	export let shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

function touch(mutates h Holder)
	match h.shape 'shape'
		box(mutates w) then w.at = 7
		count(mutates n) then n = 7
	end 'shape'
end 'touch'

function main() returns ExitCode
	var first = Holder.create(Shape.box(Word.create(1)))
	var second = Holder.create(Shape.count(1))
	touch(first)
	touch(second)
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/let-fields-through-lends/error.a-match-arm-changes-no-payload-of-a-let-union.maxon:27:7: 'shape' is a let field and cannot be changed in place; declare it with 'var'
error E2013: specs/let-fields-through-lends/error.a-match-arm-changes-no-payload-of-a-let-union.maxon:27:23: 'shape' is a let field and cannot be changed in place; declare it with 'var'
error E2013: specs/let-fields-through-lends/error.a-match-arm-changes-no-payload-of-a-let-union.maxon:28:9: 'shape' is a let field and cannot be changed in place; declare it with 'var'
error E2013: specs/let-fields-through-lends/error.a-match-arm-changes-no-payload-of-a-let-union.maxon:28:25: 'shape' is a let field and cannot be changed in place; declare it with 'var'
```

<!-- test: error.a-union-in-a-let-interface-value-changes-no-payload -->
### A union in a `let` interface value changes no payload
`turn` takes the union by address and would change the payload that lies in the `let` field `lamp`.

```maxon
typealias Num = int(0 to 1000)

interface Turned
	function turn(mutates self)
end 'Turned'

union Lamp implements Turned
	lit(level Num)
	off

	function turn(mutates self)
		match self 'lamp'
			lit(mutates level) then level = 7
			off then return
		end 'lamp'
	end 'turn'
end 'Lamp'

type Holder
	export let lamp as Turned

	static function create() returns Self
		return Self{lamp: Lamp.lit(1)}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.lamp.turn()
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/let-fields-through-lends/error.a-union-in-a-let-interface-value-changes-no-payload.maxon:30:4: 'lamp' is a let field and cannot be changed in place; declare it with 'var'
```

<!-- test: error.an-interpolation-changes-no-let-field -->
### An interpolation changes no `let` field
`toString` of `Tally` takes `mutates self`, so writing `tally` into a string would change it.

```maxon
typealias Num = int(0 to 1000)

type Tally
	var shown as Num

	static function create() returns Self
		return Self{shown: 0}
	end 'create'

	function toString(mutates self) returns String
		self.shown = 1
		return "tally {self.shown}"
	end 'toString'
end 'Tally'

type Holder
	export let tally as Tally

	static function create() returns Self
		return Self{tally: Tally.create()}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	print("{h.tally}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/let-fields-through-lends/error.an-interpolation-changes-no-let-field.maxon:27:12: 'tally' is a let field and cannot be changed in place; declare it with 'var'
```

<!-- test: run.a-let-receiver-method-lends-a-let-field-to-be-read -->
### A `let` field lent to be read is read
A lend that is only to be read serves a read, a plain `for`, a `let` parameter and a `match` on a lent union, on a
`var` receiver as on any other. A scalar is lent so too.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

typealias Words = Array with Word

union Shape
	box(w Word)
	empty
end 'Shape'

type Holder
	export var reads as Num
	export let word as Word
	export let words as Words
	export let shape as Shape
	export let size as Num

	static function create() returns Self
		return Self{reads: 0, word: Word.create(1), words: [Word.create(2), Word.create(3)], shape: Shape.box(Word.create(4)), size: 5}
	end 'create'

	function peek() returns borrowed Word
		return self.word
	end 'peek'

	function all() returns borrowed Words
		return self.words
	end 'all'

	function shapeRef() returns borrowed Shape
		return self.shape
	end 'shapeRef'

	function sizeRef() returns borrowed Num
		return self.size
	end 'sizeRef'
end 'Holder'

function show(w Word)
	print("parameter {w.at}\n")
end 'show'

function main() returns ExitCode
	var h = Holder.create()
	h.reads = 1
	print("read {h.peek().at} {h.sizeRef()}\n")
	for w in h.all() 'each'
		print("walk {w.at}\n")
	end 'each'
	show(h.peek())
	let boxed = match h.shapeRef() 's'
		box(w) gives w.at
		empty gives 0
	end 's'
	print("boxed {boxed} reads {h.reads}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
read 1 5
walk 2
walk 3
parameter 1
boxed 4 reads 1
```

<!-- test: run.a-let-receiver-method-lends-a-var-field-to-be-changed -->
### A `var` field lent by a `let` receiver is changed
`word` is a `var` field, so `peek` lends it with the access its caller has to `h`.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

type Holder
	export var word as Word

	static function create() returns Self
		return Self{word: Word.create(1)}
	end 'create'

	function peek() returns borrowed Word
		return self.word
	end 'peek'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.peek().at = 7
	print("{h.word.at}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: run.a-type-builds-its-let-fields -->
### A type builds its `let` fields
A literal sets the `let` fields, a `consumes self` method builds its type again from one, and the record moved out
of a `let` field is changed by its new owner.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

type Holder
	export let word as Word
	export let label as String

	static function create(consumes word Word, n Num) returns Self
		return Self{word: word, label: "holder number {n}"}
	end 'create'

	function renumbered(consumes self, at Num) returns Self
		var w = self.word
		w.at = at
		return Self{word: w, label: "rebuilt as number {at}"}
	end 'renumbered'
end 'Holder'

function main() returns ExitCode
	let first = Holder.create(Word.create(1), n: 1)
	let second = first.renumbered(2)
	print("{second.word.at} {second.label}\n")
	var taken = second.word
	taken.at = 3
	print("{taken.at}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 rebuilt as number 2
3
```

<!-- test: run.a-destructor-changes-what-left-a-let-field -->
### A destructor changes the value that left a `let` field
`finish` ends the record that `word` held, which is the destructor's own to change.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'

	function finish(destructs self) returns Num
		self.at = 7
		return self.at
	end 'finish'
end 'Word'

type Holder
	export let word as Word

	static function create() returns Self
		return Self{word: Word.create(1)}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let holder = Holder.create()
	print("{holder.word.finish()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: run.a-generic-take-gives-a-value-to-change -->
### What a generic type gives out of its `let` field is changed
`take` consumes the box, so what `item` held is its caller's.

```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function create(at Num) returns Self
		return Self{at: at}
	end 'create'
end 'Word'

type Box uses T
	export let item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'

	function take(consumes self) returns T
		return self.item
	end 'take'
end 'Box'

typealias WordBox = Box with Word

function main() returns ExitCode
	var word = WordBox.create(Word.create(1)).take()
	word.at = 7
	print("{word.at}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: run.a-record-of-let-fields-is-replaced-whole -->
### A record of `let` fields is replaced as a whole
`point` is a `var` field, so a `mutates` parameter and `exchange` through a lend give it another record.

```maxon
typealias Num = int(0 to 1000)

type Point
	export let x as Num
	export let y as Num

	static function create(x Num, y Num) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

type Holder
	export var point as Point

	static function create() returns Self
		return Self{point: Point.create(1, y: 2)}
	end 'create'

	function lend(mutates self) returns borrowed Point
		return self.point
	end 'lend'
end 'Holder'

function replace(mutates p Point)
	p = Point.create(9, y: 9)
end 'replace'

function main() returns ExitCode
	var h = Holder.create()
	replace(h.point)
	print("{h.point.x} {h.point.y}\n")
	_ = exchange(h.lend(), value: Point.create(3, y: 4))
	print("{h.point.x} {h.point.y}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9 9
3 4
```
