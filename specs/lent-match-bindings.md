---
feature: lent-match-bindings
status: experimental
keywords: [union, match, borrowed, returns, payload, binding, mutates, ownership]
category: ownership
---

# What a `match` binds, returned as borrowed

## Documentation

A binding of a `match` that does not consume its subject owns nothing: it stands for a part of the subject. A
`returns borrowed T` function returns a binding, or a place inside one, where it may return a place of the subject.

- **The subject** is a place the caller lent. A local, a value made in the function and a `consumes` parameter end with the
  function (`E3926`), and so does what `match consumes` binds. A `let` or a `var` bound to a borrowed result, and the variable
  of a `for`, stand for what lends them, unless the function lends a place to be changed.
- **A `mutates self` method** lends through a binding written `mutates`, of a subject that lies in `self`, and lends what lies
  behind the payload: a field or an element. It lends the payload itself only where its type names no type parameter and is
  held in place.
- **While the arm runs** its subject is not changed, and while the caller holds the result what lent it is not.

Each `error.` case here is a program that is refused. The programs that are accepted are in the corpus, but for a tuple that
only an instance makes, the last case.

## Tests

<!-- test: error.the-subject-is-a-local -->
### The subject is a local
The union is freed as the function returns, and its payload with it.

```maxon
union Text
	words(value String)
	blank
end 'Text'

function made(name String) returns borrowed String
	let text = Text.words(name.clone())
	match text 'held'
		words(w) then return w
		blank then panic("blank")
	end 'held'
end 'made'

function main() returns ExitCode
	print("{made("a")}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.the-subject-is-a-local.maxon:10:24: 'w' is part of the subject of its 'match': 'text' lies in the local 'text', which ends when 'made' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.the-subject-is-a-value-made-here -->
### The subject is a value made in the function
No place holds the subject once the statement ends.

```maxon
union Text
	words(value String)
	blank
end 'Text'

function made(name String) returns borrowed String
	match Text.words(name.clone()) 'held'
		words(w) then return w
		blank then panic("blank")
	end 'held'
end 'made'

function main() returns ExitCode
	print("{made("a")}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.the-subject-is-a-value-made-here.maxon:9:24: 'w' is part of the subject of its 'match': 'made' returns a borrowed place, and that subject is a value made here, which nothing owns once it returns; return a parameter, or a field or an element of one, or declare 'returns T' to give a value
```

<!-- test: error.the-subject-is-a-consumes-parameter -->
### The subject is a `consumes` parameter
The function owns what it consumes, which ends with it.

```maxon
union Text
	words(value String)
	blank
end 'Text'

function taken(consumes text Text) returns borrowed String
	match text 'held'
		words(w) then return w
		blank then panic("blank")
	end 'held'
end 'taken'

function main() returns ExitCode
	print("{taken(Text.words("a"))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.the-subject-is-a-consumes-parameter.maxon:9:24: 'w' is part of the subject of its 'match': 'text' lies in 'text', a 'consumes' parameter, which 'taken' owns and ends when it returns; take 'text' as a let or a 'mutates' parameter, or declare 'returns T' to give a value
```

<!-- test: error.the-subject-is-a-for-variable -->
### The subject is the variable of a `for` over a local
The variable stands for an element of what the loop walks, which ends with the function.

```maxon
union Text
	words(value String)
	blank
end 'Text'

typealias Texts = Array with Text

function first() returns borrowed String
	let texts = [Text.blank, Text.words("a")] as Texts
	for text in texts 'each'
		match text 'held'
			words(w) then return w
			blank then print("blank\n")
		end 'held'
	end 'each'
	panic("no words")
end 'first'

function main() returns ExitCode
	print("{first()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.the-subject-is-a-for-variable.maxon:13:25: 'w' is part of the subject of its 'match': 'texts' lies in the local 'texts', which ends when 'first' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.a-binding-of-a-consuming-match -->
### A binding of `match consumes`
The arm owns the payload, which ends with it.

```maxon
union Text
	words(value String)
	blank

	function taken(consumes self) returns borrowed String
		match consumes self 'held'
			words(w) then return w
			blank then panic("blank")
		end 'held'
	end 'taken'
end 'Text'

function main() returns ExitCode
	print("{Text.words("a").taken()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.a-binding-of-a-consuming-match.maxon:8:25: 'w' lies in the local 'w', which ends when 'taken' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.the-subject-is-a-lent-try-with-a-fallback-made-here -->
### The subject is a lent `try` with a made fallback
The fallback is made in the function, and the subject may be it.

```maxon
union Text
	words(value String)
	blank
end 'Text'

typealias Texts = Array with Text

function wordsOf(texts Texts, at ElementIndex) returns borrowed String
	match try texts.get(at) otherwise Text.blank 'held'
		words(w) then return w
		blank then panic("blank")
	end 'held'
end 'wordsOf'

function main() returns ExitCode
	let texts = [Text.words("a")] as Texts
	print("{wordsOf(texts, at: 0)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.the-subject-is-a-lent-try-with-a-fallback-made-here.maxon:11:24: 'w' is part of the subject of its 'match': 'wordsOf' returns a borrowed place, and what its 'try' falls back to is a value made here, which nothing owns once it returns; leave on a failure, as 'otherwise panic(..)' does, or fall back to a parameter, or a field or an element of one, or declare 'returns T' to give a value
```

<!-- test: error.a-binding-of-a-local-returned-as-an-interface-value -->
### A binding of a local returned as an interface value
The interface value is a box made at the return, which names what the binding does, in the local.

```maxon
interface Speaks
	function speak() returns String
end 'Speaks'

type Dog implements Speaks
	var name as String

	static function make() returns Self
		return Self{name: "rex"}
	end 'make'

	function speak() returns String
		return "woof from {name}"
	end 'speak'
end 'Dog'

union Pet
	some(value Dog)
	nothing
end 'Pet'

function petOf() returns borrowed Speaks
	let pet = Pet.some(Dog.make())
	match pet 'held'
		some(d) then return d
		nothing then panic("nothing")
	end 'held'
end 'petOf'

function main() returns ExitCode
	print("{petOf().speak()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.a-binding-of-a-local-returned-as-an-interface-value.maxon:26:23: 'd' is part of the subject of its 'match': 'pet' lies in the local 'pet', which ends when 'petOf' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.a-cursor-made-from-a-binding -->
### A cursor made from a binding of a local
What a cursor's `current` lends lies in what the cursor borrows, here a binding of a union that ends with the function.

```maxon
typealias Names = Array with String

union Held
	some(value Names)
	nothing
end 'Held'

function first() returns borrowed String
	let held = Held.some(["a"])
	match held 'held'
		some(n) then return (try n.cursor() otherwise panic("empty")).current()
		nothing then panic("nothing")
	end 'held'
end 'first'

function main() returns ExitCode
	print("{first()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.a-cursor-made-from-a-binding.maxon:12:65: 'n' is part of the subject of its 'match': 'held' lies in the local 'held', which ends when 'first' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.a-plain-binding-returned-from-a-method-that-lends-to-be-changed -->
### A plain binding returned from a `mutates self` method
The record is held in place and `self` may lend it, through a binding written `mutates`.

```maxon
typealias Word = int(i64.min to i64.max)

type Point
	export var x as Word

	static function make() returns Self
		return Self{x: 41}
	end 'make'
end 'Point'

union Held
	some(value Point)
	nothing
end 'Held'

type Holder
	var held as Held

	static function make() returns Self
		return Self{held: Held.some(Point.make())}
	end 'make'

	function lent(mutates self) returns borrowed Point
		match held 'held'
			some(p) then return p
			nothing then panic("nothing")
		end 'held'
	end 'lent'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.make()
	print("{holder.lent().x}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.a-plain-binding-returned-from-a-method-that-lends-to-be-changed.maxon:26:24: 'lent' lends a place to be changed, and 'p' is bound without 'mutates', which only reads the payload; write 'mutates p' in the pattern to lend what lies in it
```

<!-- test: error.a-payload-record-that-holds-a-string-is-lent-to-be-changed -->
### A record that holds a `String`, itself lent to be changed
A record with something to drop is not held in place, so no binding of it lends it.

```maxon
type Point
	export var x as String

	static function make() returns Self
		return Self{x: "a"}
	end 'make'
end 'Point'

union Held
	some(value Point)
	nothing
end 'Held'

type Holder
	var held as Held

	static function make() returns Self
		return Self{held: Held.some(Point.make())}
	end 'make'

	function lent(mutates self) returns borrowed Point
		match held 'held'
			some(p) then return p
			nothing then panic("nothing")
		end 'held'
	end 'lent'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.make()
	print("{holder.lent().x}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.a-payload-record-that-holds-a-string-is-lent-to-be-changed.maxon:24:24: 'lent' lends a place to be changed, and 'p' is the whole payload, of the type 'Point', which is lent so only where that type is held in place and names no type parameter; lend a field or an element of it, where it has one, or take 'self' as a let to lend it to be read, or declare 'returns T' to give a value
```

<!-- test: error.a-plain-binding-in-a-method-that-lends-to-be-changed -->
### An element behind a plain binding in a `mutates self` method
A plain binding is read-only, so what lies behind it cannot be lent to be changed.

```maxon
typealias Names = Array with String

union Held
	some(value Names)
	nothing
end 'Held'

type Holder
	var held as Held

	static function make() returns Self
		return Self{held: Held.some(["a"])}
	end 'make'

	function lent(mutates self) returns borrowed String
		match held 'held'
			some(n) then return try n.get(0) otherwise panic("range")
			nothing then panic("nothing")
		end 'held'
	end 'lent'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.make()
	print("{holder.lent()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.a-plain-binding-in-a-method-that-lends-to-be-changed.maxon:18:24: 'lent' lends a place to be changed, and 'n' is bound without 'mutates', which only reads the payload; write 'mutates n' in the pattern to lend what lies in it
```

<!-- test: error.a-string-payload-itself-is-lent-to-be-changed -->
### A `String` payload itself, lent to be changed
A `String` is not held in place.

```maxon
union Held
	some(value String)
	nothing
end 'Held'

type Holder
	var held as Held

	static function make() returns Self
		return Self{held: Held.some("a")}
	end 'make'

	function lent(mutates self) returns borrowed String
		match held 'held'
			some(mutates v) then return v
			nothing then panic("nothing")
		end 'held'
	end 'lent'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.make()
	print("{holder.lent()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.a-string-payload-itself-is-lent-to-be-changed.maxon:16:32: 'lent' lends a place to be changed, and 'v' is the whole payload, of the type 'String', which is lent so only where that type is held in place and names no type parameter; lend a field or an element of it, where it has one, or take 'self' as a let and drop 'mutates' to lend it to be read, or declare 'returns T' to give a value
```

<!-- test: error.a-string-payload-of-a-boxed-union-is-lent-to-be-changed -->
### A `String` payload of a union of several payloads, itself lent to be changed
The box holds a place of the payload, and the payload's type is still not held in place.

```maxon
typealias Turns = int(0 to 1000)

union Held
	some(value String, n Turns)
	nothing
end 'Held'

type Holder
	var held as Held

	static function make() returns Self
		return Self{held: Held.some("a", n: 1)}
	end 'make'

	function lent(mutates self) returns borrowed String
		match held 'held'
			some(mutates v, _) then return v
			nothing then panic("nothing")
		end 'held'
	end 'lent'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.make()
	print("{holder.lent()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.a-string-payload-of-a-boxed-union-is-lent-to-be-changed.maxon:18:35: 'lent' lends a place to be changed, and 'v' is the whole payload, of the type 'String', which is lent so only where that type is held in place and names no type parameter; lend a field or an element of it, where it has one, or take 'self' as a let and drop 'mutates' to lend it to be read, or declare 'returns T' to give a value
```

<!-- test: error.an-array-payload-itself-is-lent-to-be-changed -->
### An array payload itself, lent to be changed
The union is one word, the array's address or null.

```maxon
typealias Names = Array with String

union Held
	some(value Names)
	nothing
end 'Held'

type Holder
	var held as Held

	static function make() returns Self
		return Self{held: Held.some(["a"])}
	end 'make'

	function lent(mutates self) returns borrowed Names
		match held 'held'
			some(mutates v) then return v
			nothing then panic("nothing")
		end 'held'
	end 'lent'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.make()
	print("{holder.lent().count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.an-array-payload-itself-is-lent-to-be-changed.maxon:18:32: 'lent' lends a place to be changed, and 'v' is the whole payload, of the type 'Array with String', which is lent so only where that type is held in place and names no type parameter; lend a field or an element of it, where it has one, or take 'self' as a let and drop 'mutates' to lend it to be read, or declare 'returns T' to give a value
```

<!-- test: error.a-tagged-payload-itself-is-lent-to-be-changed -->
### A payload itself of a tagged union, lent to be changed
The union is one tagged word, which holds no place of the payload's type.

```maxon
typealias Names = Array with String

typealias Texts = Array with Names

union Held
	some(value Names)
	other(value Texts)
	nothing
end 'Held'

type Holder
	var held as Held

	static function make() returns Self
		return Self{held: Held.some(["a"])}
	end 'make'

	function lent(mutates self) returns borrowed Names
		match held 'held'
			some(mutates v) then return v
			other(_) then panic("other")
			nothing then panic("nothing")
		end 'held'
	end 'lent'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.make()
	print("{holder.lent().count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.a-tagged-payload-itself-is-lent-to-be-changed.maxon:21:32: 'lent' lends a place to be changed, and 'v' is the whole payload, of the type 'Array with String', which is lent so only where that type is held in place and names no type parameter; lend a field or an element of it, where it has one, or take 'self' as a let and drop 'mutates' to lend it to be read, or declare 'returns T' to give a value
```

<!-- test: error.a-niche-payload-itself-is-lent-to-be-changed -->
### A payload itself of a union held as its scalar, lent to be changed
The union is the scalar, a value out of its range standing for the empty case.

```maxon
typealias Score = int(0 to 1000)

union Held
	some(value Score)
	nothing
end 'Held'

type Holder
	var held as Held

	static function make() returns Self
		return Self{held: Held.some(417)}
	end 'make'

	function lent(mutates self) returns borrowed Score
		match held 'held'
			some(mutates v) then return v
			nothing then panic("nothing")
		end 'held'
	end 'lent'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.make()
	print("{holder.lent()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.a-niche-payload-itself-is-lent-to-be-changed.maxon:18:32: 'lent' lends a place to be changed, and 'v' is the whole payload, of the type 'Score', which is lent so only where that type is held in place and names no type parameter; lend a field or an element of it, where it has one, or take 'self' as a let and drop 'mutates' to lend it to be read, or declare 'returns T' to give a value
```

<!-- test: error.a-scalar-payload-of-a-boxed-union-is-lent-to-be-changed -->
### A scalar payload of a boxed union, itself lent to be changed
A scalar is not held in place.

```maxon
typealias Word = int(i64.min to i64.max)

union Held
	some(value Word)
	nothing
	unset
end 'Held'

type Holder
	var held as Held

	static function make() returns Self
		return Self{held: Held.some(417)}
	end 'make'

	function lent(mutates self) returns borrowed Word
		match held 'held'
			some(mutates v) then return v
			nothing then panic("nothing")
			unset then panic("unset")
		end 'held'
	end 'lent'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.make()
	print("{holder.lent()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.a-scalar-payload-of-a-boxed-union-is-lent-to-be-changed.maxon:19:32: 'lent' lends a place to be changed, and 'v' is the whole payload, of the type 'Word', which is lent so only where that type is held in place and names no type parameter; lend a field or an element of it, where it has one, or take 'self' as a let and drop 'mutates' to lend it to be read, or declare 'returns T' to give a value
```

<!-- test: error.the-number-of-a-union-held-as-two-words-is-lent-to-be-changed -->
### The number of a union held as two words, itself lent to be changed
It is a scalar, which is not held in place.

```maxon
typealias Word = int(i64.min to i64.max)

union Held
	some(value Word)
	nothing
end 'Held'

type Holder
	var held as Held

	static function make() returns Self
		return Self{held: Held.some(417)}
	end 'make'

	function lent(mutates self) returns borrowed Word
		match held 'held'
			some(mutates v) then return v
			nothing then panic("nothing")
		end 'held'
	end 'lent'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.make()
	print("{holder.lent()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.the-number-of-a-union-held-as-two-words-is-lent-to-be-changed.maxon:18:32: 'lent' lends a place to be changed, and 'v' is the whole payload, of the type 'Word', which is lent so only where that type is held in place and names no type parameter; lend a field or an element of it, where it has one, or take 'self' as a let and drop 'mutates' to lend it to be read, or declare 'returns T' to give a value
```

<!-- test: error.a-generic-payload-itself-is-lent-to-be-changed -->
### A payload itself of a type parameter's type, lent to be changed
The union's form is each instance's, so a payload of a type parameter's type is lent by none.

```maxon
union Slot uses T
	full(value T)
	empty
end 'Slot'

type Case uses T where T implements Droppable
	var held as Slot with T

	static function of(consumes value T) returns Self
		return Self{held: Slot.full(value)}
	end 'of'

	function lent(mutates self) returns borrowed T
		match held 'held'
			full(mutates v) then return v
			empty then panic("empty")
		end 'held'
	end 'lent'
end 'Case'

typealias TextCase = Case with String

function main() returns ExitCode
	var text = TextCase.of("a")
	print("{text.lent()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.a-generic-payload-itself-is-lent-to-be-changed.maxon:16:32: 'lent' lends a place to be changed, and 'v' is the whole payload, of the type 'T', which is lent so only where that type is held in place and names no type parameter; lend a field or an element of it, where it has one, or take 'self' as a let and drop 'mutates' to lend it to be read, or declare 'returns T' to give a value
```

<!-- test: error.a-let-field-of-a-binding-is-lent-to-be-changed -->
### A `let` field behind a binding, lent to be changed
A `let` field is read-only through whatever reaches it.

```maxon
type Rec
	export let label as String

	static function make() returns Self
		return Self{label: "a"}
	end 'make'
end 'Rec'

union Held
	some(value Rec)
	nothing
end 'Held'

type Holder
	var held as Held

	static function make() returns Self
		return Self{held: Held.some(Rec.make())}
	end 'make'

	function lent(mutates self) returns borrowed String
		match held 'held'
			some(mutates r) then return r.label
			nothing then panic("nothing")
		end 'held'
	end 'lent'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.make()
	print("{holder.lent()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.a-let-field-of-a-binding-is-lent-to-be-changed.maxon:24:34: 'lent' lends a place to be changed, and 'r.label' lies in the let field 'label', which nothing may change; declare it with 'var', or lend it from a method with a 'let' receiver and drop 'mutates', which lends it to be read
```

<!-- test: error.what-lies-in-a-frozen-payload-is-lent-to-be-changed -->
### What lies in a frozen payload, lent to be changed
The contents of a frozen value are read-only.

```maxon
type Rec
	export var label as String

	static function make() returns Self
		return Self{label: "a"}
	end 'make'
end 'Rec'

union Held
	some(value frozen with Rec)
	nothing
end 'Held'

type Holder
	var held as Held

	static function make() returns Self
		return Self{held: Held.some(freeze(Rec.make()))}
	end 'make'

	function lent(mutates self) returns borrowed String
		match held 'held'
			some(mutates r) then return r.label
			nothing then panic("nothing")
		end 'held'
	end 'lent'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.make()
	print("{holder.lent()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.what-lies-in-a-frozen-payload-is-lent-to-be-changed.maxon:24:34: 'lent' lends a place to be changed, and 'r.label' is part of a frozen value, which nothing changes; return a place outside it, or take 'self' as a let and drop 'mutates' to lend it to be read
```

<!-- test: error.a-subject-in-a-parameter-is-lent-to-be-changed -->
### A subject in a parameter, changed through its lend
A `mutates self` method lends a place in `self` alone to be changed, and one in another parameter to be read.

```maxon
type Rec
	export var label as String

	static function make() returns Self
		return Self{label: "a"}
	end 'make'
end 'Rec'

union Held
	some(value Rec)
	nothing
end 'Held'

type Holder
	export var held as Held

	static function make() returns Self
		return Self{held: Held.some(Rec.make())}
	end 'make'

	function lentFrom(mutates self, mutates other Holder) returns borrowed String
		match other.held 'held'
			some(mutates r) then return r.label
			nothing then panic("nothing")
		end 'held'
	end 'lentFrom'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.make()
	var other = Holder.make()
	print("{holder.lentFrom(other)}\n")
	_ = exchange(holder.lentFrom(other), value: "changed")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/lent-match-bindings/error.a-subject-in-a-parameter-is-lent-to-be-changed.maxon:34:22: 'lentFrom' returns a borrowed place to be read, since a return of it gives what does not lie in its 'self', or what the compiler cannot follow there, so what it gives cannot be passed to the 'mutates' parameter 'place'; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = lentFrom(...).clone()'
```

<!-- test: error.the-subject-is-changed-in-the-arm-before-the-return -->
### The subject is changed in the arm before the return
The arm holds its subject, which the binding lies in.

```maxon
union Text
	words(value String)
	blank
end 'Text'

type Holder
	export var text as Text

	static function make() returns Self
		return Self{text: Text.words("a")}
	end 'make'
end 'Holder'

function emptied(mutates subject Text, kept String) returns borrowed String
	subject = Text.blank
	return kept
end 'emptied'

function once(mutates holder Holder) returns borrowed String
	match holder.text 'held'
		words(w) then return emptied(holder.text, kept: w)
		blank then panic("blank")
	end 'held'
end 'once'

function main() returns ExitCode
	var holder = Holder.make()
	print("{once(holder)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/lent-match-bindings/error.the-subject-is-changed-in-the-arm-before-the-return.maxon:22:39: 'holder.text' is borrowed by a binding of an enclosing match on 'holder.text'; match on a copy: 'holder.text.clone()', or change it after the match
```

<!-- test: error.the-lender-is-changed-while-the-result-is-used -->
### The lender is changed while the result is used
The result lies in what lent it, which holds until the result's last use.

```maxon
union Text
	words(value String)
	blank
end 'Text'

type Holder
	export var text as Text

	static function make() returns Self
		return Self{text: Text.words("a")}
	end 'make'

	function whole() returns borrowed String
		match text 'held'
			words(w) then return w
			blank then panic("blank")
		end 'held'
	end 'whole'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.make()
	let words = holder.whole()
	holder.text = Text.blank
	print("{words}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/lent-match-bindings/error.the-lender-is-changed-while-the-result-is-used.maxon:25:2: 'holder' is lent to 'words', which is still used at line 26, so 'holder' cannot be changed or moved here; copy what 'words' is bound to with '.clone()', or change it after the last use of 'words'
```

<!-- test: error.a-match-expression-gives-what-lies-behind-a-binding -->
### A `match` expression bound to a `let` gives a borrowed place
A `match` that a `return` gives is each of its arms returned. What any other `match` expression gives is a value of its own,
which a borrowed place is not.

```maxon
typealias Names = Array with String

union Held
	some(value Names)
	nothing
end 'Held'

function firstOf(held Held) returns String
	let first = match held 'held'
		some(n) gives try n.get(0) otherwise panic("range")
		nothing gives panic("nothing")
	end 'held'
	return first
end 'firstOf'

function main() returns ExitCode
	let held = Held.some(["a"])
	print("{firstOf(held)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/lent-match-bindings/error.a-match-expression-gives-what-lies-behind-a-binding.maxon:11:23: 'get' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the result of a conditional or match; copy it with '.clone()', or take it out with remove, swapRemove, pop or drain, or keep it in a Slots and take it
```

<!-- test: error.a-consuming-method-takes-the-subject-that-is-lent -->
### A consuming method takes a union that was lent
A method that consumes its receiver takes a value of its own, which a field of a borrowed `self` is not.

```maxon
typealias Names = Array with String

union Held
	some(value Names)
	nothing

	function taken(consumes self) returns Names
		match consumes self 'held'
			some(value) then return value
			nothing then panic("nothing")
		end 'held'
	end 'taken'
end 'Held'

type Holder
	var held as Held

	static function make() returns Self
		return Self{held: Held.some(["a"])}
	end 'make'

	function first() returns borrowed String
		return try held.taken().get(0) otherwise panic("range")
	end 'first'
end 'Holder'

function main() returns ExitCode
	let holder = Holder.make()
	print("{holder.first()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/lent-match-bindings/error.a-consuming-method-takes-the-subject-that-is-lent.maxon:24:14: 'self.held' is borrowed, not owned, so it cannot be moved into parameter 'self'; use 'self.held.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-cursor-copied-from-a-binding-borrows-a-local -->
### A cursor copied from a binding whose subject borrows a local
The copy borrows what the subject borrows, which ends with the function.

```maxon
typealias Names = Array with String

typealias Walk = ArrayIterator with String

union Walker
	one(c Walk)
	none
end 'Walker'

function take() returns Walk
	let names = ["a"] as Names
	let walker = Walker.one(try names.cursor() otherwise panic("empty"))
	match walker 'held'
		one(c) then return c.clone()
		none then panic("none")
	end 'held'
end 'take'

function main() returns ExitCode
	let got = take()
	print("{got.current()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/lent-match-bindings/error.a-cursor-copied-from-a-binding-borrows-a-local.maxon:15:24: this value borrows 'names', which ends when the function returns, so it cannot be returned: it would outlive what it borrows; make it from a parameter the caller lends, or use it where 'names' lives
```

<!-- test: error.a-mutates-binding-of-a-subject-that-cannot-change -->
### A `mutates` binding of a parameter that is not `mutates`
A parameter taken to be read lends no payload to change.

```maxon
type Rec
	export var label as String

	static function make() returns Self
		return Self{label: "a"}
	end 'make'
end 'Rec'

union Held
	some(value Rec)
	nothing
end 'Held'

function labelOf(held Held) returns borrowed String
	match held 'held'
		some(mutates r) then return r.label
		nothing then panic("nothing")
	end 'held'
end 'labelOf'

function main() returns ExitCode
	let held = Held.some(Rec.make())
	print("{labelOf(held)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/lent-match-bindings/error.a-mutates-binding-of-a-subject-that-cannot-change.maxon:17:8: 'held' cannot be changed because 'held' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: error.a-mutates-binding-of-a-let-field-in-a-method-that-lends-to-be-changed -->
### A `mutates` binding of a `let` field, lent to be changed
The arm cannot be lent the payload, so nothing further is said of what it returns.

```maxon
typealias Names = Array with String

union Held
	some(value Names)
	nothing
end 'Held'

type Holder
	let held as Held

	static function make() returns Self
		return Self{held: Held.some(["a"])}
	end 'make'

	function element(mutates self) returns borrowed String
		match held 'held'
			some(mutates n) then return try n.get(0) otherwise panic("range")
			nothing then panic("nothing")
		end 'held'
	end 'element'

	function whole(mutates self) returns borrowed Names
		match held 'held'
			some(mutates n) then return n
			nothing then panic("nothing")
		end 'held'
	end 'whole'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.make()
	print("{holder.element()}\n")
	print("{holder.whole().count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/lent-match-bindings/error.a-mutates-binding-of-a-let-field-in-a-method-that-lends-to-be-changed.maxon:18:9: 'held' is a let field and cannot be changed in place; declare it with 'var'
error E2013: specs/lent-match-bindings/error.a-mutates-binding-of-a-let-field-in-a-method-that-lends-to-be-changed.maxon:25:9: 'held' is a let field and cannot be changed in place; declare it with 'var'
```

<!-- test: error.the-subject-is-what-a-call-lends-from-a-default -->
### The subject is lent from an argument a call leaves out
The default is made in the function, and the subject may lie in it.

```maxon
union Text
	words(value String)
	blank
end 'Text'

function shared(text Text = Text.words("made")) returns borrowed Text
	return text
end 'shared'

function wordsOf() returns borrowed String
	match shared() 'held'
		words(w) then return w
		blank then panic("blank")
	end 'held'
end 'wordsOf'

function main() returns ExitCode
	print("{wordsOf()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.the-subject-is-what-a-call-lends-from-a-default.maxon:13:24: 'w' is part of the subject of its 'match': 'wordsOf' returns a borrowed place, and 'shared' may return a place in its parameter 'text', which this call leaves out: its default is made here, and nothing owns it once 'wordsOf' returns; pass 'text' a place 'wordsOf' was lent, or declare 'returns T' to give a value
```

<!-- test: error.a-view-that-carries-what-a-binding-borrows-of-a-local -->
### A view made from a cursor a binding holds, of a local
The view carries what the cursor borrows, which is what the subject borrows.

```maxon
typealias Names = Array with String

typealias Walk = ArrayIterator with String

typealias Part = ArrayView with String

union Walker
	one(c Walk)
	none
end 'Walker'

function rest(c Walk, of Names) returns Part
	print("{c.current()}\n")
	return try of.slice(0, endIndex: 1) otherwise panic("range")
end 'rest'

function firstOf(names Names) returns borrowed String
	let made = ["a"] as Names
	let walker = Walker.one(try made.cursor() otherwise panic("empty"))
	match walker 'held'
		one(c) then return try rest(c, of: names).get(0) otherwise panic("range")
		none then panic("none")
	end 'held'
end 'firstOf'

function main() returns ExitCode
	print("{firstOf(["b"])}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.a-view-that-carries-what-a-binding-borrows-of-a-local.maxon:22:22: 'c' is part of the subject of its 'match': 'made' lies in the local 'made', which ends when 'firstOf' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.a-plain-binding-of-a-subject-that-cannot-be-lent-to-be-changed -->
### A plain binding of a subject that cannot be lent to be changed
Writing `mutates` before the binding would not help, so the message is what stands in the way of the subject. One in
another parameter is lent to be read, which a plain binding does, so only the change of it is refused.

```maxon
type Box
	export var name as String

	static function make() returns Self
		return Self{name: "b"}
	end 'make'
end 'Box'

union Boxed
	some(value Box)
	nothing
end 'Boxed'

typealias Boxes = Array with Boxed

type Holder
	let fixed as Boxed
	var held as Boxed
	var all as Boxes

	static function make() returns Self
		return Self{fixed: Boxed.some(Box.make()), held: Boxed.some(Box.make()), all: [Boxed.nothing]}
	end 'make'

	function fromParameter(mutates self, other Boxed) returns borrowed String
		match other 'held'
			some(b) then return b.name
			nothing then panic("nothing")
		end 'held'
	end 'fromParameter'

	function fromLetField(mutates self) returns borrowed String
		match fixed 'held'
			some(b) then return b.name
			nothing then panic("nothing")
		end 'held'
	end 'fromLetField'

	function fromValue(mutates self) returns borrowed String
		match Boxed.some(Box.make()) 'held'
			some(b) then return b.name
			nothing then panic("nothing")
		end 'held'
	end 'fromValue'

	function fromFallback(mutates self) returns borrowed String
		match try all.get(0) otherwise held 'held'
			some(b) then return b.name
			nothing then panic("nothing")
		end 'held'
	end 'fromFallback'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.make()
	print("{holder.fromLetField()}\n")
	let other = Boxed.some(Box.make())
	_ = exchange(holder.fromParameter(other), value: "changed")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.a-plain-binding-of-a-subject-that-cannot-be-lent-to-be-changed.maxon:35:26: 'b' is part of the subject of its 'match': 'fromLetField' lends a place to be changed, and 'self.fixed' lies in the let field 'fixed', which nothing may change; declare it with 'var', or lend it from a method with a 'let' receiver, which lends it to be read
error E3926: specs/lent-match-bindings/error.a-plain-binding-of-a-subject-that-cannot-be-lent-to-be-changed.maxon:42:26: 'b' is part of the subject of its 'match': 'fromValue' returns a borrowed place, and that subject is a value made here, which nothing owns once it returns; return a place in 'self', or declare 'returns T' to give a value
error E3926: specs/lent-match-bindings/error.a-plain-binding-of-a-subject-that-cannot-be-lent-to-be-changed.maxon:49:26: 'b' is part of the subject of its 'match': 'fromFallback' lends a place to be changed, and a try that gives a value on a failure lends the place, or its fallback, only to be read; leave on a failure, as a try block does, or declare 'returns T' to give a value
error E2013: specs/lent-match-bindings/error.a-plain-binding-of-a-subject-that-cannot-be-lent-to-be-changed.maxon:59:22: 'fromParameter' returns a borrowed place to be read, since a return of it gives what does not lie in its 'self', or what the compiler cannot follow there, so what it gives cannot be passed to the 'mutates' parameter 'place'; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = fromParameter(...).clone()'
```

<!-- test: error.a-frozen-payload-itself-is-lent-to-be-changed -->
### A frozen payload itself, lent to be changed
A frozen value is not held in place, so the whole payload is not lent to be changed, and no part of it is, since nothing changes what lies in one. The arm that binds it `mutates` may replace it.

```maxon
type Rec
	export var label as String

	static function make() returns Self
		return Self{label: "a"}
	end 'make'
end 'Rec'

union Held
	some(value frozen with Rec)
	nothing
end 'Held'

type Holder
	var held as Held

	static function make() returns Self
		return Self{held: Held.some(freeze(Rec.make()))}
	end 'make'

	function lent(mutates self) returns borrowed Rec
		match held 'held'
			some(mutates r) then return r
			nothing then panic("nothing")
		end 'held'
	end 'lent'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.make()
	print("{holder.lent().label}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.a-frozen-payload-itself-is-lent-to-be-changed.maxon:24:32: 'lent' lends a place to be changed, and 'r' is the whole payload, of the type 'frozen with Rec', which is lent so only where that type is held in place and names no type parameter; take 'self' as a let and drop 'mutates' to lend it to be read, or declare 'returns frozen with Rec' and return a copy, 'r.clone()'
```

<!-- test: error.the-subject-is-a-let-bound-to-a-borrowed-result -->
### The subject is a `let` bound to a borrowed result, lent to be changed
A `let` holds what the call lends to be read. A match on the call itself is judged by what the call lends from.

```maxon
type Rec
	export var label as String

	static function make() returns Self
		return Self{label: "a"}
	end 'make'
end 'Rec'

union Held
	some(value Rec)
	nothing
end 'Held'

type Holder
	var held as Held

	static function make() returns Self
		return Self{held: Held.some(Rec.make())}
	end 'make'

	function all() returns borrowed Held
		return held
	end 'all'

	function changed(mutates self) returns borrowed String
		let it = self.all()
		match it 'held'
			some(r) then return r.label
			nothing then panic("nothing")
		end 'held'
	end 'changed'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.make()
	print("{holder.changed()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.the-subject-is-a-let-bound-to-a-borrowed-result.maxon:29:26: 'r' is part of the subject of its 'match': 'changed' lends a place to be changed, which lies in 'self', and 'it' lies in 'it'; match on the call that 'it' is bound to in place of 'it', or declare 'returns T' to give a value
```

<!-- test: a-tuple-that-only-an-instance-makes-is-lent-to-be-changed -->
### A tuple that only an instance makes, lent to be changed
The tuple lies behind the payload that `mutates` binds, so the caller changes it where it lies.

```maxon
union Slot uses T
	full(value Pack with T)
	empty
end 'Slot'

type Pack uses T
	export var value as T

	static function of(consumes value T) returns Self
		return Self{value: value}
	end 'of'
end 'Pack'

type Case uses T
	var slot as Slot with T

	static function of(consumes value T) returns Self
		return Self{slot: Slot.full(Pack.of(value))}
	end 'of'

	function lent(mutates self) returns borrowed T
		match slot 'held'
			full(mutates pack) then return pack.value
			empty then panic("empty")
		end 'held'
	end 'lent'
end 'Case'

typealias Count = int(0 to 1000)

typealias Pair = (String, Count)

typealias PairCase = Case with Pair

function main() returns ExitCode
	var pair = PairCase.of(("a", 1))
	pair.lent().0 = "a text long enough to lie on the heap"
	let old = exchange(pair.lent().1, value: 2)
	print("{old} {pair.lent().0}\n")
	print("{pair.lent().1}\n")
	return 0
end 'main'
```
```stdout
1 a text long enough to lie on the heap
2
```
