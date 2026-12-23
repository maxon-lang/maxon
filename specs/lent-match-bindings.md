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

- **The subject** is a place the caller lent. A local, a value made in the function, a `consumes` parameter and the variable
  of a `for` end with the function (`E3926`), and so does what `match consumes` binds.
- **A `mutates self` method** lends through a binding written `mutates`, of a subject that lies in `self`, and lends what lies
  behind the payload: a field or an element. It lends the payload itself only where its type names no type parameter and is
  held in place.
- **While the arm runs** its subject is not changed, and while the caller holds the result what lent it is not.

Each case here is a program that is refused. The programs that are accepted are in the corpus.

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
error E3926: specs/lent-match-bindings/error.the-subject-is-a-local.maxon:10:24: 'w' lies in the local 'w', which ends when 'made' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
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
error E3926: specs/lent-match-bindings/error.the-subject-is-a-value-made-here.maxon:9:24: 'w' lies in the local 'w', which ends when 'made' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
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
error E3926: specs/lent-match-bindings/error.the-subject-is-a-consumes-parameter.maxon:9:24: 'w' lies in the local 'w', which ends when 'taken' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.the-subject-is-a-for-variable -->
### The subject is the variable of a `for`
The variable of a `for` is no place the function was lent.

```maxon
union Text
	words(value String)
	blank
end 'Text'

typealias Texts = Array with Text

type Page
	var texts as Texts

	static function make() returns Self
		return Self{texts: [Text.words("a")]}
	end 'make'

	function first() returns borrowed String
		for text in texts 'each'
			match text 'held'
				words(w) then return w
				blank then print("blank\n")
			end 'held'
		end 'each'
		panic("no words")
	end 'first'
end 'Page'

function main() returns ExitCode
	let page = Page.make()
	print("{page.first()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.the-subject-is-a-for-variable.maxon:19:26: 'w' lies in the local 'w', which ends when 'first' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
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
error E3926: specs/lent-match-bindings/error.the-subject-is-a-lent-try-with-a-fallback-made-here.maxon:11:24: 'w' lies in the local 'w', which ends when 'wordsOf' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```

<!-- test: error.a-binding-returned-as-an-interface-value -->
### A binding returned as an interface value
The interface value is a box made at the return, which nothing owns.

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

function petOf(pet Pet) returns borrowed Speaks
	match pet 'held'
		some(d) then return d
		nothing then panic("nothing")
	end 'held'
end 'petOf'

function main() returns ExitCode
	let pet = Pet.some(Dog.make())
	print("{petOf(pet).speak()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.a-binding-returned-as-an-interface-value.maxon:25:23: 'petOf' returns a borrowed place, and this one would be put in a new box to be the interface it returns; return a place that holds the interface value, or declare 'returns T' to give a value
```

<!-- test: error.a-cursor-made-from-a-binding -->
### A cursor made from a binding
The cursor is made in the function, so what its `current` lends ends with it.

```maxon
typealias Names = Array with String

union Held
	some(value Names)
	nothing
end 'Held'

function firstOf(held Held) returns borrowed String
	match held 'held'
		some(n) then return (try n.cursor() otherwise panic("empty")).current()
		nothing then panic("nothing")
	end 'held'
end 'firstOf'

function main() returns ExitCode
	let held = Held.some(["a"])
	print("{firstOf(held)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.a-cursor-made-from-a-binding.maxon:11:24: 'firstOf' returns a borrowed place, and this is a value made here, which nothing owns once it returns; return a parameter, or a field or an element of one, or declare 'returns T' to give a value
```

<!-- test: error.a-plain-binding-returned-from-a-method-that-lends-to-be-changed -->
### A plain binding returned from a `mutates self` method
The record is held in place and `self` may lend it, through a binding written `mutates`.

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
error E3926: specs/lent-match-bindings/error.a-plain-binding-returned-from-a-method-that-lends-to-be-changed.maxon:24:24: 'lent' lends a place to be changed, which lies in 'self', and 'p' lies in 'p'; return a place in 'self', or declare 'returns T' to give a value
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
error E3926: specs/lent-match-bindings/error.a-plain-binding-in-a-method-that-lends-to-be-changed.maxon:18:24: 'lent' lends a place to be changed, and 'get' lends this one only to be read; lend a place in 'self', or one that a 'mutates self' method lends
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
error E3926: specs/lent-match-bindings/error.a-string-payload-itself-is-lent-to-be-changed.maxon:16:32: 'lent' lends a place to be changed, which lies in 'self', and 'v' lies in 'v'; return a place in 'self', or declare 'returns T' to give a value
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
error E3926: specs/lent-match-bindings/error.a-string-payload-of-a-boxed-union-is-lent-to-be-changed.maxon:18:35: 'lent' lends a place to be changed, which lies in 'self', and 'v' lies in 'v'; return a place in 'self', or declare 'returns T' to give a value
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
error E3926: specs/lent-match-bindings/error.an-array-payload-itself-is-lent-to-be-changed.maxon:18:32: 'lent' lends a place to be changed, which lies in 'self', and 'v' lies in 'v'; return a place in 'self', or declare 'returns T' to give a value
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
error E3926: specs/lent-match-bindings/error.a-tagged-payload-itself-is-lent-to-be-changed.maxon:21:32: 'lent' lends a place to be changed, which lies in 'self', and 'v' lies in 'v'; return a place in 'self', or declare 'returns T' to give a value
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
error E3926: specs/lent-match-bindings/error.a-niche-payload-itself-is-lent-to-be-changed.maxon:18:32: 'lent' lends a place to be changed, which lies in 'self', and 'v' lies in 'v'; return a place in 'self', or declare 'returns T' to give a value
```

<!-- test: error.a-scalar-payload-of-a-boxed-union-is-lent-to-be-changed -->
### A scalar payload of a boxed union, itself lent to be changed
A scalar is not held in place.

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
error E3926: specs/lent-match-bindings/error.a-scalar-payload-of-a-boxed-union-is-lent-to-be-changed.maxon:18:32: 'lent' lends a place to be changed, which lies in 'self', and 'v' lies in 'v'; return a place in 'self', or declare 'returns T' to give a value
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
error E3926: specs/lent-match-bindings/error.a-generic-payload-itself-is-lent-to-be-changed.maxon:16:32: 'lent' lends a place to be changed, which lies in 'self', and 'v' lies in 'v'; return a place in 'self', or declare 'returns T' to give a value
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
error E3926: specs/lent-match-bindings/error.a-let-field-of-a-binding-is-lent-to-be-changed.maxon:24:34: 'lent' lends a place to be changed, which lies in 'self', and 'r.label' lies in 'r'; return a place in 'self', or declare 'returns T' to give a value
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
error E3926: specs/lent-match-bindings/error.what-lies-in-a-frozen-payload-is-lent-to-be-changed.maxon:24:34: 'lent' lends a place to be changed, which lies in 'self', and 'r.label' lies in 'r'; return a place in 'self', or declare 'returns T' to give a value
```

<!-- test: error.a-subject-in-a-parameter-is-lent-to-be-changed -->
### A subject in a parameter, lent to be changed
A `mutates self` method lends a place in `self` alone.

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
	return 0
end 'main'
```
```maxoncstderr
error E3926: specs/lent-match-bindings/error.a-subject-in-a-parameter-is-lent-to-be-changed.maxon:24:34: 'lentFrom' lends a place to be changed, which lies in 'self', and 'r.label' lies in 'r'; return a place in 'self', or declare 'returns T' to give a value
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
error E3186: specs/lent-match-bindings/error.the-subject-is-changed-in-the-arm-before-the-return.maxon:22:39: 'holder.text' is borrowed by a binding of an enclosing match on 'holder.text'; copy the payload out with '.clone()' before changing it, or change it after the match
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
error E3926: specs/lent-match-bindings/error.the-lender-is-changed-while-the-result-is-used.maxon:16:25: 'w' lies in the local 'w', which ends when 'whole' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
error E3186: specs/lent-match-bindings/error.the-lender-is-changed-while-the-result-is-used.maxon:25:2: 'holder' is lent to 'words', which is still used at line 26, so 'holder' cannot be changed or moved here; copy what 'words' is bound to with '.clone()', or change it after the last use of 'words'
```

<!-- test: error.a-match-expression-gives-what-lies-behind-a-binding -->
### A `match` expression that gives a borrowed place
What a `match` expression gives is a value of its own, which a borrowed place is not.

```maxon
typealias Names = Array with String

union Held
	some(value Names)
	nothing
end 'Held'

function firstOf(held Held) returns borrowed String
	return match held 'held'
		some(n) gives try n.get(0) otherwise panic("range")
		nothing gives panic("nothing")
	end 'held'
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
error E3927: specs/lent-match-bindings/error.a-cursor-copied-from-a-binding-borrows-a-local.maxon:15:24: this value borrows what 'c' borrows, which may end before the function returns, so it cannot be returned; make it from a parameter the caller lends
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
error E3926: specs/lent-match-bindings/error.a-mutates-binding-of-a-subject-that-cannot-change.maxon:17:33: 'r.label' lies in the local 'r', which ends when 'labelOf' returns; return a place in a let or a 'mutates' parameter or in 'self', or declare 'returns T' to give a value
```
