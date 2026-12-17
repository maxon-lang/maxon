---
feature: first-class-functions
status: stable
keywords: function, closure, callback, higher-order, function pointer
category: functions
---
# First-Class Functions

## Documentation

Functions in Maxon are first-class citizens. They can be stored in variables, passed as arguments to other functions, and returned from functions.

## Function Types

Function types are introduced with the `function` keyword and must be named via
`typealias` — the literal `function(...) returns T` form is only legal as the
right-hand side of a `typealias` declaration. Anywhere else (parameters, return
types, struct fields, variable annotations, generic arguments), reference the
alias by name.

```maxon
typealias Score = int(i64.min to i64.max)

// A function that takes a Score and returns a Score
typealias Transform = function(Score) returns Score

// A function that takes two Scores and returns a bool
typealias Compare = function(Score, Score) returns bool

// A function with no parameters that returns void
typealias Callback = function()
```

Parameter names inside a function-type signature are optional and act as
documentation:

```maxon
typealias Score = int(i64.min to i64.max)

typealias Operation = function(x Score, y Score) returns Score
```

## Using Function-Type Aliases

Once defined, a function-type alias can be used anywhere a type is expected
(function parameters, return types, struct fields, generic arguments):

```maxon
typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

typealias BinaryOp = function(Integer, Integer) returns Integer

function apply(f UnaryOp, x Integer) returns Integer
	return f(x)
end 'apply'

function pickDouble() returns UnaryOp
	return double
end 'pickDouble'
```

## Function References

To get a reference to a function, use the function name without parentheses:

```maxon
typealias Score = int(i64.min to i64.max)

function double(x Score) returns Score
	return x * 2
end 'double'

function main() returns ExitCode
	let f = double // f is a function reference
	return f(21) // calls double(21), returns 42
end 'main'
```
```exitcode
42
```

## Calling a Function Value as a Statement

A function value is called for its EFFECT the same way a named function is — as a bare-call
statement, with its result discarded. This is the position a function value whose signature returns
nothing is called in (a table of callbacks or compiler passes, each stored as a function value and
driven for effect), and a value-returning function value called this way simply drops its result:

```maxon
typealias Integer = int(i64.min to i64.max)

function record(n Integer) returns Integer
	return n
end 'record'

function main() returns ExitCode
	let f = record
	f(1) // called as a statement; the result is discarded
	return 0 as ExitCode
end 'main'
```

A bare name that is not a function value stays an ordinary call: `frob()` where nothing named `frob`
is a function-typed local is still resolved as a direct call, so an undefined callee is an
undefined-function error, not an indirect call.

## Passing Functions as Arguments

Functions can be passed to other functions via a function-type alias:

```maxon
typealias Score = int(i64.min to i64.max)

typealias ScoreOp = function(Score) returns Score

function apply(f ScoreOp, x Score) returns Score
	return f(x)
end 'apply'

function triple(n Score) returns Score
	return n * 3
end 'triple'

function main() returns ExitCode
	return apply(triple, x: 10) // returns 30
end 'main'
```
```exitcode
30
```

A function may be referenced by name *before* its declaration appears in the
source. Name resolution of a bare function reference is deferred until every
declaration is known, so a forward reference resolves to the same function
value as a backward one:

```maxon
typealias Score = int(i64.min to i64.max)

typealias ScoreOp = function(Score) returns Score

function apply(f ScoreOp, x Score) returns Score
	return f(x)
end 'apply'

function main() returns ExitCode
	return apply(triple, x: 10) // triple is declared below — returns 30
end 'main'

function triple(n Score) returns Score
	return n * 3
end 'triple'
```
```exitcode
30
```

## Function-Typed Fields

A struct field may hold a function. The field is declared with a function-type alias
like any other field, and the value it holds is called through the field directly —
a normal indirect call:

```maxon
typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

type Handler
	export var op as UnaryOp

	static function create(op UnaryOp) returns Self
		return Self{op: op}
	end 'create'

	function run(x Integer) returns Integer
		return self.op(x) // call the field from inside a method
	end 'run'
end 'Handler'
```

A function-typed field is an ordinary value, so every position a function value is
legal in accepts one: call it (`h.op(x)`), bind it (`let f = h.op`), pass it
(`apply(h.op, x: 1)`), and return it (`return h.op`). A field whose signature returns
nothing is called as a statement — which is the shape a table of handlers or
compiler passes keyed by a struct field takes.

A field holds a function value, which is one word: the address of a closure record.
A closure that CAPTURES may be stored in one; the record owns what it captured, and the
field holds a counted reference to it.

## Closures

Closures are inline anonymous functions written with the `function` keyword:

```maxon
typealias Score = int(i64.min to i64.max)

function main() returns ExitCode
	let f = function(x Score) gives x * 2
	return f(21) // returns 42
end 'main'
```
```exitcode
42
```

Closures can be passed directly to higher-order functions:

```maxon
typealias Score = int(i64.min to i64.max)

typealias ScoreOp = function(Score) returns Score

function apply(f ScoreOp, x Score) returns Score
	return f(x)
end 'apply'

function main() returns ExitCode
	return apply(function(n Score) gives n + 5, x: 10) // returns 15
end 'main'
```
```exitcode
15
```

A closure captures the variables it names from its enclosing scope: a managed local moves into it, a
scalar is copied, and a parameter, `self`, a field or a borrower is retained. `closure-capture.md` states
the rules.

## Tests

<!-- test: first-class-function.basic-reference -->
```maxon

typealias Integer = int(i64.min to i64.max)

function double(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
end 'double'

function main() returns ExitCode
	let f = double
	return try f(21) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.pass-as-argument -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

function apply(f UnaryOp, x Integer) returns Integer
	return f(x)
end 'apply'

function triple(n Integer) returns Integer
	return try n * 3 otherwise panic("out of range")
end 'triple'

function main() returns ExitCode
	return try apply(triple, x: 10) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
30
```

<!-- test: first-class-function.closure-in-variable -->
```maxon

typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	let f = function(x Integer) gives try x * 5 otherwise panic("out of range")
	return try f(8) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
40
```

<!-- test: first-class-function.closure-as-argument -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

function apply(f UnaryOp, x Integer) returns Integer
	return f(x)
end 'apply'

function main() returns ExitCode
	return try apply(function(n Integer) gives try n + 7 otherwise panic("out of range"), x: 10) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
17
```

<!-- test: first-class-function.multiple-params -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias BinaryOp = function(Integer, Integer) returns Integer

function calculate(f BinaryOp, a Integer, b Integer) returns Integer
	return f(a, b)
end 'calculate'

function add(x Integer, y Integer) returns Integer
	return try x + y otherwise panic("out of range")
end 'add'

function main() returns ExitCode
	return try calculate(add, a: 15, b: 27) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.reassign -->
```maxon

typealias Integer = int(i64.min to i64.max)

function double(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
end 'double'

function triple(x Integer) returns Integer
	return try x * 3 otherwise panic("out of range")
end 'triple'

function main() returns ExitCode
	var f = double
	let a = f(10)
	f = triple
	let b = f(10)
	return try a + b otherwise panic("out of range")
end 'main'
```
```exitcode
50
```

<!-- test: first-class-function.typealias-single-param -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

function double(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
end 'double'

function apply(f UnaryOp, x Integer) returns Integer
	return f(x)
end 'apply'

function main() returns ExitCode
	return try apply(double, x: 21) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.typealias-multi-param -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias BinaryOp = function(Integer, Integer) returns Integer

function add(x Integer, y Integer) returns Integer
	return try x + y otherwise panic("out of range")
end 'add'

function compute(f BinaryOp, a Integer, b Integer) returns Integer
	return f(a, b)
end 'compute'

function main() returns ExitCode
	return try compute(add, a: 15, b: 27) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.typealias-with-closure -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

function apply(f UnaryOp, x Integer) returns Integer
	return f(x)
end 'apply'

function main() returns ExitCode
	return try apply(function(n Integer) gives try n + 5 otherwise panic("out of range"), x: 37) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.let-from-call-returning-fn -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

function double(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
end 'double'

function pickDouble() returns UnaryOp
	return double
end 'pickDouble'

function main() returns ExitCode
	let f = pickDouble()
	return try f(21) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.forward-reference-arg -->
A bare function name may be passed as a function-typed argument even when the
function is declared *later* in the file. The parser can't resolve the
reference at the call site (the signature isn't registered yet), so it defers
to type resolution, which rewrites the read to a function reference once every
declaration is known.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

function apply(f UnaryOp, x Integer) returns Integer
	return f(x)
end 'apply'

function driver() returns Integer
	return apply(dbl, x: 21)
end 'driver'

function dbl(n Integer) returns Integer
	return try n * 2 otherwise panic("out of range")
end 'dbl'

function main() returns ExitCode
	return try driver() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.forward-reference-named-arg -->
Two distinct forward-declared functions passed by name as a NAMED, non-first
argument must each dispatch to the correct target: `useDbl` yields 40 and `useTrip`
yields 30, so their difference is 10 only when both references resolved
correctly.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

function apply(x Integer, f UnaryOp) returns Integer
	return f(x)
end 'apply'

function useDbl() returns Integer
	return apply(20, f: dbl)
end 'useDbl'

function useTrip() returns Integer
	return apply(10, f: trip)
end 'useTrip'

function dbl(n Integer) returns Integer
	return try n * 2 otherwise panic("out of range")
end 'dbl'

function trip(n Integer) returns Integer
	return try n * 3 otherwise panic("out of range")
end 'trip'

function main() returns ExitCode
	return try useDbl() - useTrip() otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: first-class-function.cross-file-extension-typealias-param -->
A function-typed parameter must work even when its typealias is declared
inside an `extension` block in a SEPARATE file that the loader hasn't reached
yet. The stdlib loader walks `stdlib/` in whatever order the OS returns from
`Directory.list`, so the consumer file may parse before the file that
declares the typealias — the shape `stdlib/helpers/sort/smallSort.maxon` (which
uses `cmp SortComparator`) has whenever `stdlib/helpers/sort/insertionSort.maxon`
(which declares `SortComparator` inside `extension Array`) parses later.

A parameter type stamped at parse time, before the inner typealias is
drained into the extended type's inner aliases, would be the wrong type —
and the call-argument slotting and the indirect-call lowering both read the
parameter's type, so the function's ABI shape would be wrong with it. The
parameter's function type is therefore settled only once every file in the
project has been parsed.
```maxon
// --- file: aaa_alias.maxon
extension Sorter
	typealias Comparator = function(Element, Element) returns Element
end 'Sorter'

// --- file: zzz_consumer.maxon
typealias Integer = int(i64.min to i64.max)

type Sorter uses Element
	var stub as Integer

	static function create() returns Self
		return Self{stub: 0}
	end 'create'

	function compareAndSwap(a Element, b Element, cmp Comparator) returns Element
		return cmp(a, b)
	end 'compareAndSwap'
end 'Sorter'

// --- file: main.maxon
typealias Number = int(i64.min to i64.max)

typealias NumberSorter = Sorter with Number

function pickLarger(a Number, b Number) returns Number
	if a > b 'aBig'
		return a
	end 'aBig'
	return b
end 'pickLarger'

function main() returns ExitCode
	let s = NumberSorter.create()
	let winner = s.compareAndSwap(10, b: 25, cmp: pickLarger)
	if winner == 25 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: first-class-function.type-extension-alias-over-a-type-parameter-at-two-instantiations -->
The case above proves ONE instantiation, and one instantiation cannot tell an alias that is genuinely
per-instantiation from one the compiler resolved against whichever instantiation it happened to meet first.
`Transform` is `function(Element) returns Element` and `Predicate` is `function(Element) returns bool`, both
written ONCE on `type Holder uses Element` — so `Holder with Integer` needs `fn(int) returns int`,
`Holder with bool` needs `fn(bool) returns bool` and `Holder with String` needs `fn(String) returns bool`,
out of two written declarations. The three differ in their parameter TAG, not merely in a range, so an alias
that collapsed to a single signature could not accept all three; and every answer is COMPUTED, so one that
collapsed silently would print the wrong bytes rather than merely compiling.
```maxon
typealias Integer = int(i64.min to i64.max)

type Holder uses Element
	export var value as Element

	static function create(v Element) returns Self where Element implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Holder'

export extension Holder
	export typealias Transform = function(Element) returns Element
	export typealias Predicate = function(Element) returns bool

	function apply(f Transform) returns Element
		return f(self.value)
	end 'apply'

	function check(p Predicate) returns bool
		return p(self.value)
	end 'check'
end 'Holder'

typealias IntHolder = Holder with Integer

typealias FlagHolder = Holder with bool

typealias TextHolder = Holder with String

function twice(n Integer) returns Integer
	return try n * 2 otherwise panic("out of range")
end 'twice'

function flip(b bool) returns bool
	return not b
end 'flip'

function isBig(n Integer) returns bool
	return n > 10
end 'isBig'

function isLoud(s String) returns bool
	return s.count() > 3
end 'isLoud'

function main() returns ExitCode
	let n = IntHolder.create(21)
	let g = FlagHolder.create(false)
	let t = TextHolder.create("hi")
	let doubled = n.apply(twice)
	let flipped = g.apply(flip)
	print("{doubled} {flipped} {n.check(isBig)} {t.check(isLoud)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42 true true false
```

<!-- test: first-class-function.an-inner-function-alias-naming-self-is-substituted-per-instance -->
A function-type alias declared inside a generic type names both `Self` and the type parameter, and a method
taking it is called on an instance with a closure over that instance's own type.
```maxon
type Cell uses T
	export var v as T
	typealias Pick = function(Self) returns T

	static function make(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'make'

	function through(p Pick) returns T
		return p(self)
	end 'through'
end 'Cell'

typealias StrCell = Cell with String

function main() returns ExitCode
	let c = StrCell.make("picked")
	print("{c.through(function(x StrCell) gives x.v.clone())}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
picked
```

<!-- test: first-class-function.alias-over-a-type-parameter-bound-to-an-enum -->
An ENUM type argument is the one binding that turns a slot with NO pre-erasure identity into one that HAS
one: `Element` carries none where the alias is written, `Shade` erases to a bare `int` at resolution, and
what tells one erased `int` from another is the identity column beside it. The declared side's column is
captured at the parse, where the slot is still opaque — so a substitution that moved the TYPE and left
the column behind would report `expected 'fn(int) returns int', got 'fn(Shade) returns Shade'` and refuse this
program; the substitution moves both.
```maxon
enum Shade
	light
	dark
end 'Shade'

type Holder uses Element
	export var value as Element

	static function create(v Element) returns Self where Element implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Holder'

export extension Holder
	export typealias Transform = function(Element) returns Element

	function apply(f Transform) returns Element
		return f(self.value)
	end 'apply'
end 'Holder'

typealias ShadeHolder = Holder with Shade

function invert(s Shade) returns Shade
	if s == Shade.light 'wasLight'
		return Shade.dark
	end 'wasLight'
	return Shade.light
end 'invert'

function main() returns ExitCode
	let h = ShadeHolder.create(Shade.light)
	let flipped = h.apply(invert)
	if flipped == Shade.dark 'ok'
		print("dark\n")
	end 'ok'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
dark
```

<!-- test: first-class-function.interface-extension-alias-over-an-associated-type-at-two-instantiations -->
The same alias reached through an INTERFACE extension, which is the shape `stdlib/Interfaces.maxon`'s
`extension Iterable` wears: `ItemPredicate` names the interface's ASSOCIATED type `Item`, and the conformer
binds that associated type to its OWN type parameter (`implements Container with Element`). Keying the
alias per CONFORMER — which the extension fold already does — is therefore not enough on its own, because
one conformer still spans every instantiation of itself, and here the two instantiations do not even share a
parameter tag.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Container uses Item
	function only() returns Item
end 'Container'

extension Container
	export typealias ItemPredicate = function(Item) returns bool

	function checkOnly(p ItemPredicate) returns bool where Item implements Droppable
		return p(self.only())
	end 'checkOnly'
end 'Container'

type Bag uses Element implements Container with Element where Element implements Copyable
	export var value as Element

	static function create(v Element) returns Self where Element implements Copyable
		return Self{value: v.clone()}
	end 'create'

	function only() returns Element
		return self.value.clone()
	end 'only'
end 'Bag'

typealias IntBag = Bag with Integer

typealias TextBag = Bag with String

function isBig(n Integer) returns bool
	return n > 10
end 'isBig'

function isLoud(s String) returns bool
	return s.count() > 3
end 'isLoud'

function main() returns ExitCode
	let n = IntBag.create(21)
	let t = TextBag.create("hi")
	print("{n.checkOnly(isBig)} {t.checkOnly(isLoud)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true false
```

<!-- test: first-class-function.error.alias-over-a-type-parameter-named-outside-an-instantiation -->
<!-- skip: language difference: a typealias that an extension of a generic type declares over its type parameter is not a name at file scope, so naming it there is an unknown type (E3011), where maxon reaches the alias and refuses it at the door (E3005) (docs/DIFFERENCES.md: A typealias of an extension is a member of the type) -->
The over-acceptance guard, and the one thing about this alias that stays unrepresentable. A nested
`typealias` is published under its BARE name as well as under `<Type>.<member>`, so `Transform` can be
written at FILE SCOPE — where there is no receiver, no instantiation and therefore nothing to bind `Element`
to. The declared place keeps the opaque parameter it was written with and the door refuses the concrete
function that arrives at it: the alias is admitted where an instance can say what `T` is, and nowhere else.
```maxon
typealias Integer = int(i64.min to i64.max)

type Holder uses Element
	export var value as Element

	static function create(v Element) returns Self
		return Self{value: v}
	end 'create'
end 'Holder'

export extension Holder
	export typealias Transform = function(Element) returns Element

	function apply(f Transform) returns Element
		return f(self.value)
	end 'apply'
end 'Holder'

typealias IntHolder = Holder with Integer

function twice(n Integer) returns Integer
	return n * 2
end 'twice'

function callAtFileScope(f Transform) returns Integer
	return f(21)
end 'callAtFileScope'

function main() returns ExitCode
	let h = IntHolder.create(4)
	let viaMethod = h.apply(twice)
	let viaFileScope = callAtFileScope(twice)
	print("{viaMethod} {viaFileScope}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:33:21: argument type mismatch for 'f': expected 'fn(type parameter) returns type parameter', got 'fn(Integer) returns Integer'
```

<!-- test: first-class-function.alias-over-a-type-parameter-returning-a-MANAGED-element -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Holder uses Element
	export var value as Element

	static function create(v Element) returns Self where Element implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Holder'

export extension Holder
	export typealias Transform = function(Element) returns Element

	function apply(f Transform) returns Element
		return f(self.value)
	end 'apply'
end 'Holder'

typealias IntHolder = Holder with Integer

typealias TextHolder = Holder with String

function twice(n Integer) returns Integer
	return try n * 2 otherwise panic("out of range")
end 'twice'

function shout(s String) returns String
	return "{s}!"
end 'shout'

function main() returns ExitCode
	let n = IntHolder.create(21)
	let t = TextHolder.create("hi")
	let doubled = n.apply(twice)
	let loud = t.apply(shout)
	print("{doubled} {loud}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42 hi!
```

<!-- test: first-class-function.field-call -->
A function stored in a struct field is called through the field. The field holds a
function pointer, so this is an indirect call — the same lowering a function-typed
parameter gets, reached from a different producer.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

type Handler
	export var op as UnaryOp

	static function create(consumes op UnaryOp) returns Self
		return Self{op: op}
	end 'create'
end 'Handler'

function double(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
end 'double'

function main() returns ExitCode
	let h = Handler.create(double)
	return try h.op(21) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.field-bind -->
Binding a function-typed field to a local recovers the field's declared signature, so
the local is callable.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

type Handler
	export var op as UnaryOp

	static function create(consumes op UnaryOp) returns Self
		return Self{op: op}
	end 'create'
end 'Handler'

function double(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
end 'double'

function main() returns ExitCode
	let h = Handler.create(double)
	let f = h.op
	return try f(21) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.field-pass-and-return -->
A function-typed field is an ordinary value: it can be passed as an argument and
returned from a function.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

type Handler
	export var op as UnaryOp

	static function create(consumes op UnaryOp) returns Self
		return Self{op: op}
	end 'create'
end 'Handler'

function double(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
end 'double'

function apply(f UnaryOp, x Integer) returns Integer
	return f(x)
end 'apply'

function pick(h Handler) returns UnaryOp
	return h.op
end 'pick'

function main() returns ExitCode
	let h = Handler.create(double)
	let viaArg = apply(h.op, x: 10)
	let returned = pick(h)
	return try viaArg + returned(11) otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.field-self-dispatch -->
A method dispatches through its own function-typed field with `self.op(...)`.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

type Handler
	export var op as UnaryOp

	static function create(consumes op UnaryOp) returns Self
		return Self{op: op}
	end 'create'

	function run(x Integer) returns Integer
		return self.op(x)
	end 'run'
end 'Handler'

function triple(x Integer) returns Integer
	return try x * 3 otherwise panic("out of range")
end 'triple'

function main() returns ExitCode
	let h = Handler.create(triple)
	return try h.run(14) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.field-nested-receiver -->
The receiver of a field call may itself be reached through a field chain.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

type Handler
	export var op as UnaryOp

	static function create(consumes op UnaryOp) returns Self
		return Self{op: op}
	end 'create'
end 'Handler'

type Outer
	export var inner as Handler

	static function create(inner Handler) returns Self
		return Self{inner: inner.clone()}
	end 'create'
end 'Outer'

function double(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
end 'double'

function main() returns ExitCode
	let o = Outer.create(Handler.create(double))
	return try o.inner.op(21) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.field-void-statement -->
A field whose signature returns nothing is called as a statement, with no result to
bind. This is the shape a table of handlers or compiler passes keyed by a struct field
takes: each entry stores a function, and driving the table calls it for its effect.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Pass = function(Integer)

type PassEntry
	export var run as Pass

	static function create(consumes run Pass) returns Self
		return Self{run: run}
	end 'create'
end 'PassEntry'

typealias PassArray = Array with PassEntry

function widen(x Integer)
	print("widen {x}\n")
end 'widen'

function narrow(x Integer)
	print("narrow {x}\n")
end 'narrow'

function main() returns ExitCode
	var passes = PassArray.create(0)
	passes.push(PassEntry.create(widen))
	passes.push(PassEntry.create(narrow))
	for p in passes 'drive'
		p.run(7)
	end 'drive'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
widen 7
narrow 7
```

<!-- test: first-class-function.call-returned-function -->
A call whose return type is a function is itself callable, so the result can be called
without binding it first.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

function double(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
end 'double'

function pick() returns UnaryOp
	return double
end 'pick'

function main() returns ExitCode
	return try pick()(21) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.void-value-called-as-statement -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue) -->
A VOID function value is called at STATEMENT position, for its effect, with no result to bind — the
call the statement position exists for, and the shape a table of void callbacks is driven by. The
statement-position call path sends a function-typed local's name to the same indirect-call lowering the
expression position uses; treated as a direct callee it would be E3004 ("call to undefined function"). The side effect (two increments of a shared cell
passed to the callback) proves the call actually RAN, not merely that it compiled — a no-op would return 0.
```maxon
// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue)
typealias Cell = SharedValue with FullRangeInt

function bump(sideEffect Cell)
	let next = sideEffect.current() + 7
	sideEffect.publish(next)
end 'bump'

function main() returns ExitCode
	let sideEffect = Cell.create(0 as FullRangeInt)
	let cb = bump
	cb(sideEffect)
	cb(sideEffect)
	return sideEffect.current() as ExitCode
end 'main'
```
```exitcode
14
```

<!-- test: first-class-function.value-called-as-statement-discarded -->
A VALUE-returning function value called at statement position discards its result, exactly as a
value-returning DIRECT call does there. Discarding the first result must not disturb a later call:
`f(10)` is dropped, `f(41)` yields 42.
```maxon
typealias Integer = int(i64.min to i64.max)

function inc(n Integer) returns Integer
	return try n + 1 otherwise panic("out of range")
end 'inc'

function main() returns ExitCode
	let f = inc
	f(10)
	return try f(41) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.undefined-value-called-as-statement-errors -->
The over-acceptance guard. The statement-position indirect-call diversion fires ONLY for a
function-typed local; a bare name that is no such binding stays a direct call, so a genuinely
undefined callee at statement position is still E3004 — the diversion widens what compiles, never
what is silently accepted.
```maxon
function main() returns ExitCode
	cb()
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:2: call to undefined function 'cb'
```

### Calling a Postfix Callee as a Statement

A function value produced by a POSTFIX expression — a function-typed FIELD read (`h.op`), a field reached
through a chain (`o.inner.op`), or a call whose result is itself a function (`pick()`) — is called for its
EFFECT at statement position exactly as a bare-name function value is. The statement dispatcher parses
the postfix expression and applies the trailing `(args)` through the SAME indirect-call lowering the expression position uses. Only a postfix FOLLOWED BY
`(` becomes a call statement — a bare field read (`h.op`) is not a statement and stays an error.

<!-- test: first-class-function.field-void-called-as-statement -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue) -->
A VOID function-typed FIELD called at STATEMENT position, for its effect — the shape a table of
callbacks or compiler passes keyed by a struct field is driven by, each entry a function value called for
effect. The statement dispatcher parses `h.op` as a field load and applies the trailing call through the
indirect-call lowering. The side effect (two
increments of a shared cell passed to the callback) proves the call RAN — a no-op would return 0.
```maxon
// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue)
typealias Cell = SharedValue with FullRangeInt

typealias Task = function(Cell)

type Holder
	export var op as Task

	static function create(t Task) returns Self
		return Self{op: t}
	end 'create'
end 'Holder'

function bump(sideEffect Cell)
	let next = sideEffect.current() + 7
	sideEffect.publish(next)
end 'bump'

function main() returns ExitCode
	let sideEffect = Cell.create(0 as FullRangeInt)
	let h = Holder.create(bump)
	h.op(sideEffect)
	h.op(sideEffect)
	return sideEffect.current() as ExitCode
end 'main'
```
```exitcode
14
```

<!-- test: first-class-function.field-value-called-as-statement-discarded -->
A VALUE-returning function-typed field called at statement position discards its result, exactly as a
value-returning DIRECT call does there. Discarding the first result must not disturb a later call: `h.op(10)`
is dropped, `h.op(41)` yields 42.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

type Handler
	export var op as UnaryOp

	static function create(consumes op UnaryOp) returns Self
		return Self{op: op}
	end 'create'
end 'Handler'

function inc(n Integer) returns Integer
	return try n + 1 otherwise panic("out of range")
end 'inc'

function main() returns ExitCode
	let h = Handler.create(inc)
	h.op(10)
	return try h.op(41) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.field-two-fields-called-as-statements -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue) -->
A struct with TWO function-typed fields, each called at statement position. Each call must dispatch through
its OWN field — `p.first` runs `bumpA` (+10) and `p.second` runs `bumpB` (+4) — so the total is 14 only when
the two field loads are not confused.
```maxon
// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue)
typealias Cell = SharedValue with FullRangeInt

typealias Task = function(Cell)

type Pair
	export var first as Task
	export var second as Task

	static function create(first Task, second Task) returns Self
		return Self{first: first, second: second}
	end 'create'
end 'Pair'

function bumpA(effA Cell)
	let next = effA.current() + 10
	effA.publish(next)
end 'bumpA'

function bumpB(effB Cell)
	let next = effB.current() + 4
	effB.publish(next)
end 'bumpB'

function main() returns ExitCode
	let effA = Cell.create(0 as FullRangeInt)
	let effB = Cell.create(0 as FullRangeInt)
	let p = Pair.create(bumpA, second: bumpB)
	p.first(effA)
	p.second(effB)
	return (effA.current() + effB.current()) as ExitCode
end 'main'
```
```exitcode
14
```

<!-- test: first-class-function.field-nested-void-called-as-statement -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue) -->
The receiver of a field call may itself be reached through a field CHAIN. `o.inner.op()` resolves the chain
to the function-typed field and applies the trailing call for effect — the statement-position twin of the
value-position `o.inner.op(21)`. The side effect (two increments) proves it ran.
```maxon
// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue)
typealias Cell = SharedValue with FullRangeInt

typealias Task = function(Cell)

type Holder
	export var op as Task

	static function create(t Task) returns Self
		return Self{op: t}
	end 'create'
end 'Holder'

type Outer
	export var inner as Holder

	static function create(inner Holder) returns Self
		return Self{inner: inner}
	end 'create'
end 'Outer'

function bump(sideEffect Cell)
	let next = sideEffect.current() + 5
	sideEffect.publish(next)
end 'bump'

function main() returns ExitCode
	let sideEffect = Cell.create(0 as FullRangeInt)
	let o = Outer.create(Holder.create(bump))
	o.inner.op(sideEffect)
	o.inner.op(sideEffect)
	return sideEffect.current() as ExitCode
end 'main'
```
```exitcode
10
```

<!-- test: first-class-function.call-result-called-as-statement -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue) -->
A call whose RESULT is a function value is itself called at statement position, for its effect. `pickBump()`
yields the `bump` function and the trailing `()` calls it — the statement-position twin of the value-position
`pick()(21)`, and the chaining `parsePostfix` already does in expression position. The side effect (two
increments) proves both hops ran.
```maxon
// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue)
typealias Cell = SharedValue with FullRangeInt

typealias Task = function(Cell)

function bump(sideEffect Cell)
	let next = sideEffect.current() + 6
	sideEffect.publish(next)
end 'bump'

function pickBump() returns Task
	return bump
end 'pickBump'

function main() returns ExitCode
	let sideEffect = Cell.create(0 as FullRangeInt)
	pickBump()(sideEffect)
	pickBump()(sideEffect)
	return sideEffect.current() as ExitCode
end 'main'
```
```exitcode
12
```

<!-- test: first-class-function.field-string-result-called-as-statement-leak-free -->
The managed-result-discard guard. A function-typed field whose signature returns a STRING is called at
statement position and its result DISCARDED. The owned heap String is adopted as a statement temp and dropped
by `drainPendingTemps` — twice — so a leak would trip the runtime's exit-101 balance check. Exit 0 is the
pass: the discarded managed result is freed, not leaked.
```maxon
typealias Msg = function() returns String

type Holder
	export var op as Msg

	static function create(consumes op Msg) returns Self
		return Self{op: op}
	end 'create'
end 'Holder'

function greet() returns String
	return "hello world this is a heap string"
end 'greet'

function main() returns ExitCode
	let h = Holder.create(greet)
	h.op()
	h.op()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: first-class-function.field-read-statement-still-errors -->
The over-acceptance guard for a postfix callee: ONLY a postfix FOLLOWED BY `(` becomes a call statement. A
bare function-typed field READ (`h.op` with no `(`) is not a call and not a statement, so it is an
unsupported-statement error.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

type Handler
	export var op as UnaryOp

	static function create(consumes op UnaryOp) returns Self
		return Self{op: op}
	end 'create'
end 'Handler'

function inc(n Integer) returns Integer
	return try n + 1 otherwise panic("out of range")
end 'inc'

function main() returns ExitCode
	let h = Handler.create(inc)
	h.op
	return 0 as ExitCode
end 'main'
```
```maxoncstderr
error E2015: specs/first-class-functions/first-class-function.field-read-statement-still-errors.maxon:20:2: Unsupported: identifier statement: only a call can stand alone as a statement; bind the value with 'let', or discard it with '_ ='
```

<!-- test: first-class-function.method-call-statement-still-direct -->
The control: a real instance METHOD called at statement position stays a DIRECT method dispatch, not
routed through the indirect-call path. `c.tick()` is a method on `Counter`, not a function-typed field,
so it dispatches as a method. Two calls (+3 each) prove it ran.
```maxon
typealias Ticks = int(i64.min to i64.max)

type Counter
	export var n as Ticks

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function tick(mutates self)
		self.n = try self.n + 3 otherwise panic("out of range")
	end 'tick'
end 'Counter'

function main() returns ExitCode
	var c = Counter.create()
	c.tick()
	c.tick()
	return try c.n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: first-class-function.field-cross-file -->
A function-typed field declared in another file is called the same way: the field's
signature travels with the type, not with the file that reads it.
```maxon
// --- file: handler.maxon
typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

type Handler
	var op as UnaryOp

	static function create(consumes op UnaryOp) returns Self
		return Self{op: op}
	end 'create'

	function run(x Integer) returns Integer
		return self.op(x)
	end 'run'
end 'Handler'

// --- file: main.maxon
function double(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
end 'double'

function pick(h Handler) returns UnaryOp
	return h.op
end 'pick'

function main() returns ExitCode
	let h = Handler.create(double)
	let viaField = h.op(10)
	let viaSelf = h.run(5)
	let f = pick(h)
	return try viaField + viaSelf + f(1) otherwise panic("out of range")
end 'main'
```
```exitcode
32
```

<!-- test: first-class-function.non-capturing-closure-in-field -->
A closure that captures NOTHING is a plain function reference, so it is stored in a
function-typed field and called like any other. It is what a table of handlers is built from.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

type Handler
	export var op as UnaryOp

	static function create(consumes op UnaryOp) returns Self
		return Self{op: op}
	end 'create'
end 'Handler'

function main() returns ExitCode
	let h = Handler.create(function(n Integer) gives try n * 2 otherwise panic("out of range"))
	return try h.op(21) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

### A capturing closure owns its environment

A function value is one word: the address of a refcounted record holding the function's code and what it
captured. The record takes a reference of its own to every managed capture and releases it when the last
holder of the closure drops it. So a capturing closure may be stored in a field, a container or a union
payload, returned, merged through a ternary, a `match` or an `otherwise`, and handed to a callee that keeps
it, exactly as a closure that captures nothing may.

<!-- test: first-class-function.capturing-closure-in-field -->
A capturing closure stored into a function-typed FIELD is called through it; the field owns the closure.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

type Handler
	export var op as UnaryOp

	static function create(consumes op UnaryOp) returns Self
		return Self{op: op}
	end 'create'
end 'Handler'

function double(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
end 'double'

function main() returns ExitCode
	var h = Handler.create(double)
	let bump = 20
	h.op = function(n Integer) gives try n + bump otherwise panic("out of range")
	return try h.op(22) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.capturing-closure-in-struct-construction -->
A capturing closure stored at CONSTRUCTION (`Self{op: closure}`) outlives the factory that built it.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

type Handler
	export var op as UnaryOp

	static function trap(bump Integer) returns Self
		return Self{op: function(n Integer) gives try n + bump otherwise panic("out of range")}
	end 'trap'
end 'Handler'

function main() returns ExitCode
	let h = Handler.trap(20)
	return try h.op(22) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.capturing-closure-returned -->
RETURNING a capturing closure hands its environment to the caller: `makeAdder`'s frame is gone when `add` runs.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

function makeAdder(bump Integer) returns UnaryOp
	let f = function(n Integer) gives try n + bump otherwise panic("out of range")
	return f
end 'makeAdder'

function main() returns ExitCode
	let add = makeAdder(20)
	return try add(22) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.capturing-closure-in-container -->
A capturing closure in an array literal is owned by the array, beside a plain function reference.
```maxon

typealias Integer = int(i64.min to i64.max)

function double(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
end 'double'

function main() returns ExitCode
	let bump = 20
	let ops = [double, function(n Integer) gives try n + bump otherwise panic("out of range")]
	var total = 0 as Integer
	for op in ops 'each'
		total = try total + op(11) otherwise panic("out of range")
	end 'each'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
53
```

<!-- test: first-class-function.capturing-closure-in-union-payload -->
A capturing closure rides in a union PAYLOAD out of the frame that built it and is called from the match.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

union Action
	run(op UnaryOp)
	idle
end 'Action'

function make(bump Integer) returns Action
	return Action.run(function(n Integer) gives try n + bump otherwise panic("out of range"))
end 'make'

function main() returns ExitCode
	let a = make(20)
	match a 'go'
		run(op) then return try op(22) as ExitCode otherwise panic("out of range")
		idle then return 1
	end 'go'
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.capturing-closure-in-payload-binding -->
A capturing closure stored into a payload is owned by the union's box, and the binding that reads it back calls it.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

function double(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
end 'double'

union Action
	run(op UnaryOp)
	idle
end 'Action'

function main() returns ExitCode
	let bump = 20
	var a = Action.run(double)
	a = Action.run(function(n Integer) gives try n + bump otherwise panic("out of range"))
	match a 'call'
		run(op) then return try op(22) as ExitCode otherwise panic("out of range")
		idle then return 1
	end 'call'
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.capturing-closure-used-in-frame -->
A capturing closure called directly AND passed DOWN to a callee that only CALLS it. The closure record
travels as the one-word value, and `apply`'s `f(x)` hands that record to the code as its environment, so
`apply(f, …)` returns the captured `bump` correctly. The cases below cover a callee that STORES or RETURNS
it.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

function apply(f UnaryOp, x Integer) returns Integer
	return f(x)
end 'apply'

function main() returns ExitCode
	let bump = 20
	let f = function(n Integer) gives try n + bump otherwise panic("out of range")
	let direct = f(2)
	return try apply(f, x: 20) + direct otherwise panic("out of range")
end 'main'
```
```exitcode
62
```

<!-- test: first-class-function.capturing-closure-stored-by-callee -->
A callee that STORES the closure it is handed keeps it: the struct field owns a reference of its own.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

type Handler
	export var op as UnaryOp

	static function create(consumes op UnaryOp) returns Self
		return Self{op: op}
	end 'create'
end 'Handler'

function main() returns ExitCode
	let bump = 20
	let f = function(n Integer) gives try n + bump otherwise panic("out of range")
	let h = Handler.create(f)
	return try h.op(21) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
41
```

<!-- test: first-class-function.capturing-closure-returned-by-callee -->
A callee that RETURNS the closure it is handed gives the caller a reference of its own.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

function identity(consumes f UnaryOp) returns UnaryOp
	return f
end 'identity'

function main() returns ExitCode
	let bump = 20
	let f = function(n Integer) gives try n + bump otherwise panic("out of range")
	let g = identity(f)
	return try g(21) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
41
```

<!-- test: first-class-function.capturing-closure-through-a-chain-that-only-calls -->
A capturing closure survives an arbitrarily deep pass-DOWN chain. `ping` hands `f` to `pong`, which hands it back to `ping`, which
eventually CALLS it — a mutually recursive pass-through, which is the shape `stdlib/Array.maxon`'s sort cone
is written in (`sort()` → `driftsortRange` → `createRun` → `stableQuicksortRange` → `smallSortRange`, all of
them only calling the comparator).

It is a RUN and not a compile: the answer proves the closure record, and the captures it holds, travelled
the whole chain.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

function ping(f UnaryOp, n Integer) returns Integer
	if n <= 0 'done'
		return f(n)
	end 'done'
	return pong(f, n: n - 1)
end 'ping'

function pong(f UnaryOp, n Integer) returns Integer
	return ping(f, n: try n - 1 otherwise panic("out of range"))
end 'pong'

function main() returns ExitCode
	let bump = 20
	return try ping(function(n Integer) gives try n + bump otherwise panic("out of range"), n: 5) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
19
```

<!-- test: first-class-function.capturing-closure-through-a-chain-that-stores -->
Three hops of pass-down ending in a callee that stores the closure: the stored closure is called after every hop has returned.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

type Handler
	export var op as UnaryOp

	static function create(consumes op UnaryOp) returns Self
		return Self{op: op}
	end 'create'
end 'Handler'

function hop3(consumes f UnaryOp) returns Handler
	return Handler.create(f)
end 'hop3'

function hop2(consumes f UnaryOp) returns Handler
	return hop3(f)
end 'hop2'

function hop1(consumes f UnaryOp) returns Handler
	return hop2(f)
end 'hop1'

function main() returns ExitCode
	let bump = 20
	let h = hop1(function(n Integer) gives try n + bump otherwise panic("out of range"))
	return try h.op(21) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
41
```

<!-- test: first-class-function.capturing-closure-through-a-cycle-that-stores -->
A cycle whose store is inside it: `ping` and `pong` call each other and `ping` stores the closure.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

type Holder
	export var op as UnaryOp

	static function create(consumes op UnaryOp) returns Self
		return Self{op: op}
	end 'create'
end 'Holder'

function ping(consumes f UnaryOp, n Integer) returns Holder
	if n <= 0 'done'
		return Holder.create(f)
	end 'done'
	return pong(f, n: n - 1)
end 'ping'

function pong(consumes f UnaryOp, n Integer) returns Holder
	return ping(f, n: try n - 1 otherwise panic("out of range"))
end 'pong'

function main() returns ExitCode
	let bump = 20
	let h = pong(function(n Integer) gives try n + bump otherwise panic("out of range"), n: 5)
	return try h.op(21) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
41
```

<!-- test: first-class-function.capturing-closure-called-from-nested-block -->
The same closure, called from a DIFFERENT block of the same frame: the call happens inside `main`,
the frame is alive, and the only difference is which block the call sits in.

It is a separate test from `capturing-closure-used-in-frame` because that one calls `f` in the
block that binds it, where the call reuses the SSA value the closure literal produced. Crossing a
block boundary forces the value to be re-read from the variable, and THAT is the route this pins:
the re-read value is the closure record, and the call hands that record to `_$closure_0` as its
environment. Both arms of the `if` are exercised so neither the taken nor the untaken path can hide it.
```maxon

typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	let bump = 5
	let f = function(n Integer) gives try n + bump otherwise panic("out of range")
	var total = 0 as Integer
	total = total + f(1)
	if total > 0 'taken'
		total = try total + f(10) otherwise panic("out of range")
	end 'taken'
	var i = 0 as Integer
	while i < 2 'loop'
		total = try total + f(100) otherwise panic("out of range")
		i = i + 1
	end 'loop'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
231
```

<!-- test: first-class-function.capturing-closure-bound-outside-loop-called-inside -->
The shape people actually write, and the one the two tests around it both miss: the closure is
bound OUTSIDE the loop and called INSIDE it, so ONE environment must survive being read on many
iterations. `capturing-closure-rebound-in-loop` binds afresh each iteration and never carries an
environment across one; `capturing-closure-called-from-nested-block` crosses a block but not a
scope_end that runs repeatedly.

This asserts the VALUES, not just a clean exit, because the failure it guards is a
USE-AFTER-FREE and a freed block is not immediately a wrong one: if the loop body's
`maxon.scope_end` released an environment the enclosing scope still owns, the first read after the
free would still find the old bytes and answer correctly, and the reads after `print` had recycled
the block would return garbage that changes per iteration.

⚠ A leak gate cannot see this. `mm_alloc == mm_free` balances perfectly here — the block IS
freed, exactly once, just far too early. Freed-too-early and never-freed are different faults,
and only one of them is a leak. `print` is load-bearing: it churns the heap, which is what turns
a silent read of dead memory into a visible wrong answer.
```maxon

typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	let bump = 5 as Integer
	let f = function(n Integer) gives try n + bump otherwise panic("out of range")
	var i = 0 as Integer
	var acc = 0 as Integer
	while i < 5 'loop'
		let r = f(i)
		print("i={i} -> {r}\n")
		acc = try acc + r otherwise panic("out of range")
		i = i + 1
	end 'loop'
	return try acc as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
35
```
```stdout
i=0 -> 5
i=1 -> 6
i=2 -> 7
i=3 -> 8
i=4 -> 9
```

<!-- test: first-class-function.capturing-closure-bound-outside-loop-passed-down -->
The same closure, read across iterations through a CALLEE rather than directly. The callee
receives the closure as a parameter, borrowed for the length of the call. The callee must not
release it: its own scope_end cleans a parameter named just like a binding, and treating the two
alike would free the CALLER's live closure record on the first call and leave every later
iteration reading dead memory.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

function apply(f UnaryOp, x Integer) returns Integer
	return f(x)
end 'apply'

function main() returns ExitCode
	let bump = 5 as Integer
	let f = function(n Integer) gives try n + bump otherwise panic("out of range")
	var i = 0 as Integer
	var acc = 0 as Integer
	while i < 5 'loop'
		acc = try acc + apply(f, x: i) otherwise panic("out of range")
		i = i + 1
	end 'loop'
	return try acc as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
35
```

<!-- test: first-class-function.capturing-closure-passed-to-try-call -->
A capturing closure handed to a THROWING callee, through `try`. A try-call flattens its arguments
exactly as a plain call does, and the closure is one word among them: the record carries its own
captures, so the callee reads `bump` whichever call shape delivered it.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

enum ApplyError implements Error
	negative = "n must not be negative"
end 'ApplyError'

function applyChecked(f UnaryOp, n Integer) returns Integer throws ApplyError
	if n < 0 'guard'
		throw ApplyError.negative
	end 'guard'
	return f(n)
end 'applyChecked'

function main() returns ExitCode
	let bump = 5 as Integer
	let f = function(n Integer) gives try n + bump otherwise panic("out of range")
	let ok = try applyChecked(f, n: 10) otherwise 0
	let bad = try applyChecked(f, n: -1) otherwise 99
	return try (ok + bad) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
114
```

<!-- test: first-class-function.capturing-closure-rebound-in-loop -->
A closure bound afresh on every iteration and called from a block NESTED inside that loop. Each
iteration builds its own closure record, so each call must see its OWN `bump` rather than the first
or the last — one record reused across iterations would still pass the cross-block test above while
quietly reading a stale value here.

It also pins the refcount discipline: each iteration's record is owned by `f` and released when the
iteration's scope ends, so five iterations allocate five records and free five — a second release
would double-free them, and a missing one would leak them.
```maxon

typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	var total = 0 as Integer
	var i = 0 as Integer
	while i < 5 'l'
		let bump = try i * 10 otherwise panic("out of range")
		let f = function(n Integer) gives try n + bump otherwise panic("out of range")
		if true 'inner'
			total = try total + f(1) otherwise panic("out of range")
		end 'inner'
		i = i + 1
	end 'l'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
105
```

<!-- test: first-class-function.capturing-closure-name-not-leaked -->
A variable name means nothing outside the function that declared it: a capturing `op` in one
function and an unrelated parameter `op` in another are different values. Here `storeIt` stores a
plain function reference through a parameter that happens to share the name, and both are called.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

type Handler
	export var op as UnaryOp

	static function create(consumes op UnaryOp) returns Self
		return Self{op: op}
	end 'create'
end 'Handler'

function double(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
end 'double'

function usesClosure(bump Integer) returns Integer
	let op = function(n Integer) gives try n + bump otherwise panic("out of range")
	return op(1)
end 'usesClosure'

function storeIt(h Handler, consumes op UnaryOp) returns Handler
	var hh = h.clone()
	hh.op = op
	return hh
end 'storeIt'

function main() returns ExitCode
	let h = Handler.create(double)
	let h2 = storeIt(h, op: double)
	return try h2.op(20) + usesClosure(1) otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.non-capturing-closure-returned -->
A closure that captures NOTHING is returned: it lowers to a plain function reference, an immortal
static record that no drop releases.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

function pick() returns UnaryOp
	return function(n Integer) gives try n * 2 otherwise panic("out of range")
end 'pick'

function main() returns ExitCode
	let f = pick()
	return try f(21) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.non-capturing-closure-in-union-payload -->
The union payload's accept side: a non-capturing closure rides in an associated value and is
matched back out.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

union Action
	run(op UnaryOp)
	idle
end 'Action'

function make() returns Action
	return Action.run(function(n Integer) gives try n + 1 otherwise panic("out of range"))
end 'make'

function main() returns ExitCode
	let a = make()
	match a 'go'
		run then return 42
		idle then return 1
	end 'go'
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.capturing-closure-in-ternary-arm -->
A capturing closure as a ternary ARM merges with the other arm and is returned out of its frame.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

function makeAdder(bump Integer) returns UnaryOp
	let inc = function(n Integer) gives try n + bump otherwise panic("out of range")
	let dbl = function(n Integer) gives try n * 2 otherwise panic("out of range")
	return inc if bump > 0 else dbl
end 'makeAdder'

function main() returns ExitCode
	let f = makeAdder(20)
	return try f(22) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.capturing-closure-in-ternary-used-in-frame -->
A capturing closure merged through a ternary and called in the same frame.
```maxon

typealias Integer = int(i64.min to i64.max)

function dbl(n Integer) returns Integer
	return try n * 2 otherwise panic("out of range")
end 'dbl'

function main() returns ExitCode
	let bump = 20
	let f = function(n Integer) gives try n + bump otherwise panic("out of range")
	let h = f if bump > 0 else dbl
	return try h(22) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.capturing-closure-in-match-arm -->
A capturing closure as a `gives` arm of a match expression merges with the other arm and is called.
```maxon

typealias Integer = int(i64.min to i64.max)

function dbl(n Integer) returns Integer
	return try n * 2 otherwise panic("out of range")
end 'dbl'

function main() returns ExitCode
	let bump = 20
	let f = function(n Integer) gives try n + bump otherwise panic("out of range")
	let sel = 1 as Integer
	let h = match sel 'pick'
		1 gives f
		default gives dbl
	end 'pick'
	return try h(22) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.capturing-closure-in-otherwise -->
A capturing closure as an `otherwise` fallback: the call throws, so the merge takes the closure.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

function dbl(n Integer) returns Integer
	return try n * 2 otherwise panic("out of range")
end 'dbl'

enum E implements Error
	bad = 1
end 'E'

function pick(x Integer) returns UnaryOp throws E
	if x < 0 'g'
		throw E.bad
	end 'g'
	return dbl
end 'pick'

function main() returns ExitCode
	let bump = 20
	let f = function(n Integer) gives try n + bump otherwise panic("out of range")
	let h = try pick(-1) otherwise f
	return try h(22) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.capturing-closure-returned-from-other-block -->
Returning a capturing closure from a block other than the one that bound it.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

function dbl(n Integer) returns Integer
	return try n * 2 otherwise panic("out of range")
end 'dbl'

function makeAdder(bump Integer) returns UnaryOp
	let f = function(n Integer) gives try n + bump otherwise panic("out of range")
	if bump > 0 'guard'
		return f
	end 'guard'
	return dbl
end 'makeAdder'

function main() returns ExitCode
	let add = makeAdder(20)
	return try add(22) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.non-capturing-closure-through-ternary -->
A closure that captures NOTHING merges through a ternary like any other function value — and the
merged result is callable, which requires the signature to have survived the merge.
```maxon

typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	let c = 1
	let twice = function(n Integer) gives try n * 2 otherwise panic("out of range")
	let thrice = function(n Integer) gives try n * 3 otherwise panic("out of range")
	let h = twice if c > 0 else thrice
	return try h(21) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

### A function value only fits a function-typed place

A function value is assignable to a place declared with a function `typealias`, and to nothing
else. This is a TYPE rule: it fires for a plain top-level function that captures nothing, and it
would fire just the same if closures did not exist.

<!-- test: first-class-function.function-value-into-int-local-errors -->
The same rule for a LOCAL. The value is never read, so nothing downstream would report the mismatch:
without this rule the whole program would compile CLEAN.
```maxon

typealias Integer = int(i64.min to i64.max)

function dbl(n Integer) returns Integer
	return try n * 2 otherwise panic("out of range")
end 'dbl'

function main() returns ExitCode
	var loc = 0 as Integer
	loc = dbl
	return 0 as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/first-class-function.function-value-into-int-local-errors.maxon:11:2: cannot assign a value of type 'function' to variable 'loc', which holds 'Integer': a function value is only usable where a function type declared with 'typealias' is expected
```

<!-- test: first-class-function.capturing-closure-into-int-local-errors -->
A CLOSURE into the same int local. The type rule answers: a function value does not fit an `int`.
```maxon

typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	let bump = 5 as Integer
	var loc = 0 as Integer
	loc = function(n Integer) gives n + bump
	return 0 as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/first-class-function.capturing-closure-into-int-local-errors.maxon:8:2: cannot assign a value of type 'function' to variable 'loc', which holds 'Integer': a function value is only usable where a function type declared with 'typealias' is expected
```

<!-- test: first-class-function.function-value-returned-as-int-errors -->
The RETURN position reaches the same mismatch by a different road: the numeric widening table
answers only for numeric kinds, so the return check asks the type rule first, and a function kind
gets the worded type error rather than falling off the table as an E9001 "Unhandled cast
combination: Function -> Integer".
```maxon

typealias Integer = int(i64.min to i64.max)

function dbl(n Integer) returns Integer
	return try n * 2 otherwise panic("out of range")
end 'dbl'

function bad() returns Integer
	return dbl
end 'bad'

function main() returns ExitCode
	return try bad() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/first-class-function.function-value-returned-as-int-errors.maxon:10:2: Cannot return 'function' from function declared to return 'Integer': a function value is only usable where a function type declared with 'typealias' is expected
```

<!-- test: first-class-function.function-value-as-arg-errors -->
The CALL-ARGUMENT position reaches the same type rule through `SemanticCheck.checkArgTypes`. Without a
test here a sabotage of the `functionIntoNonFunction` routing at that site stays green — the condition
is single-homed (`checkDeclaredType`), and this case is what pins the ROUTE.
```maxon

typealias Integer = int(i64.min to i64.max)

function dbl(n Integer) returns Integer
	return try n * 2 otherwise panic("out of range")
end 'dbl'

function takesInt(n Integer) returns Integer
	return n
end 'takesInt'

function main() returns ExitCode
	return takesInt(dbl) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/first-class-function.function-value-as-arg-errors.maxon:14:9: cannot pass a value of type 'function' as argument 'n', which holds 'Integer': a function value is only usable where a function type declared with 'typealias' is expected
```

<!-- test: first-class-function.function-value-into-field-errors -->
The FIELD-STORE position (`b.slot = dbl`, a struct field holding a non-function). This case is what pins
the field-store `functionIntoNonFunction` arm; nothing else in the suite reaches it.
```maxon

typealias Integer = int(i64.min to i64.max)

type Box
	export var slot as Integer

	static function create() returns Self
		return Self{slot: 0}
	end 'create'
end 'Box'

function dbl(n Integer) returns Integer
	return try n * 2 otherwise panic("out of range")
end 'dbl'

function main() returns ExitCode
	var b = Box.create()
	b.slot = dbl
	return b.slot as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/first-class-function.function-value-into-field-errors.maxon:19:4: cannot assign a value of type 'function' to field 'slot', which holds 'Integer': a function value is only usable where a function type declared with 'typealias' is expected
```

<!-- test: first-class-function.throwing-function-as-value-errors -->
A **`throws` function cannot be taken as a value.** A function type has no throws clause — the
grammar is `function(T) returns U` — so the binding would drop it, and there is no channel to carry
it back: `StdIndirectCallOp` has no error flag, unlike `StdTryCallOp`.

Without this check the indirect call would be not merely unchecked but **wrong**. `risky(99)` takes its
error return (ordinal in RDX, `xor rax, rax` in RAX); an indirect caller reads RAX, ignores RDX, and would
receive **0 — the dummy — as a normal result**, bypassing `try` entirely by round-tripping the function
through a value.

It is refused rather than supported because no spec and no stdlib file wants a throwing function value.
```maxon
typealias Num = int(0 to 1000)

enum Err implements Error
	bad
end 'Err'

function risky(a Num) returns Num throws Err
	if a > 5 'guard'
		throw Err.bad
	end 'guard'
	return a + 1
end 'risky'

function main() returns ExitCode
	let f = risky
	let r = f(99)
	print("unreachable: {r}")
	return 0
end 'main'
```
```maxoncstderr
error E3101: specs/first-class-functions/first-class-function.throwing-function-as-value-errors.maxon:16:10: Cannot use throwing function 'risky' as a value: it throws 'Err', and a function type cannot express 'throws'. Wrap the call in a non-throwing function that handles the error with 'try'.
```

<!-- test: first-class-function.non-throwing-function-as-value-still-works -->
The guard above is about `throws` and nothing else — an ordinary function value is untouched.
```maxon
typealias Num = int(0 to 200)

typealias Op = function(Num) returns Num

function double(a Num) returns Num
	return try a * 2 otherwise panic("out of range")
end 'double'

function apply(f Op, x Num) returns Num
	return f(x)
end 'apply'

function main() returns ExitCode
	let f = double
	return apply(f, x: 21)
end 'main'
```
```exitcode
42
```

### A method is not a function value

A function value is a bare free-function name or a closure literal. `Type.method` written without its call
names a method, static or instance, which has no function value, and the refusal says so and offers the
closure that calls it. A base that declares no such method is refused for what it is: a sized type keeps its
`.min` and `.max`, and any other base is told it has no such member.

<!-- test: error.static-method-of-a-plain-type-is-not-a-function-value -->
A static method of a plain type passed where a function is wanted.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Transform = function(Integer) returns Integer

type Ops
	static function twice(n Integer) returns Integer
		return try n * 2 otherwise panic("out of range")
	end 'twice'
end 'Ops'

function apply(f Transform, x Integer) returns Integer
	return f(x)
end 'apply'

function main() returns ExitCode
	return apply(Ops.twice, x: 21) as ExitCode
end 'main'
```
```maxoncstderr
error E2078: specs/first-class-functions/error.static-method-of-a-plain-type-is-not-a-function-value.maxon:17:19: 'Ops.twice' is a method, and a method is not a function value: wrap the call in a closure, such as 'function(...) gives Ops.twice(...)'
```

<!-- test: error.static-method-of-a-generic-instance-alias-is-not-a-function-value -->
The base is a `typealias` of a generic instance, so the declaration lives on the generic type.
```maxon
typealias Integer = int(i64.min to i64.max)

type Holder uses T
	var item as T

	static function pick(a T, b T) returns T where T implements Copyable
		return a.clone()
	end 'pick'
end 'Holder'

typealias IntHolder = Holder with Integer

function main() returns ExitCode
	let f = IntHolder.pick
	return 0
end 'main'
```
```maxoncstderr
error E2078: specs/first-class-functions/error.static-method-of-a-generic-instance-alias-is-not-a-function-value.maxon:15:20: 'IntHolder.pick' is a method, and a method is not a function value: wrap the call in a closure, such as 'function(...) gives IntHolder.pick(...)'
```

<!-- test: error.static-method-of-a-bare-generic-type-is-not-a-function-value -->
<!-- skip: language difference: a generic type written without its type arguments is refused where it is written (E2056), where maxon keeps a bare base and reads the member it names (docs/DIFFERENCES.md: a generic type is named with its arguments) -->
The base is the generic type itself.
```maxon
typealias Integer = int(i64.min to i64.max)

type Holder uses T
	var item as T

	static function pick(a T, b T) returns T
		return a
	end 'pick'
end 'Holder'

function main() returns ExitCode
	let f = Holder.pick
	return 0
end 'main'
```
```maxoncstderr
error E2078: specs/first-class-functions/error.static-method-of-a-bare-generic-type-is-not-a-function-value.maxon:13:17: 'Holder.pick' is a method, and a method is not a function value: wrap the call in a closure, such as 'function(...) gives Holder.pick(...)'
```

<!-- test: error.static-method-of-a-ranged-instance-alias-is-not-a-function-value -->
The alias argument is itself ranged, and the member is not one of its bounds.
```maxon
typealias Small = int(0 to 100)

type Box uses T
	var item as T

	static function width(b Self) returns Small
		return 1
	end 'width'
end 'Box'

typealias SmallBox = Box with Small

function main() returns ExitCode
	let f = SmallBox.width
	return 0
end 'main'
```
```maxoncstderr
error E2078: specs/first-class-functions/error.static-method-of-a-ranged-instance-alias-is-not-a-function-value.maxon:15:19: 'SmallBox.width' is a method, and a method is not a function value: wrap the call in a closure, such as 'function(...) gives SmallBox.width(...)'
```

<!-- test: error.static-method-named-like-a-bound-is-not-a-function-value -->
A static method whose name spells a bound is still a static method.
```maxon
typealias Integer = int(i64.min to i64.max)

type Clamp
	static function min(a Integer, b Integer) returns Integer
		return a
	end 'min'
end 'Clamp'

function main() returns ExitCode
	let f = Clamp.min
	return 0
end 'main'
```
```maxoncstderr
error E2078: specs/first-class-functions/error.static-method-named-like-a-bound-is-not-a-function-value.maxon:11:16: 'Clamp.min' is a method, and a method is not a function value: wrap the call in a closure, such as 'function(...) gives Clamp.min(...)'
```

<!-- test: error.static-method-through-self-is-not-a-function-value -->
`Self` denotes the enclosing type, so the sentence names it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Transform = function(Integer) returns Integer

type Ops
	static function twice(n Integer) returns Integer
		return try n * 2 otherwise panic("out of range")
	end 'twice'

	static function chosen() returns Transform
		return Self.twice
	end 'chosen'
end 'Ops'

function main() returns ExitCode
	let f = Ops.chosen()
	return 0
end 'main'
```
```maxoncstderr
error E2078: specs/first-class-functions/error.static-method-through-self-is-not-a-function-value.maxon:12:15: 'Self.twice' is a method, and a method is not a function value: wrap the call in a closure, such as 'function(...) gives Self.twice(...)'
```

<!-- test: error.static-method-through-self-in-a-generic-body-is-not-a-function-value -->
Inside the body of a generic type, `Self` names the generic base itself.
```maxon
type Box uses T
	var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	static function width() returns Count
		return 4
	end 'width'

	function viaValue() returns Count
		let f = Self.width
		return f()
	end 'viaValue'
end 'Box'

typealias Small = int(0 to 65535)

typealias SmallBox = Box with Small

function main() returns ExitCode
	let a = SmallBox.create()
	print("{a.viaValue()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2078: <fragment>:14:16: 'Self.width' is a method, and a method is not a function value: wrap the call in a closure, such as 'function(...) gives Self.width(...)'
```

<!-- test: error.static-method-through-a-directory-is-not-a-function-value -->
The type is named through the directory that declares it.
```maxon
// --- file: lib/ops.maxon
export typealias Quantity = int(0 to 200)

export type Ops
	export static function twice(n Quantity) returns Quantity
		return try n * 2 otherwise panic("out of range")
	end 'twice'
end 'Ops'

// --- file: main.maxon
typealias Transform = function(lib.Quantity) returns lib.Quantity

function apply(f Transform, x lib.Quantity) returns lib.Quantity
	return f(x)
end 'apply'

function main() returns ExitCode
	return apply(lib.Ops.twice, x: 21) as ExitCode
end 'main'
```
```maxoncstderr
error E2078: <fragment>:19:23: 'lib.Ops.twice' is a method, and a method is not a function value: wrap the call in a closure, such as 'function(...) gives lib.Ops.twice(...)'
```

<!-- test: static-method-closure-and-sized-bounds-still-work -->
The cure the sentence offers runs, and a sized type still reads its bounds.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Transform = function(Integer) returns Integer

type Ops
	static function twice(n Integer) returns Integer
		return try n * 2 otherwise panic("out of range")
	end 'twice'
end 'Ops'

function apply(f Transform, x Integer) returns Integer
	return f(x)
end 'apply'

function main() returns ExitCode
	let doubled = apply(function(n) gives Ops.twice(n), x: 1)
	let ok = doubled == 2 and (u8.max as Integer) == 255 and (u8.min as Integer) == 0
	return 0 if ok else 1
end 'main'
```
```exitcode
0
```

<!-- test: error.a-method-name-on-a-ranged-alias-is-a-missing-member -->
<!-- skip: language difference: another module's names are always qualified by its path, so a bare name of another module's alias is an undefined name here (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
The bare name means the author's ranged alias, which declares no members, even though the library's type of
that name declares `stdin`.
```maxon
// --- file: lib/console.maxon
export typealias Console = int(0 to 9)

// --- file: app/main.maxon
function main() returns ExitCode
	let c = Console.stdin
	return 0
end 'main'
```
```maxoncstderr
error E2073: app/<fragment>:7:18: 'Console' is a ranged alias and has no member 'stdin'
```

<!-- test: error.an-instance-method-read-through-its-type-is-not-a-function-value -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Adder
	var n as Integer

	function bump(by Integer) returns Integer
		return try n + by otherwise panic("out of range")
	end 'bump'
end 'Adder'

function main() returns ExitCode
	let f = Adder.bump
	return 0
end 'main'
```
```maxoncstderr
error E2078: <fragment>:13:16: 'Adder.bump' is an instance method, and a method is not a function value: call it on a value, or wrap that call in a closure, such as 'function(value) gives value.bump(...)'
```

<!-- test: error.assigning-to-a-method-is-refused -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Ops
	static function twice(n Integer) returns Integer
		return try n * 2 otherwise panic("out of range")
	end 'twice'
end 'Ops'

function other(n Integer) returns Integer
	return n
end 'other'

function main() returns ExitCode
	Ops.twice = other
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:15:6: 'Ops.twice' is a method, and a method cannot be assigned
```

<!-- test: error.a-primitive-static-int-is-not-a-function-value -->
```maxon
function main() returns ExitCode
	let f = int.fromString
	return 0
end 'main'
```
```maxoncstderr
error E2078: <fragment>:3:14: 'int.fromString' is a method, and a method is not a function value: wrap the call in a closure, such as 'function(...) gives int.fromString(...)'
```

<!-- test: error.a-primitive-static-float-is-not-a-function-value -->
```maxon
function main() returns ExitCode
	let f = float.fromString
	return 0
end 'main'
```
```maxoncstderr
error E2078: <fragment>:3:16: 'float.fromString' is a method, and a method is not a function value: wrap the call in a closure, such as 'function(...) gives float.fromString(...)'
```

<!-- test: error.a-primitive-static-byte-is-not-a-function-value -->
<!-- skip: language difference: there is no byte type, so byte names nothing here and a member read after it is an undefined name (docs/DIFFERENCES.md: sizeof) -->
```maxon
function main() returns ExitCode
	let f = byte.fromString
	return 0
end 'main'
```
```maxoncstderr
error E2078: <fragment>:3:15: 'byte.fromString' is a method, and a method is not a function value: wrap the call in a closure, such as 'function(...) gives byte.fromString(...)'
```

<!-- test: error.a-static-declared-in-a-primitive-extension-is-not-a-function-value -->
```maxon
typealias Integer = int(i64.min to i64.max)

extension int
	static function make() returns Integer
		return 1
	end 'make'
end 'int'

function main() returns ExitCode
	let f = int.make
	return 0
end 'main'
```
```maxoncstderr
error E2078: <fragment>:11:14: 'int.make' is a method, and a method is not a function value: wrap the call in a closure, such as 'function(...) gives int.make(...)'
```

<!-- test: error.a-requirement-through-a-type-parameter-is-not-a-function-value -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Maker
	static function make() returns Integer
	function id() returns Integer
end 'Maker'

type Widget implements Maker
	var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	static function make() returns Integer
		return 7
	end 'make'

	function id() returns Integer
		return self.n
	end 'id'
end 'Widget'

function build(x T) uses T returns Integer where T implements Maker
	let f = T.make
	return x.id()
end 'build'

function main() returns ExitCode
	let w = Widget.create(1)
	return try build(w) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2078: <fragment>:26:12: 'T.make' is a requirement of 'Maker', and a requirement is not a function value: it is reached on a concrete type that implements 'Maker'
```

<!-- test: error.an-unknown-member-of-a-type-parameter-is-refused -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Maker
	function id() returns Integer
end 'Maker'

type Widget implements Maker
	var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	function id() returns Integer
		return self.n
	end 'id'
end 'Widget'

function build(x T) uses T returns Integer where T implements Maker
	let f = T.nope
	return x.id()
end 'build'

function main() returns ExitCode
	let w = Widget.create(1)
	return try build(w) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2073: specs/first-class-functions/error.an-unknown-member-of-a-type-parameter-is-refused.maxon:21:12: 'T' is a type parameter, which has no member 'nope': a type parameter has only the methods of its bounds, called on a value
```

<!-- test: error.a-static-requirement-through-its-interface-is-not-a-function-value -->
```maxon
function main() returns ExitCode
	let f = Parsable.fromString
	return 0
end 'main'
```
```maxoncstderr
error E2073: <fragment>:3:19: 'Parsable' is an interface, so 'Parsable.fromString' names no value: a static member is read through a concrete type
```

<!-- test: error.a-static-of-a-type-named-like-a-sized-type-is-not-a-function-value -->
```maxon
typealias Integer = int(i64.min to i64.max)

type u8
	static function parse() returns Integer
		return 1
	end 'parse'
end 'u8'

function main() returns ExitCode
	let f = u8.parse
	return 0
end 'main'
```
```maxoncstderr
error E2078: <fragment>:11:13: 'u8.parse' is a method, and a method is not a function value: wrap the call in a closure, such as 'function(...) gives u8.parse(...)'
```

<!-- test: error.a-static-of-a-directory-qualified-generic-alias-is-not-a-function-value -->
```maxon
// --- file: lib/holder.maxon
export type Holder uses T
	export var item as T

	export static function pick(a T, b T) returns T where T implements Copyable
		return a.clone()
	end 'pick'
end 'Holder'

export typealias FlagHolder = Holder with bool

// --- file: main.maxon
function main() returns ExitCode
	let f = lib.FlagHolder.pick
	return 0
end 'main'
```
```maxoncstderr
error E2078: <fragment>:15:25: 'lib.FlagHolder.pick' is a method, and a method is not a function value: wrap the call in a closure, such as 'function(...) gives lib.FlagHolder.pick(...)'
```

<!-- test: error.a-static-read-at-module-scope-is-not-a-function-value -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Ops
	static function twice(n Integer) returns Integer
		return try n * 2 otherwise panic("out of range")
	end 'twice'
end 'Ops'

let chosen = Ops.twice

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2078: <fragment>:10:18: 'Ops.twice' is a method, and a method is not a function value: wrap the call in a closure, such as 'function(...) gives Ops.twice(...)'
```

<!-- test: error.a-hidden-static-read-as-a-value-is-refused-for-its-visibility -->
```maxon
// --- file: lib/ops.maxon
export type Ops
	static function twice(b bool) returns bool
		return b
	end 'twice'
end 'Ops'

// --- file: main.maxon
function main() returns ExitCode
	let f = lib.Ops.twice
	return 0
end 'main'
```
```maxoncstderr
error E3008: specs/first-class-functions/error.a-hidden-static-read-as-a-value-is-refused-for-its-visibility.maxon:11:18: 'Ops.twice' is not exported from module lib: mark it 'export' to use it from the project root
```

<!-- test: error.a-container-alias-create-is-not-a-function-value -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Numbers = Array with Integer

function main() returns ExitCode
	let f = Numbers.create
	return 0
end 'main'
```
```maxoncstderr
error E2078: specs/first-class-functions/error.a-container-alias-create-is-not-a-function-value.maxon:7:18: 'Numbers.create' is a method, and a method is not a function value: wrap the call in a closure, such as 'function(...) gives Numbers.create(...)'
```

<!-- test: error.a-compiler-owned-surface-static-is-not-a-function-value -->
<!-- tier: stdlib -->
```maxon
function main() returns ExitCode
	let f = __ManagedFile.openRead
	return 0
end 'main'
```
```maxoncstderr
error E2078: specs/first-class-functions/error.a-compiler-owned-surface-static-is-not-a-function-value.maxon:3:24: 'stdlib.system.file.__ManagedFile.openRead' is a method, and a method is not a function value: wrap the call in a closure, such as 'function(...) gives stdlib.system.file.__ManagedFile.openRead(...)'
```

<!-- test: error.an-unknown-static-of-int-is-refused-for-what-it-lacks -->
```maxon
function main() returns ExitCode
	let f = int.max
	return 0
end 'main'
```
```maxoncstderr
error E2073: <fragment>:3:14: 'int' has no static method named 'max' — a primitive type's statics come from `extension` declarations on it, and none of that name exists
```

<!-- test: error.an-unknown-static-of-bool-is-refused-for-what-it-lacks -->
```maxon
function main() returns ExitCode
	let f = bool.x
	return 0
end 'main'
```
```maxoncstderr
error E2073: <fragment>:3:15: 'bool' has no static method named 'x' — a primitive type's statics come from `extension` declarations on it, and none of that name exists
```

<!-- test: error.an-unknown-static-of-byte-is-refused-for-what-it-lacks -->
<!-- skip: language difference: there is no byte type, so byte names nothing here and a member read after it is an undefined name (docs/DIFFERENCES.md: sizeof) -->
```maxon
function main() returns ExitCode
	let f = byte.max
	return 0
end 'main'
```
```maxoncstderr
error E2073: <fragment>:3:15: 'byte' has no static method named 'max' — a primitive type's statics come from `extension` declarations on it, and none of that name exists
```

<!-- test: error.a-member-of-a-directory-it-does-not-declare-is-refused -->
```maxon
// --- file: lib/helper.maxon
export function helper() returns bool
	return true
end 'helper'

// --- file: main.maxon
function main() returns ExitCode
	let f = lib.nope
	return 0
end 'main'
```
```maxoncstderr
error E2073: specs/first-class-functions/error.a-member-of-a-directory-it-does-not-declare-is-refused.maxon:9:14: module lib declares no 'nope'
```

<!-- test: error.a-shared-value-alias-static-it-lacks-is-refused-as-a-value -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue) -->
```maxon
// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue)
typealias Flag = SharedValue with bool

function main() returns ExitCode
	let f = Flag.nope
	return 0
end 'main'
```
```maxoncstderr
error E2073: <fragment>:5:15: type 'Flag' has no static member named 'nope'
```

<!-- test: error.a-shared-value-alias-static-it-lacks-is-refused-as-a-call -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue) -->
```maxon
// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue)
typealias Flag = SharedValue with bool

function main() returns ExitCode
	let f = Flag.nope()
	return 0
end 'main'
```
```maxoncstderr
error E2073: <fragment>:5:15: type 'Flag' has no static member named 'nope'
```

<!-- test: error.a-shared-value-alias-static-it-lacks-is-refused-as-a-store -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue) -->
```maxon
// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue)
typealias Flag = SharedValue with bool

function main() returns ExitCode
	Flag.nope = true
	return 0
end 'main'
```
```maxoncstderr
error E2073: <fragment>:5:7: type 'Flag' has no static member named 'nope'
```

<!-- test: error.a-shared-value-alias-static-is-not-a-function-value -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue) -->
```maxon
// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue)
typealias Flag = SharedValue with bool

function main() returns ExitCode
	let f = Flag.create
	return 0
end 'main'
```
```maxoncstderr
error E2078: <fragment>:5:15: 'Flag.create' is a method, and a method is not a function value: wrap the call in a closure, such as 'function(...) gives Flag.create(...)'
```

<!-- test: error.a-shared-value-alias-instance-method-is-not-a-function-value -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue) -->
```maxon
// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue)
typealias Flag = SharedValue with bool

function main() returns ExitCode
	let f = Flag.current
	return 0
end 'main'
```
```maxoncstderr
error E2078: <fragment>:5:15: 'Flag.current' is an instance method, and a method is not a function value: call it on a value, or wrap that call in a closure, such as 'function(value) gives value.current(...)'
```

<!-- test: error.a-directory-qualified-shared-value-alias-static-it-lacks-is-refused -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue) -->
```maxon
// --- file: lib/flag.maxon
// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue)
export typealias Flag = SharedValue with bool

// --- file: main.maxon
function main() returns ExitCode
	let f = lib.Flag.nope
	return 0
end 'main'
```
```maxoncstderr
error E2073: <fragment>:7:19: type 'lib.Flag' has no static member named 'nope'
```

<!-- test: error.an-interface-instance-alias-static-names-no-value -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntIter = Iterator with Integer

function main() returns ExitCode
	let f = IntIter.next
	return 0
end 'main'
```
```maxoncstderr
error E2073: specs/first-class-functions/error.an-interface-instance-alias-static-names-no-value.maxon:7:18: 'IntIter' is an interface instance, so 'IntIter.next' names no value: a static member is read through a concrete type
```

<!-- test: error.a-static-of-a-generic-type-read-through-its-alias-names-the-type -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	var item as T
	static let LIMIT = 42
end 'Box'

typealias IntBox = Box with Integer

function main() returns ExitCode
	let n = IntBox.LIMIT
	return 0
end 'main'
```
```maxoncstderr
error E2073: <fragment>:12:17: 'IntBox.LIMIT' is a static of 'Box', which is read through the type itself: write 'Box.LIMIT'
```

<!-- test: a-static-of-a-generic-type-is-read-through-the-type -->
```maxon
type Box uses T
	var item as T
	static let LIMIT = 42
end 'Box'

function main() returns ExitCode
	return Box.LIMIT
end 'main'
```
```exitcode
42
```

<!-- test: error.a-directory-qualified-shared-value-alias-static-it-lacks-is-refused-as-a-call -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue) -->
```maxon
// --- file: lib/flag.maxon
// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue)
export typealias Flag = SharedValue with bool

// --- file: main.maxon
function main() returns ExitCode
	let f = lib.Flag.nope()
	return 0
end 'main'
```
```maxoncstderr
error E2073: <fragment>:7:19: type 'lib.Flag' has no static member named 'nope'
```

<!-- test: error.an-unknown-static-of-a-primitive-at-module-scope-is-refused-for-what-it-lacks -->
```maxon
let n = int.nope()

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2073: <fragment>:2:13: 'int' has no static method named 'nope' — a primitive type's statics come from `extension` declarations on it, and none of that name exists
```

<!-- test: error.an-unknown-static-of-byte-at-module-scope-is-refused-for-what-it-lacks -->
<!-- skip: language difference: there is no byte type, so byte names nothing here and a member read after it is an undefined name (docs/DIFFERENCES.md: sizeof) -->
```maxon
let n = byte.nope()

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2073: <fragment>:2:14: 'byte' has no static method named 'nope' — a primitive type's statics come from `extension` declarations on it, and none of that name exists
```

<!-- test: error.a-requirement-through-a-type-parameter-outranks-a-top-level-type-of-that-name -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Maker
	static function make() returns Integer
	function id() returns Integer
end 'Maker'

type T
	static function make() returns Integer
		return 3
	end 'make'
end 'T'

type Widget implements Maker
	var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	static function make() returns Integer
		return 7
	end 'make'

	function id() returns Integer
		return self.n
	end 'id'
end 'Widget'

function build(x T) uses T returns Integer where T implements Maker
	let f = T.make
	return 0
end 'build'

function main() returns ExitCode
	return try build(Widget.create(1)) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2078: <fragment>:32:12: 'T.make' is a requirement of 'Maker', and a requirement is not a function value: it is reached on a concrete type that implements 'Maker'
```

<!-- test: error.a-call-through-a-type-parameter-outranks-a-top-level-type-of-that-name -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Maker
	static function make() returns Integer
	function id() returns Integer
end 'Maker'

type T
	static function make() returns Integer
		return 3
	end 'make'
end 'T'

type Widget implements Maker
	var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	static function make() returns Integer
		return 7
	end 'make'

	function id() returns Integer
		return self.n
	end 'id'
end 'Widget'

function build(x T) uses T returns Integer where T implements Maker
	return T.make() + x.id()
end 'build'

function main() returns ExitCode
	return try build(Widget.create(1)) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3116: <fragment>:32:11: 'T.make' is a `static` requirement, and a `static` member has no receiver to dispatch on — so the type parameter 'T' cannot reach it. Call a `static` member on a concrete type
```

<!-- test: error.an-instance-requirement-called-through-a-type-parameter-is-not-called-static -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Maker
	function id() returns Integer
end 'Maker'

type Widget implements Maker
	var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	function id() returns Integer
		return self.n
	end 'id'
end 'Widget'

function build(x T) uses T returns Integer where T implements Maker
	return T.id()
end 'build'

function main() returns ExitCode
	return try build(Widget.create(1)) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2073: <fragment>:21:11: 'T' is a type parameter and 'id' is an instance requirement of 'Maker', so 'T.id' names no static: call it on a value of type 'T'
```

<!-- test: error.an-instance-requirement-read-through-a-type-parameter-is-not-a-static-value -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Maker
	function id() returns Integer
end 'Maker'

type Widget implements Maker
	var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	function id() returns Integer
		return self.n
	end 'id'
end 'Widget'

function build(x T) uses T returns Integer where T implements Maker
	let f = T.id
	return 0
end 'build'

function main() returns ExitCode
	return try build(Widget.create(1)) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2078: specs/first-class-functions/error.an-instance-requirement-read-through-a-type-parameter-is-not-a-static-value.maxon:21:12: 'T.id' is a requirement of 'Maker', and a requirement is not a function value: it is reached on a concrete type that implements 'Maker'
```

<!-- test: error.a-static-requirement-called-as-a-statement-through-a-type-parameter -->
```maxon
typealias Digit = int(0 to 9)

interface Pinger
	static function ping()
end 'Pinger'

type Widget implements Pinger
	var n as Digit

	static function create(n Digit) returns Self
		return Self{n: n}
	end 'create'

	static function ping()
		return
	end 'ping'
end 'Widget'

function build(x T) uses T where T implements Pinger
	T.ping()
end 'build'

function main() returns ExitCode
	build(Widget.create(1))
	return 0
end 'main'
```
```maxoncstderr
error E3116: <fragment>:21:4: 'T.ping' is a `static` requirement, and a `static` member has no receiver to dispatch on — so the type parameter 'T' cannot reach it. Call a `static` member on a concrete type
```

<!-- test: error.a-static-requirement-called-as-a-statement-through-a-type-parameter-beside-a-top-level-type-of-that-name -->
```maxon
typealias Digit = int(0 to 9)

interface Pinger
	static function ping()
end 'Pinger'

type T
	static function ping()
		return
	end 'ping'
end 'T'

type Widget implements Pinger
	var n as Digit

	static function create(n Digit) returns Self
		return Self{n: n}
	end 'create'

	static function ping()
		return
	end 'ping'
end 'Widget'

function build(x T) uses T where T implements Pinger
	T.ping()
end 'build'

function main() returns ExitCode
	build(Widget.create(1))
	return 0
end 'main'
```
```maxoncstderr
error E3116: <fragment>:27:4: 'T.ping' is a `static` requirement, and a `static` member has no receiver to dispatch on — so the type parameter 'T' cannot reach it. Call a `static` member on a concrete type
```

<!-- test: a-body-factory-through-a-generic-instance-alias-is-called -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var item as T

	static function make(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'make'
end 'Box'

typealias IntBox = Box with Integer

function main() returns ExitCode
	let b = IntBox.make(5)
	return try b.item as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: a-factory-through-a-generic-instance-alias-is-called -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var item as T

	static function make(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'make'
end 'Box'

typealias IntBox = Box with Integer

function main() returns ExitCode
	let b = IntBox.make(5)
	return try b.item as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: error.a-type-call-through-a-type-parameter-reaches-the-static-requirement -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Maker
	static function make() returns Integer
end 'Maker'

interface Namer
	function name() returns Integer
end 'Namer'

type Widget implements Maker, Namer
	var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	static function make() returns Integer
		return 7
	end 'make'

	function name() returns Integer
		return self.n
	end 'name'
end 'Widget'

function build(x T) uses T returns Integer where T implements Maker and Namer
	return T.make() + x.name()
end 'build'

function main() returns ExitCode
	return try build(Widget.create(3)) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3116: <fragment>:29:11: 'T.make' is a `static` requirement, and a `static` member has no receiver to dispatch on — so the type parameter 'T' cannot reach it. Call a `static` member on a concrete type
```

<!-- test: error.an-unknown-static-of-a-compiler-owned-type-is-refused-as-a-value -->
```maxon
function main() returns ExitCode
	let x = String.nope
	return 0
end 'main'
```
```maxoncstderr
error E2073: <fragment>:3:17: 'String' has no static method named 'nope' — the compiler owns that type name, so a static of its own can only come from the module that declares it or from an `extension` of it, and no declaration of that name exists
```

<!-- test: error.an-unknown-static-of-a-compiler-owned-type-at-module-scope-is-refused-as-a-value -->
```maxon
let x = String.nope

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2073: <fragment>:2:16: 'String' has no static method named 'nope' — the compiler owns that type name, so a static of its own can only come from the module that declares it or from an `extension` of it, and no declaration of that name exists
```

<!-- test: error.an-unknown-static-of-a-builtin-container-at-module-scope-is-refused-as-a-value -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

let x = IntArray.nope

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2073: specs/first-class-functions/error.an-unknown-static-of-a-builtin-container-at-module-scope-is-refused-as-a-value.maxon:6:18: `Array` static method 'nope' — the compiler provides two: `create()` and `init(managed)`
```

<!-- test: a-call-through-a-directory-named-like-a-primitive-reaches-the-directory -->
```maxon
// --- file: byte/m.maxon
export typealias Integer = int(i64.min to i64.max)

export type Pair
	export var n as Integer

	export static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Pair'

export function make() returns Pair
	return Pair.create(3)
end 'make'

// --- file: main.maxon
function main() returns ExitCode
	let h = byte.make()
	return try h.n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: error.a-raw-handle-static-read-as-a-value-in-user-code-is-not-reachable -->
```maxon
function main() returns ExitCode
	let f = __ManagedFile.openRead
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:3:10: '__ManagedFile' named outside the library tiers: the raw OS file handle type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use 'File'
```

<!-- test: error.a-raw-handle-static-stored-to-in-user-code-is-not-reachable -->
```maxon
function main() returns ExitCode
	__ManagedFile.openRead = 1
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:3:2: '__ManagedFile' named outside the library tiers: the raw OS file handle type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use 'File'
```

<!-- test: error.a-raw-handle-static-at-module-scope-in-user-code-is-not-reachable -->
<!-- skip: language difference: a constant may call a literal factory, and E3220 names what it may call (docs/DIFFERENCES.md: Raw values) -->
```maxon
let h = __ManagedFile.openRead("p")

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:2:9: '__ManagedFile' named outside the library tiers: the raw OS file handle type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use 'File'
```

<!-- test: error.a-raw-handle-unknown-static-called-in-user-code-is-not-reachable -->
```maxon
function main() returns ExitCode
	let f = __ManagedFile.bogus("p")
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:3:10: '__ManagedFile' named outside the library tiers: the raw OS file handle type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use 'File'
```

<!-- test: error.an-instance-method-read-through-its-type-is-an-instance-method -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	function size() returns Integer
		return self.n
	end 'size'
end 'Box'

function main() returns ExitCode
	let f = Box.size
	return 0
end 'main'
```
```maxoncstderr
error E2078: <fragment>:17:14: 'Box.size' is an instance method, and a method is not a function value: call it on a value, or wrap that call in a closure, such as 'function(value) gives value.size(...)'
```

<!-- test: error.an-instance-method-of-a-compiler-owned-type-read-through-its-type-is-an-instance-method -->
```maxon
function main() returns ExitCode
	let f = String.byteLength
	return 0
end 'main'
```
```maxoncstderr
error E2078: <fragment>:3:17: 'String.byteLength' is an instance method, and a method is not a function value: call it on a value, or wrap that call in a closure, such as 'function(value) gives value.byteLength(...)'
```

<!-- test: error.a-primitive-keyword-static-call-at-module-scope-is-refused -->
```maxon
let n = try int.fromString("5") otherwise 0

function main() returns ExitCode
	return n as ExitCode
end 'main'
```
```maxoncstderr
error E2045: <fragment>:2:17: Function calls are not allowed in global variable initializers; 'fromString()' is not a constant expression
```

<!-- test: a-primitive-keyword-static-call-in-a-function-body-is-called -->
```maxon
function main() returns ExitCode
	let n = try int.fromString("5") otherwise 0
	return try n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: a-module-binding-named-like-a-primitive-calls-the-binding -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Integers = Array with Integer

let byte = Integers from [6]

function main() returns ExitCode
	let first = try byte.get(0) otherwise 0
	return try first as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: a-statement-call-through-a-directory-named-like-a-primitive-reaches-the-directory -->
```maxon
// --- file: byte/m.maxon
export typealias Integer = int(i64.min to i64.max)

export function ping()
	print("ping\n")
end 'ping'

export function twice(n Integer) returns Integer
	return try n * 2 otherwise panic("out of range")
end 'twice'

// --- file: main.maxon
function main() returns ExitCode
	byte.ping()
	return try byte.twice(2) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```
```stdout
ping
```


<!-- test: a-directory-function-read-as-a-value-through-a-directory-named-like-a-primitive-is-called -->
```maxon
// --- file: byte/m.maxon
export typealias Integer = int(i64.min to i64.max)

export function ping()
	print("ping\n")
end 'ping'

export function twice(n Integer) returns Integer
	return try n * 2 otherwise panic("out of range")
end 'twice'

// --- file: main.maxon
function main() returns ExitCode
	byte.ping()
	let f = byte.twice
	return try f(3) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```
```stdout
ping
```


<!-- test: a-directory-lets-are-read-in-a-body-through-a-directory-named-like-a-primitive -->
```maxon
// --- file: byte/m.maxon
export let LIMIT = 7

export let counter = 1 as Count

// --- file: main.maxon
function main() returns ExitCode
	return byte.LIMIT + (byte.counter as ExitCode)
end 'main'
```
```exitcode
8
```


<!-- test: a-directory-lets-are-read-at-module-scope-through-a-directory-named-like-a-primitive -->
```maxon
// --- file: byte/m.maxon
export let LIMIT = 7

export let counter = 1 as Count

// --- file: main.maxon
let a = byte.LIMIT

function main() returns ExitCode
	return a + (byte.counter as ExitCode)
end 'main'
```
```exitcode
8
```


<!-- test: error.a-store-to-a-directory-let-through-a-directory-named-like-a-primitive-names-nothing -->
```maxon
// --- file: byte/m.maxon
export typealias Integer = int(i64.min to i64.max)

export let LIMIT = 7

export let counter = 1 as Integer

export function ping()
	print("ping\n")
end 'ping'

export function twice(n Integer) returns Integer
	return try n * 2 otherwise panic("out of range")
end 'twice'

// --- file: main.maxon
function main() returns ExitCode
	byte.counter = 3
	return 0
end 'main'
```
```maxoncstderr
error E2004: <fragment>:19:2: Undefined variable 'byte'
```


<!-- test: a-directory-function-read-as-a-value-at-module-scope-through-a-directory-named-like-a-primitive-is-called -->
```maxon
// --- file: byte/m.maxon
export typealias Integer = int(i64.min to i64.max)

export function ping()
	print("ping\n")
end 'ping'

export function twice(n Integer) returns Integer
	return try n * 2 otherwise panic("out of range")
end 'twice'

// --- file: main.maxon
let f = byte.twice

function main() returns ExitCode
	byte.ping()
	return try f(3) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```
```stdout
ping
```


<!-- test: a-statement-call-through-an-ordinary-directory-reaches-the-directory -->
```maxon
// --- file: lib/m.maxon
export typealias Integer = int(i64.min to i64.max)

export function ping()
	print("ping\n")
end 'ping'

export function twice(n Integer) returns Integer
	return try n * 2 otherwise panic("out of range")
end 'twice'

// --- file: main.maxon
function main() returns ExitCode
	lib.ping()
	return try lib.twice(2) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```
```stdout
ping
```


<!-- test: a-directory-function-read-as-a-value-through-an-ordinary-directory-is-called -->
```maxon
// --- file: lib/m.maxon
export typealias Integer = int(i64.min to i64.max)

export function ping()
	print("ping\n")
end 'ping'

export function twice(n Integer) returns Integer
	return try n * 2 otherwise panic("out of range")
end 'twice'

// --- file: main.maxon
function main() returns ExitCode
	lib.ping()
	let f = lib.twice
	return try f(3) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```
```stdout
ping
```


<!-- test: a-directory-lets-are-read-in-a-body-through-an-ordinary-directory -->
```maxon
// --- file: lib/m.maxon
export let LIMIT = 7

export let counter = 1 as Count

// --- file: main.maxon
function main() returns ExitCode
	return lib.LIMIT + (lib.counter as ExitCode)
end 'main'
```
```exitcode
8
```


<!-- test: a-directory-lets-are-read-at-module-scope-through-an-ordinary-directory -->
```maxon
// --- file: lib/m.maxon
export let LIMIT = 7

export let counter = 1 as Count

// --- file: main.maxon
let a = lib.LIMIT

function main() returns ExitCode
	return a + (lib.counter as ExitCode)
end 'main'
```
```exitcode
8
```


<!-- test: error.a-store-to-a-directory-let-through-an-ordinary-directory-names-nothing -->
```maxon
// --- file: lib/m.maxon
export typealias Integer = int(i64.min to i64.max)

export let LIMIT = 7

export let counter = 1 as Integer

export function ping()
	print("ping\n")
end 'ping'

export function twice(n Integer) returns Integer
	return try n * 2 otherwise panic("out of range")
end 'twice'

// --- file: main.maxon
function main() returns ExitCode
	lib.counter = 3
	return 0
end 'main'
```
```maxoncstderr
error E2004: <fragment>:19:2: Undefined variable 'lib'
```


<!-- test: a-directory-function-read-as-a-value-at-module-scope-through-an-ordinary-directory-is-called -->
```maxon
// --- file: lib/m.maxon
export typealias Integer = int(i64.min to i64.max)

export function ping()
	print("ping\n")
end 'ping'

export function twice(n Integer) returns Integer
	return try n * 2 otherwise panic("out of range")
end 'twice'

// --- file: main.maxon
let f = lib.twice

function main() returns ExitCode
	lib.ping()
	return try f(3) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```
```stdout
ping
```


<!-- test: a-statement-call-through-a-directory-beside-a-type-of-its-name-reaches-the-directory -->
```maxon
// --- file: Point/free.maxon
public function helper()
	print("helped\n")
end 'helper'

// --- file: app/main.maxon
public type Point
	export var x as ExitCode

	export static function create() returns ExitCode
		return 9
	end 'create'
end 'Point'

function main() returns ExitCode
	Point.helper()
	return Point.create()
end 'main'
```
```exitcode
9
```
```stdout
helped
```


<!-- test: error.a-type-parameter-outranks-a-container-alias-of-its-name -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias T = Array with Integer

interface Maker
	static function create() returns Integer
end 'Maker'

type Widget implements Maker
	var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'

	static function create() returns Integer
		return 7
	end 'create'
end 'Widget'

function build(x T) uses T returns Integer where T implements Maker
	return T.create(0)
end 'build'

function main() returns ExitCode
	return try build(Widget.make(1)) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3116: specs/first-class-functions/error.a-type-parameter-outranks-a-container-alias-of-its-name.maxon:23:11: 'T.create' is a `static` requirement, and a `static` member has no receiver to dispatch on — so the type parameter 'T' cannot reach it. Call a `static` member on a concrete type
```


<!-- test: error.a-type-parameter-outranks-a-shared-value-alias-of-its-name -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue) -->
```maxon
typealias Integer = int(i64.min to i64.max)

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue)
typealias T = SharedValue with bool

interface Maker
	static function create() returns Integer
end 'Maker'

type Widget implements Maker
	var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'

	static function create() returns Integer
		return 7
	end 'create'
end 'Widget'

function build(x T) uses T returns Integer where T implements Maker
	return T.create()
end 'build'

function main() returns ExitCode
	return build(Widget.make(1)) as ExitCode
end 'main'
```
```maxoncstderr
error E3116: <fragment>:22:11: 'T.create' is a `static` requirement, and a `static` member has no receiver to dispatch on — so the type parameter 'T' cannot reach it. Call a `static` member on a concrete type
```


<!-- test: error.the-raw-cursor-type-named-as-a-static-base-is-not-reachable -->
```maxon
function main() returns ExitCode
	let x = __ManagedMemoryCursor.create()
	return 0
end 'main'
```
```maxoncstderr
error E3185: specs/first-class-functions/error.the-raw-cursor-type-named-as-a-static-base-is-not-reachable.maxon:3:10: '__ManagedMemoryCursor' named outside the library tiers: the raw buffer cursor type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — walk an 'Array' with 'for'
```


<!-- test: error.the-raw-cursor-type-named-as-a-spawn-base-is-not-reachable -->
```maxon
function main() returns ExitCode
	let p = async __ManagedMemoryCursor.create()
	return 0
end 'main'
```
```maxoncstderr
error E3185: specs/first-class-functions/error.the-raw-cursor-type-named-as-a-spawn-base-is-not-reachable.maxon:3:16: '__ManagedMemoryCursor' named outside the library tiers: the raw buffer cursor type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — walk an 'Array' with 'for'
```


<!-- test: error.a-static-of-a-directory-type-read-as-a-value-at-module-scope-is-named-by-its-whole-chain -->
```maxon
// --- file: lib/ops.maxon
export typealias Integer = int(i64.min to i64.max)

export type Ops
	export static function twice(n Integer) returns Integer
		return try n * 2 otherwise panic("out of range")
	end 'twice'
end 'Ops'

// --- file: main.maxon
let f = lib.Ops.twice

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2078: <fragment>:12:17: 'lib.Ops.twice' is a method, and a method is not a function value: wrap the call in a closure, such as 'function(...) gives lib.Ops.twice(...)'
```


<!-- test: error.a-generic-instance-method-read-through-its-type-is-an-instance-method -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	function pick(other U) uses U returns Integer
		return self.n
	end 'pick'
end 'Box'

function main() returns ExitCode
	let f = Box.pick
	return 0
end 'main'
```
```maxoncstderr
error E2078: <fragment>:17:14: 'Box.pick' is an instance method, and a method is not a function value: call it on a value, or wrap that call in a closure, such as 'function(value) gives value.pick(...)'
```


<!-- test: error.a-generic-static-read-through-its-type-is-a-method -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	static function wrap(other U) uses U returns Integer
		return 1
	end 'wrap'
end 'Box'

function main() returns ExitCode
	let f = Box.wrap
	return 0
end 'main'
```
```maxoncstderr
error E2078: <fragment>:17:14: 'Box.wrap' is a method, and a method is not a function value: wrap the call in a closure, such as 'function(...) gives Box.wrap(...)'
```


<!-- test: error.a-call-through-a-type-parameter-names-a-static-requirement-in-a-generic-type-body -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Maker
	static function make() returns Integer
end 'Maker'

type Widget implements Maker
	var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	static function make() returns Integer
		return 7
	end 'make'
end 'Widget'

type Holder uses T where T implements Maker
	var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	function go() returns Integer
		return T.make()
	end 'go'
end 'Holder'

typealias WidgetHolder = Holder with Widget

function main() returns ExitCode
	let h = WidgetHolder.create(1)
	return try h.go() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3116: <fragment>:28:12: 'T.make' is a `static` requirement, and a `static` member has no receiver to dispatch on — so the type parameter 'T' cannot reach it. Call a `static` member on a concrete type
```

<!-- test: error.a-requirement-through-a-type-parameter-of-a-generic-type-is-not-a-function-value -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Maker
	static function make() returns Integer
end 'Maker'

type Widget implements Maker
	var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	static function make() returns Integer
		return 7
	end 'make'
end 'Widget'

type Holder uses T where T implements Maker
	var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	function go() returns Integer
		let f = T.make
		return 0
	end 'go'
end 'Holder'

typealias WidgetHolder = Holder with Widget

function main() returns ExitCode
	let h = WidgetHolder.create(1)
	return try h.go() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2078: <fragment>:28:13: 'T.make' is a requirement of 'Maker', and a requirement is not a function value: it is reached on a concrete type that implements 'Maker'
```

<!-- test: error.a-call-through-a-type-parameter-names-a-static-requirement-in-a-generic-function -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Maker
	static function make() returns Integer
	function id() returns Integer
end 'Maker'

type Widget implements Maker
	var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	static function make() returns Integer
		return 7
	end 'make'

	function id() returns Integer
		return self.n
	end 'id'
end 'Widget'

function build(x T) uses T returns Integer where T implements Maker
	return T.make() + x.id()
end 'build'

function main() returns ExitCode
	return try build(Widget.create(1)) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3116: <fragment>:26:11: 'T.make' is a `static` requirement, and a `static` member has no receiver to dispatch on — so the type parameter 'T' cannot reach it. Call a `static` member on a concrete type
```

<!-- test: error.an-async-spawn-of-a-static-a-container-alias-lacks-is-refused-for-what-it-lacks -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Numbers = Array with Integer

function main() returns ExitCode
	let p = async Numbers.nope()
	return 0
end 'main'
```
```maxoncstderr
error E2073: specs/first-class-functions/error.an-async-spawn-of-a-static-a-container-alias-lacks-is-refused-for-what-it-lacks.maxon:7:24: `Array` static method 'nope' — the compiler provides two: `create()` and `init(managed)`
```

<!-- test: error.an-undeclared-base-is-an-undefined-variable -->
```maxon
function main() returns ExitCode
	let f = Nope.thing
	return 0
end 'main'
```
```maxoncstderr
error E2004: <fragment>:3:10: Undefined variable 'Nope'
```

<!-- test: error.an-undeclared-base-as-a-named-argument-is-an-undefined-variable -->
```maxon
function take(a String, b String)
	print("{a}{b}")
end 'take'

function main() returns ExitCode
	take("x", b: Nope.thing)
	return 0
end 'main'
```
```maxoncstderr
error E2004: <fragment>:7:15: Undefined variable 'Nope'
```

<!-- test: error.a-range-bound-on-a-declared-type-wants-a-sized-type -->
```maxon
type Ops
	static function foo() returns bool
		return true
	end 'foo'
end 'Ops'

typealias Bad = int(0 to Ops.foo)

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: <fragment>:8:26: Expected 'a sized numeric type (u8/u16/u32/u64/i8/i16/i32/i64/f32/f64)' but got 'Ops'
```

### Float function values carry the callee's float result and param types

A function VALUE returns and takes floats exactly as a direct call does. The indirect-call
lowering carries the function value's own signature, so a float RESULT is captured from the
float return register (xmm0/d0, or a wasm f64 result) instead of the integer one, and a float
ARGUMENT travels in a float argument register (its own separate counter) instead of a GPR. An
integer function value is untouched — the tests above are its control.

<!-- test: first-class-function.float-return-called-indirectly -->
A function value that RETURNS a float, called indirectly. The indirect call reads the result from
the float return register; reading it from the integer one would color a move across register files
(x64: `r8` → `xmm0`; wasm: an `i64` → `f64` coerce).
```maxon

typealias Ratio = float(0.0 to 1000.0)

typealias FloatFn = function() returns Ratio

function getVal() returns Ratio
	return 3.75
end 'getVal'

function callIt(f FloatFn) returns Ratio
	return f()
end 'callIt'

function main() returns ExitCode
	let fn = getVal
	let r = callIt(fn)
	return try trunc(r) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: first-class-function.float-param-called-indirectly -->
A function value that TAKES a float parameter, called indirectly through its `__fnref_` thunk.
The float argument travels in a float argument register, and the thunk types its forwarded
parameter as the target's real float type so the register files agree caller-to-callee.
```maxon

typealias Ratio = float(0.0 to 1000.0)

typealias ScaleFn = function(Ratio) returns Ratio

function scale(x Ratio) returns Ratio
	return try (x * 2.0) as Ratio otherwise panic("out of range")
end 'scale'

function apply(f ScaleFn, v Ratio) returns Ratio
	return f(v)
end 'apply'

function main() returns ExitCode
	let fn = scale
	let r = apply(fn, v: 10.5)
	return try trunc(r) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
21
```

<!-- test: first-class-function.mixed-int-float-params-indirect -->
An INT parameter followed by a FLOAT one, called indirectly: the int rides a GPR argument
register and the float rides a float one, each on its own counter, so the callee reads each
back from the file the caller wrote it to.
```maxon

typealias Ratio = float(0.0 to 1000.0)

typealias Count = int(0 to 1000)

typealias MixFn = function(Count, Ratio) returns Ratio

function combine(n Count, x Ratio) returns Ratio
	if n > 0 'pos'
		return try (x * 2.0) as Ratio otherwise panic("out of range")
	end 'pos'
	return x
end 'combine'

function apply(f MixFn, n Count, x Ratio) returns Ratio
	return f(n, x)
end 'apply'

function main() returns ExitCode
	let fn = combine
	let r = apply(fn, n: 3, x: 5.25)
	return try trunc(r) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: first-class-function.float-then-int-params-indirect -->
The reverse order — a FLOAT parameter followed by an INT — proves the separate int/float
argument counters, not a shared positional one: a shared counter would put the float in float
slot 0 but the int in GPR slot 1, and the callee reads the int from GPR slot 0.
```maxon

typealias Ratio = float(0.0 to 1000.0)

typealias Count = int(0 to 1000)

typealias MixFn = function(Ratio, Count) returns Ratio

function combine(x Ratio, n Count) returns Ratio
	if n > 1 'pos'
		return try (x * 4.0) as Ratio otherwise panic("out of range")
	end 'pos'
	return x
end 'combine'

function apply(f MixFn, x Ratio, n Count) returns Ratio
	return f(x, n)
end 'apply'

function main() returns ExitCode
	let fn = combine
	let r = apply(fn, x: 2.5, n: 5)
	return try trunc(r) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: first-class-function.float-closure-param-and-return -->
A closure (no `__fnref_` thunk) taking and returning a float, called indirectly: the lifted
closure already declares its float parameter, so the caller's float-argument routing must agree
with the closure's own float-parameter capture.
```maxon

typealias Ratio = float(0.0 to 1000.0)

function main() returns ExitCode
	let f = function(x Ratio) gives x * 2.0
	let r = f(10.5)
	return try trunc(r) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
21
```

### A merge carries the closure

A `var` holding a capturing closure and reassigned inside an `if` or a `while` merges through a block-argument
phi, which carries the record; the closure the assignment replaces is dropped.

<!-- test: first-class-function.capturing-closure-across-if-merge -->
A `var` holding a capturing closure reassigned inside an `if`: the merge carries the closure, and the replaced one is dropped.
```maxon

typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	let bump = 20
	var f = function(n Integer) gives try n + bump otherwise panic("out of range")
	if bump > 5 'branch'
		f = function(n Integer) gives try n * bump otherwise panic("out of range")
	end 'branch'
	return try f(2) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
40
```

<!-- test: first-class-function.capturing-closure-handed-to-async -->
<!-- skip: language difference: an async call lends its coroutine what it passes instead of sharing it, so it takes a local by reference, no temporary at a let parameter and a promise only at a consumes parameter, and its promise is tied to what it lent (docs/DIFFERENCES.md: An async call lends its coroutine what it passes, instead of sharing it) -->
A capturing closure handed to an `async` call is held by the coroutine until it ends.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Step = function(Integer) returns Integer

function later(step Step) returns Integer
	Scheduler.yield()
	return step(2)
end 'later'

function main() returns ExitCode
	let bump = 20
	let p = async later(function(n Integer) gives n + bump)
	return (await p) as ExitCode
end 'main'
```
```exitcode
22
```

<!-- test: first-class-function.capturing-closure-across-loop-merge -->
A `var` holding a capturing closure carried across a loop's back edge; each replaced closure is dropped.
```maxon

typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	let bump = 20
	var f = function(n Integer) gives try n + bump otherwise panic("out of range")
	var i = 0 as Integer
	while i < 2 'loop'
		f = function(n Integer) gives try n * bump otherwise panic("out of range")
		i = i + 1
	end 'loop'
	return try f(2) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
40
```

<!-- test: first-class-function.capturing-closure-through-witness-dispatch -->
<!-- skip: language difference: a closure that borrows what it captures does not escape (docs/DIFFERENCES.md: Function values) -->
A capturing closure handed to an interface method dispatched through a witness, which stores it and calls it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

interface Stasher
	function stash(mutates self, mutates fn UnaryOp) returns Integer
end 'Stasher'

type Slot implements Stasher
	export var op as UnaryOp

	static function create(op UnaryOp) returns Self
		return Self{op: op}
	end 'create'

	function stash(mutates fn UnaryOp) returns Integer
		self.op = fn
		return self.op(2)
	end 'stash'
end 'Slot'

type W uses T where T implements Stasher
	export var inner as T

	static function create(inner T) returns Self
		return Self{inner: inner}
	end 'create'

	function put(k Integer) returns Integer
		var op = function(n Integer) gives n + k
		return self.inner.stash(op)
	end 'put'
end 'W'

typealias SlotW = W with Slot

function plain(n Integer) returns Integer
	return n
end 'plain'

function main() returns ExitCode
	let s = Slot.create(plain)
	let w = SlotW.create(s)
	return w.put(5)
end 'main'
```
```exitcode
7
```

<!-- test: first-class-function.capturing-closure-into-container -->
A capturing closure pushed into an Array is owned by the Array.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

typealias OpArray = Array with UnaryOp

function main() returns ExitCode
	let bump = 20
	var a = OpArray.create(0)
	a.push(function(n Integer) gives try n + bump otherwise panic("out of range"))
	var total = 0 as Integer
	for op in a 'each'
		total = try total + op(22) otherwise panic("out of range")
	end 'each'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.int-literal-widens-at-indirect-call -->
An INT LITERAL passed at a `float` parameter of a function value. A DIRECT call widens it
(`LowerMaxonToStd.widenIntArgsToFloatParams`); an indirect call must widen it the same way, off the
DECLARED parameter types of the function type the call goes through. Without that the raw i64 `2`
travels in a GPR to a callee reading `xmm0`, and `v * 2.0` multiplies whatever was left there —
a silent wrong answer, not a crash.
```maxon

typealias Real = float(f64.min to f64.max)

typealias Scaler = function(Real) returns Real

function twice(v Real) returns Real
	return v * 2.0
end 'twice'

function apply(f Scaler) returns Real
	return f(2)
end 'apply'

function main() returns ExitCode
	let fn = twice
	let r = apply(fn)
	return try trunc(r) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: first-class-function.int-literal-widens-through-function-ref -->
The same widening where the callee value is a bare FUNCTION REFERENCE rather than a function-typed
parameter — its declared type is the function's own signature, not an alias's, so the two must reach
the same answer through one lookup.
```maxon

typealias Ratio = float(0.0 to 1000.0)

function scale(x Ratio) returns Ratio
	return try (x * 2.0) as Ratio otherwise panic("out of range")
end 'scale'

function main() returns ExitCode
	let fn = scale
	return try trunc(fn(3)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: first-class-function.int-literal-widens-through-closure -->
The third callee kind: a LIFTED CLOSURE, whose declared parameter types are its own. The closure
declares `x Ratio`, so the literal `3` widens exactly as it does for a named function.
```maxon

typealias Ratio = float(0.0 to 1000.0)

function main() returns ExitCode
	let f = function(x Ratio) gives x * 2.0
	return try trunc(f(3)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: first-class-function.mixed-int-float-literal-args-indirect -->
The formal→actual MAPPING, pinned rather than "some argument widened": an int literal at an `int`
parameter must STAY an integer while an int literal at a `float` parameter must widen. Each failure
mode has its own answer — widening the wrong one makes `n == 3` compare an f64 bit pattern (5), and
widening neither leaves `x` an integer whose f64 reading is ~2.5e-323 (0).
```maxon

typealias Ratio = float(0.0 to 1000.0)

typealias Count = int(0 to 1000)

typealias MixFn = function(Count, Ratio) returns Ratio

function combine(n Count, x Ratio) returns Ratio
	if n == 3 'exact'
		return try (x * 10.0) as Ratio otherwise panic("out of range")
	end 'exact'
	return x
end 'combine'

function apply(f MixFn) returns Ratio
	return f(3, 5)
end 'apply'

function main() returns ExitCode
	let fn = combine
	return try trunc(apply(fn)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
50
```

<!-- test: first-class-function.matching-signature-cast-accepted -->
A cast to a function type whose signature MATCHES stays legal and stays a no-op — the guard against
an over-strict signature rule, which would otherwise refuse every cast a program legitimately writes.
```maxon

typealias Real = float(f64.min to f64.max)

typealias Scaler = function(Real) returns Real

function twice(v Real) returns Real
	return v * 2.0
end 'twice'

function main() returns ExitCode
	let f = twice as Scaler
	return try trunc(f(3.0)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: first-class-function.closure-into-alias-typed-param-accepted -->
A closure passed into a parameter declared with a function typealias takes the alias's parameter
and result types: its body is a `float` computation, checked against the alias's `Ratio` result at the
closure.
```maxon

typealias Ratio = float(0.0 to 1000.0)

typealias ScaleFn = function(Ratio) returns Ratio

function apply(f ScaleFn, v Ratio) returns Ratio
	return f(v)
end 'apply'

function main() returns ExitCode
	return try trunc(apply(function(x Ratio) gives try (x * 3.0) as Ratio otherwise panic("out of range"), v: 4.0)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
12
```

<!-- test: first-class-function.error.cast-return-type-mismatch -->
A cast whose target function type returns something else. Accepted, the integer the function really
returns would be read back out of the float return register.
```maxon

typealias Real = float(f64.min to f64.max)

typealias Integer = int(i64.min to i64.max)

typealias FloatFn = function(Real) returns Real

function intish(x Real) returns Integer
	return try trunc(x) + 14 otherwise panic("out of range")
end 'intish'

function main() returns ExitCode
	let f = intish as FloatFn
	return trunc(f(1.0)) as ExitCode
end 'main'
```
```maxoncstderr
error E3009: specs/first-class-functions/first-class-function.error.cast-return-type-mismatch.maxon:14:17: function type mismatch in cast: expected 'FloatFn', got 'fn(Real) returns Integer'
```

<!-- test: first-class-function.error.cast-param-type-mismatch -->
The parameter half of the same rule: the target function type declares a `float` parameter the
function itself declares as an int, so every call through the cast value would write the argument to
the wrong register file.
```maxon

typealias Real = float(f64.min to f64.max)

typealias Integer = int(i64.min to i64.max)

typealias FloatFn = function(Real) returns Real

function intParam(x Integer) returns Real
	return x * 2.0
end 'intParam'

function main() returns ExitCode
	let f = intParam as FloatFn
	return trunc(f(1)) as ExitCode
end 'main'
```
```maxoncstderr
error E3009: specs/first-class-functions/first-class-function.error.cast-param-type-mismatch.maxon:14:19: function type mismatch in cast: expected 'FloatFn', got 'fn(Integer) returns Real'
```

<!-- test: first-class-function.error.cast-arity-mismatch -->
The arity half: a one-parameter function cast to a two-parameter function type. Every call through it
supplies an argument the callee never reads and reads a parameter the caller never wrote.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Bin = function(Integer, Integer) returns Integer

function one(a Integer) returns Integer
	return try a + 1 otherwise panic("out of range")
end 'one'

function main() returns ExitCode
	let f = one as Bin
	return f(3) as ExitCode
end 'main'
```
```maxoncstderr
error E3009: specs/first-class-functions/first-class-function.error.cast-arity-mismatch.maxon:12:14: function type mismatch in cast: expected 'Bin', got 'fn(Integer) returns Integer'
error E3036: specs/first-class-functions/first-class-function.error.cast-arity-mismatch.maxon:13:9: 'Bin' expects 2 argument(s) but 1 were provided
```

<!-- test: first-class-function.error.wrong-signature-into-function-param -->
The rule is NOT cast-only. The same disagreement reached through a function-typed PARAMETER — no cast
anywhere — is refused the same way; an argument check that compared only the `function` TAG would accept it.
```maxon

typealias Real = float(f64.min to f64.max)

typealias Integer = int(i64.min to i64.max)

typealias FloatFn = function(Real) returns Real

function intish(x Real) returns Integer
	return try trunc(x) + 14 otherwise panic("out of range")
end 'intish'

function use(f FloatFn) returns Real
	return f(1.0)
end 'use'

function main() returns ExitCode
	let r = use(intish)
	return trunc(r) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/first-class-function.error.wrong-signature-into-function-param.maxon:18:10: argument type mismatch for 'f': expected 'fn(Real) returns Real', got 'fn(Real) returns Integer'
```

<!-- test: first-class-function.error.wrong-signature-returned -->
And through a `return`, the third door — a two-parameter function handed back where a one-parameter
function type is declared.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

function add(a Integer, b Integer) returns Integer
	return try a + b otherwise panic("out of range")
end 'add'

function pick() returns UnaryOp
	return add
end 'pick'

function main() returns ExitCode
	let f = pick()
	return try f(4) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/first-class-function.error.wrong-signature-returned.maxon:12:2: function type mismatch in return: expected 'fn(Integer) returns Integer', got 'fn(Integer, Integer) returns Integer'
```

<!-- test: first-class-function.error.wrong-signature-into-union-payload -->
And through a union PAYLOAD, the fourth door — the one position a declared function type reaches that no
`PendingFunctionTypeDoor` covered. `requireScalarPayloadArg` gated on `checkDeclaredType` alone, which
answers `ok` for function-into-function on the TAG, so a two-parameter function stored in a one-parameter
payload and called through it read a slot nobody passed (`v=7` on arm64-macOS) and trapped
`indirect call type mismatch` on wasm32-wasi.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias OneArg = function(Integer) returns Integer

union Box
	held(f OneArg)
	empty
end 'Box'

function twoArg(a Integer, b Integer) returns Integer
	return try a + b otherwise panic("out of range")
end 'twoArg'

function call(x Box) returns Integer
	return match x 'm'
		held(f) gives f(7)
		empty gives 0
	end 'm'
end 'call'

function main() returns ExitCode
	let v = call(Box.held(twoArg))
	print("v={v}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/first-class-function.error.wrong-signature-into-union-payload.maxon:24:19: argument type mismatch for 'f': expected 'fn(Integer) returns Integer', got 'fn(Integer, Integer) returns Integer'
```

<!-- test: first-class-function.error.different-enum-param-into-function-param -->
⭐⭐ **THE SAME DOOR, DECIDED FROM AN ERASED PARAMETER.**
`TypeResolution.resolveType` collapses a boxed enum/union parameter to bare `integer`, so
`function(Shade)` and `function(Color)` are the SAME `paramTypes`, and by those alone every enum agrees with
every other enum. The call would then hand the callee a `Color` ordinal its own `match` has no arm for —
a clean compile that dies SIGSEGV (139) on x64-linux and `ACCESS_VIOLATION` on x64-windows. The identity a
parameter loses at resolution rides in `FunctionShape.paramAggregateNames`, and this is the door that
reads it.
```maxon

enum Color
	red
	green
	blue
end 'Color'

enum Shade
	dark
	light
end 'Shade'

typealias ColorFn = function(Color) returns Color

function shadeFn(s Shade) returns Color
	match s 'k'
		dark then return Color.red
		light then return Color.green
	end 'k'
end 'shadeFn'

function takesFn(f ColorFn) returns Color
	return f(Color.blue)
end 'takesFn'

function main() returns ExitCode
	let c = takesFn(shadeFn)
	match c 'k'
		red then print("red\n")
		green then print("green\n")
		blue then print("blue\n")
	end 'k'
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:28:10: argument type mismatch for 'f': expected 'fn(Color) returns Color', got 'fn(Shade) returns Color'
```

<!-- test: first-class-function.error.different-enum-param-into-union-payload -->
The PAYLOAD door is wired to that same checker, so it catches a wrong ENUM exactly as it catches a wrong
ARITY. One predicate serves six doors, which is the point: pinning it at more than one door is what
proves the rule is in the predicate rather than in a door.
```maxon

enum Color
	red
	green
	blue
end 'Color'

enum Shade
	dark
	light
end 'Shade'

typealias ColorFn = function(Color) returns Color

union Holder
	held(f ColorFn)
	empty
end 'Holder'

function shadeFn(s Shade) returns Color
	match s 'k'
		dark then return Color.red
		light then return Color.green
	end 'k'
end 'shadeFn'

function call(h Holder) returns Color
	return match h 'm'
		held(f) gives f(Color.blue)
		empty gives Color.red
	end 'm'
end 'call'

function main() returns ExitCode
	let c = call(Holder.held(shadeFn))
	match c 'k'
		red then print("red\n")
		green then print("green\n")
		blue then print("blue\n")
	end 'k'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/first-class-function.error.different-enum-param-into-union-payload.maxon:36:22: argument type mismatch for 'f': expected 'fn(Color) returns Color', got 'fn(Shade) returns Color'
```

<!-- test: first-class-function.error.different-enum-return-into-function-param -->
The RETURN slot has the identical erasure and needs the identical carrier: a `function() returns Color`
arriving where `function() returns Shade` is declared would hand back a three-case ordinal to a two-arm
`match` — a clean compile that dies `STATUS_STACK_OVERFLOW` falling off the end of it.
A shape's return column carries ONE name rather than a per-position array, because a function type
returns exactly one thing.
```maxon

enum Color
	red
	green
	blue
end 'Color'

enum Shade
	dark
	light
end 'Shade'

typealias Integer = int(i64.min to i64.max)

typealias ShadeMaker = function() returns Shade

function makeColor() returns Color
	return Color.blue
end 'makeColor'

function useMaker(f ShadeMaker) returns Integer
	let s = f()
	match s 'k'
		dark then return 10
		light then return 20
	end 'k'
end 'useMaker'

function main() returns ExitCode
	print("{useMaker(makeColor)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/first-class-function.error.different-enum-return-into-function-param.maxon:31:10: argument type mismatch for 'f': expected 'fn() returns Shade', got 'fn() returns Color'
```

<!-- test: first-class-function.error.int-function-into-enum-function-type -->
And the other half of the erasure — a function over a plain ranged INT reaching an enum-typed function
place. It is the same wrong answer with the identity missing on one side rather than differing on both:
the callee would read an ordinal as a number, or a number as an ordinal. Refused at the CAST door, so
this rule is pinned at four of the six doors one predicate serves.
```maxon

enum Color
	red
	green
	blue
end 'Color'

typealias Integer = int(i64.min to i64.max)

typealias ColorFn = function(Color) returns Color

function bump(n Integer) returns Integer
	return try n + 1 otherwise panic("out of range")
end 'bump'

function main() returns ExitCode
	let f = bump as ColorFn
	return f(Color.red).ordinal as ExitCode
end 'main'
```
```maxoncstderr
error E3009: specs/first-class-functions/first-class-function.error.int-function-into-enum-function-type.maxon:18:15: function type mismatch in cast: expected 'ColorFn', got 'fn(Integer) returns Integer'
```

<!-- test: first-class-function.matching-enum-shape-agrees-across-doors -->
The POSITIVE twin of all four, at three doors in one program: an enum-parameter function type that
genuinely agrees must still pass the ARGUMENT door, the PAYLOAD door and the `return` door. A rule that
only refuses is half a rule — the identity comparison is exact NAME equality, so the very same enum on
both sides has to reach agreement rather than merely a different kind of refusal.
```maxon

enum Color
	red
	green
	blue
end 'Color'

typealias ColorFn = function(Color) returns Color

union Holder
	held(f ColorFn)
	empty
end 'Holder'

function next(c Color) returns Color
	match c 'k'
		red then return Color.green
		green then return Color.blue
		blue then return Color.red
	end 'k'
end 'next'

function pick() returns ColorFn
	return next
end 'pick'

function callThrough(f ColorFn) returns Color
	return f(Color.red)
end 'callThrough'

function callPayload(h Holder) returns Color
	return match h 'm'
		held(f) gives f(Color.green)
		empty gives Color.red
	end 'm'
end 'callPayload'

function show(c Color)
	match c 'k'
		red then print("red\n")
		green then print("green\n")
		blue then print("blue\n")
	end 'k'
end 'show'

function main() returns ExitCode
	show(callThrough(next))
	show(callPayload(Holder.held(next)))
	show(pick()(Color.blue))
	return 0
end 'main'
```
```stdout
green
blue
red
```

<!-- test: first-class-function.per-instance-alias-param-agrees -->
<!-- skip: ranged typealiases in a generic type are not supported in minimaxon: each instance has a type of its own -->
⚠ **THE FALSE-REFUSAL CONTROL, and it is why the two fill sites are ONE rather than the comparison
loosened.** Both branches that build a `FunctionShape` — the DECLARED one and the ALIAS one — classify a
parameter through ONE parser-tier extraction (`Parser.aggregateNameOf`: a struct OR an enum OR a
per-instance alias). Were the alias branch to ask `containsEnum` alone, `IntPool.Idx` would carry an
identity on one side and none on the other, and this legal program would be refused.
```maxon

typealias Integer = int(i64.min to i64.max)

type Pool uses T
	// TODO: ranged typealiases in a generic type are not supported in minimaxon: each instance has a type of its own
	export typealias Idx = int(0 to 15)
	export var v as T

	static function create(v T) returns Pool
		return Self{v: v}
	end 'create'
end 'Pool'

typealias IntPool = Pool with Integer

typealias IdxFn = function(IntPool.Idx) returns Integer

function widen(i IntPool.Idx) returns Integer
	return i as Integer
end 'widen'

function run(f IdxFn) returns Integer
	return f(3 as IntPool.Idx)
end 'run'

function main() returns ExitCode
	print("{run(widen)}\n")
	return 0
end 'main'
```
```stdout
3
```

<!-- test: first-class-function.union-payload-param-called-through-function-type -->
⚠ **THE OTHER FALSE REFUSAL THE SAME CARRIER PREVENTS.** An INDIRECT call reads the pre-erasure
union/enum identity from the function type's column. Without it the consequence would be not a missed
refusal but a WRONG one: calling a `function(Payload)` with a `Payload` would be rejected as
*"expected 'int', got 'Payload'"*, a sentence naming the erasure rather than the program.
```maxon

typealias Integer = int(i64.min to i64.max)

union Payload
	num(n Integer)
	none
end 'Payload'

typealias PayloadFn = function(Payload) returns Integer

function unwrap(p Payload) returns Integer
	return match p 'm'
		num(n) gives n
		none gives 0
	end 'm'
end 'unwrap'

function run(f PayloadFn) returns Integer
	return f(Payload.num(4))
end 'run'

function main() returns ExitCode
	print("{run(unwrap)}\n")
	return 0
end 'main'
```
```stdout
4
```

<!-- test: first-class-function.closure-inferred-enum-return-agrees -->
A lifted closure's return type is INFERRED from its body, so the carrier on the arriving side is filled
from a type nobody spelled. It must still name the enum, or the very construct the return rule exists to
admit — a closure handed to an enum-returning function type — becomes a refusal. The parameter half is
here too, spelled rather than inferred.
```maxon

typealias Integer = int(i64.min to i64.max)

enum Color
	red
	green
	blue
end 'Color'

typealias ColorMaker = function() returns Color

typealias ColorEater = function(Color) returns Integer

function useMaker(f ColorMaker) returns Integer
	let c = f()
	match c 'k'
		red then return 1
		green then return 2
		blue then return 3
	end 'k'
end 'useMaker'

function useEater(f ColorEater) returns Integer
	return f(Color.green)
end 'useEater'

function main() returns ExitCode
	let mk = function() gives Color.blue
	let et = function(c Color) gives 40 if c == Color.green else 0
	print("{useMaker(mk)} {useEater(et)}\n")
	return 0
end 'main'
```
```stdout
3 40
```

<!-- test: first-class-function.nested-function-type-agrees-by-alias-name -->
A function type whose own PARAMETER is a function type. The descent is the same one level down, and it
stops at an alias NAME: `Outer = function(f InnerA)` accepts a function declared `(f InnerA)`, and a
function declared over a different alias of the same shape is refused there
(`nominal-function-alias.md`'s `error.nested-alias-position-is-nominal`).

```maxon

typealias Integer = int(i64.min to i64.max)

typealias InnerA = function(Integer) returns Integer

typealias Outer = function(InnerA) returns Integer

function dbl(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
end 'dbl'

function runner(f InnerA) returns Integer
	return f(21)
end 'runner'

// The door under test is the ARGUMENT one: `runner` is an `fn(InnerA) returns Integer` arriving where an
// `Outer` — an `fn(InnerA) returns Integer` — is declared.
function drive(o Outer) returns Integer
	return o(dbl)
end 'drive'

function main() returns ExitCode
	return try drive(runner) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: first-class-function.error.nested-function-type-mismatch -->
The other half of the same descent: when the nested function types genuinely DISAGREE the door must
refuse, because `runner`'s own body calls its parameter through `InnerB`'s signature while the caller
supplied an `InnerA` — the wrong answer lands one level in, where nothing else looks. The diagnostic
names the nested types, which is what makes it readable at all.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Real = float(f64.min to f64.max)

typealias InnerA = function(Integer) returns Integer

typealias InnerB = function(Real) returns Real

typealias Outer = function(InnerA) returns Integer

function runner(_ InnerB) returns Integer
	return 1
end 'runner'

function drive(_ Outer) returns Integer
	return 2
end 'drive'

function main() returns ExitCode
	return drive(runner) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/first-class-function.error.nested-function-type-mismatch.maxon:22:9: argument type mismatch for '_': expected 'fn(InnerA) returns Integer', got 'fn(InnerB) returns Integer'
```

<!-- test: first-class-function.error.indirect-call-too-few-args -->
An indirect call that supplies fewer arguments than the function type declares. The missing argument
would be read out of whatever the register held — `f(3)` against `a + b` would return 3 — and the arity
a function value promises is exactly the fact the declared type carries.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Bin = function(Integer, Integer) returns Integer

function two(a Integer, b Integer) returns Integer
	return try a + b otherwise panic("out of range")
end 'two'

function use(f Bin) returns Integer
	return f(3)
end 'use'

function main() returns ExitCode
	return try use(two) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3036: specs/first-class-functions/first-class-function.error.indirect-call-too-few-args.maxon:12:9: 'Bin' expects 2 argument(s) but 1 were provided
```

<!-- test: first-class-function.error.indirect-call-arg-type-mismatch -->
And an indirect call whose argument is the wrong KIND. Unchecked, a `String` at an int parameter would
reach the backend untouched and the callee would do integer arithmetic on a heap pointer.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Un = function(Integer) returns Integer

function one(a Integer) returns Integer
	return try a + 1 otherwise panic("out of range")
end 'one'

function use(f Un) returns Integer
	return f("hello")
end 'use'

function main() returns ExitCode
	return try use(one) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/first-class-function.error.indirect-call-arg-type-mismatch.maxon:12:10: argument type mismatch for 1: expected 'Integer', got 'String'
```

<!-- test: first-class-function.indirect-call-arity-13 -->
The BOUNDARY below the x64 argument pool, so a change that moves the cliff is caught from both
directions. A plain function reached as a VALUE is called through its `__fnref_` env
thunk, whose signature is `(userargs, __env)` — so a 13-argument function value makes a
14-parameter thunk, exactly the x64 pool, and it fits. Result is `sum(1..13) = 91`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Op13 = function(Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer) returns Integer

function sum13(a0 Integer, a1 Integer, a2 Integer, a3 Integer, a4 Integer, a5 Integer, a6 Integer, a7 Integer, a8 Integer, a9 Integer, a10 Integer, a11 Integer, a12 Integer) returns Integer
	return try a0 + a1 + a2 + a3 + a4 + a5 + a6 + a7 + a8 + a9 + a10 + a11 + a12 otherwise panic("out of range")
end 'sum13'

function callIt(f Op13) returns Integer
	return f(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13)
end 'callIt'

function main() returns ExitCode
	return try callIt(sum13) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
91
```

<!-- test: first-class-function.indirect-call-arity-14 -->
⭐ THE ARITY AT THE EDGE OF THE x64 POOL — and the call site is not what makes it hard. The
thunk's trailing `__env` is materialized and then read by nothing, so it is a DEAD DEF: live at no
program point, invisible to every popcount over a live set, and still occupying a real register
(the load that produces it clobbers one whatever becomes of the value). Fourteen live forwarded
arguments plus that one dead load is fifteen against a pool of fourteen, an overflow no live-set
count shows, so the allocator has to count the dead def's demand itself. A DIRECT call of the same
arity has no such def, which is what makes the boundary look like an indirect-call fact rather than
the dead-def fact it is (see `ir-specs/register-pressure.md`, where the same demand appears with
no function value anywhere). Result is `sum(1..14) = 105`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Op14 = function(Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer) returns Integer

function sum14(a0 Integer, a1 Integer, a2 Integer, a3 Integer, a4 Integer, a5 Integer, a6 Integer, a7 Integer, a8 Integer, a9 Integer, a10 Integer, a11 Integer, a12 Integer, a13 Integer) returns Integer
	return try a0 + a1 + a2 + a3 + a4 + a5 + a6 + a7 + a8 + a9 + a10 + a11 + a12 + a13 otherwise panic("out of range")
end 'sum14'

function callIt(f Op14) returns Integer
	return f(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14)
end 'callIt'

function main() returns ExitCode
	return try callIt(sum14) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
105
```

<!-- test: first-class-function.indirect-call-arity-20 -->
Comfortably PAST the boundary, so a cliff shifted by one does not pass. Twenty
forwarded arguments plus the dead `__env` is twenty-one against fourteen, relieved by cold splits
in the thunk and in the caller alike. Result is `sum(1..20) = 210`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Op20 = function(Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer) returns Integer

function sum20(a0 Integer, a1 Integer, a2 Integer, a3 Integer, a4 Integer, a5 Integer, a6 Integer, a7 Integer, a8 Integer, a9 Integer, a10 Integer, a11 Integer, a12 Integer, a13 Integer, a14 Integer, a15 Integer, a16 Integer, a17 Integer, a18 Integer, a19 Integer) returns Integer
	return try a0 + a1 + a2 + a3 + a4 + a5 + a6 + a7 + a8 + a9 + a10 + a11 + a12 + a13 + a14 + a15 + a16 + a17 + a18 + a19 otherwise panic("out of range")
end 'sum20'

function callIt(f Op20) returns Integer
	return f(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20)
end 'callIt'

function main() returns ExitCode
	return try callIt(sum20) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
210
```

<!-- test: first-class-function.indirect-call-arity-26 -->
The arm64 twin: arm64 allocates from 25 GPRs (x15 is the asynchronous-preemption trampoline's
return register), so its `__fnref_` thunk cliff is at 25 user arguments where x64's is at 14, and
twenty-six arguments is one past it. It is not gated to arm64 — on x64 it is
simply further past the pool, which is worth pinning on both lanes. The trailing arguments are zero
so the sum fits an exit code while the first twenty stay distinct. Result is `sum(1..20) = 210`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Op26 = function(Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer) returns Integer

function sum26(a0 Integer, a1 Integer, a2 Integer, a3 Integer, a4 Integer, a5 Integer, a6 Integer, a7 Integer, a8 Integer, a9 Integer, a10 Integer, a11 Integer, a12 Integer, a13 Integer, a14 Integer, a15 Integer, a16 Integer, a17 Integer, a18 Integer, a19 Integer, a20 Integer, a21 Integer, a22 Integer, a23 Integer, a24 Integer, a25 Integer) returns Integer
	return try a0 + a1 + a2 + a3 + a4 + a5 + a6 + a7 + a8 + a9 + a10 + a11 + a12 + a13 + a14 + a15 + a16 + a17 + a18 + a19 + a20 + a21 + a22 + a23 + a24 + a25 otherwise panic("out of range")
end 'sum26'

function callIt(f Op26) returns Integer
	return f(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 0, 0, 0, 0, 0, 0)
end 'callIt'

function main() returns ExitCode
	return try callIt(sum26) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
210
```

<!-- test: first-class-function.indirect-call-arity-20-computed-args -->
The same arity with arguments that CANNOT be rematerialized, which is the case that pins the real
relief path. Every other test here passes literals, and the splitter's cheapest tier re-emits a
constant for free — so a caller full of literals is relieved without a single store, and only the
thunk exercises a spill. Here each argument is `base + k`, a computed value the remat tier refuses,
so the caller's twenty live arguments must be relieved by genuine cold splits. Result is
`sum(1..20) = 210`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Op20 = function(Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer) returns Integer

function sum20(a0 Integer, a1 Integer, a2 Integer, a3 Integer, a4 Integer, a5 Integer, a6 Integer, a7 Integer, a8 Integer, a9 Integer, a10 Integer, a11 Integer, a12 Integer, a13 Integer, a14 Integer, a15 Integer, a16 Integer, a17 Integer, a18 Integer, a19 Integer) returns Integer
	return try a0 + a1 + a2 + a3 + a4 + a5 + a6 + a7 + a8 + a9 + a10 + a11 + a12 + a13 + a14 + a15 + a16 + a17 + a18 + a19 otherwise panic("out of range")
end 'sum20'

function callIt(f Op20, base Integer) returns Integer
	return f(try base + 1 otherwise panic("out of range"), try base + 2 otherwise panic("out of range"), try base + 3 otherwise panic("out of range"), try base + 4 otherwise panic("out of range"), try base + 5 otherwise panic("out of range"), try base + 6 otherwise panic("out of range"), try base + 7 otherwise panic("out of range"), try base + 8 otherwise panic("out of range"), try base + 9 otherwise panic("out of range"), try base + 10 otherwise panic("out of range"), try base + 11 otherwise panic("out of range"), try base + 12 otherwise panic("out of range"), try base + 13 otherwise panic("out of range"), try base + 14 otherwise panic("out of range"), try base + 15 otherwise panic("out of range"), try base + 16 otherwise panic("out of range"), try base + 17 otherwise panic("out of range"), try base + 18 otherwise panic("out of range"), try base + 19 otherwise panic("out of range"), try base + 20 otherwise panic("out of range"))
end 'callIt'

function main() returns ExitCode
	return try callIt(sum20, base: 0) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
210
```

<!-- test: first-class-function.exitcode-return-through-alias -->
⭐ **THE WIDTH A FUNCTION TYPEALIAS MUST CARRY.** `ExitCode` is the ONE builtin type name
whose tag carries a sub-64 width (`MaxonType.exitCode` → u32), and a function typealias stores its
declared return interner-free as a `(tag, NAME)` pair — so a `returns ExitCode` arrives at every
reader as the tag `named` plus the bytes `ExitCode`, and rebuilding it through `maxonTypeOfTag`
alone would give back a `named`, an i64. The call site would then declare `(i64) -> i64` against a
`__fnref_nine` thunk whose own return width comes from the resolved declaration and is i32.

Invisible on every register target — an i64 and a u32 occupy the same GPR — and a hard
**`wasm trap: indirect call type mismatch`** on wasm, whose `call_indirect` checks the declared
functype against the funcref's own EXACTLY. So this case is the whole assertion on wasm and
runs on every lane for that reason. No closure is involved: a bare function reference through a typealias
is enough.
```maxon
typealias Thunk = function() returns ExitCode

function nine() returns ExitCode
	return 9
end 'nine'

function callThunk(t Thunk) returns ExitCode
	return t()
end 'callThunk'

function main() returns ExitCode
	return callThunk(nine)
end 'main'
```
```exitcode
9
```

<!-- test: first-class-function.ranged-alias-return-through-alias -->
⭐ **THE CONTROL FOR THE CASE ABOVE, AND THE CONTROL IS THE POINT.** `Code` is declared over
`ExitCode`'s EXACT range, so the two cases differ in the NAME and in nothing else — which is what
shows the difference is a WIDTH recovered from a name and not a name treated specially. A user
ranged alias erases to width-free `integer` on both sides of the call (an i64 either way), so the
two ends agree whatever the rebuild does; losing `ExitCode`'s width would leave this case green and
the one above red, which is precisely the pair that says which.
```maxon
typealias Code = int(0 to u32.max)

typealias CodeThunk = function() returns Code

function nine() returns Code
	return 9
end 'nine'

function callThunk(t CodeThunk) returns Code
	return t()
end 'callThunk'

function main() returns ExitCode
	return try callThunk(nine) as ExitCode otherwise panic("callThunk(nine) is not an exit code")
end 'main'
```
```exitcode
9
```

<!-- test: first-class-function.exitcode-return-through-alias-computed -->
The recovered return type is a VALUE, not just a return slot: the indirect call's result is bound
and then arithmetic is done on it. A width recovered only where the call's functype is declared
would still leave the bound value carrying the wrong tag, and the tag is what every later rule
reads — so this pins that an `ExitCode` recovered from a function typealias is usable as the
integral value it is, and not merely callable. `4 + 4 + 1`.
```maxon
typealias Thunk = function() returns ExitCode

function four() returns ExitCode
	return 4
end 'four'

function twice(t Thunk) returns ExitCode
	let v = t()
	return try v + v + 1 otherwise panic("out of range")
end 'twice'

function main() returns ExitCode
	return twice(four)
end 'main'
```
```exitcode
9
```

<!-- test: first-class-function.exitcode-param-through-alias -->
The PARAMETER half of the same registry, isolated from the return half — the alias takes an
`ExitCode` and returns a user ranged alias, so the only sub-64 name in the signature is on the
argument side. An indirect call's argument widths come from the RESOLVED `functionAliasShapes`,
so this case is what would catch the two columns being single-sourced the wrong way round — the
parameter's answer moved onto a parser rebuild. `8 + 1`.
⚠ It cannot tell a width carried from a width lost on both ends: a function-value ABI that passed
every non-float argument as one machine word would have the call site say i64 and the `__fnref_`
thunk say i64, agreeing by both being wrong together. `argNarrowMask` carries the width, so both
ends say i32 — and the case that catches the difference is `bool-param-through-closure` below,
where there is no thunk to lose the width symmetrically.
```maxon
typealias Outcome = int(0 to u32.max)

typealias Bump = function(ExitCode) returns Outcome

function bump(c ExitCode) returns Outcome
	if c > 1000 'wide'
		panic("out of range")
	end 'wide'
	return c + 1
end 'bump'

function applyIt(f Bump, c ExitCode) returns Outcome
	return f(c)
end 'applyIt'

function main() returns ExitCode
	return try applyIt(bump, c: 8) as ExitCode otherwise panic("applyIt(bump, c: 8) is not an exit code")
end 'main'
```
```exitcode
9
```

<!-- test: first-class-function.bool-param-through-closure -->
⭐⭐ **THE PARAMETER WIDTH WHERE NOTHING CAN LOSE IT SYMMETRICALLY — a LIFTED CLOSURE taking a
`bool`.** A plain function reached as a value goes through the `__fnref_` thunk, so a width lost at
both ends is invisible there. A closure has NO thunk — it is already `(userargs, __env)`-shaped, so it
is called at its OWN declared widths — and that is the shape where the two ends must agree. **Without
`argNarrowMask` this program answers `11` on x64-windows and dies `wasm trap: indirect call type
mismatch` under wasmtime**, because `call_indirect` checks the declared functype against the target's
own EXACTLY and a `bool` would be a wasm `i32` on one side and an `i64` on the other. It is the same
fact `interface-conformance/interface-impl-ignore-param-name` needs through a witness table, reached by
a route no `.rdata`-slot guard could see: a
capturing closure's code address is stored into its heap record at run time, in no `.rdata` slot at all.
The captured `bump` is what keeps it a genuine closure rather than a closure the compiler could lower
as a plain function, and the `if loud` is what makes the answer depend on the argument actually
arriving: pass the wrong word and `7 + 4` does not come back.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias BoolFn = function(bool) returns Integer

function apply(f BoolFn) returns Integer
	return f(true)
end 'apply'

function main() returns ExitCode
	let bump = 4
	return try apply(function(loud bool) gives (7 + bump) if loud else 3) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
11
```

<!-- test: first-class-function.bool-param-through-fnref-thunk -->
The `__fnref_` half of the case above, and the reason BOTH ends carry the width. A plain named
function used as a value is reached through the synthesized `__fnref_<name>` thunk, whose parameter
types are its own declaration — so with the call site declaring a `bool` argument at its real i32
width, a thunk widening that parameter to an i64 would trap. The thunk asks the one
`maxonTypeToStdType` collapse the call site's masks ask, which is what makes the two callable shapes of
a function value one shape. This case is the guard on that agreement: it fails the moment they
diverge. Returns `7`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias BoolFn = function(bool) returns Integer

function takesBool(loud bool) returns Integer
	return 7 if loud else 3
end 'takesBool'

function apply(f BoolFn) returns Integer
	return f(true)
end 'apply'

function main() returns ExitCode
	return try apply(takesBool) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: first-class-function.exitcode-return-through-alias-high -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
⚠ **A WINDOWS-LANE READING, WHICH IS A REAL LOSS ON WASM.**
`return 4000000000` is E3005 on every other target — `ExitCode` is `int(0 to 255)` there — so those lanes
cannot express this program, which is what the `unsupported-targets:` restriction says. It cannot be re-pinned on
wasm through any other type, and the reason it cannot (plus the array-element route that looks like a
substitute and measurably is not) is stated once, in `exit-code-range.md`'s *"What the narrowing costs
the other lanes"*.

⭐⭐ **THE WIDTH RECOVERED ABOVE 2^31 — THE CASE THE VALUE `9` CANNOT SEE.** The case above
proves an `ExitCode` returned through a function typealias is the right WIDTH; it cannot prove the
right VALUE, because 9 is the same number under every extension rule. `ExitCode` is a **u32**
(`valueTagToStdType`), so on wasm it lives in an `i32` and has to be widened back to the `i64` world
every Maxon value inhabits — and widening it as SIGNED would read its top bit as a sign: wasm would
print **-294967296** where the host prints `4000000000`, through the alias and through a DIRECT call
alike, a silent wrong answer.

Both readings are asserted, and the pair is the assertion: an unsigned widening on only the indirect
path would leave `direct=` red, and one only in the declared functype would leave both red while
`exitcode-return-through-alias` above stayed green. `4000000000` is chosen because it
exceeds `i32.max` and fits `u32.max`, which is exactly the band where the two extensions disagree.
```maxon
typealias Thunk = function() returns ExitCode

function big() returns ExitCode
	return 4000000000
end 'big'

function viaAlias(t Thunk) returns ExitCode
	let v = t()
	print("alias={v}\n")
	return 0
end 'viaAlias'

function main() returns ExitCode
	print("direct={big()}\n")
	return viaAlias(big)
end 'main'
```
```exitcode
0
```
```stdout
direct=4000000000
alias=4000000000
```

<!-- test: first-class-function.exitcode-through-alias-computes-at-machine-width -->
<!-- skip: language difference: a shift whose result is past the range of its type fails with overflow, where maxon's gives 0 (docs/DIFFERENCES.md: A shift past the width overflows) -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
⚠ **A WINDOWS-LANE READING, WHICH IS A REAL LOSS ON WASM.**
`return 4000000000` is E3005 on every other target — `ExitCode` is `int(0 to 255)` there — so those lanes
cannot express this program, which is what the `unsupported-targets:` restriction says. It cannot be re-pinned on
wasm through any other type, and the reason it cannot (plus the array-element route that looks like a
substitute and measurably is not) is stated once, in `exit-code-range.md`'s *"What the narrowing costs
the other lanes"*.

⭐⭐ **AN OPERAND'S DECLARED TYPE IS NOT THE WIDTH THE OPERATION IS PERFORMED AT.** The case
above proves an `ExitCode` READ back through a function typealias is the right value. This one asks what
happens when that value is then USED. `ExitCode` is a **u32** (`valueTagToStdType`), the Std `binOp`/`cmp`
carry their left operand's type as `operandType`, and a backend whose locals are typed could read that as
the arithmetic's width — while the native backends compute every integer op in a 64-bit register
whatever the Std type says. Performed at 32 bits on `wasm32-wasi`, `v * 2` would answer **3705032704**
for 8000000000, `not v` **294967295** for -4000000001, `v shl 1` **3705032704** for 8000000000, and
`v > 100` **le** for **gt**.

⚠ **THE ALIAS IS LOAD-BEARING, WHICH IS WHY THIS CASE LIVES HERE AND NOT IN `division.md`.** A DIRECT
call to the same function does not reproduce any of it: only the function-typealias entrances — a function
typealias, and an interface method — mint a genuinely `exitCode`-TAGGED SSA value, and the tag is what
puts `u32` on the op. A case written against `big()` directly would pass with the width wrong, which is
why `comparison-operators/compare-against-a-literal-keeps-the-operand-width` cannot stand in for this half.

Each reading is paired with its non-folded twin (`* 2` beside `* d`, `> 100` beside `> d`) because the
immediate and register forms are different emitters: one can be right while the other is wrong, and a
single reading cannot see that.
```maxon
typealias Thunk = function() returns ExitCode

function big() returns ExitCode
	return 4000000000
end 'big'

function two() returns ExitCode
	return 2
end 'two'

function viaAlias(t Thunk, s Thunk) returns ExitCode
	let v = t()
	let d = s()
	print("literalMul={v * 2}\n")
	print("valueMul={v * d}\n")
	print("bitNot={not v}\n")
	print("shl={v shl 1}\n")
	print("literalCmp={1 if v > 100 else 0}\n")
	print("valueCmp={1 if v > d else 0}\n")
	return 0
end 'viaAlias'

function main() returns ExitCode
	return viaAlias(big, s: two)
end 'main'
```
```exitcode
0
```
```stdout
literalMul=8000000000
valueMul=8000000000
bitNot=-4000000001
shl=8000000000
literalCmp=1
valueCmp=1
```

<!-- test: first-class-function.character-return-through-alias -->
`Character` is DELIBERATELY absent from `TypeResolution.builtinTypeNameTag`, and this is the case that
turns the reason into an assertion rather than an argument. `parseTypeReference` settles
`Character` SYNTACTICALLY, so a function typealias stores it by TAG with an EMPTY name and the
name→tag table is never consulted for it — which is only true while the storage convention holds. If a
later change ever routed `Character` through the NAME column, this case goes red at the door, instead
of the omission being justified by prose nothing checks.
```maxon
typealias CharThunk = function() returns Character

function ch() returns Character
	return 'x'
end 'ch'

function callIt(f CharThunk) returns ExitCode
	let c = f()
	print("{c}\n")
	return 7
end 'callIt'

function main() returns ExitCode
	return callIt(ch)
end 'main'
```
```exitcode
7
```
```stdout
x
```

<!-- test: first-class-function.string-return-through-alias -->
`Character`'s twin, and the one that matters for OWNERSHIP rather than width. A `String` is
MANAGED, so a function typealias that returned it under the wrong tag would not merely mis-size the
value — it would put it on the wrong side of the drop walk. It rides the TAG column for
`Character`'s reason (`parseTypeReference` settles `String` syntactically, storing an empty name), so
the table is never asked; the leak gate is what makes the ownership half of that an assertion.
```maxon
typealias Namer = function() returns String

function name() returns String
	return "abc"
end 'name'

function callIt(f Namer) returns ExitCode
	let s = f()
	print("{s}\n")
	return 3
end 'callIt'

function main() returns ExitCode
	return callIt(name)
end 'main'
```
```exitcode
3
```
```stdout
abc
```

<!-- test: first-class-function.bool-return-through-alias -->
The other keyword-settled tag, and the other sub-64 one: `bool` is an `i1` — a wasm `i32` — so a
function typealias returning it has the same width to lose that `ExitCode` has. It cannot lose it by
the same route (`bool` is a KEYWORD, so it can never arrive as a `named` name), and that asymmetry is
what this case pins beside `exitcode-return-through-alias`: the two sub-64 returns reach their width
through DIFFERENT columns, and only the `named` column can lose it.
```maxon
typealias Num = int(0 to 100)

typealias Pred = function(Num) returns bool

function isBig(n Num) returns bool
	return n > 50
end 'isBig'

function callIt(p Pred) returns ExitCode
	return 5 if p(90) else 0
end 'callIt'

function main() returns ExitCode
	return callIt(isBig)
end 'main'
```
```exitcode
5
```

<!-- test: first-class-function.exitcode-through-alias-struct-field -->
A THIRD door into the function-alias registry: the alias
names a struct FIELD's type, so the recovered return width has to survive being stored in a box and
loaded back out before the indirect call is made. A width recovered only where a PARAMETER is typed
would leave this one declaring `() -> i64` against a `() -> i32` thunk — the same trap arriving
through a different door.
```maxon
typealias Thunk = function() returns ExitCode

type Holder
	export let cb as Thunk

	static function create(consumes cb Thunk) returns Self
		return Self{cb: cb}
	end 'create'
end 'Holder'

function nine() returns ExitCode
	return 9
end 'nine'

function main() returns ExitCode
	let h = Holder.create(nine)
	return h.cb()
end 'main'
```
```exitcode
9
```

<!-- test: first-class-function.exitcode-through-alias-array-element -->
The FOURTH door — the alias as an `Array` ELEMENT type. It is the struct-field case's twin
with one difference that is worth its own case: the element type reaches the alias registry through
the GENERIC instance machinery rather than a field declaration, so the two are separate readers of the
same stored `(tag, name)` pair, and either could have been left behind.
```maxon
typealias Thunk = function() returns ExitCode

typealias ThunkArray = Array with Thunk

function nine() returns ExitCode
	return 9
end 'nine'

function main() returns ExitCode
	var a = ThunkArray.create(0)
	a.push(nine)
	let f = a.get(0)
	return f()
end 'main'
```
```exitcode
9
```

<!-- test: first-class-function.generic-instance-returned-through-alias-is-identified-by-type-not-by-intern-order -->
⭐⭐ **THE MIRROR OF THE FOUR DOORS ABOVE: a generic INSTANCE as the alias's OWN return type, and it is
the one spelling whose identity a `(tag, name)` pair cannot carry.** A `genericInstance`'s identity is a
`GenericInstanceId`, not an interned name, so the alias carries it in its own column
(`FunctionAliasParam.identity`). With only a name slot the rebuild would substitute
`UnnamedTypeId` — which is **0**, a perfectly valid instance id — and the declared side of every
comparison would read as *"generic instance #0"*: whichever instantiation the declaration sweep happened
to intern FIRST.

⚠ **`SmallArray` IS THE TEST, AND IT IS DECLARED FIRST ON PURPOSE.** With `FieldArray` alone an ordinal
reading would pass, because `Array with Field` is then instance 0 and the wrong answer coincides with the
right one. Declaring an unrelated instantiation ahead of it moves `Array with Field` to id 1, where an
ordinal reading refuses the legal program — and, without a `genericInstance` arm in the renderer, says
`expected 'fn(int) returns struct', got 'fn(int) returns struct'`, a type not matching itself. Nothing
about this is cross-file: the ORDINAL is the hazard, and a declaration two lines up is enough to move it.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Small = int(0 to 10)

typealias SmallArray = Array with Small

type Field
	export var v as Integer

	static function create(v Integer) returns Field
		return Self{v: v}
	end 'create'
end 'Field'

typealias FieldArray = Array with Field

typealias FieldsBuilder = function(Integer) returns FieldArray

function buildFields(n Integer) returns FieldArray
	var out = FieldArray.create(0)
	out.push(Field.create(n))
	return out
end 'buildFields'

function apply(f FieldsBuilder) returns Integer
	let produced = f(7)
	let first = try produced.get(0) otherwise panic("apply: empty array")
	return first.v
end 'apply'

function main() returns ExitCode
	var s = SmallArray.create(0)
	s.push(3)
	return try (apply(buildFields) + (s.count() as Integer)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

<!-- test: first-class-function.generic-instance-parameter-through-alias-is-identified-by-type-not-by-intern-order -->
The PARAMETER half of the same loss. `FunctionAliasParam` stores its type the same interner-free way the
return does — one extractor fills both — so a generic instance is dropped at either door and the halves
must be pinned separately: carrying the return's identity and not the parameter's would leave this
program refused, with `expected 'SmallArray', got 'FieldArray'` at the indirect call — naming a type this
program never writes in that position, because the alias's parameter type would have BECOME instance 0's.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Small = int(0 to 10)

typealias SmallArray = Array with Small

type Field
	export var v as Integer

	static function create(v Integer) returns Field
		return Self{v: v}
	end 'create'
end 'Field'

typealias FieldArray = Array with Field

typealias FieldConsumer = function(FieldArray) returns Integer

function countFields(fields FieldArray) returns Integer
	return fields.count()
end 'countFields'

function apply(f FieldConsumer) returns Integer
	var fields = FieldArray.create(0)
	fields.push(Field.create(5))
	return f(fields)
end 'apply'

function main() returns ExitCode
	var s = SmallArray.create(0)
	s.push(3)
	return try (apply(countFields) + (s.count() as Integer)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: first-class-function.error.generic-instance-returned-through-alias-refuses-a-different-instance -->
⛔⛔ **THE WRONG ANSWER, AND IT IS A SEGFAULT.** The two cases above are false REFUSALS — a legal program
turned away. This is the other polarity, and it is what makes the lost identity a memory-safety defect
rather than an inconvenience: `buildSmalls` returns `Array with Small`, a **ranged-integer** array, where
`FieldsBuilder` promises `Array with Field`, an array of **structs**. Were the declared side to decay
to *"instance #0"* — and `Array with Small`, declared first, genuinely IS instance 0 — the comparison
would be `0 == 0` and the call **accepted**; `first.v` would then read the integer `3` as a `Field`
pointer and dereference it: a clean compile, and a **SIGSEGV** from the program.

⚠ **The refusal must name the two instances.** `maxonTypeName` spells a `genericInstance` through the
interner; spelled as `typeTagName`'s bare word `struct`, even the correctly-refused twin below would say
a type did not match itself.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Small = int(0 to 10)

typealias SmallArray = Array with Small

type Field
	export var v as Integer

	static function create(v Integer) returns Field
		return Self{v: v}
	end 'create'
end 'Field'

typealias FieldArray = Array with Field

typealias FieldsBuilder = function(Integer) returns FieldArray

function buildSmalls(_ Integer) returns SmallArray
	var out = SmallArray.create(0)
	out.push(3)
	return out
end 'buildSmalls'

function apply(f FieldsBuilder) returns Integer
	let produced = f(7)
	let first = try produced.get(0) otherwise panic("apply: empty array")
	return first.v
end 'apply'

function main() returns ExitCode
	return apply(buildSmalls) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/first-class-function.error.generic-instance-returned-through-alias-refuses-a-different-instance.maxon:34:9: argument type mismatch for 'f': expected 'fn(Integer) returns Array with Field', got 'fn(Integer) returns Array with Small'
```

<!-- test: first-class-function.error.generic-instance-returned-through-alias-refuses-a-different-instance-either-order -->
⭐ **THE ORDER TWIN, AND IT IS THE ONE THAT ISOLATES THE RENDERER.** The identical program with the two
generic aliases declared the other way round, so `Array with Field` is instance 0 and the decayed
declared side coincides with the truth. An ordinal reading would therefore reach the **right verdict here**
— it refuses — while accepting the twin above; a pair is what makes *"the answer does not depend on which
instance was interned first"* a claim a test can fail.

⚠ **The MESSAGE is pinned too**, which is why this half is not decoration: a refusal reading
`expected 'fn(int) returns struct', got 'fn(int) returns struct'` renders both sides of a mismatch
identically and names nothing, and a reader who trusts it concludes the compiler is broken in some way it
is not.
```maxon

typealias Integer = int(i64.min to i64.max)

type Field
	export var v as Integer

	static function create(v Integer) returns Field
		return Self{v: v}
	end 'create'
end 'Field'

typealias FieldArray = Array with Field

typealias Small = int(0 to 10)

typealias SmallArray = Array with Small

typealias FieldsBuilder = function(Integer) returns FieldArray

function buildSmalls(_ Integer) returns SmallArray
	var out = SmallArray.create(0)
	out.push(3)
	return out
end 'buildSmalls'

function apply(f FieldsBuilder) returns Integer
	let produced = f(7)
	let first = try produced.get(0) otherwise panic("apply: empty array")
	return first.v
end 'apply'

function main() returns ExitCode
	return apply(buildSmalls) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/first-class-function.error.generic-instance-returned-through-alias-refuses-a-different-instance-either-order.maxon:34:9: argument type mismatch for 'f': expected 'fn(Integer) returns Array with Field', got 'fn(Integer) returns Array with Small'
```

<!-- test: first-class-function.generic-instance-returned-through-an-extension-body-alias-is-identified-by-type-not-by-intern-order -->
⭐⭐ **THE SAME LOSS AT THE ONE POPULATION WHOSE STORED ID IS ALREADY LIVE WHEN THE WHOLE-PROGRAM INDEX
RECORDS IT — an `extension` body's nested function typealias.** The four cases above declare their alias at
FILE SCOPE, and a file-scope alias is folded into the index by the declaration sweep, which runs ABOVE
`signatures.allFilesFolded`: `parseTypeReference`'s alias registries sit behind that gate, so the swept copy
carries a bare `named` and no instance id at all. `foldExtensionDeclarations` runs BELOW the flag, so an
alias declared inside an `extension` body is the one that reaches the index already tagged `genericInstance`
carrying a real, dense `GenericInstanceId`.

⚠ **THIS CASE *REACHES* THE CACHE-KEY ARM; IT DOES NOT DISCRIMINATE IT, AND THE DIFFERENCE IS THE WHOLE
REASON THE CLAUSE IS WORDED THIS WAY.** `Builder` arrives
at `ProgramSignatures.recordFunctionTypeAlias` tagged `genericInstance` with **gid 1** — 1 and not 0
precisely because `SmallArray` is declared first, which is the same theft the file-scope cases pin — and
none of the four cases above reaches that arm at all. But a spec case observes stdout, stderr and an exit
code, and **nothing here observes `ProgramSignatures.hash`**: revert the hash's `genericInstance` arm to mix
that raw gid and this case and its twin below both still PASS. What this case pins is the TYPE half, which
it does discriminate — the alias's stored identity, checked by `functionShapesAgree`.

⇒ **The hash half's evidence is not in the suite and cannot be put there.** It is an isolated-contribution
probe outside the suite: the same alias's hash contribution compared across four programs, one
per polarity — an unrelated declaration removed so the gid moves 1 → 0 with the type unchanged (contribution
must not move), the return retyped (must move), a parameter retyped (must move), and the file reformatted
(must not move). A warm rebuild across a source edit — the situation the key exists for — is not
constructible in-process at all, because the query cache is in-memory only.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Small = int(0 to 10)

typealias SmallArray = Array with Small

type Field
	export var v as Integer

	static function create(v Integer) returns Field
		return Self{v: v}
	end 'create'
end 'Field'

typealias FieldArray = Array with Field

extension Field
	export typealias Builder = function(Integer) returns FieldArray

	function runIt(f Builder) returns Integer
		let produced = f(7)
		let first = try produced.get(0) otherwise panic("runIt: empty array")
		return first.v
	end 'runIt'
end 'Field'

function buildFields(n Integer) returns FieldArray
	var out = FieldArray.create(0)
	out.push(Field.create(n))
	return out
end 'buildFields'

function main() returns ExitCode
	var s = SmallArray.create(0)
	s.push(3)
	let f = Field.create(1)
	return try (f.runIt(buildFields) + (s.count() as Integer)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

<!-- test: first-class-function.error.generic-instance-through-an-extension-body-alias-refuses-a-different-instance -->
⛔ **THE NEGATIVE TWIN OF THE CASE ABOVE, so the extension-body population is pinned in BOTH polarities
exactly as the file-scope one is.** `buildSmalls` returns `Array with Small` where `Builder` promises
`Array with Field`; the identity carried in `FunctionAliasParam.identity` is what makes that a
refusal rather than a `0 == 0` acceptance, and the instance display name is what makes the sentence name two
types rather than saying `struct` twice.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Small = int(0 to 10)

typealias SmallArray = Array with Small

type Field
	export var v as Integer

	static function create(v Integer) returns Field
		return Self{v: v}
	end 'create'
end 'Field'

typealias FieldArray = Array with Field

extension Field
	export typealias Builder = function(Integer) returns FieldArray

	function runIt(f Builder) returns Integer
		let produced = f(7)
		let first = try produced.get(0) otherwise panic("runIt: empty array")
		return first.v
	end 'runIt'
end 'Field'

function buildSmalls(_ Integer) returns SmallArray
	var out = SmallArray.create(0)
	out.push(3)
	return out
end 'buildSmalls'

function main() returns ExitCode
	let f = Field.create(1)
	return f.runIt(buildSmalls) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/first-class-function.error.generic-instance-through-an-extension-body-alias-refuses-a-different-instance.maxon:37:11: argument type mismatch for 'f': expected 'fn(Integer) returns Array with Field', got 'fn(Integer) returns Array with Small'
```

<!-- test: first-class-function.an-inner-function-alias-naming-self-offers-the-instance-to-an-untyped-closure -->
A closure literal with an UNTYPED parameter, written at a method parameter declared with an inner function
alias whose parameter is `Self`, is offered the receiver's own instance.
```maxon
type Cell uses T
	export var v as T
	typealias Pick = function(Self) returns T

	static function make(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'make'

	function through(p Pick) returns T
		return p(self)
	end 'through'
end 'Cell'

typealias StrCell = Cell with String

function main() returns ExitCode
	let c = StrCell.make("inferred")
	print("{c.through(function(x) gives x.v.clone())}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
inferred
```

<!-- test: first-class-function.a-function-field-read-through-an-instance-takes-its-arguments -->
```maxon
type Cell uses T
	export var v as T
	export var pick as Pick
	typealias Pick = function(T) returns T

	static function make(v T, consumes pick Pick) returns Self where T implements Copyable
		return Self{v: v.clone(), pick: pick}
	end 'make'
end 'Cell'

typealias StrCell = Cell with String

function shout(s String) returns String
	return "{s}!"
end 'shout'

function main() returns ExitCode
	let c = StrCell.make("stored", pick: shout)
	let p = c.pick
	print("{p(c.v)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
stored!
```


<!-- test: first-class-function.a-function-field-naming-self-is-called-with-the-instance -->
```maxon
type Cell uses T
	export var v as T
	export var pick as Pick
	typealias Pick = function(Self) returns T

	static function make(v T, consumes pick Pick) returns Self where T implements Copyable
		return Self{v: v.clone(), pick: pick}
	end 'make'
end 'Cell'

typealias StrCell = Cell with String

function first(c StrCell) returns String
	return "first {c.v}"
end 'first'

function main() returns ExitCode
	let c = StrCell.make("stored", pick: first)
	print("{c.pick(c)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
first stored
```


<!-- test: first-class-function.a-function-field-stored-through-an-instance-is-called-with-its-arguments -->
```maxon
type Cell uses T
	export var v as T
	export var pick as Pick
	typealias Pick = function(T) returns T

	static function make(v T, consumes pick Pick) returns Self where T implements Copyable
		return Self{v: v.clone(), pick: pick}
	end 'make'
end 'Cell'

typealias StrCell = Cell with String

function shout(s String) returns String
	return "{s}!"
end 'shout'

function whisper(s String) returns String
	return "{s}..."
end 'whisper'

function main() returns ExitCode
	var c = StrCell.make("stored", pick: shout)
	c.pick = whisper
	print("{c.pick(c.v)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
stored...
```


<!-- test: first-class-function.a-function-value-returned-through-an-instance-takes-its-arguments -->
```maxon
type Cell uses T
	export var v as T
	export var pick as Pick
	typealias Pick = function(T) returns T

	static function make(v T, consumes pick Pick) returns Self where T implements Copyable
		return Self{v: v.clone(), pick: pick}
	end 'make'

	function getter() returns Pick
		return pick
	end 'getter'
end 'Cell'

typealias StrCell = Cell with String

function shout(s String) returns String
	return "{s}!"
end 'shout'

function main() returns ExitCode
	let c = StrCell.make("got", pick: shout)
	let g = c.getter()
	print("{g(c.v)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
got!
```


<!-- test: first-class-function.a-function-field-read-through-an-instance-fits-a-concrete-function-type -->
```maxon
typealias Transform = function(String) returns String

type Cell uses T
	export var v as T
	export var pick as Pick
	typealias Pick = function(T) returns T

	static function make(v T, consumes pick Pick) returns Self where T implements Copyable
		return Self{v: v.clone(), pick: pick}
	end 'make'
end 'Cell'

typealias StrCell = Cell with String

function shout(s String) returns String
	return "{s}!"
end 'shout'

function apply(f Transform, s String) returns String
	return f(s)
end 'apply'

function main() returns ExitCode
	let c = StrCell.make("passed", pick: shout)
	print("{apply(c.pick, s: c.v)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
passed!
```


<!-- test: error.first-class-function.a-function-field-read-through-an-instance-refuses-a-wrong-argument -->
```maxon
type Cell uses T
	export var v as T
	export var pick as Pick
	typealias Pick = function(T) returns T

	static function make(v T, consumes pick Pick) returns Self where T implements Copyable
		return Self{v: v.clone(), pick: pick}
	end 'make'
end 'Cell'

typealias StrCell = Cell with String

function shout(s String) returns String
	return "{s}!"
end 'shout'

function main() returns ExitCode
	let c = StrCell.make("stored", pick: shout)
	let p = c.pick
	_ = p(42)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/error.first-class-function.a-function-field-read-through-an-instance-refuses-a-wrong-argument.maxon:21:7: argument type mismatch for 1: expected 'String', got 'int'
```

<!-- test: first-class-function.capturing-closure-passed-to-a-function-value -->
The callee is a plain function reached as a value; its `__fnref_` thunk forwards the closure argument to `run`.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Op = function(Integer) returns Integer

typealias Runner = function(Op, Integer) returns Integer

function run(f Op, x Integer) returns Integer
	return f(x)
end 'run'

function pick() returns Runner
	return run
end 'pick'

function main() returns ExitCode
	let offset = 5
	let runner = pick()
	let result = runner(function(n Integer) gives try n + offset otherwise panic("out of range"), 10)
	print("{result}\n")
	return 0
end 'main'
```
```stdout
15
```

<!-- test: first-class-function.capturing-closure-passed-to-a-closure-parameter -->
The callee is a closure literal handed down as a parameter; two capturing arguments, one call each.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Op = function(Integer) returns Integer

typealias Runner = function(Op, Integer) returns Integer

function twice(runner Runner, x Integer) returns Integer
	let scale = 3
	return try runner(function(n Integer) gives try n * scale otherwise panic("out of range"), x) + runner(function(n Integer) gives try n + scale otherwise panic("out of range"), x) otherwise panic("out of range")
end 'twice'

function main() returns ExitCode
	let bump = 1
	let result = twice(function(f Op, x Integer) gives try f(x) + bump otherwise panic("out of range"), x: 4)
	print("{result}\n")
	return 0
end 'main'
```
```stdout
21
```

<!-- test: first-class-function.capturing-closure-forwarded-through-an-indirect-call -->
A function-typed PARAMETER forwarded into an indirect call is the closure it arrived as, captures included.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Op = function(Integer) returns Integer

typealias Runner = function(Op, Integer) returns Integer

function run(f Op, x Integer) returns Integer
	return f(x)
end 'run'

function relay(f Op, runner Runner) returns Integer
	return runner(f, 7)
end 'relay'

function main() returns ExitCode
	let offset = 30
	let result = relay(function(n Integer) gives try n + offset otherwise panic("out of range"), runner: run)
	print("{result}\n")
	return 0
end 'main'
```
```stdout
37
```

<!-- test: first-class-function.capturing-closures-at-two-function-parameters-beside-a-float -->
Two function-typed parameters around a float one: each closure is one word in its own argument position.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Real = float(f64.min to f64.max)

typealias Op = function(Integer) returns Integer

typealias Scale = function(Real) returns Real

typealias Mixer = function(Op, Real, Scale, Integer) returns Real

function mix(f Op, r Real, g Scale, n Integer) returns Real
	return g(r) + (f(n) as Real)
end 'mix'

function chosen(consumes m Mixer) returns Mixer
	return m
end 'chosen'

function main() returns ExitCode
	let add = 2
	let factor = 1.5
	let mixer = chosen(function(f Op, r Real, g Scale, n Integer) gives mix(f, r: r, g: g, n: n) * 2.0)
	let result = mixer(function(n Integer) gives try n + add otherwise panic("out of range"), 2.0, function(x Real) gives x * factor, 10)
	print("{result}\n")
	return 0
end 'main'
```
```stdout
30.0
```

<!-- test: first-class-function.capturing-closure-to-a-function-value-that-keeps-it -->
A capturing closure handed through a function value to a body that stores it.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Op = function(Integer) returns Integer

type Keeper
	export var kept as Op

	static function create(consumes f Op) returns Keeper
		return Keeper{kept: f}
	end 'create'
end 'Keeper'

function keep(consumes f Op, x Integer) returns Integer
	let k = Keeper.create(f)
	return k.kept(x)
end 'keep'

function main() returns ExitCode
	let offset = 5
	let runner = keep
	let result = runner(function(n Integer) gives try n + offset otherwise panic("out of range"), 10)
	print("{result}\n")
	return 0
end 'main'
```
```stdout
15
```

<!-- test: a-closure-literal-result-takes-the-exit-code-its-function-type-returns -->
A closure passed where a function type returning `ExitCode` is declared returns `ExitCode`, as a `return`
of the same literal would in a function declared that way.
```maxon
type Box
	let v as ExitCode

	static function make() returns Box
		return Box{v: 9}
	end 'make'
end 'Box'

typealias Op = function(Box) returns ExitCode

function probe(o Op) returns ExitCode
	return o(Box.make())
end 'probe'

function main() returns ExitCode
	return probe(function(_) gives 4)
end 'main'
```
```exitcode
4
```

<!-- test: a-closure-literal-result-is-range-checked-against-its-function-types-ranged-return -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (docs/DIFFERENCES.md: Arithmetic that can fail needs a proof or a `try`) -->
A closure passed where `function(Small) returns Small` is declared returns `Small`, under the rules a
`return` from a function declared `returns Small` is held to. `v * 3` cannot be proved in range, so it is
checked when the closure returns: 5 passes, and 12 stops the program.
```maxon
typealias Small = int(0 to 9)

typealias Op = function(Small) returns Small

function apply(o Op, v Small) returns Small
	return o(v)
end 'apply'

function main() returns ExitCode
	print("{apply(function(_) gives 5, v: 1)}")
	return apply(function(v) gives v * 3, v: 4) as ExitCode
end 'main'
```
```stdout
5
```
```exitcode
2
```
```stderr
panic at a-closure-literal-result-is-range-checked-against-its-function-types-ranged-return.test:11: Range check failed: value outside typealias 'Small'
Stack trace:
  in main$closure_1
  in apply
  in main
  in mrt_start
```

<!-- test: error.a-closure-literal-result-outside-its-function-types-ranged-return-is-refused -->
A literal is proved against the declared return type where it is written, as `return 50` from a function
declared `returns Small` is.
```maxon
typealias Small = int(0 to 9)

typealias Op = function(Small) returns Small

function apply(o Op, v Small) returns Small
	return o(v)
end 'apply'

function main() returns ExitCode
	return apply(function(_) gives 50, v: 1) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/error.a-closure-literal-result-outside-its-function-types-ranged-return-is-refused.maxon:11:33: Value 50 is outside the range of 'Small' (int(0 to 9))
```

<!-- test: error.a-function-value-called-with-three-hundred-arguments-is-an-arity-error -->
A call through a function-typed parameter that writes three hundred arguments is refused as an arity mismatch, the same as one that writes two, rather than overflowing the table that tracks which argument position forwards to which parameter.

```maxon
typealias Count = int(0 to 1000)

typealias Op = function(Count) returns Count

function h(g Op, p Count) returns Count
	return g(p, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
end 'h'

function twice(x Count) returns Count
	return (x + x) and 255
end 'twice'

function main() returns ExitCode
	print("{h(twice, p: 3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3036: specs/first-class-functions/error.a-function-value-called-with-three-hundred-arguments-is-an-arity-error.maxon:7:9: 'Op' expects 1 argument(s) but 300 were provided
```

<!-- test: error.a-function-of-the-wrong-shape-written-into-a-function-typed-field-is-refused -->
A function-typed field is a slot with a declared shape, and a write into it is judged against that shape as a call through the field will rely on it: a one-parameter function stored in a field that declares none is refused, rather than called later with an argument nobody passed.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Thunk = function() returns Integer

function seven() returns Integer
	return 7
end 'seven'

function add(a Integer) returns Integer
	return try a + 1 otherwise panic("out of range")
end 'add'

type Holder
	export var op as Thunk

	static function create() returns Holder
		return Holder{op: seven}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.op = add
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/error.a-function-of-the-wrong-shape-written-into-a-function-typed-field-is-refused.maxon:24:4: function type mismatch assigning to field 'op': expected 'fn() returns Integer', got 'fn(Integer) returns Integer'
```

<!-- test: error.a-function-of-the-wrong-shape-written-into-a-function-typed-field-through-self-is-refused -->
The write through `self` inside a method is the same door as the write through a variable.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Thunk = function() returns Integer

function seven() returns Integer
	return 7
end 'seven'

function add(a Integer) returns Integer
	return try a + 1 otherwise panic("out of range")
end 'add'

type Holder
	var op as Thunk

	static function create() returns Holder
		return Holder{op: seven}
	end 'create'

	function rebind()
		self.op = add
	end 'rebind'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.rebind()
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/error.a-function-of-the-wrong-shape-written-into-a-function-typed-field-through-self-is-refused.maxon:22:8: function type mismatch assigning to field 'op': expected 'fn() returns Integer', got 'fn(Integer) returns Integer'
```

<!-- test: error.a-function-of-the-wrong-shape-in-a-struct-literal-field-is-refused -->
The struct literal is the third door into the same slot.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Thunk = function() returns Integer

function add(a Integer) returns Integer
	return try a + 1 otherwise panic("out of range")
end 'add'

type Holder
	var op as Thunk
	export var size as Integer

	static function create() returns Holder
		return Holder{op: add, size: 1}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create()
	print("{h.size}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/error.a-function-of-the-wrong-shape-in-a-struct-literal-field-is-refused.maxon:15:17: function type mismatch assigning to field 'op': expected 'fn() returns Integer', got 'fn(Integer) returns Integer'
```

<!-- test: error.a-function-of-the-wrong-shape-written-into-a-tuple-element-is-refused -->
A tuple element declared with a function type judges a later write to it the way the tuple literal judges its initial value.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Thunk = function() returns Integer

function seven() returns Integer
	return 7
end 'seven'

function add(a Integer) returns Integer
	return try a + 1 otherwise panic("out of range")
end 'add'

function main() returns ExitCode
	var t = (seven as Thunk, 1 as Integer)
	t.0 = add
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/error.a-function-of-the-wrong-shape-written-into-a-tuple-element-is-refused.maxon:16:4: function type mismatch assigning to field '0': expected 'fn() returns Integer', got 'fn(Integer) returns Integer'
```

<!-- test: error.a-function-of-the-wrong-shape-reassigned-to-a-variable-is-refused -->
The variable door, which already judged the shape, stays refused.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Thunk = function() returns Integer

function seven() returns Integer
	return 7
end 'seven'

function add(a Integer) returns Integer
	return try a + 1 otherwise panic("out of range")
end 'add'

function main() returns ExitCode
	var f = seven as Thunk
	f = add
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/error.a-function-of-the-wrong-shape-reassigned-to-a-variable-is-refused.maxon:16:2: function type mismatch assigning to variable 'f': expected 'fn() returns Integer', got 'fn(Integer) returns Integer'
```

<!-- test: error.a-function-of-the-wrong-shape-pushed-onto-an-array-of-functions-is-refused -->
An array element is a slot of the container's declared element type, so `push` judges the shape.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Thunk = function() returns Integer

typealias ThunkArray = Array with Thunk

function seven() returns Integer
	return 7
end 'seven'

function add(a Integer) returns Integer
	return try a + 1 otherwise panic("out of range")
end 'add'

function main() returns ExitCode
	var xs = ThunkArray.create(0)
	xs.push(seven)
	xs.push(add)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/error.a-function-of-the-wrong-shape-pushed-onto-an-array-of-functions-is-refused.maxon:19:5: argument type mismatch for 'value': expected 'fn() returns Integer', got 'fn(Integer) returns Integer'
```

<!-- test: error.a-function-of-the-wrong-shape-set-into-an-array-of-functions-is-refused -->
`set` is the second mutator that writes an element of an array in place.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Thunk = function() returns Integer

typealias ThunkArray = Array with Thunk

function seven() returns Integer
	return 7
end 'seven'

function add(a Integer) returns Integer
	return try a + 1 otherwise panic("out of range")
end 'add'

function main() returns ExitCode
	var xs = ThunkArray.create(0)
	xs.push(seven)
	try xs.set(0, value: add) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/error.a-function-of-the-wrong-shape-set-into-an-array-of-functions-is-refused.maxon:19:9: argument type mismatch for 'value': expected 'fn() returns Integer', got 'fn(Integer) returns Integer'
```

<!-- test: error.a-function-of-the-wrong-shape-in-an-array-literal-of-functions-is-refused -->
An array literal naming its element type judges every element against it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Thunk = function() returns Integer

typealias ThunkArray = Array with Thunk

function seven() returns Integer
	return 7
end 'seven'

function add(a Integer) returns Integer
	return try a + 1 otherwise panic("out of range")
end 'add'

function main() returns ExitCode
	let xs = ThunkArray from [seven, add]
	return xs.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/error.a-function-of-the-wrong-shape-in-an-array-literal-of-functions-is-refused.maxon:17:35: argument type mismatch for 'value': expected 'fn() returns Integer', got 'fn(Integer) returns Integer'
```

<!-- test: error.a-function-of-the-wrong-shape-inserted-into-an-array-of-functions-is-refused -->
`insert` is a signatured call, so its argument is judged as any call argument is.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Thunk = function() returns Integer

typealias ThunkArray = Array with Thunk

function seven() returns Integer
	return 7
end 'seven'

function add(a Integer) returns Integer
	return try a + 1 otherwise panic("out of range")
end 'add'

function main() returns ExitCode
	var xs = ThunkArray.create(0)
	xs.push(seven)
	xs.insert(0, value: add)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/error.a-function-of-the-wrong-shape-inserted-into-an-array-of-functions-is-refused.maxon:19:5: argument type mismatch for 'value': expected 'fn() returns Integer', got 'fn(Integer) returns Integer'
```

<!-- test: error.a-function-of-the-wrong-shape-upserted-into-a-map-of-functions-is-refused -->
`upsert` is a signatured call, so its argument is judged as any call argument is.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Thunk = function() returns Integer

typealias ThunkMap = Map with (Integer, Thunk)

function add(a Integer) returns Integer
	return try a + 1 otherwise panic("out of range")
end 'add'

function main() returns ExitCode
	var m = ThunkMap.create()
	m.upsert(1, value: add)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/error.a-function-of-the-wrong-shape-upserted-into-a-map-of-functions-is-refused.maxon:14:4: argument type mismatch for 'value': expected 'fn() returns Integer', got 'fn(Integer) returns Integer'
```

<!-- test: a-function-of-the-declared-shape-is-accepted-by-every-store-into-a-function-typed-slot -->
The shape check refuses a different shape and nothing else: a function of the declared shape is stored through a field write, a tuple element write, a `push`, a `set` and an array literal, and each is called back.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Thunk = function() returns Integer

typealias ThunkArray = Array with Thunk

function seven() returns Integer
	return 7
end 'seven'

function nine() returns Integer
	return 9
end 'nine'

type Holder
	export var op as Thunk

	static function create() returns Holder
		return Holder{op: seven}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.op = nine
	var t = (seven as Thunk, 1 as Integer)
	t.0 = nine
	var xs = ThunkArray from [seven, seven]
	xs.push(nine)
	xs.set(0, value: nine)
	let fromTuple = t.0
	let fromArray = xs.get(0)
	let pushed = try xs.get(2) otherwise panic("get")
	print("{h.op()} {fromTuple()} {fromArray()} {pushed()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9 9 9 9
```

<!-- test: error.a-call-through-a-reassigned-function-typed-variable-reports-only-the-refused-assignment -->
A call through a function-typed variable is typed by the variable's declared function type, not by the function last assigned to it, so a refused assignment is the only diagnostic: the call is not also judged against the refused function's parameters.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Thunk = function() returns Integer

function seven() returns Integer
	return 7
end 'seven'

function add(a Integer) returns Integer
	return try a + 1 otherwise panic("out of range")
end 'add'

function main() returns ExitCode
	var f = seven as Thunk
	f = add
	return f() as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/error.a-call-through-a-reassigned-function-typed-variable-reports-only-the-refused-assignment.maxon:16:2: function type mismatch assigning to variable 'f': expected 'fn() returns Integer', got 'fn(Integer) returns Integer'
```

<!-- test: a-call-through-a-function-typed-variable-assigned-on-one-branch-calls-the-function-it-holds -->
A function-typed variable reassigned on one branch only is called through the value it holds at run time: the call reaches the reassigned function when the branch ran and the original when it did not.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Thunk = function() returns Integer

function seven() returns Integer
	return 7
end 'seven'

function eight() returns Integer
	return 8
end 'eight'

function pick(c bool) returns Integer
	var f = seven as Thunk
	if c 'b'
		f = eight
	end 'b'
	return f()
end 'pick'

function main() returns ExitCode
	print("{pick(true)} {pick(false)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
8 7
```

<!-- test: error.a-call-through-a-cast-result-is-checked-against-the-cast-type -->
A variable bound to a refused cast is declared at the cast's function type, so a call that matches that type adds no diagnostic of its own and the cast is the only refusal.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Thunk = function() returns Integer

function add(a Integer) returns Integer
	return try a + 1 otherwise panic("out of range")
end 'add'

function main() returns ExitCode
	let k = add as Thunk
	return k() as ExitCode
end 'main'
```
```maxoncstderr
error E3009: specs/first-class-functions/error.a-call-through-a-cast-result-is-checked-against-the-cast-type.maxon:11:14: function type mismatch in cast: expected 'Thunk', got 'fn(Integer) returns Integer'
```

<!-- test: error.a-function-over-a-narrower-parameter-is-refused-at-a-wider-function-type -->
Agreement is variance-aware. A function type's parameter is a place the caller writes into, so the declared parameter must fit inside the range the function itself accepts: `takesByte` accepts `0 to 255`, so it is refused as a function over an unranged `int`, whose caller may pass `1000`.
```maxon
typealias Byte = int(0 to 255)

typealias Thunk = function(int)

function takesByte(b Byte)
	print("{b}\n")
end 'takesByte'

function main() returns ExitCode
	let f = takesByte as Thunk
	f(1000)
	return 0
end 'main'
```
```maxoncstderr
error E3009: specs/first-class-functions/error.a-function-over-a-narrower-parameter-is-refused-at-a-wider-function-type.maxon:11:20: function type mismatch in cast: expected 'Thunk', got 'fn(Byte)'
```

<!-- test: error.a-function-over-a-wider-return-is-refused-at-a-narrower-function-type -->
The return slot runs the other way: the declared return must contain every value the function can return, so a function whose result is an unranged `int` is refused where a `Byte` result is declared.
```maxon
typealias Byte = int(0 to 255)

typealias Wide = function() returns int

typealias Narrow = function() returns Byte

function run(g Wide) returns ExitCode
	let f = g as Narrow
	return f() as ExitCode
end 'run'

function one() returns Byte
	return 1
end 'one'

function main() returns ExitCode
	return run(one)
end 'main'
```
```maxoncstderr
error E3009: specs/first-class-functions/error.a-function-over-a-wider-return-is-refused-at-a-narrower-function-type.maxon:9:12: function type mismatch in cast: expected 'Narrow', got 'Wide'
```

<!-- test: a-function-over-a-wider-parameter-and-a-narrower-return-is-accepted -->
The two sound directions stay accepted: a function over a wider parameter stands where a `Byte` parameter is declared, and a function returning a `Byte` stands where an unranged result is declared.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Byte = int(0 to 255)

typealias Wide = function(int) returns int

typealias Narrow = function(Byte) returns int

typealias WideReturn = function() returns int

function small() returns Byte
	return 200
end 'small'

function twice(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
end 'twice'

function through(g Wide) returns Integer
	let f = g as Narrow
	return f(9)
end 'through'

function main() returns ExitCode
	let h = small as WideReturn
	print("{through(twice)} {h()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18 200
```

<!-- test: error.a-function-over-a-narrower-parameter-is-refused-at-a-function-typed-argument -->
The same variance holds at an argument door: a function over a `Byte` parameter is refused where a function over an unranged parameter is declared.
```maxon
typealias Byte = int(0 to 255)

typealias Wide = function(int)

function takesByte(b Byte)
	print("{b}\n")
end 'takesByte'

function run(g Wide)
	g(1000)
end 'run'

function main() returns ExitCode
	run(takesByte)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/error.a-function-over-a-narrower-parameter-is-refused-at-a-function-typed-argument.maxon:15:2: argument type mismatch for 'g': expected 'fn(FullRangeInt)', got 'fn(Byte)'
```

<!-- test: error.a-function-held-at-a-function-type-is-judged-at-that-type-by-every-door -->
A function value held at a function type is judged at that type, not at the function behind it: `f` is held at `Thunk`, so `apply` declaring a distinct brand `Callback` of the same shape refuses it after a reassignment too, exactly as it refuses any value of type `Thunk`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Thunk = function() returns Integer

typealias Callback = function() returns Integer

function seven() returns Integer
	return 7
end 'seven'

function eight() returns Integer
	return 8
end 'eight'

function apply(c Callback) returns Integer
	return c()
end 'apply'

function through(t Thunk) returns Integer
	var f = t
	f = eight
	return apply(f)
end 'through'

function main() returns ExitCode
	return try through(seven) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/error.a-function-held-at-a-function-type-is-judged-at-that-type-by-every-door.maxon:23:9: argument type mismatch for 'c': expected 'Callback', got 'Thunk'
```

<!-- test: error.a-function-typed-parameter-is-judged-at-its-declared-type-at-an-argument-door -->
The control for the case above: a value that IS a `Thunk` is refused by `apply` the same way, with the same sentence.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Thunk = function() returns Integer

typealias Callback = function() returns Integer

function seven() returns Integer
	return 7
end 'seven'

function apply(c Callback) returns Integer
	return c()
end 'apply'

function through(t Thunk) returns Integer
	return apply(t)
end 'through'

function main() returns ExitCode
	return try through(seven) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/error.a-function-typed-parameter-is-judged-at-its-declared-type-at-an-argument-door.maxon:17:9: argument type mismatch for 'c': expected 'Callback', got 'Thunk'
```

<!-- test: error.a-closure-without-an-offered-result-does-not-fit-a-narrower-declared-result -->
A closure literal bound by `let` is parsed without the function type it will meet, so its result is the unranged `int` its body computes and nothing range-checks it. It therefore does not fit a function type declaring a `Byte` result, however it is passed.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Byte = int(0 to 255)

typealias Make = function(Integer) returns Byte

function run(m Make) returns Byte
	return m(1000)
end 'run'

function main() returns ExitCode
	let f = function(_ Integer) gives 1000
	print("{run(f)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/error.a-closure-without-an-offered-result-does-not-fit-a-narrower-declared-result.maxon:14:10: argument type mismatch for 'm': expected 'fn(Integer) returns Byte', got 'fn(Integer) returns int(-9223372036854775808 to 9223372036854775807)'
```

<!-- test: a-closure-written-at-a-function-typed-field-takes-the-fields-result -->
A closure literal written where a function type is declared (a struct-literal field, a field or variable write) is offered that type's parameter and result types, so its result is checked against the declared `Count` rather than inferred as an unranged `int`.
```maxon
typealias Count = int(0 to 1000)

typealias Read = function() returns Count

type Slot
	export var show as Read

	static function create() returns Self
		return Self{show: function() gives 7}
	end 'create'
end 'Slot'

function main() returns ExitCode
	var s = Slot.create()
	print("{s.show()}\n")
	s.show = function() gives 9
	print("{s.show()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
9
```

<!-- test: a-closure-returned-from-a-function-declared-to-return-a-function-type-takes-its-result -->
A closure literal returned from a function declared to return a function type is written where that type is declared, so it is offered the type's parameter and result types and its result is checked against the declared `Count`.
```maxon
typealias Count = int(0 to 1000)

typealias Read = function() returns Count

typealias Scale = function(Count) returns Count

function make() returns Read
	return function() gives 7
end 'make'

function scaler() returns Scale
	return function(n) gives try n * 2 otherwise panic("out of range")
end 'scaler'

function main() returns ExitCode
	let r = make()
	let s = scaler()
	print("{r()} {s(21)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 42
```

<!-- test: error.a-closure-returned-from-a-function-declared-to-return-a-function-type-is-range-checked -->
The offer is what checks the returned closure: a body outside the declared `Count` range is refused at the closure.
```maxon
typealias Count = int(0 to 1000)

typealias Read = function() returns Count

function make() returns Read
	return function() gives 5000
end 'make'

function main() returns ExitCode
	let r = make()
	print("{r()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/first-class-functions/error.a-closure-returned-from-a-function-declared-to-return-a-function-type-is-range-checked.maxon:7:26: Value 5000 is outside the range of 'Count' (int(0 to 1000))
```


<!-- test: multi-line-closure-parameter-list -->
A closure's parameter list may span lines: a line break inside its parentheses is layout.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

function apply(f UnaryOp, x Integer) returns Integer
	return f(x)
end 'apply'

function main() returns ExitCode
	let inc = function(x Integer) gives try x + 1 otherwise panic("out of range")
	let r = apply(function(n Integer) gives try n * 2 otherwise panic("out of range"), x: 20)
	return try inc(r) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
41
```

<!-- test: multi-line-function-type-alias-parameter-list -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Combine = function(Integer, Integer) returns Integer

function add(a Integer, b Integer) returns Integer
	return try a + b otherwise panic("out of range")
end 'add'

function run(f Combine) returns Integer
	return f(2, 3)
end 'run'

function main() returns ExitCode
	return try run(add) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```
