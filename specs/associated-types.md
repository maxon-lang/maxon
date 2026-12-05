---
feature: associated-types
status: experimental
keywords: [uses, with, interface, associated, element, iterable]
category: type-system
---

# Associated Types

## Documentation

Associated types allow interfaces to declare type placeholders that implementing types must define. This enables generic interfaces where the concrete types vary by implementation.

### Declaring Associated Types in Interfaces

Use the `uses` keyword after the interface name to declare associated types:

```maxon
interface Container uses Element
	function get(index Index) returns Element
	function set(index Index, value Element) returns Self
end 'Container'
```

Associated types can be used in:
- Return types (`Element`)
- Parameter types (`value Element`)
- Combined with `Self` in the same signature

### Implementing Associated Types

Types bind concrete types to associated types using `with` after the interface name. Interface methods use `function methodName(params)` syntax:

```maxon
typealias Score = int(i64.min to i64.max)

type ScoreArray implements Container with Score
	var data as array of 100 Score
	var len as Score

	function get(index Index) returns Score
		return data[index]
	end 'get'

	function set(index Index, value Score) returns ScoreArray
		data[index] = value
		return ScoreArray{data: data, len: len}
	end 'set'
end 'ScoreArray'
```

The `with` types map positionally to the interface's `uses` types. Method signatures use the concrete type (`int`) that was bound.

### Multiple Associated Types

For interfaces with multiple associated types, list them in order:

```maxon
typealias ID = int(i64.min to i64.max)
typealias Weight = float(f64.min to f64.max)

interface Pair uses First, Second
	function getFirst() returns First
	function getSecond() returns Second
end 'Pair'

type PersonRecord implements Pair with ID, Weight
	let a as ID
	let b as Weight

	function getFirst() returns ID
		return a
	end 'getFirst'

	function getSecond() returns Weight
		return b
	end 'getSecond'
end 'PersonRecord'
```

### The Iterable Interface

The standard library `Iterable` interface uses associated types:

```maxon
interface Iterable uses Element
	function next() returns Element throws IterationError
end 'Iterable'
```

Different iterators define different element types:

- `Iterator` (for `range()`): `implements Iterable with int`
- `string`: `implements Iterable with character` (grapheme cluster)
- `ByteView`: `implements Iterable with byte` (byte value)
- `UTF16View`: `implements Iterable with int` (UTF-16 code unit)
- `CodepointView`: `implements Iterable with int` (Unicode codepoint)

### For-Loop Type Inference

When iterating with `for`, the loop variable's type is inferred from the iterator's `Element` type:

```maxon
function main() returns ExitCode
	let s = "Hi"
	for ch in s 'chars'
		// ch has type 'character' (inferred from string's Element type - grapheme cluster)
		print("{ch}\n")
	end 'chars'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
H
i
```

### Conformance Requirements

A type conforming to an interface with associated types must:

1. Bind all associated types with `with Type1, Type2` (positional order matches `uses`)
2. Implement **all** methods - partial implementation is an error
3. Use exact type matches in method signatures (no implicit conversions)

```maxon
typealias Score = int(i64.min to i64.max)

interface Summable uses Element
	function sum() returns Element
end 'Summable'

type ScorePair implements Summable with Score
	let a as Score
	let b as Score

	function sum() returns Score
		return a + b
	end 'sum'

	static function create(a Score, b Score) returns Self
		return Self{a: a, b: b}
	end 'create'
end 'ScorePair'

function main() returns ExitCode
	let p = ScorePair.create(10, b: 32)
	return p.sum()
end 'main'
```
```exitcode
42
```

### Calling Methods

Methods are called using the method call syntax:

```maxon
let p = IntPair.create(10, b: 32)
let result = p.sum()    // Call sum() method on instance p
```

### Error: Missing Type Binding

If a type doesn't bind required associated types:

```maxon
typealias Score = int(i64.min to i64.max)

interface HasElement uses Element
	function get() returns Element
end 'HasElement'

type Broken implements HasElement
	let value as Score

	function get() returns Score
		return value
	end 'get'
end 'Broken'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/associated-types/docs-example-3.maxon:8:6: Type 'Broken' does not define required associated type 'Element' from interface 'HasElement'
```

### Error: Partial Implementation

If a type doesn't implement all interface methods:

```maxon
typealias Score = int(i64.min to i64.max)

interface TwoMethods uses Element
	function first() returns Element
	function second() returns Element
end 'TwoMethods'

type Partial implements TwoMethods with Score
	let value as Score

	function first() returns Score
		return value
	end 'first'
end 'Partial'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/associated-types/docs-example-4.maxon:9:6: Partial interface implementation: type 'Partial' is missing 1 method(s):
  - second() returns Score
```

### Error: Type Mismatch in Method

If a method's signature doesn't match the resolved associated type:

```maxon
typealias ID = int(i64.min to i64.max)
typealias Weight = float(f64.min to f64.max)

interface Producer uses Output
	function produce() returns Output
end 'Producer'

type WrongReturn implements Producer with Weight
	let value as ID

	function produce() returns ID
		return value
	end 'produce'
end 'WrongReturn'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/associated-types/docs-example-5.maxon:9:6: Partial interface implementation: type 'WrongReturn' has 1 method(s) with wrong signature:
  - produce() returns ID (expected produce() returns Weight)
```


## Tests

<!-- test: basic-associated-type -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Wrapper uses Inner
	function unwrap() returns Inner
end 'Wrapper'

type IntBox implements Wrapper with Integer
	let value as Integer

	function unwrap() returns Integer
		return value
	end 'unwrap'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'IntBox'

function main() returns ExitCode
	let box = IntBox.create(42)
	return try box.unwrap() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: associated-type-in-param -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Accumulator uses Item
	function add(item Item) returns Self
	function total() returns Integer
end 'Accumulator'

type IntSum implements Accumulator with Integer
	let sum as Integer

	function add(item Integer) returns IntSum
		return IntSum{sum: try sum + item otherwise panic("out of range")}
	end 'add'

	function total() returns Integer
		return sum
	end 'total'

	static function create(sum Integer) returns Self
		return Self{sum: sum}
	end 'create'
end 'IntSum'

function main() returns ExitCode
	var acc = IntSum.create(0)
	acc = acc.add(10)
	acc = acc.add(32)
	return try acc.total() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: multiple-associated-types -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Float = float(f64.min to f64.max)

interface Pair uses First, Second
	function getFirst() returns First
	function getSecond() returns Second
end 'Pair'

type IntFloat implements Pair with (Integer, Float)
	let a as Integer
	let b as Float

	function getFirst() returns Integer
		return a
	end 'getFirst'

	function getSecond() returns Float
		return b
	end 'getSecond'

	static function create(a Integer, b Float) returns Self
		return Self{a: a, b: b}
	end 'create'
end 'IntFloat'

function main() returns ExitCode
	let p = IntFloat.create(40, b: 2.5)
	let x = p.getFirst()
	let y = trunc(p.getSecond()) as Integer
	return try x + y otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: character-element-type -->
`CharSource` declares no `extends`, so `implements CharSource with Character` is the ordinary root-entry
binding every case above it uses; `Character.codepoints()` supplies the value, and the program exits **65**.
```maxon
// character is a grapheme cluster type, use codepoints() to access codepoint values
interface CharSource uses Element
	function getChar() returns Element
end 'CharSource'

type SingleChar implements CharSource with Character
	let ch as Character

	function getChar() returns Character
		return ch.clone()
	end 'getChar'

	static function create(ch Character) returns Self
		return Self{ch: ch.clone()}
	end 'create'
end 'SingleChar'

function main() returns ExitCode
	let s = SingleChar.create('A')
	let c = s.getChar()
	for cp in c.codepoints() 'loop'
		return cp
	end 'loop'
	return 0
end 'main'
```
```exitcode
65
```


<!-- test: byte-element-type -->
```maxon

typealias Byte = int(0 to u8.max)

interface ByteSource uses Element
	function getByte() returns Element
end 'ByteSource'

type SingleByte implements ByteSource with Byte
	let b as Byte

	function getByte() returns Byte
		return b
	end 'getByte'

	static function create(b Byte) returns Self
		return Self{b: b}
	end 'create'
end 'SingleByte'

function main() returns ExitCode
	let s = SingleByte.create(42)
	let b = s.getByte()
	return b
end 'main'
```
```exitcode
42
```


<!-- test: missing-type-binding-error -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface NeedsElement uses Element
	function get() returns Element
end 'NeedsElement'

type Missing implements NeedsElement
	let value as Integer

	function get() returns Integer
		return value
	end 'get'
end 'Missing'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/associated-types/missing-type-binding-error.maxon:9:6: Type 'Missing' does not define required associated type 'Element' from interface 'NeedsElement'
```


<!-- test: partial-implementation-error -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface TwoMethods uses Element
	function first() returns Element
	function second() returns Element
end 'TwoMethods'

type Partial implements TwoMethods with Integer
	let value as Integer

	function first() returns Integer
		return value
	end 'first'
end 'Partial'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/associated-types/partial-implementation-error.maxon:10:6: Partial interface implementation: type 'Partial' is missing 1 method(s):
  - second() returns Integer
```


<!-- test: wrong-return-type-error -->
<!-- positions: moved -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Float = float(f64.min to f64.max)

interface Typed uses Output
	function make() returns Output
end 'Typed'

type WrongType implements Typed with Float
	let value as Integer

	function make() returns Integer
		return value
	end 'make'
end 'WrongType'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/associated-types/wrong-return-type-error.maxon:10:6: Partial interface implementation: type 'WrongType' has 1 method(s) with wrong signature:
  - make() returns Integer (expected make() returns Float)
```


<!-- test: wrong-param-type-error -->
<!-- positions: moved -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Float = float(f64.min to f64.max)

interface Acceptor uses Input
	function accept(val Input) returns Integer
end 'Acceptor'

type WrongParam implements Acceptor with Float
	let value as Integer

	function accept(val Integer) returns Integer
		return value + val
	end 'accept'
end 'WrongParam'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/associated-types/wrong-param-type-error.maxon:10:6: Partial interface implementation: type 'WrongParam' has 1 method(s) with wrong signature:
  - accept(val Integer) returns Integer (expected accept(val Float) returns Integer)
```


<!-- test: implicit-self-field-access -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Countable
	function getCount() returns Integer
end 'Countable'

type Counter implements Countable
	let count as Integer

	function getCount() returns Integer
		return count
	end 'getCount'

	static function create(count Integer) returns Self
		return Self{count: count}
	end 'create'
end 'Counter'

function main() returns ExitCode
	let c = Counter.create(42)
	return try c.getCount() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: method-call-syntax -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Addable
	function addOne() returns Integer
end 'Addable'

type Number implements Addable
	let value as Integer

	function addOne() returns Integer
		return try value + 1 otherwise panic("out of range")
	end 'addOne'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Number'

function main() returns ExitCode
	let n = Number.create(41)
	return try n.addOne() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


### the compiler regression cases

The cases below probe the substitution of associated types for false rejects and false accepts. Each names
the mechanism it pins.

### A conformance may bind an associated type to the CONFORMER'S OWN type parameter

`type ArrayIterator uses Element implements BidirectionalIterator with Element` is how every generic
container in `stdlib/` declares its conformance (`Array.maxon:484`, `List.maxon:158`, `Map.maxon:343`,
`Set.maxon:356`), so this is the shape the feature exists for and not a corner.

The hazard is a wrong REJECTION on the IMPL side rather than the interface side: an interface requirement
spells a type parameter by its declared name, so an impl method's types rendered through `maxonTypeName`,
whose fallback for a `typeParameter` is the bare tag word, would read `held() returns type parameter`
against `held() returns T` and never agree — `E3016 … held() returns type parameter (expected held()
returns T)` on a program that must compile and run (exit 42).

<!-- test: conformance-argument-is-the-conformers-own-type-parameter -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Holder uses Element
	function held() returns Element
end 'Holder'

type Box uses T implements Holder with T where T implements Copyable
	let value as T

	function held() returns T
		return value.clone()
	end 'held'

	static function create(value T) returns Self where T implements Copyable
		return Self{value: value.clone()}
	end 'create'
end 'Box'

typealias IntBox = Box with Integer

function main() returns ExitCode
	let b = IntBox.create(42)
	return try b.held() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


### …and the WRONG type parameter is still a mismatch, named

The other half of the same rendering rule, and the reason it is a rule and not a relaxation: with every
parameter rendered as one string, a diagnostic could not tell `T` from `U`. Here the conformance binds
`Element := T` and the method returns `U`.

<!-- test: conformance-argument-type-parameter-mismatch -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Holder uses Element
	function held() returns Element
end 'Holder'

type Pair uses T, U implements Holder with T
	let first as T
	let second as U

	function held() returns U
		return second
	end 'held'

	static function create(first T, second U) returns Self
		return Self{first: first, second: second}
	end 'create'
end 'Pair'

typealias IntPair = Pair with (Integer, Integer)

function main() returns ExitCode
	let p = IntPair.create(1, second: 2)
	return try p.held() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3016: <fragment>:9:6: Partial interface implementation: type 'Pair' has 1 method(s) with wrong signature:
  - held() returns U (expected held() returns T)
```


### An `implements` list mixes bound and unbound interfaces, and the comma belongs to whichever takes it

An unparenthesized `with` reads as many arguments as the interface has `uses` names, so the comma
after an argument is ambiguous between "another argument" and "another interface" and the ARITY is what
settles it. `Alpha` takes one, so the comma after `Integer` opens a sibling conformance;
`stdlib/List.maxon:12` is written in exactly this shape. A greedy reader eats `Beta` as an argument.

<!-- test: mixed-bound-and-unbound-interfaces -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Float = float(f64.min to f64.max)

interface Alpha uses A
	function one() returns A
end 'Alpha'

interface Beta uses B
	function two() returns B
end 'Beta'

interface Plain
	function three() returns Integer
end 'Plain'

type Multi implements Alpha with Integer, Beta with Float, Plain
	let n as Integer

	function one() returns Integer
		return n
	end 'one'

	function two() returns Float
		return 1.0
	end 'two'

	function three() returns Integer
		return 42
	end 'three'

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Multi'

function main() returns ExitCode
	let m = Multi.create(7)
	return try m.one() + m.three() otherwise panic("out of range")
end 'main'
```
```exitcode
49
```


### The arity is a WHOLE-PROGRAM fact, so an interface declared BELOW its conformance still supplies it

The file's own `artifact.interfaces` is filled by the linear parse as it REACHES each declaration, so read
from there an interface written below the type that conforms to it is invisible, the arity defaults to 1,
and `implements Duo with Score, Weight` truncates after `Score`: `E3016 … type 'Both' does not define
required associated type 'Q'` plus `E3015 … implements unknown interface 'Weight'`, on a program that must
compile and run (exit 42). The arity comes from the whole-program declaration sweep, which visits every
file's `interface` declarations before any file is parsed — the same guarantee `type` and `enum` have.

<!-- test: interface-declared-below-its-conformance -->
```maxon

typealias Score = int(i64.min to i64.max)

typealias Weight = float(f64.min to f64.max)

type Both implements Duo with (Score, Weight)
	let a as Score
	let b as Weight

	function getFirst() returns Score
		return a
	end 'getFirst'

	function getSecond() returns Weight
		return b
	end 'getSecond'

	static function create(a Score, b Weight) returns Self
		return Self{a: a, b: b}
	end 'create'
end 'Both'

interface Duo uses P, Q
	function getFirst() returns P
	function getSecond() returns Q
end 'Duo'

function main() returns ExitCode
	let v = Both.create(42, b: 1.5)
	return try v.getFirst() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


### …and in ANOTHER file, which is the half a same-file rule could never reach

The cross-file case is the one a per-file lookup cannot answer even in principle: a file's parse
sees only its own declarations. It is the same hazard and the same sweep, and it is spelled separately
because "declared lower in this file" and "declared in a file swept later" are two different reasons a
per-file lookup misses, and only one of them a re-ordering of declarations could hide.

<!-- test: interface-declared-in-a-later-file -->
```maxon
// --- file: a.maxon
typealias Score = int(i64.min to i64.max)

typealias Weight = float(f64.min to f64.max)

type Both implements Duo with (Score, Weight)
	let a as Score
	let b as Weight

	function getFirst() returns Score
		return a
	end 'getFirst'

	function getSecond() returns Weight
		return b
	end 'getSecond'

	static function create(a Score, b Weight) returns Self
		return Self{a: a, b: b}
	end 'create'
end 'Both'

function main() returns ExitCode
	let v = Both.create(42, b: 1.5)
	return try v.getFirst() as ExitCode otherwise panic("out of range")
end 'main'

// --- file: b.maxon
interface Duo uses P, Q
	function getFirst() returns P
	function getSecond() returns Q
end 'Duo'
```
```exitcode
42
```


### ⚠ THE OVER-FIX GUARD: a FORWARD interface's arity must STOP the comma loop, not merely start it

`mixed-bound-and-unbound-interfaces` with every interface moved BELOW the type. `Alpha` takes ONE
associated type, so the comma after `Integer` opens a SIBLING conformance — and since the arity is
resolvable for a forward interface, a reader that consulted it and then over-consumed would eat `Beta` as
`Alpha`'s second argument. An unresolvable default of 1 would also keep this case green, for the wrong
reason; it must stay green for the right one.

<!-- test: forward-interface-comma-still-opens-a-sibling-conformance -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Float = float(f64.min to f64.max)

type Multi implements Alpha with Integer, Beta with Float, Plain
	let n as Integer

	function one() returns Integer
		return n
	end 'one'

	function two() returns Float
		return 1.0
	end 'two'

	function three() returns Integer
		return 42
	end 'three'

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Multi'

interface Alpha uses A
	function one() returns A
end 'Alpha'

interface Beta uses B
	function two() returns B
end 'Beta'

interface Plain
	function three() returns Integer
end 'Plain'

function main() returns ExitCode
	let m = Multi.create(7)
	return try m.one() + m.three() otherwise panic("out of range")
end 'main'
```
```exitcode
49
```


### A forward interface with NO `uses` clause does not swallow the conformance that follows it

`Plain` declares no associated type, so its surplus `with Score` binds nothing (the rule the case below
states) and the comma after it opens the SIBLING `Duo` — whose own two `uses` names then take BOTH of the
remaining arguments. Every interface here is declared below the type, so the arity of each comes from the
whole-program sweep. Without that sweep it fails the way the two cases above would — `Duo` truncates at
`Score` and `Weight` is read as an interface — so what it pins is that a FORWARD `Plain` still stops its own
comma loop while a FORWARD `Duo` continues one, in a single `implements` list.

⚠ **IT DOES NOT PIN ARITY 0 AS DISTINCT FROM THE UNRESOLVABLE DEFAULT OF 1, AND NO CASE CAN.**
`parseConformanceWithArgs` consults the arity only once a first argument is already read
and its loop is `while args.count() < arity`, so 0 and 1 stop at exactly the same token through the sole
reader that exists. Collapsing `DeclaredInterfaceArity.declared(0)` into that default leaves every case
green — so the 0-vs-undeclared split in `SignatureIndex.maxon` is
correct modelling that the corpus cannot exercise, and an edit that breaks it will be caught by
nothing here. Do not read this case as its guard.

<!-- test: forward-interface-with-no-uses-clause -->
<!-- skip: language difference: a 'with' on an interface that declares no 'uses' is an arity error (E2056) wherever it is written, where maxon ignores a bare argument beyond the interface's own associated types (docs/DIFFERENCES.md: a generic interface's associated types are bound as type arguments are) -->
```maxon

typealias Score = int(i64.min to i64.max)

typealias Weight = float(f64.min to f64.max)

type Both implements Plain with Score, Duo with (Score, Weight)
	let a as Score
	let b as Weight

	function getFirst() returns Score
		return a
	end 'getFirst'

	function getSecond() returns Weight
		return b
	end 'getSecond'

	function plain() returns Score
		return a
	end 'plain'

	static function create(a Score, b Weight) returns Self
		return Self{a: a, b: b}
	end 'create'
end 'Both'

interface Plain
	function plain() returns Score
end 'Plain'

interface Duo uses P, Q
	function getFirst() returns P
	function getSecond() returns Q
end 'Duo'

function main() returns ExitCode
	let v = Both.create(42, b: 1.5)
	return try v.getFirst() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


### An UNPARENTHESIZED `with` argument an interface declares no `uses` name for is IGNORED, not rejected

The clause binds `min(names, args)` and drops the rest, *for this spelling*. See
`ConformanceCheck.checkOneInterfaceConformance` for the argument in full; the short form is that without
parentheses the list's LENGTH is not something the author asserted — it is decided by the interface's `uses`
arity, and a trailing comma legitimately belongs to the outer `implements` list.

⚖ The PARENTHESIZED spelling of the same surplus is refused — see the case below, which is this exact
program with two characters added.

<!-- test: surplus-conformance-argument-is-ignored -->
<!-- skip: language difference: a 'with' on an interface that declares no 'uses' is an arity error (E2056) wherever it is written, where maxon ignores a bare argument beyond the interface's own associated types (docs/DIFFERENCES.md: a generic interface's associated types are bound as type arguments are) -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface NoUses
	function value() returns Integer
end 'NoUses'

type Odd implements NoUses with Integer
	let n as Integer

	function value() returns Integer
		return n
	end 'value'

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Odd'

function main() returns ExitCode
	let o = Odd.create(42)
	return try o.value() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

This compiler judges the count of every `with` at one place, so the same program is refused where the argument is
written, as a bound or a type that writes it is:

<!-- test: error.unparenthesized-argument-against-no-uses-is-an-arity-error -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface NoUses
	function value() returns Integer
end 'NoUses'

type Odd implements NoUses with Integer
	let n as Integer

	function value() returns Integer
		return n
	end 'value'
end 'Odd'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2056: <fragment>:8:21: generic type 'NoUses' expects 0 type argument(s), but 1 were supplied
```


### A requirement typed by a GENERIC INSTANCE is checked by the instance's identity, not by its kind

A requirement typed by a generic instance stores that instance as its identity, and only the same instance
meets it. The hazard is a false ACCEPT: compared by kind, `Array with Integer` and `Array with String` would
satisfy each other, and this program would compile and run where it must report E3016.

<!-- test: conformance-requirement-typed-by-a-generic-instance -->
<!-- positions: moved -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias StrArray = Array with String

interface Bag
	function take(xs IntArray) returns Integer
end 'Bag'

type Sack implements Bag
	let n as Integer

	function take(xs StrArray) returns Integer
		return n + (xs.count() as Integer)
	end 'take'

	static function create() returns Self
		return Self{n: 41}
	end 'create'
end 'Sack'

function main() returns ExitCode
	let s = Sack.create()
	var f = StrArray.create(0)
	f.push("a")
	return try s.take(f) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3016: <fragment>:11:6: Partial interface implementation: type 'Sack' has 1 method(s) with wrong signature:
  - take(xs StrArray) returns Integer (expected take(xs IntArray) returns Integer)
```


### …and TWO ALIAS SPELLINGS of ONE instance do NOT conform — the comparison reads the spelled alias

The instance identity says whether two requirements name the same LAYOUT; the alias spelled on each side
says whether they name the same TYPE, and a conformance compares the brands (`nominal-generic-alias.md`).
`IntArray` and `AlsoIntArray` are two brands of one instance, so `take(xs AlsoIntArray)` does not implement
`take(xs IntArray)`, and the diagnostic prints the two spellings rather than the instance mint.

<!-- test: error.two-alias-spellings-of-one-generic-instance-do-not-conform -->
<!-- positions: moved -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias AlsoIntArray = Array with Integer

interface Bag
	function take(xs IntArray) returns Integer
end 'Bag'

type Sack implements Bag
	let n as Integer

	function take(xs AlsoIntArray) returns Integer
		return n + (xs.count() as Integer)
	end 'take'

	static function create() returns Self
		return Self{n: 41}
	end 'create'
end 'Sack'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: <fragment>:11:6: Partial interface implementation: type 'Sack' has 1 method(s) with wrong signature:
  - take(xs AlsoIntArray) returns Integer (expected take(xs IntArray) returns Integer)
```

<!-- test: two-alias-spellings-of-one-generic-instance-meet-through-as -->
The legal twin: the conformer spells the interface's alias, and a caller holding the OTHER spelling
re-brands at the call.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias AlsoIntArray = Array with Integer

interface Bag
	function take(xs IntArray) returns Integer
end 'Bag'

type Sack implements Bag
	let n as Integer

	function take(xs IntArray) returns Integer
		return try n + (xs.count() as Integer) otherwise panic("out of range")
	end 'take'

	static function create() returns Self
		return Self{n: 41}
	end 'create'
end 'Sack'

function main() returns ExitCode
	let s = Sack.create()
	var f = AlsoIntArray.create(0)
	f.push(7)
	return try s.take(f as IntArray) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


### ⚖ …but a surplus INSIDE PARENTHESES is REFUSED, and the asymmetry is the whole rule

The two spellings are not the same claim. **Parentheses make the list explicit, so its LENGTH is
something the author asserted and can be wrong about.** Without them the length is decided by the
interface's `uses` arity and a trailing comma legitimately belongs to the outer `implements` list —
which is why the parser consumes exactly `arity` items there, and why the case above pins the
unparenthesized surplus as ignored. So this refusal diverges from nothing that case pinned.

Without it, `implements One with (Integer, Float)` against `interface One uses A` would bind
`A := Integer`, drop `Float` and compile: a typo nothing reported.

### ⭐⭐ AT ARITY ONE THERE IS NO REFUSAL, AND `with (A, B)` IS A TUPLE ARGUMENT

`stdlib/helpers/itertools/withIterator.maxon` writes `implements Iterator with (Source, Element)` against
a one-`uses` `Iterator`, and also declares `current() returns (Source, Element)`, so **no list reading can
make it conform** — a LIST reading would reject a program the corpus writes. **The reading
arity-discriminates**: against a single-`uses` interface a parenthesized multi-arg list is a TUPLE TYPE
rather than two separate type arguments, collapsed into one `__TupleN`.

⚠ **THE TUPLE READING NEEDS A TOP-LEVEL COMMA, WHICH IS WHAT KEEPS THE TWO SPELLINGS PINNED BELOW** —
`with (T)` holds none and stays one ordinary binding (the case further down pins it), and `with ((A, B))`
holds its comma one level DOWN and stays one binding whose single item is the tuple (pinned too). Only
`with (A, B)` moves, and only at arity one. **E2066 fires at every other arity** — the three cases
below it pin that.

⚠ **AND THE SURPLUS TYPO IS STILL CAUGHT AT ARITY ONE**, by the check that has the last word about it:
`A` is the tuple, so a `get()` that returns `Integer` disagrees with the requirement — and the sentence
names both types rather than a count.

<!-- test: error.surplus-parenthesized-conformance-argument -->
<!-- positions: moved -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Float = float(f64.min to f64.max)

interface One uses A
	function get() returns A
end 'One'

type Holder implements One with ((Integer, Float))
	let v as Integer

	function get() returns Integer
		return v
	end 'get'

	static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(42)
	return try h.get() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3016: specs/associated-types/error.surplus-parenthesized-conformance-argument.maxon:10:6: Partial interface implementation: type 'Holder' has 1 method(s) with wrong signature:
  - get() returns Integer (expected get() returns (Integer, Float))
```


### The SAME program as `surplus-conformance-argument-is-ignored`, written with parentheses

The sharpest statement of the asymmetry: an interface with NO `uses` clause at all. `with Integer` is
ignored (the case above, unchanged); `with (Integer)` is refused. Nothing but the parentheses differs,
and the parentheses are exactly what makes the count an assertion.

<!-- test: error.a-where-clause-after-a-conformance-argument-is-not-part-of-its-spelling -->
<!-- positions: moved -->
A `where` clause after a conformance's `with` argument constrains the type's parameter; it is not part of the argument, so the requirement's `A` is the conformer's `T`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface One uses A
	function get() returns A
end 'One'

type Box uses T implements One with T where T implements Equatable
	let n as Integer
	let v as T

	function get() returns Integer
		return n
	end 'get'
end 'Box'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: <fragment>:8:6: Partial interface implementation: type 'Box' has 1 method(s) with wrong signature:
  - get() returns Integer (expected get() returns T)
```

<!-- test: error.surplus-parenthesized-argument-against-no-uses -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface NoUses
	function value() returns Integer
end 'NoUses'

type Odd implements NoUses with (Integer)
	let n as Integer

	function value() returns Integer
		return n
	end 'value'

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Odd'

function main() returns ExitCode
	let o = Odd.create(42)
	return o.value()
end 'main'
```
```maxoncstderr
error E2066: specs/associated-types/error.surplus-parenthesized-argument-against-no-uses.maxon:9:33: interface 'NoUses' declares 0 associated type(s), but this parenthesized 'with' clause binds 1
```


### ⚠ THE FALSE-REJECT GUARD: an interface name that resolves to NOTHING has no arity to be surplus of

The hazard a new refusal carries is that it fires one nesting level below where it was tested. An
interface no file declares is the sharpest instance: the arity door answers `unresolvable`, and a
count-shaped default (there is one, for the unparenthesized arm — `UnresolvableInterfaceUsesArity`)
would turn every misspelled interface with a two-argument `with (…)` into an arity complaint about an
interface the compiler never found. The program's real error is that the name resolves to nothing, and
that is the only sentence it earns.

<!-- test: error.surplus-parenthesized-argument-on-unresolvable-interface -->
<!-- positions: moved -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Float = float(f64.min to f64.max)

interface One uses A
	function get() returns A
end 'One'

type Holder implements Onee with (Integer, Float)
	let v as Integer

	function get() returns Integer
		return v
	end 'get'

	static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(42)
	return h.get()
end 'main'
```
```maxoncstderr
error E3015: specs/associated-types/error.surplus-parenthesized-argument-on-unresolvable-interface.maxon:10:6: type 'Holder' implements unknown interface 'Onee'
```


### The three shapes a `with` clause gets RIGHT, one case each — the guards the refusal must not touch

A rejection rule is worth nothing if it also rejects the programs it was supposed to leave alone, so
each legal shape is pinned on its own rather than left to be inferred from a suite that happens to be
green. `with (A)` ≡ `with A` is prose elsewhere (`specs/interfaces.md`); here it is two cases that
differ in nothing but the parentheses.

<!-- test: conformance-argument-in-parentheses-at-arity-one -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface One uses A
	function get() returns A
end 'One'

type Holder implements One with (Integer)
	let v as Integer

	function get() returns Integer
		return v
	end 'get'

	static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(42)
	return try h.get() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: conformance-argument-unparenthesized-at-arity-one -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface One uses A
	function get() returns A
end 'One'

type Holder implements One with Integer
	let v as Integer

	function get() returns Integer
		return v
	end 'get'

	static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(42)
	return try h.get() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: conformance-arguments-in-parentheses-at-arity-two -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Float = float(f64.min to f64.max)

interface Two uses A, B
	function first() returns A
	function second() returns B
end 'Two'

type Pair implements Two with (Integer, Float)
	let a as Integer
	let b as Float

	function first() returns Integer
		return a
	end 'first'

	function second() returns Float
		return b
	end 'second'

	static function create(a Integer, b Float) returns Self
		return Self{a: a, b: b}
	end 'create'
end 'Pair'

function main() returns ExitCode
	let p = Pair.create(42, b: 1.5)
	return try p.first() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


### ⚠ THE NESTING LEVEL BELOW: the refusal must not touch a GENERIC conformer's own type parameter

`conformance-argument-is-the-conformers-own-type-parameter`, written with parentheses. It is spelled
separately because the two arms read their arguments through the same `readConformanceWithArg` but only
one of them COUNTS them, and a rejection rule's false rejects hide one nesting level below where it
was tested — a bare `Integer` inside the parentheses exercises the count against a concrete type, and a
`T` exercises it against a name that only exists inside this declaration's own `uses` list.

<!-- test: conformance-argument-in-parentheses-is-the-conformers-own-type-parameter -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Holder uses Element
	function held() returns Element
end 'Holder'

type Box uses T implements Holder with (T) where T implements Copyable
	let value as T

	function held() returns T
		return value.clone()
	end 'held'

	static function create(value T) returns Self where T implements Copyable
		return Self{value: value.clone()}
	end 'create'
end 'Box'

typealias IntBox = Box with Integer

function main() returns ExitCode
	let b = IntBox.create(42)
	return try b.held() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


### ⭐ A TUPLE is still bindable at arity ONE, and this case is what keeps the refusal a TYPO CHECK

The outer parentheses open the LIST; a `(…)` INSIDE one of its items is an ordinary tuple TYPE
reference, so `with ((Integer, Float))` binds ONE argument and is accepted where `with (Integer, Float)`
is refused. That distinction is the entire reason E2066 removes no capability: an author who genuinely
means "bind this one associated type to a pair" has a spelling, and the refused program is the one that
meant two bindings and had one to give.

⚠ It is pinned because nothing else in the suite would notice it going away. The count comes off
`args.count()`, so a reader that flattened the parenthesized arm — or that counted commas instead of
items — would turn this legal program into an arity complaint while every other case stayed green.

<!-- test: conformance-argument-in-parentheses-is-a-tuple-type -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Float = float(f64.min to f64.max)

interface One uses A
	function get() returns A
end 'One'

type Holder implements One with ((Integer, Float))
	let v as Integer
	let f as Float

	function get() returns (Integer, Float)
		return (v, f)
	end 'get'

	static function create(v Integer, f Float) returns Self
		return Self{v: v, f: f}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(42, f: 1.5)
	let t = h.get()
	return try t.0 as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


### ⚖ An `extends`-INHERITED `uses` name does NOT count toward the arity, and the sentence changes here

`conformanceUsesArity` counts the interface's OWN `uses` names and not its `extends`-inherited ones.
`extendsInterfaces` rides the signature index's hash (a witness dispatch numbers its slot against the
interface's transitive requirement list), so incrementality does not bind this; what does is that the
compiler does not inherit associated-type BINDINGS at all:
widening the count without also inheriting the binding would accept an argument nothing then substitutes
(the function's header carries the argument in full).

⚠ **This case pins that the parentheses change the SENTENCE and not the VERDICT, so that inheriting bindings
turns it red and forces the decision rather than quietly widening.** The compiler does not inherit the
binding, so `interface Sub extends Base` — where `Base uses Element` — rejects `implements Sub with
(Integer)`, and the control below is the same program without the parentheses, reported by `ConformanceCheck`
as a wrong SIGNATURE.

<!-- test: error.surplus-parenthesized-argument-against-an-inherited-uses-name -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Base uses Element
	function get() returns Element
end 'Base'

interface Sub extends Base
	function extra() returns Integer
end 'Sub'

type Impl implements Sub with (Integer)
	let v as Integer

	function get() returns Integer
		return v
	end 'get'

	function extra() returns Integer
		return 1
	end 'extra'

	static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'
end 'Impl'

function main() returns ExitCode
	let i = Impl.create(42)
	return i.get()
end 'main'
```
```maxoncstderr
error E2066: specs/associated-types/error.surplus-parenthesized-argument-against-an-inherited-uses-name.maxon:13:31: interface 'Sub' declares 0 associated type(s), but this parenthesized 'with' clause binds 1
```


### …and the control: unparenthesized, the same program is a SIGNATURE error

The case above with two characters removed. It is what proves the parenthesized refusal is a different
rejection of a program already rejected, rather than a rejection of one otherwise accepted.

<!-- test: error.inherited-uses-name-unparenthesized-is-still-a-signature-error -->
<!-- skip: language difference: a 'with' on an interface that declares no 'uses' is an arity error (E2056) wherever it is written, where maxon ignores a bare argument beyond the interface's own associated types (docs/DIFFERENCES.md: a generic interface's associated types are bound as type arguments are) -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Base uses Element
	function get() returns Element
end 'Base'

interface Sub extends Base
	function extra() returns Integer
end 'Sub'

type Impl implements Sub with Integer
	let v as Integer

	function get() returns Integer
		return v
	end 'get'

	function extra() returns Integer
		return 1
	end 'extra'

	static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'
end 'Impl'

function main() returns ExitCode
	let i = Impl.create(42)
	return try i.get() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3016: specs/associated-types/error.inherited-uses-name-unparenthesized-is-still-a-signature-error.maxon:13:6: Partial interface implementation: type 'Impl' has 1 method(s) with wrong signature:
  - get() returns Integer (expected get() returns Element)
```


### An argument for an inherited `uses` name is an ARITY error, and the extending interface passes the name on

`Sub` declares no `uses`, so `with Integer` gives it an argument it has no parameter for: the count is judged
where the `with` is written (`E2056`), before any signature is compared, and the argument is never dropped.

<!-- test: error.an-argument-for-an-inherited-uses-name-is-an-arity-error -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Base uses Element
	function get() returns Element
end 'Base'

interface Sub extends Base
	function extra() returns Integer
end 'Sub'

type Impl implements Sub with Integer
	let v as Integer

	function get() returns Integer
		return v
	end 'get'

	function extra() returns Integer
		return 1
	end 'extra'
end 'Impl'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2056: <fragment>:12:22: generic type 'Sub' expects 0 type argument(s), but 1 were supplied
```

The interface that means to take the argument declares the parameter and passes it on, and implementing it implies
the parent at that argument: `Impl` meets a bound of `Base with Integer`.

<!-- test: an-interface-passes-its-uses-name-to-the-interface-it-extends -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Base uses Element
	function get() returns Element
end 'Base'

interface Sub uses Element extends Base with Element
	function extra() returns Integer
end 'Sub'

type Impl implements Sub with Integer
	let v as Integer

	function get() returns Integer
		return v
	end 'get'

	function extra() returns Integer
		return 1
	end 'extra'

	static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'
end 'Impl'

function fromBase(b T) uses T, E returns E where T implements Base with E
	return b.get()
end 'fromBase'

function main() returns ExitCode
	let i = Impl.create(41)
	return try (fromBase(i) + i.extra()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: associated-types.uses-name-shadowing-a-builtin -->
<!-- skip: language difference: a call through a value of a bare interface of a requirement that names one of its associated types is refused (E3120), since an agreed binding would be a search over conformers, whose answer would change when a module is added (docs/DIFFERENCES.md: Associated types held at an interface) -->
⭐⭐ **A `uses` PARAMETER IS AN IDENTIFIER, AND IDENTIFIERS CAN SPELL BUILTINS.** `float`, `bool` and
`int` are KEYWORDS a `uses` list cannot hold (E2010), but `ExitCode` and `String` are not — so
`interface Taker uses ExitCode` is a legal program in which `ExitCode` is a TYPE PARAMETER denoting
whatever each conformer binds, here `Integer`. A witness call's argument ABI must therefore ask
"is this an associated type?" BEFORE it asks "is this a builtin type name?".
**Asking the builtin table first reads the formal as the `u32` builtin and declares the argument a wasm
i32 against an i64 callee — x64 answers 31 and wasm traps `indirect call type mismatch`.**
The requirement stores a `uses` name as a type parameter, never as the builtin it spells. Returns `31`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses ExitCode
	function take(e ExitCode) returns Integer
end 'Taker'

type Runner implements Taker with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return base + e
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

function useIt(x Taker) returns Integer
	return x.take(11)
end 'useIt'

function main() returns ExitCode
	return useIt(Runner.create(20)) as ExitCode
end 'main'
```
```exitcode
31
```

<!-- test: associated-types.assoc-bound-to-exitcode-through-type-parameter -->
<!-- skip: language difference: a generic body is checked once, so a bound names the associated types of its interface (E2056 for a bare bound) and its body cannot pass a value of a concrete type to one, where maxon checks the body of each instance with the conformer's binding (docs/DIFFERENCES.md: a bound names its associated types) -->
An associated type bound to `ExitCode` — the one narrow (`u32`) type a Maxon signature can name — as a
requirement's PARAMETER, dispatched through a constrained type parameter. The formal's own spelling
(`Element`) says nothing about its width; `implements Taker with ExitCode` is what makes the argument a
wasm `i32`, so the call site has to resolve the BINDING to declare the same functype the impl does.
**Unresolved: `wasm trap: indirect call type mismatch`, x64 `31`.** Returns `31`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type Runner implements Taker with ExitCode
	let base as Integer

	function take(e ExitCode) returns Integer
		return base + (e as Integer)
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

type Box uses T where T implements Taker
	let item as T

	function run(c ExitCode) returns Integer
		return self.item.take(c)
	end 'run'

	static function create(item T) returns Self
		return Self{item: item}
	end 'create'
end 'Box'

typealias RunnerBox = Box with Runner

function main() returns ExitCode
	return RunnerBox.create(Runner.create(20)).run(11) as ExitCode
end 'main'
```
```exitcode
31
```

<!-- test: associated-types.assoc-bound-to-exitcode-through-existential -->
<!-- skip: language difference: a call through a value of a bare interface of a requirement that names one of its associated types is refused (E3120), since an agreed binding would be a search over conformers, whose answer would change when a module is added (docs/DIFFERENCES.md: Associated types held at an interface) -->
The EXISTENTIAL twin of the case above: one dispatch mechanism, two receiver kinds, and the binding has
to be resolved on both. **Unresolved: wasm traps, x64 `31`.** Returns `31`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type Runner implements Taker with ExitCode
	let base as Integer

	function take(e ExitCode) returns Integer
		return base + (e as Integer)
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

function useIt(t Taker, c ExitCode) returns Integer
	return t.take(c)
end 'useIt'

function main() returns ExitCode
	return useIt(Runner.create(20), c: 11) as ExitCode
end 'main'
```
```exitcode
31
```

<!-- test: associated-types.assoc-bound-to-float-takes-an-int-actual -->
<!-- skip: language difference: a generic body is checked once, so a bound names the associated types of its interface (E2056 for a bare bound) and its body cannot pass a value of a concrete type to one, where maxon checks the body of each instance with the conformer's binding (docs/DIFFERENCES.md: a bound names its associated types) -->
An associated type bound to `float`, given an INTEGER actual. The requirement spells `Element`, so the
parser's own float widening — which keys on a formal SPELLED `float` — cannot see that this argument
must become an f64; the lowering resolves the binding and widens there, through the same
`widenIntArgsToFloatParams` a function-value call uses. **Unwidened, note WHICH half is worse:
x64-windows compiles clean and answers `20` where the program computes `40` — a SILENT WRONG ANSWER,
the integer `20` handed to a callee that compares `e > 19.0` — while wasm traps.** Returns `40`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type Runner implements Taker with float
	let base as Integer

	function take(e Real) returns Integer
		return base + (20 if e > 19.0 else 0)
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

type Box uses T where T implements Taker
	let item as T

	function run() returns Integer
		return self.item.take(20)
	end 'run'

	static function create(item T) returns Self
		return Self{item: item}
	end 'create'
end 'Box'

typealias RunnerBox = Box with Runner

function main() returns ExitCode
	return RunnerBox.create(Runner.create(20)).run() as ExitCode
end 'main'

typealias Real = float(f64.min to f64.max)
```
```exitcode
40
```

<!-- test: associated-types.assoc-bound-to-float-returned-through-an-alias -->
An associated type bound to `float` in a RETURN position, implemented by a method declared `returns Real`:
the requirement is an unnamed slot and a named value decays into it, exactly as `take(e Real)` implements
`take(e Element)` above. Prints `1.5`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Real = float(-1000.0 to 1000.0)

interface Giver uses Element
	function give() returns Element
end 'Giver'

type Runner implements Giver with float
	let base as Integer

	function give() returns Real
		return 1.5
	end 'give'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

function main() returns ExitCode
	let r = Runner.create(1)
	print("{r.give()}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1.5
```

<!-- test: associated-types.assoc-bound-to-float-takes-a-float-actual -->
<!-- skip: language difference: a generic body is checked once, so a bound names the associated types of its interface (E2056 for a bare bound) and its body cannot pass a value of a concrete type to one, where maxon checks the body of each instance with the conformer's binding (docs/DIFFERENCES.md: a bound names its associated types) -->
The FALSE-REJECT CONTROL for the two refusals below, and for the widening above: an associated type
bound to `float` in a PARAMETER position, given a float actual, is a correct program and must keep
compiling. A rule that refused associated types in ABI positions outright would take this with it.
Returns `40`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type Runner implements Taker with float
	let base as Integer

	function take(e Real) returns Integer
		return base + (20 if e > 19.0 else 0)
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

type Box uses T where T implements Taker
	let item as T

	function run() returns Integer
		return self.item.take(20.0)
	end 'run'

	static function create(item T) returns Self
		return Self{item: item}
	end 'create'
end 'Box'

typealias RunnerBox = Box with Runner

function main() returns ExitCode
	return RunnerBox.create(Runner.create(20)).run() as ExitCode
end 'main'

typealias Real = float(f64.min to f64.max)
```
```exitcode
40
```

<!-- test: error.two-conformers-binding-one-associated-type-differently -->
<!-- skip: language difference: a call through a value of a bare interface of a requirement that names one of its associated types is refused (E3120) at the call, where maxon refuses the conformer's binding, since an agreed binding would be a search over conformers, whose answer would change when a module is added (docs/DIFFERENCES.md: Associated types held at an interface) -->
<!-- positions: moved -->
⭐⭐ **ONE ABI CLASS IS NOT AGREEMENT.** `Integer` and `Score` are different ranged aliases and the same
machine word, so a rule comparing the ABI CLASS would hold the two conformers to agree. They do not:
**with `t.take(5000)` at a call site both conformers reach, `A` answers 5000 and `B` RANGE-PANICS at run
time**, because `Score`'s `int(0 to 100)` is `B`'s declared parameter and the shared body is compiled
against `A`'s. Its sibling is worse — `String` beside `Integer`, also one ABI class, SEGFAULTS on x64
(exit 139) and silently answers 20 on wasm.
⇒ The line is "two conformers bind a dispatched associated type to different TYPES", not "to different
ABI classes". Under dictionary passing there is no per-conformer specialization at all: the body is
compiled ONCE, against one binding, and every other conformer reinterprets those bits. An ABI-class
rule is strictly inside where the wrong answers fall.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Score = int(0 to 100)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type A implements Taker with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return base + e
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'A'

type B implements Taker with Score
	let base as Integer

	function take(e Score) returns Integer
		return base + (e as Integer)
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'B'

function useIt(t Taker) returns Integer
	return t.take(5000)
end 'useIt'

function main() returns ExitCode
	return (useIt(A.create(0)) + useIt(B.create(0))) as ExitCode
end 'main'
```
```maxoncstderr
error E3119: specs/associated-types/error.two-conformers-binding-one-associated-type-differently.maxon:21:6: 'B' binds 'Taker's associated type 'Element' to 'Score', but 'A' binds it to 'Integer' — and 'Element' is written as a parameter or return type of a requirement this program DISPATCHES THROUGH A RECEIVER THAT DOES NOT SAY WHICH BINDING IT HOLDS. A witness dispatch is compiled ONCE for every conformer, with no per-conformer specialization, so the shared body would be compiled against one of those two types and hand the other conformer's impl bits it reads as something else. Declare that receiver at 'Taker with <binding>', which settles it for that dispatch; or bind the associated type to the same type in both conformances; or give the two conformers different interfaces
```

<!-- test: associated-types.two-conformers-binding-the-same-type-still-compile -->
<!-- skip: language difference: a call through a value of a bare interface of a requirement that names one of its associated types is refused (E3120), since an agreed binding would be a search over conformers, whose answer would change when a module is added (docs/DIFFERENCES.md: Associated types held at an interface) -->
The FALSE-REJECT CONTROL for E3119: TWO conformers binding one associated
type to the SAME type is exactly what the refusal above must NOT take with it, and it is the only
two-conformer shape a shared body can be compiled for. `(5 + 10) + (6 + 10)`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type A implements Taker with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return base + e
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'A'

type B implements Taker with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return base + e
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'B'

function useIt(t Taker) returns Integer
	return t.take(10)
end 'useIt'

function main() returns ExitCode
	return (useIt(A.create(5)) + useIt(B.create(6))) as ExitCode
end 'main'
```
```exitcode
31
```

<!-- test: a-conformer-binding-spelled-qualified-agrees-with-the-bare-declaration -->
<!-- skip: language difference: a call through a value of a bare interface of a requirement that names one of its associated types is refused (E3120), since an agreed binding would be a search over conformers, whose answer would change when a module is added (docs/DIFFERENCES.md: Associated types held at an interface) -->
The same agreement across two spellings. `A`, inside `alpha/`, binds `Element` to `Integer` bare; `B`, in
`beta/`, binds it to `alpha.Integer`. Both name `alpha/`'s one declaration, so the two conformers bind one
type and the dispatch in `useIt` is compiled for both. `(5 + 10) + (6 + 10)`.
```maxon
// --- file: alpha/ifc.maxon
export typealias Integer = int(i64.min to i64.max)

export interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

export type A implements Taker with Integer
	let base as Integer

	export function take(e Integer) returns Integer
		return base + e
	end 'take'

	export static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'A'

// --- file: beta/impl.maxon
export type B implements Taker with alpha.Integer
	let base as alpha.Integer

	export function take(e alpha.Integer) returns alpha.Integer
		return base + e
	end 'take'

	export static function create(base alpha.Integer) returns Self
		return Self{base: base}
	end 'create'
end 'B'

// --- file: main.maxon
function useIt(t Taker) returns Integer
	return t.take(10)
end 'useIt'

function main() returns ExitCode
	return (useIt(A.create(5)) + useIt(B.create(6))) as ExitCode
end 'main'
```
```exitcode
31
```

<!-- test: a-written-binding-spelled-qualified-matches-its-conformers -->
A use site's binding spelled through the declaring directory. `A`, inside `alpha/`, binds `Element` to
`Integer` bare; `main.maxon` writes the claim as `Taker with alpha.Integer`. Both name one declaration, so the
claim is the binding the conformer holds. `20 + 11`.
```maxon
// --- file: alpha/ifc.maxon
export typealias Integer = int(i64.min to i64.max)

export interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

export type A implements Taker with Integer
	let base as Integer

	export function take(e Integer) returns Integer
		return try base + e otherwise panic("out of range")
	end 'take'

	export static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'A'

// --- file: main.maxon
typealias IntTaker = alpha.Taker with alpha.Integer

function useIt(t IntTaker, c alpha.Integer) returns alpha.Integer
	return t.take(c)
end 'useIt'

function main() returns ExitCode
	return try useIt(alpha.A.create(20), c: 11) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

<!-- test: associated-types.conformers-disagree-but-nothing-dispatches -->
⭐⭐ **THE DISPATCH GATE, AND WITHOUT IT E3119 REFUSES A CORRECT PROGRAM.** Two conformers bind
`Element` to `float` and to `Integer` — the disagreement the case two above refuses — but every call
here is statically resolved, so no shared body is compiled against both and no witness table exists to
be wrong about. **This program builds and answers 51 correctly on both targets, and a rule keyed only
on "a requirement WRITES the name in an ABI position" would refuse it.** The compiler is whole-program,
so which interfaces are actually dispatched is knowable exactly, and the check reads it off the
`witnessDispatch` ops the parser emitted. `(0 + 20) + (11 + 20)`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type FloatRunner implements Taker with float
	let base as Integer

	function take(e Real) returns Integer
		return try base + (20 if e > 19.0 else 0) otherwise panic("out of range")
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'FloatRunner'

type IntRunner implements Taker with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return try base + e otherwise panic("out of range")
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'IntRunner'

function main() returns ExitCode
	return try (FloatRunner.create(0).take(20.0) + IntRunner.create(11).take(20)) as ExitCode otherwise panic("out of range")
end 'main'

typealias Real = float(f64.min to f64.max)
```
```exitcode
51
```

<!-- test: error.dispatched-associated-type-bound-to-a-string-beside-an-int -->
<!-- skip: language difference: a call through a value of a bare interface of a requirement that names one of its associated types is refused (E3120) at the call, where maxon refuses the conformer's binding, since an agreed binding would be a search over conformers, whose answer would change when a module is added (docs/DIFFERENCES.md: Associated types held at an interface) -->
⭐⭐ **E3119's STRING-BESIDE-INT FAILURE, PINNED BY A CASE RATHER THAN BY ITS OWN HEADER.** `String`
beside `Integer` is the pair the entry calls the worst of the three: both are one ABI class and one machine
word, so no width rule and no register-file rule can separate them, and the shared body compiled against
`Integer` hands `TextRunner.take` the literal `20` to read as a String pointer. **With the refusal lifted,
x64-windows: SEGFAULT, exit 139.** The refusal is the only thing between this program and that fault,
and this case is what catches the refusal being lifted.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type IntRunner implements Taker with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return base + e
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'IntRunner'

type TextRunner implements Taker with String
	let base as Integer

	function take(e String) returns Integer
		return base + (e.byteLength() as Integer)
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'TextRunner'

function useIt(t Taker) returns Integer
	return t.take(20)
end 'useIt'

function main() returns ExitCode
	return (useIt(IntRunner.create(0)) + useIt(TextRunner.create(11))) as ExitCode
end 'main'
```
```maxoncstderr
error E3119: specs/associated-types/error.dispatched-associated-type-bound-to-a-string-beside-an-int.maxon:20:6: 'TextRunner' binds 'Taker's associated type 'Element' to 'String', but 'IntRunner' binds it to 'Integer' — and 'Element' is written as a parameter or return type of a requirement this program DISPATCHES THROUGH A RECEIVER THAT DOES NOT SAY WHICH BINDING IT HOLDS. A witness dispatch is compiled ONCE for every conformer, with no per-conformer specialization, so the shared body would be compiled against one of those two types and hand the other conformer's impl bits it reads as something else. Declare that receiver at 'Taker with <binding>', which settles it for that dispatch; or bind the associated type to the same type in both conformances; or give the two conformers different interfaces
```

<!-- test: error.dispatched-associated-type-bound-to-a-float-beside-an-int -->
<!-- skip: language difference: a call through a value of a bare interface of a requirement that names one of its associated types is refused (E3120), since an agreed binding would be a search over conformers, whose answer would change when a module is added (docs/DIFFERENCES.md: Associated types held at an interface) -->
<!-- positions: moved -->
⭐⭐ **E3119's FLOAT-BESIDE-INT FAILURE, IN THE PLAIN SHAPE THE ENTRY DESCRIBES.** The `extends` projection case
is about the TRANSITIVE slot list; this is the direct disagreement. **With the refusal lifted, x64-windows:
the program compiles clean and answers 31 where it computes 51** — `FloatRunner.take` reads its `e` out of
xmm0 while the shared body, compiled against `Integer`, passes it in a general-purpose register. It is the
twin of `associated-types.conformers-disagree-but-nothing-dispatches` two cases up, differing in exactly the
fact that gates the rule: there every call is direct, here one is a dispatch.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type IntRunner implements Taker with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return base + e
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'IntRunner'

type FloatRunner implements Taker with float
	let base as Integer

	function take(e Real) returns Integer
		return base + (20 if e > 19.0 else 0)
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'FloatRunner'

function useIt(t Taker) returns Integer
	return t.take(20)
end 'useIt'

function main() returns ExitCode
	return (useIt(IntRunner.create(11)) + useIt(FloatRunner.create(0))) as ExitCode
end 'main'

typealias Real = float(f64.min to f64.max)
```
```maxoncstderr
error E3119: specs/associated-types/error.dispatched-associated-type-bound-to-a-float-beside-an-int.maxon:20:6: 'FloatRunner' binds 'Taker's associated type 'Element' to 'float', but 'IntRunner' binds it to 'Integer' — and 'Element' is written as a parameter or return type of a requirement this program DISPATCHES THROUGH A RECEIVER THAT DOES NOT SAY WHICH BINDING IT HOLDS. A witness dispatch is compiled ONCE for every conformer, with no per-conformer specialization, so the shared body would be compiled against one of those two types and hand the other conformer's impl bits it reads as something else. Declare that receiver at 'Taker with <binding>', which settles it for that dispatch; or bind the associated type to the same type in both conformances; or give the two conformers different interfaces
```

<!-- test: associated-types.disagreement-in-a-requirement-no-dispatch-reaches -->
⭐⭐ **THE GATE IS THE DISPATCHED SLOT, NOT THE DISPATCHED INTERFACE NAME.** `Tally` declares two
requirements: `take`, which writes `Element` in a parameter, and `label`, which writes nothing associated.
The only dispatch in the program jumps through `label`. There is therefore no shared body compiled against
either binding of `Element` — the two `take`s are reached by DIRECT calls, each against its own conformer's
declared parameter type — and the E3119 hazard has no site to occur at. Read off the interface NAME the rule
would refuse this program anyway, for a requirement no witness call reaches. **It runs and answers 51**
(`20 + 11 + 20`). Both consumers of the whole-program fold are keyed on `(interfaceDeclIndex, methodIndex)` —
`LowerMaxonToStd.witnessFormalType` resolves the formals of the requirement a `witnessCall` names, and the
parser types that same requirement's result — so a slot nothing dispatches has no consumer to be wrong.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Score = int(0 to 100)

interface Tally uses Element
	function take(e Element) returns Integer
	function label() returns Integer
end 'Tally'

type Wide implements Tally with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return try base + e otherwise panic("out of range")
	end 'take'

	function label() returns Integer
		return base
	end 'label'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Wide'

type Narrow implements Tally with Score
	let base as Integer

	function take(e Score) returns Integer
		return try base + (e as Integer) otherwise panic("out of range")
	end 'take'

	function label() returns Integer
		return base
	end 'label'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Narrow'

function useIt(t Tally) returns Integer
	return t.label()
end 'useIt'

function main() returns ExitCode
	return try (useIt(Wide.create(20)) + useIt(Narrow.create(11)) + Wide.create(0).take(20)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
51
```

<!-- test: error.associated-return-bound-to-a-managed-type -->
<!-- skip: language difference: a call through a value of a bare interface of a requirement that names one of its associated types is refused (E3120) at the call, where maxon refuses the conformer's binding, since an agreed binding would be a search over conformers, whose answer would change when a module is added (docs/DIFFERENCES.md: Associated types held at an interface) -->
⭐⭐ **"MACHINE WORD" IS THE WRONG PREDICATE FOR E3120, AND WHAT IT LETS THROUGH LEAKS.** A `String`
binding IS a machine word — a pointer — so a machine-word rule admits it. The parser types
`m.make()` off the requirement, whose return is the associated type `Element`, as `int`, so nothing takes
OWNERSHIP of the returned refcounted value and nothing releases it.
**Admitted, `with String` and `with Point` both run to completion and exit 101 — the leak gate — on
x64-windows AND wasm32-wasi. The same interface with the return SPELLED `String` instead of associated
is clean, which attributes the leak exactly to the associated-return path.**
⇒ The conjunct is an UNMANAGED machine word, and what "managed" means is
`ProgramSignatures.declaredNameIsManaged` — the same answer a struct field's drop routing takes.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Maker uses Element
	function make() returns Element
end 'Maker'

type Runner implements Maker with String
	let base as String

	function make() returns String
		return base
	end 'make'

	static function create(base String) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

function useIt(m Maker) returns Integer
	return m.make() + 11
end 'useIt'

function main() returns ExitCode
	return useIt(Runner.create("hello")) as ExitCode
end 'main'
```
```maxoncstderr
error E3120: specs/associated-types/error.associated-return-bound-to-a-managed-type.maxon:8:6: 'Runner' binds 'Maker's associated type 'Element' to 'String', and 'Element' is the RETURN type of one of 'Maker's requirements. A dispatch's result type flows on into the code around it — which instruction the arithmetic picks, and whether the value is OWNED and released — and no dispatch through it holds a receiver that says which binding it is, so that is chosen while the interface is still only a NAME. Declare such a receiver at 'Maker with <binding>', which settles the result type at the site; or bind it to an `int`, a ranged typealias or a payload-free enum; or take the value as a PARAMETER instead, where the binding IS resolved
```

<!-- test: associated-types.assoc-return-bound-to-a-machine-word-still-compiles -->
<!-- skip: language difference: a call through a value of a bare interface of a requirement that names one of its associated types is refused (E3120), since an agreed binding would be a search over conformers, whose answer would change when a module is added (docs/DIFFERENCES.md: Associated types held at an interface) -->
The FALSE-REJECT CONTROL for E3120: an associated type in a RETURN position bound to a ranged alias is
a machine word, so the front end's `named` reading of `Element` and the impl's own return agree, and
the program compiles and answers correctly. Refusing associated returns outright would take this with
it. `20 + 11`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Maker uses Element
	function make() returns Element
end 'Maker'

type Runner implements Maker with Integer
	let base as Integer

	function make() returns Integer
		return base
	end 'make'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

function useIt(m Maker) returns Integer
	return m.make() + 11
end 'useIt'

function main() returns ExitCode
	return useIt(Runner.create(20)) as ExitCode
end 'main'
```
```exitcode
31
```

<!-- test: error.extends-projected-associated-type-disagreement -->
<!-- skip: language difference: a call through a value of a bare interface of a requirement that names one of its associated types is refused (E3120), since an agreed binding would be a search over conformers, whose answer would change when a module is added (docs/DIFFERENCES.md: Associated types held at an interface) -->
<!-- positions: moved -->
⭐⭐ **E3119 MUST NOT BE ESCAPABLE THROUGH `extends`, AND THE ESCAPE IS A SILENT WRONG ANSWER.** `Base` declares
`take(e Element)`; `Derived extends Base` redeclares `uses Element`; two conformers of `Derived` bind it
to `Integer` and to `float`; the dispatch goes through a `Derived` existential.
A check that scans only `Derived`'s OWN requirements (which write nothing), with a lowering that resolves
the formal against the DECLARING interface `Base` — which no conformance names (`implements Base with X`
is unconstructible, E3016), so it answers "nothing conforms" and falls back to the machine word for every
inherited requirement — **compiles clean and answers `31` on x64-windows where the program computes `51`,
while wasm traps.**
⇒ Both use the TRANSITIVE list a witness table actually holds (`interfaceWitnessSlots`) and key on
the DISPATCHED interface. The same disagreement declared on the CHILD fires by its own requirements.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Base uses Element
	function take(e Element) returns Integer
end 'Base'

interface Derived extends Base uses Element
	function extra() returns Integer
end 'Derived'

type A implements Derived with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return base + e
	end 'take'

	function extra() returns Integer
		return 1
	end 'extra'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'A'

type B implements Derived with float
	let base as Integer

	function take(e Real) returns Integer
		return base + (20 if e > 19.0 else 0)
	end 'take'

	function extra() returns Integer
		return 2
	end 'extra'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'B'

function useIt(t Derived) returns Integer
	return t.take(20) + t.extra()
end 'useIt'

function main() returns ExitCode
	return (useIt(A.create(10)) + useIt(B.create(9))) as ExitCode
end 'main'

typealias Real = float(f64.min to f64.max)
```
```maxoncstderr
error E3119: specs/associated-types/error.extends-projected-associated-type-disagreement.maxon:28:6: 'B' binds 'Derived's associated type 'Element' to 'float', but 'A' binds it to 'Integer' — and 'Element' is written as a parameter or return type of a requirement this program DISPATCHES THROUGH A RECEIVER THAT DOES NOT SAY WHICH BINDING IT HOLDS. A witness dispatch is compiled ONCE for every conformer, with no per-conformer specialization, so the shared body would be compiled against one of those two types and hand the other conformer's impl bits it reads as something else. Declare that receiver at 'Derived with <binding>', which settles it for that dispatch; or bind the associated type to the same type in both conformances; or give the two conformers different interfaces
```

<!-- test: associated-types.extends-projected-associated-type-single-conformer -->
<!-- skip: language difference: a call through a value of a bare interface of a requirement that names one of its associated types is refused (E3120), since an agreed binding would be a search over conformers, whose answer would change when a module is added (docs/DIFFERENCES.md: Associated types held at an interface) -->
The FALSE-REJECT CONTROL for the case above. ONE conformer, binding `Derived`'s `Element` to `float`,
with `Base`'s `take` projected in through `extends`.
**The control compiles and answers 31. Resolving the formal against the DECLARING interface instead finds
no conformance and falls back to the machine word while the impl declares an f64, and PANICS the x64
emitter — `a register-to-register move from xmm0 to rdx crosses register files`, with no source
position.** Resolving against the DISPATCHED interface
is what makes the single-conformer case right and the two-conformer case refusable. `(0 + 20) + 11`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Base uses Element
	function take(e Element) returns Integer
end 'Base'

interface Derived extends Base uses Element
	function extra() returns Integer
end 'Derived'

type FloatRunner implements Derived with float
	let base as Integer

	function take(e Real) returns Integer
		return self.base + (20 if e > 19.0 else 0)
	end 'take'

	function extra() returns Integer
		return 11
	end 'extra'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'FloatRunner'

function useIt(t Derived) returns Integer
	return t.take(20.0) + t.extra()
end 'useIt'

function main() returns ExitCode
	return useIt(FloatRunner.create(0)) as ExitCode
end 'main'

typealias Real = float(f64.min to f64.max)
```
```exitcode
31
```

<!-- test: an-inherited-requirement-returns-the-bound-type-through-the-derived-interface -->
<!-- skip: language difference: a call through a value of a bare interface of a requirement that names one of its associated types is refused (E3120), since an agreed binding would be a search over conformers, whose answer would change when a module is added (docs/DIFFERENCES.md: Associated types held at an interface) -->
A base interface's requirement that returns its associated type, called through the derived interface, returns the conformer's binding.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Source uses Item
	function take(item Item) returns Item
end 'Source'

interface Sink extends Source uses Item
	function extra() returns Integer
end 'Sink'

type Keeper implements Sink with Integer
	let base as Integer

	function take(item Integer) returns Integer
		return self.base + item
	end 'take'

	function extra() returns Integer
		return 1
	end 'extra'

	static function create() returns Self
		return Self{base: 0}
	end 'create'
end 'Keeper'

function useIt(t Sink) returns Integer
	return t.take(50) + t.extra()
end 'useIt'

function main() returns ExitCode
	if useIt(Keeper.create()) == 51 'taken'
		return 0
	end 'taken'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: an-inherited-requirement-result-is-not-a-same-named-file-alias -->
<!-- skip: language difference: a call through a value of a bare interface of a requirement that names one of its associated types is refused (E3120), since an agreed binding would be a search over conformers, whose answer would change when a module is added (docs/DIFFERENCES.md: Associated types held at an interface) -->
The same call beside a file-scope alias that shares the associated type's name: the result is still the binding.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Item = int(0 to 3)

interface Source uses Item
	function take(item Item) returns Item
end 'Source'

interface Sink extends Source uses Item
	function extra() returns Integer
end 'Sink'

type Keeper implements Sink with Integer
	let base as Integer

	function take(item Integer) returns Integer
		return self.base + item
	end 'take'

	function extra() returns Integer
		return 1
	end 'extra'

	static function create() returns Self
		return Self{base: 0}
	end 'create'
end 'Keeper'

function useIt(t Sink) returns Integer
	return t.take(50) + t.extra()
end 'useIt'

function small() returns bool
	let one = 1 as Item
	return one == 1
end 'small'

function main() returns ExitCode
	if useIt(Keeper.create()) == 51 and small() 'taken'
		return 0
	end 'taken'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: a-base-interfaces-associated-type-through-a-derived-interface-that-does-not-redeclare-it -->
<!-- skip: language difference: a call through a value of a bare interface of a requirement that names one of its associated types is refused (E3120), since an agreed binding would be a search over conformers, whose answer would change when a module is added (docs/DIFFERENCES.md: Associated types held at an interface) -->
A derived interface that declares no `uses` of its own still returns the binding of its base's associated type, beside a file-scope alias of the same name.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Item = int(0 to 3)

interface Source uses Item
	function take(item Item) returns Item
end 'Source'

interface Sink extends Source
	function extra() returns Integer
end 'Sink'

type Keeper implements Source with Integer, Sink
	let base as Integer

	function take(item Integer) returns Integer
		return self.base + item
	end 'take'

	function extra() returns Integer
		return 1
	end 'extra'

	static function create() returns Self
		return Self{base: 0}
	end 'create'
end 'Keeper'

function useIt(t Sink) returns Integer
	return t.take(50) + t.extra()
end 'useIt'

function small() returns bool
	let one = 1 as Item
	return one == 1
end 'small'

function main() returns ExitCode
	if useIt(Keeper.create()) == 51 and small() 'taken'
		return 0
	end 'taken'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: a-constraint-bound-result-crosses-from-the-owner-types-file -->
A `where` constraint's binding names the alias of the file that declares the constrained type, not a same-named alias of another file.
```maxon
// --- file: a.maxon
typealias Level = int(0 to 100)

interface Cursor uses Element
	function current() returns Element
end 'Cursor'

type Gauge implements Cursor with Level
	var v as Level

	static function create() returns Self
		return Self{v: 90}
	end 'create'

	function current() returns Level
		return self.v
	end 'current'
end 'Gauge'

type W uses S where S implements Cursor with Level
	var s as S

	static function create(s S) returns Self where S implements Copyable
		return Self{s: s.clone()}
	end 'create'

	function read() returns Level
		return self.s.current()
	end 'read'
end 'W'

typealias GaugeW = W with Gauge

function main() returns ExitCode
	let w = GaugeW.create(Gauge.create())
	if z.smallOk() 'ok'
		return w.read()
	end 'ok'
	return 1
end 'main'

// --- file: z/z.maxon
typealias Level = int(0 to 3)

export function smallOk() returns bool
	let low = 1 as Level
	return low == 1
end 'smallOk'
```
```exitcode
90
```

<!-- test: error.unneeded.a-constraint-bound-float-result-cast-to-its-own-alias -->
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (docs/DIFFERENCES.md: It checks only the rules that the generated code depends on) -->
<!-- positions: moved -->
A value the constraint's binding already types as `Percent` gains nothing from a cast to `Percent`.
```maxon
// --- file: a.maxon
typealias Percent = float(0.0 to 100.0)

interface Cursor uses Element
	function current() returns Element
end 'Cursor'

type Gauge implements Cursor with Percent
	var v as Percent

	static function create() returns Self
		return Self{v: 90.0}
	end 'create'

	function current() returns Percent
		return self.v
	end 'current'
end 'Gauge'

type W uses S where S implements Cursor with Percent
	var s as S

	static function create(s S) returns Self
		return Self{s: s}
	end 'create'

	function read() returns Percent
		let p = self.s.current() as Percent
		return p
	end 'read'
end 'W'

typealias GaugeW = W with Gauge

function main() returns ExitCode
	let w = GaugeW.create(Gauge.create())
	if smallOk() 'ok'
		return trunc(w.read())
	end 'ok'
	return 1
end 'main'

// --- file: z/z.maxon
typealias Percent = float(0.0 to 1.0)

export function smallOk() returns bool
	let low = 0.5 as Percent
	return low < 1.0
end 'smallOk'
```
```maxoncstderr
error E3010: <fragment>:29:28: unneeded cast: 'Percent' already fits in 'Percent'
```

<!-- test: an-instance-bound-result-reads-its-alias-where-the-instance-is-written -->
An interface instance's result is typed by the alias its binding names in the file that writes the instance, not by a same-named alias of the interface's file.
```maxon
// --- file: a/a.maxon
typealias Level = int(0 to 100)

export interface Cursor uses Element
	function current() returns Element
end 'Cursor'

export function wideOk() returns bool
	let top = 100 as Level
	return top == 100
end 'wideOk'

// --- file: z.maxon
typealias Level = int(0 to 3)

type Tick implements a.Cursor with Level
	var v as Level

	static function create() returns Self
		return Self{v: 2}
	end 'create'

	function current() returns Level
		return self.v
	end 'current'
end 'Tick'

typealias LevelCursor = a.Cursor with Level

function read(c LevelCursor) returns Level
	return try c.current() + (1 as Level) otherwise panic("out of range")
end 'read'

function main() returns ExitCode
	if a.wideOk() 'ok'
		return read(Tick.create())
	end 'ok'
	return 0
end 'main'
```
```exitcode
3
```

<!-- test: error.an-exported-conformance-with-a-file-private-alias-is-refused -->
An interface instance written in the interface's file names that file's unmarked `Level`. `Tick` binds the interface's `Element` to it in its `implements` clause and `LevelCursor` is the alias of the instance, and neither may be exported over an unmarked alias, so a file with its own `Level` can never call through them.
```maxon
// --- file: a/a.maxon
typealias Level = int(0 to 100)

export interface Cursor uses Element
	function current() returns Element
end 'Cursor'

export type Tick implements Cursor with Level
	var v as Level

	export static function create() returns Self
		return Self{v: 50}
	end 'create'

	function current() returns Level
		return self.v
	end 'current'
end 'Tick'

export typealias LevelCursor = Cursor with Level

// --- file: z.maxon
typealias Level = int(0 to 3)

function isHalf(c a.LevelCursor) returns bool
	return c.current() == 50
end 'isHalf'

function main() returns ExitCode
	let small = 2 as Level
	if isHalf(a.Tick.create()) and small == 2 'half'
		return 7
	end 'half'
	return 1
end 'main'
```
```maxoncstderr
error E3167: a/<fragment>:9:13: exported type 'a.Tick' names unexported typealias 'Level' in its implements clause
error E3167: a/<fragment>:21:18: exported typealias 'a.LevelCursor' names unexported typealias 'Level' in its target
```

<!-- test: error.associated-return-bound-to-a-generic-instance -->
<!-- skip: language difference: a call through a value of a bare interface of a requirement that names one of its associated types is refused (E3120) at the call, where maxon refuses the conformer's binding, since an agreed binding would be a search over conformers, whose answer would change when a module is added (docs/DIFFERENCES.md: Associated types held at an interface) -->
⭐⭐ **E3120 MUST NOT ADMIT A GENERIC INSTANCE, OR THE PROGRAM LEAKS.** A `Box with Integer` IS a machine
word — a pointer — and it is managed. A generic-instance binding is asked about by the compiler's own
CANONICAL name (`Box_Integer`), while `genericAliases` is keyed by the ALIAS (`IntBox`) — so
`declaredNameIsManaged` has to answer for canonical instance names; a `declaredFormOf` that matched no
registry would fall through its `otherwise return false`, and **`with IntBox` and `with IntArr` (an
`Array with Integer`) would both run to completion and exit 101, the leak gate, on x64 and wasm alike.**
Nor is an undeclared name safe here on the grounds that E3011 would fire — `Box_Integer` is the compiler's
own spelling of a declared type and no diagnostic fires on it.

⚠ **A DIAGNOSTIC NAMES A TYPE THE WAY THE AUTHOR WROTE IT.** The canonical mint is the right key for the
ownership question above and is not a type name: the author wrote `IntBox`, and no source line in this
program holds the other spelling. Every message in `ConformanceCheck` that prints a conformance's recorded
binding goes through
`displaySpellingOfDeclaredName`, the name-keyed twin of `instanceDisplayName`.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	let v as T

	static function create(v T) returns Self
		return Self{v: v}
	end 'create'
end 'Box'

typealias IntBox = Box with Integer

interface Maker uses Element
	function make() returns Element
end 'Maker'

type Runner implements Maker with IntBox
	let base as IntBox

	function make() returns IntBox
		return self.base
	end 'make'

	static function create(base IntBox) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

function useIt(m Maker) returns Integer
	return m.make() + 11
end 'useIt'

function main() returns ExitCode
	return useIt(Runner.create(IntBox.create(20))) as ExitCode
end 'main'
```
```maxoncstderr
error E3120: specs/associated-types/error.associated-return-bound-to-a-generic-instance.maxon:18:6: 'Runner' binds 'Maker's associated type 'Element' to 'IntBox', and 'Element' is the RETURN type of one of 'Maker's requirements. A dispatch's result type flows on into the code around it — which instruction the arithmetic picks, and whether the value is OWNED and released — and no dispatch through it holds a receiver that says which binding it is, so that is chosen while the interface is still only a NAME. Declare such a receiver at 'Maker with <binding>', which settles the result type at the site; or bind it to an `int`, a ranged typealias or a payload-free enum; or take the value as a PARAMETER instead, where the binding IS resolved
```

<!-- test: error.associated-type-bound-to-an-interface -->
<!-- skip: language difference: a call through a value of a bare interface of a requirement that names one of its associated types is refused (E3120) at the call, where maxon refuses the conformer's binding, since an agreed binding would be a search over conformers, whose answer would change when a module is added (docs/DIFFERENCES.md: Associated types held at an interface) -->
⭐⭐ **AN ASSOCIATED TYPE BOUND TO AN INTERFACE NAME SEGFAULTS.** A value held at an interface is a
two-word fat pointer `(value, witness)`, and a witness call carries ONE machine word per argument — so
the second word is dropped and the impl reads a witness that was never passed: exit 139 on x64-windows,
and a trap on wasm. The width question must not be read off the OWNERSHIP door:
`declaredNameIsManaged`'s `interfaceType` arm answers `false`, which is true (an existential owns no
record) and is not the question.
⚠ Refused wherever the associated type reaches the calling convention, PARAMETER as well as return —
this case's `Element` is a parameter, which a return-only rule cannot see.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
end 'Shape'

type Sq implements Shape
	let s as Integer

	function area() returns Integer
		return self.s
	end 'area'

	static function create(s Integer) returns Self
		return Self{s: s}
	end 'create'
end 'Sq'

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type Runner implements Taker with Shape
	let base as Integer

	function take(e Shape) returns Integer
		return self.base + e.area()
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

function useIt(t Taker) returns Integer
	return t.take(Sq.create(11))
end 'useIt'

function main() returns ExitCode
	return useIt(Runner.create(20)) as ExitCode
end 'main'
```
```maxoncstderr
error E3120: specs/associated-types/error.associated-type-bound-to-an-interface.maxon:24:6: 'Runner' binds 'Taker's associated type 'Element' to the interface type 'Shape', and 'Element' reaches the calling convention of a requirement this program DISPATCHES through a receiver that does not say which binding it holds — a value held at an interface type is a two-word fat pointer `(value, witness)`, and a witness call carries one machine word per argument and one per result — so the second word is dropped and the impl reads a witness that was never passed. Bind the associated type to a concrete type
```

### ⭐⭐ A PARAMETERIZED EXISTENTIAL CARRIES ITS ARGUMENTS INTO THE SIGNATURE, AND THE WIDENING DISCHARGES THE CLAIM

`ProgramSignatures.instanceDenotedType` collapses `Base with Args` to a bare `interfaceRef(Base)`, so the
arguments a use site wrote do not exist on the type. E3125's WHOLE-PROGRAM comparison against the one
binding the conformances settled is exactly right while the written argument is a CONCRETE type, and it is
wrong when the argument is the enclosing generic's own TYPE PARAMETER: `typealias TakerOfT = Taker with T`
inside `type Box uses T` states nothing about the program, it states something about each INSTANTIATION,
and comparing `T` against `Integer` would refuse a correct program.

So the arguments ride the SIGNATURE (`FuncSignature.paramExistentialSites` / `returnExistentialSite`),
are substituted through the call's own instance, and the claim is discharged where a concrete value
actually becomes an existential — the WIDENING, which is the one door both positions already share
(`SemanticCheck.existentialWideningVerdict`). E3125 keeps every concrete claim; only an OPAQUE one is
deferred to that door.

⚠ **A CLAIM THAT CANNOT BE RESOLVED IS REFUSED, NOT ADMITTED.** A `return` position is checked in the
DECLARATION view, where the enclosing generic's parameter is still opaque and there is no instance to
substitute it through — so an opaque claim there has no answer and E3127 says so, exactly as E3120 refuses
an associated RETURN whose binding the parser cannot resolve and points at the parameter position instead.

<!-- test: associated-types.existential-parameter-bound-to-the-enclosing-generics-own-parameter -->
⭐⭐ **THE CASE A WHOLE-PROGRAM E3125 WOULD REFUSE, AND THE PROGRAM COMPUTES.** A shared generic body binds an
existential's associated position to its OWN type parameter and dispatches through it. `Box with Integer`
makes the claim `Taker with Integer`, which is what `Runner` binds — so the widening is sound and the dispatch
is the ordinary one. **Compared whole-program: `E3125 … binds its associated type 'Element' to 'T', but
'Runner' binds it to 'Integer'`.** Returns `31`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type Runner implements Taker with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return try base + e otherwise panic("out of range")
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

type Box uses T
	export typealias TakerOfT = Taker with T
	let seed as Integer

	function run(t TakerOfT, c T) returns Integer
		return try t.take(c) + self.seed otherwise panic("out of range")
	end 'run'

	static function create(seed Integer) returns Self
		return Self{seed: seed}
	end 'create'
end 'Box'

typealias IntBox = Box with Integer

function main() returns ExitCode
	return try IntBox.create(0).run(Runner.create(20), c: 11) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

<!-- test: error.existential-parameter-claim-disagrees-with-the-widened-conformer -->
<!-- positions: moved -->
⭐⭐ **THE SAFETY CONDITION THE DEFERRAL OWES, AND WITHOUT IT THE PROGRAM IS E3119's FIRST RECORDED FAILURE
ONE INDIRECTION LATER.** The same shared body, instantiated at `String`: the site's claim is
`Taker with String` and the value widened into it is a `Runner`, which binds `Element` to `Integer`. Under
the per-site rule the conformances do not settle the question, so the WIDENING is the only place the two
bindings meet, and it refuses. Nothing here is a whole-program disagreement — there is exactly one
conformer — so neither E3119 nor E3125 can see it.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
	function label() returns Integer
end 'Taker'

type Runner implements Taker with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return try base + e otherwise panic("out of range")
	end 'take'

	function label() returns Integer
		return base
	end 'label'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

type Box uses T
	export typealias TakerOfT = Taker with T
	let seed as Integer

	function run(t TakerOfT) returns Integer
		return try t.label() + self.seed otherwise panic("out of range")
	end 'run'

	static function create(seed Integer) returns Self
		return Self{seed: seed}
	end 'create'
end 'Box'

typealias StrBox = Box with String

function main() returns ExitCode
	return StrBox.create(0).run(Runner.create(20)) as ExitCode
end 'main'
```
```maxoncstderr
error E3127: specs/associated-types/error.existential-parameter-claim-disagrees-with-the-widened-conformer.maxon:42:26: cannot widen 'Runner' into 't', which is declared at the existential type 'Taker' with its associated type 'Element' bound to 'String' — 'Runner' binds 'Element' to 'Integer'. A dispatch through this value is emitted against the binding the site claims and would reach an impl written for the other one. Write the binding the conformer declares, or widen a conformer that binds 'Element' to 'String'
```

<!-- test: associated-types.existential-parameter-with-a-concrete-claim-still-runs -->
The FALSE-REJECT CONTROL for the new door in its ordinary shape: a CONCRETE claim that restates what the
one conformer binds is what E3125 has always admitted, and the widening check must agree with it rather
than acquire an opinion of its own. Returns `31`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type Runner implements Taker with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return try base + e otherwise panic("out of range")
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

typealias IntTaker = Taker with Integer

function useIt(t IntTaker, c Integer) returns Integer
	return t.take(c)
end 'useIt'

function main() returns ExitCode
	return try useIt(Runner.create(20), c: 11) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

<!-- test: error.existential-return-claim-cannot-be-resolved-in-the-declaration-view -->
<!-- positions: moved -->
⭐ **THE HOLE THE DEFERRAL WOULD OTHERWISE OPEN, CLOSED WHERE IT OPENS.** A `return` widens too, and it is
checked once against the shared body's DECLARATION view — where `T` is still opaque and no call instance
exists to substitute it through. Admitting the claim there would let a `Box with String` hand back a
`Runner` that binds `Integer`, which is the previous case with no site left to report it at. Refused, and
the sentence names the position that CAN be resolved.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
	function label() returns Integer
end 'Taker'

type Runner implements Taker with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return try base + e otherwise panic("out of range")
	end 'take'

	function label() returns Integer
		return base
	end 'label'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

type Box uses T
	export typealias TakerOfT = Taker with T
	let seed as Integer

	function make() returns TakerOfT
		return Runner.create(20 + self.seed)
	end 'make'

	static function create(seed Integer) returns Self
		return Self{seed: seed}
	end 'create'
end 'Box'

typealias IntBox = Box with Integer

function main() returns ExitCode
	return try IntBox.create(0).make().label() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3127: specs/associated-types/error.existential-return-claim-cannot-be-resolved-in-the-declaration-view.maxon:31:3: cannot return a value from 'Box.make', which is declared to return the existential type 'Taker' with its associated type 'Element' bound to 'T' — 'T' is a type parameter of the declaring type, and a `return` is checked once against the shared body, where no instantiation has fixed it. Write the binding the conformers declare, or take the value as a PARAMETER instead, where the call's own instance resolves it
```

<!-- test: associated-types.existential-field-at-an-opaque-claim-is-filled-through-a-checked-parameter -->
⭐ **THE FIELD POSITION, WHICH IS THE THIRD PLACE A VALUE BECOMES AN EXISTENTIAL.** The deferral admits
`Taker with T` as a FIELD type as well as a parameter one, and a store into such a field is a widening site of
its own. This is the route that restates a settled claim: the field is filled from a PARAMETER declared at the
same `TakerOfT`, whose claim the widening check already discharged at the call — through a STATIC constructor
rather than an instance method, a different subject for `callInstanceSubject` to resolve the instantiation
from, and the one `stdlib` shapes are built out of. Returns `31`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
	function label() returns Integer
end 'Taker'

type Runner implements Taker with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return try base + e otherwise panic("out of range")
	end 'take'

	function label() returns Integer
		return base
	end 'label'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

type Box uses T
	typealias TakerOfT = Taker with T
	let t as TakerOfT

	function run() returns Integer
		return self.t.label()
	end 'run'

	static function create(consumes t TakerOfT) returns Self
		return Self{t: t}
	end 'create'
end 'Box'

typealias IntBox = Box with Integer

function main() returns ExitCode
	return try IntBox.create(Runner.create(31)).run() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

<!-- test: error.existential-field-at-an-opaque-claim-cannot-be-filled-inside-the-shared-body -->
<!-- positions: moved -->
⭐⭐ **THE THIRD DISCHARGE OF THE DEFERRAL: A DIRECT STORE INTO THE FIELD IS A WIDENING SITE, CHECKED BY
E3127.** The same field, filled by a struct literal inside the shared body with a concrete `Runner`. The E3125
deferral rests on every widening position discharging a claim it defers, and a field store is the third such
position beside a call argument and a `return`. Inside the shared body nothing fixes `T` — the record is the
body's own `Self{…}`, not a concrete instance — so, exactly as a `return` there is, the store is refused rather
than admitted for a `Box with String` whose `Runner` binds `Element` to `Integer`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
	function label() returns Integer
end 'Taker'

type Runner implements Taker with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return try base + e otherwise panic("out of range")
	end 'take'

	function label() returns Integer
		return base
	end 'label'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

type Box uses T
	typealias TakerOfT = Taker with T
	let t as TakerOfT

	function run() returns Integer
		return self.t.label()
	end 'run'

	static function make() returns Self
		return Self{t: Runner.create(31)}
	end 'make'
end 'Box'

typealias StrBox = Box with String

function main() returns ExitCode
	return try StrBox.make().run() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3127: <fragment>:35:10: cannot widen 'Runner' into the field 'Box.t', which is declared at the existential type 'Taker' with its associated type 'Element' bound to 'T' — 'T' is a type parameter this store fixes to nothing, so what 'Runner' would have to bind 'Element' to is not known here. Store through a concrete instance of the declaring type, or write the binding the conformers declare
```

<!-- test: associated-types.existential-field-at-an-opaque-claim-is-filled-directly-through-a-concrete-instance -->
⭐⭐ **THE POSITIVE TWIN: A STORE THROUGH A CONCRETE INSTANCE FIXES `T`, SO THE CLAIM IS SETTLED AND THE STORE
IS LEGAL.** `box` is a `Box with Integer`, so `box.t`'s `Taker with T` is `Taker with Integer` at this store,
and a `Runner` binds exactly that. The store replaces the conformer the constructor put there, and the dispatch
through `take` reaches the new one with an `Integer` argument. Returns `31`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type Runner implements Taker with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return try base + e otherwise panic("out of range")
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

type Box uses T
	typealias TakerOfT = Taker with T
	export var t as TakerOfT

	static function create(consumes t TakerOfT) returns Self
		return Self{t: t}
	end 'create'
end 'Box'

typealias IntBox = Box with Integer

function main() returns ExitCode
	var box = IntBox.create(Runner.create(1))
	box.t = Runner.create(21)
	return try box.t.take(10) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

<!-- test: error.existential-field-store-through-a-concrete-instance-disagrees-with-the-claim -->
<!-- positions: moved -->
⭐ **AND THROUGH A CONCRETE INSTANCE THE CLAIM CAN DISAGREE.** `box` is a `Box with String`, so the store's
`Taker with T` is `Taker with String`, and `Runner` binds `Element` to `Integer`: the argument position's
refusal, naming the field.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type Runner implements Taker with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return try base + e otherwise panic("out of range")
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

type Reader implements Taker with String
	function take(e String) returns Integer
		return e.count() as Integer
	end 'take'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Reader'

type Box uses T
	typealias TakerOfT = Taker with T
	export var t as TakerOfT

	static function create(consumes t TakerOfT) returns Self
		return Self{t: t}
	end 'create'
end 'Box'

typealias StrBox = Box with String

function main() returns ExitCode
	var box = StrBox.create(Reader.create())
	box.t = Runner.create(21)
	return 0
end 'main'
```
```maxoncstderr
error E3127: <fragment>:44:2: cannot widen 'Runner' into the field 'Box.t', which is declared at the existential type 'Taker' with its associated type 'Element' bound to 'String' — 'Runner' binds 'Element' to 'Integer'. A dispatch through this value is emitted against the binding the site claims and would reach an impl written for the other one. Write the binding the conformer declares, or widen a conformer that binds 'Element' to 'String'
```

<!-- test: error.a-deferred-claim-field-cannot-be-filled-from-a-value-already-held-at-the-interface -->
<!-- skip: language difference: a value of a bare interface does not fill a place that binds the interface's associated types (E3005), since it does not say what its conformer binds, where maxon accepts it at a concrete binding and refuses it at one a generic body leaves to its instance (E3127) (docs/DIFFERENCES.md: Associated types held at an interface) -->
<!-- positions: moved -->
⭐ **A VALUE ALREADY HELD AT THE BARE INTERFACE CANNOT FILL THE FIELD EITHER.** `t` is a `Taker`, which says
nothing about which conformer is inside it, so the field's deferred claim has nothing to be settled against —
the argument position's refusal of the same value, at the store. Without it a `Box with String` would hold a
`Runner` and hand `take` a `String` where it reads an `Integer`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
	function label() returns Integer
end 'Taker'

type Runner implements Taker with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return base + e
	end 'take'

	function label() returns Integer
		return base
	end 'label'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

type Box uses T
	typealias TakerOfT = Taker with T
	let t as TakerOfT

	function run() returns Integer
		return self.t.label()
	end 'run'

	static function create(t Taker) returns Self
		return Self{t: t}
	end 'create'
end 'Box'

typealias StrBox = Box with String

function relay(t Taker) returns StrBox
	return StrBox.create(t)
end 'relay'

function main() returns ExitCode
	return relay(Runner.create(31)).run() as ExitCode
end 'main'
```
```maxoncstderr
error E3127: <fragment>:35:10: cannot store a value already held at the interface type 'Taker' into the field 'Box.t', which is declared at the existential type 'Taker' with its associated type 'Element' bound to 'T' — 'T' is a type parameter of the declaring type, so this site's binding was never settled against the conformances, and a value held at an interface does not say which conformer is inside it for the store to settle it against. Store the concrete conformer, or declare the field 'Box.t' at 'Taker' with no `with` clause
```
<!-- test: associated-types.a-generic-conformers-binding-is-resolved-through-its-own-instance -->
⭐⭐ **THE CONFORMER'S SIDE IS A SOURCE SPELLING TOO, AND A GENERIC CONFORMER'S NAMES ITS OWN PARAMETER.**
`type Holder uses E implements Taker with E` records the binding as the STRING `E` — not a type, and not
anything a site's `Integer` could equal. Compared raw that is a false disagreement, and it is exactly the shape
`stdlib/Array.maxon` is made of (`type Array uses Element implements Iterable with Element`). So both sides are
reduced before they meet: the SITE's claim through the call's instance (`Box with Integer` makes `Taker with T`
into `Taker with Integer`) and the CONFORMER's binding through its own (`Holder with Integer` makes `E` into
`Integer`). Returns `31`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
	function label() returns Integer
end 'Taker'

type Holder uses E implements Taker with E
	let base as Integer
	let seed as E

	function take(e E) returns Integer
		return self.base
	end 'take'

	function label() returns Integer
		return self.base
	end 'label'

	static function create(base Integer, seed E) returns Self where E implements Copyable
		return Self{base: base, seed: seed.clone()}
	end 'create'
end 'Holder'

type Box uses T
	export typealias TakerOfT = Taker with T
	let extra as Integer

	function run(t TakerOfT) returns Integer
		return try t.label() + self.extra otherwise panic("out of range")
	end 'run'

	static function create(extra Integer) returns Self
		return Self{extra: extra}
	end 'create'
end 'Box'

typealias IntHolder = Holder with Integer

typealias IntBox = Box with Integer

function main() returns ExitCode
	return try IntBox.create(11).run(IntHolder.create(20, seed: 0)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

<!-- test: error.a-generic-conformers-resolved-binding-still-has-to-match -->
<!-- positions: moved -->
⭐ **AND THE CONTROL THAT KEEPS THE REDUCTION HONEST.** The identical program at `Box with String`: the site
claims `Taker with String` and `IntHolder`'s `E` resolves to `Integer`. A reduction that quietly
answered "agrees" for every generic conformer would pass this, so the two cases are a pair — one proves the
resolution happens, the other that it still compares.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
	function label() returns Integer
end 'Taker'

type Holder uses E implements Taker with E
	let base as Integer
	let seed as E

	function take(e E) returns Integer
		return self.base
	end 'take'

	function label() returns Integer
		return self.base
	end 'label'

	static function create(base Integer, seed E) returns Self where E implements Copyable
		return Self{base: base, seed: seed.clone()}
	end 'create'
end 'Holder'

type Box uses T
	export typealias TakerOfT = Taker with T
	let extra as Integer

	function run(t TakerOfT) returns Integer
		return try t.label() + self.extra otherwise panic("out of range")
	end 'run'

	static function create(extra Integer) returns Self
		return Self{extra: extra}
	end 'create'
end 'Box'

typealias IntHolder = Holder with Integer

typealias StrBox = Box with String

function main() returns ExitCode
	return StrBox.create(11).run(IntHolder.create(20, seed: 0)) as ExitCode
end 'main'
```
```maxoncstderr
error E3127: specs/associated-types/error.a-generic-conformers-resolved-binding-still-has-to-match.maxon:44:27: cannot widen 'IntHolder' into 't', which is declared at the existential type 'Taker' with its associated type 'Element' bound to 'String' — 'IntHolder' binds 'Element' to 'Integer'. A dispatch through this value is emitted against the binding the site claims and would reach an impl written for the other one. Write the binding the conformer declares, or widen a conformer that binds 'Element' to 'String'
```
<!-- test: error.a-deferred-claim-cannot-be-filled-from-a-value-already-held-at-the-interface -->
<!-- skip: language difference: a value of a bare interface does not fill a place that binds the interface's associated types (E3005), since it does not say what its conformer binds, where maxon accepts it at a concrete binding and refuses it at one a generic body leaves to its instance (E3127) (docs/DIFFERENCES.md: Associated types held at an interface) -->
<!-- positions: moved -->
⛔⛔ **THE HOLE A DEFERRED CLAIM OPENS, AND THE REASON E3127 IS NOT ONLY ABOUT CONCRETE CONFORMERS.** Every
check above asks what the ARRIVING TYPE binds. A value already held at `Taker` answers
nothing — which conformer is inside a fat pointer is exactly what it exists to not say — so forwarding a bare
`Taker` into a `Box with String`'s `Taker with T` passes a widening check that asks only that.
**Without this refusal it COMPILES**, `Runner.take` reads a `String` pointer as its `Integer` argument, and
the program dies `panic … Range check failed: value outside typealias 'ExitCode'`. That is E3119's own
recorded failure class one indirection later, which is precisely what E3127 exists to stop.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type Runner implements Taker with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return base + e
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

type Box uses T
	export typealias TakerOfT = Taker with T
	let seed as Integer

	function run(t TakerOfT, c T) returns Integer
		return t.take(c) + self.seed
	end 'run'

	static function create(seed Integer) returns Self
		return Self{seed: seed}
	end 'create'
end 'Box'

typealias StrBox = Box with String

function relay(t Taker) returns Integer
	return StrBox.create(0).run(t, c: "hello")
end 'relay'

function main() returns ExitCode
	return relay(Runner.create(20)) as ExitCode
end 'main'
```
```maxoncstderr
error E3127: specs/associated-types/error.a-deferred-claim-cannot-be-filled-from-a-value-already-held-at-the-interface.maxon:37:26: cannot pass a value already held at the interface type 'Taker' as 't', which is declared at the existential type 'Taker' with its associated type 'Element' bound to 'T' — 'T' is a type parameter of the declaring type, so this site's binding was never settled against the conformances, and a value held at an interface does not say which conformer is inside it for the call to settle it against. Pass the concrete conformer, or declare 't' at 'Taker' with no `with` clause
```

<!-- test: associated-types.a-concrete-claim-may-still-be-filled-from-a-value-already-held-at-the-interface -->
<!-- skip: language difference: a value of a bare interface does not fill a place that binds the interface's associated types (E3005), since it does not say what its conformer binds, where maxon accepts it at a concrete binding and refuses it at one a generic body leaves to its instance (E3127) (docs/DIFFERENCES.md: Associated types held at an interface) -->
⚖ **AND THE REASON THE REFUSAL ABOVE IS NARROW RATHER THAN BLANKET.** The identical forwarding into a
CONCRETE claim is legal and must stay so: E3125 has already checked `Taker with Integer` against the one
binding the conformances settled, and E3119 makes that binding unique — so whatever conformer is inside the fat
pointer binds `Element` to `Integer` too, and the site has nothing left to verify. Only a DEFERRED claim has
had neither check, which is the one case the refusal names. Returns `31`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type Runner implements Taker with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return base + e
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

typealias IntTaker = Taker with Integer

function useIt(t IntTaker, c Integer) returns Integer
	return t.take(c)
end 'useIt'

function relay(t Taker, c Integer) returns Integer
	return useIt(t, c: c)
end 'relay'

function main() returns ExitCode
	return relay(Runner.create(20), c: 11) as ExitCode
end 'main'
```
```exitcode
31
```
<!-- test: error.a-deferred-claim-cannot-be-laundered-through-a-return -->
<!-- skip: language difference: a value of a bare interface does not fill a place that binds the interface's associated types (E3005), since it does not say what its conformer binds, where maxon accepts it at a concrete binding and refuses it at one a generic body leaves to its instance (E3127) (docs/DIFFERENCES.md: Associated types held at an interface) -->
<!-- positions: moved -->
⭐ **THE ESCAPE ATTEMPT, RUN RATHER THAN REASONED ABOUT.** The `return` position lets an ALREADY-existential
value through — `function id(t TakerOfT) returns TakerOfT` restates its own claim and widens nothing — so the
obvious way around the refusal above is to launder a bare `Taker` into a claimed one through a return and hand
THAT to the claimed parameter. It does not work, and the reason is that a claim is only ever consumed at a
DECLARED slot: the laundered result carries no claim of its own, and the moment it reaches one it is an
already-existential argument again. Refused at the consumer, with the same sentence and the call's position.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type Runner implements Taker with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return base + e
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

type Box uses T
	export typealias TakerOfT = Taker with T
	let seed as Integer

	function pass(t Taker) returns TakerOfT
		return t
	end 'pass'

	function use(t TakerOfT, c T) returns Integer
		return t.take(c) + self.seed
	end 'use'

	static function create(seed Integer) returns Self
		return Self{seed: seed}
	end 'create'
end 'Box'

typealias StrBox = Box with String

function main() returns ExitCode
	let b = StrBox.create(0)
	return b.use(b.pass(Runner.create(20)), c: "hi") as ExitCode
end 'main'
```
```maxoncstderr
error E3127: specs/associated-types/error.a-deferred-claim-cannot-be-laundered-through-a-return.maxon:42:11: cannot pass a value already held at the interface type 'Taker' as 't', which is declared at the existential type 'Taker' with its associated type 'Element' bound to 'T' — 'T' is a type parameter of the declaring type, so this site's binding was never settled against the conformances, and a value held at an interface does not say which conformer is inside it for the call to settle it against. Pass the concrete conformer, or declare 't' at 'Taker' with no `with` clause
```

<!-- test: associated-types.two-conformers-disagree-but-every-dispatch-site-names-its-binding -->
⭐⭐ **THE PER-SITE RULE, AND IT IS THE EXACT STRING-BESIDE-INT PROGRAM E3119 REFUSES, ONE `with`
CLAUSE APART.** `String` beside `Integer` is the pair that SEGFAULTS when a single shared body is
compiled against one of them — and the body is only shared when the receiver is written at the bare
interface. Here each dispatch is reached through a receiver that names its own binding, so there are TWO
bodies and each is compiled against the binding only its own conformers can arrive at (E3127 refuses the
rest). **It compiles and answers 61.**
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntTaker = Taker with Integer

typealias TextTaker = Taker with String

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type IntRunner implements Taker with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return try base + e otherwise panic("out of range")
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'IntRunner'

type TextRunner implements Taker with String
	let base as Integer

	function take(e String) returns Integer
		return try base + (e.byteLength() as Integer) otherwise panic("out of range")
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'TextRunner'

function useInt(t IntTaker) returns Integer
	return t.take(20)
end 'useInt'

function useText(t TextTaker) returns Integer
	return t.take("abcdefghij")
end 'useText'

function main() returns ExitCode
	return try (useInt(IntRunner.create(20)) + useText(TextRunner.create(11))) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
61
```

<!-- test: associated-types.a-held-position-carries-its-own-with-arguments-through-the-dispatch -->
⭐⭐ **THE SITE'S CLAIM SURVIVES ONE INDIRECTION — through a HELD position, which is the shape
`stdlib/Array.maxon` is made of.** `Bag with (Integer, Cursor with Integer)` says `Iter` is held at `Cursor`
AND that whatever cursor arrives yields `Integer`, so `b.cursor().item()` is typed from the site rather than
from a fold over every `Cursor` conformer — and `TextCur`, which binds `Item` to `String`, is beside it in the
same program. **It answers 11** (7 from the bag, 4 from `"nope"`'s
length through a DIRECT call on the other cursor, which is what keeps both conformers live).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntCursor = Cursor with Integer

typealias IntBag = Bag with (Integer, IntCursor)

interface Cursor uses Item
	function item() returns Item
end 'Cursor'

interface Bag uses Element, Iter
	function cursor() returns Iter
end 'Bag'

type IntCur implements Cursor with Integer
	let v as Integer

	function item() returns Integer
		return v
	end 'item'

	static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'
end 'IntCur'

type TextCur implements Cursor with String
	let s as String

	function item() returns String
		return s.clone()
	end 'item'

	static function create(s String) returns Self
		return Self{s: s.clone()}
	end 'create'
end 'TextCur'

type GoodBag implements Bag with (Integer, IntCur)
	let v as Integer

	function cursor() returns IntCur
		return IntCur.create(v)
	end 'cursor'

	static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'
end 'GoodBag'

type BadBag implements Bag with (Integer, TextCur)
	let v as Integer

	function cursor() returns TextCur
		return TextCur.create("nope")
	end 'cursor'

	static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'
end 'BadBag'

function firstOf(b IntBag) returns Integer
	return b.cursor().item()
end 'firstOf'

function main() returns ExitCode
	return try (firstOf(GoodBag.create(7)) + (BadBag.create(1).cursor().item().byteLength() as Integer)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
11
```

<!-- test: error.held-position-nested-binding-disagreement -->
<!-- skip: language difference: a widening to an interface that holds an associated type at an interface is checked where the value is put in it, by the conformance that module sees, and a binding there that does not implement the held interface is E3126 at that widening, where maxon refuses the claim at the held position with E3127 (docs/DIFFERENCES.md: Associated types held at an interface) -->
<!-- positions: moved -->
⭐⭐ **THE OTHER HALF OF THE CASE ABOVE, AND WITHOUT IT THE PER-SITE RULE IS A SILENT WRONG ANSWER.** The site
claims `Cursor with Integer` at a HELD position; `BadBag` binds `Iter` to a cursor yielding `String`. E3125
DEFERS a nested claim (it is opaque inside a generic declaration), so E3127 must check it at the held
position — `IntCur` and `TextCur` may coexist. **With the claim unchecked the program compiles, `item()`
hands back a `String` pointer through a slot typed `Integer`, and the leak gate reports exit 101.** The
refusal names the level the fault is at: 'Cursor', not 'Bag', and 'TextCur', not 'BadBag'.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntCursor = Cursor with Integer

typealias IntBag = Bag with (Integer, IntCursor)

interface Cursor uses Item
	function item() returns Item
end 'Cursor'

interface Bag uses Element, Iter
	function cursor() returns Iter
end 'Bag'

type IntCur implements Cursor with Integer
	let v as Integer

	function item() returns Integer
		return v
	end 'item'

	static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'
end 'IntCur'

type TextCur implements Cursor with String
	let s as String

	function item() returns String
		return s
	end 'item'

	static function create(s String) returns Self
		return Self{s: s}
	end 'create'
end 'TextCur'

type GoodBag implements Bag with (Integer, IntCur)
	let v as Integer

	function cursor() returns IntCur
		return IntCur.create(v)
	end 'cursor'

	static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'
end 'GoodBag'

type BadBag implements Bag with (Integer, TextCur)
	let v as Integer

	function cursor() returns TextCur
		return TextCur.create("nope")
	end 'cursor'

	static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'
end 'BadBag'

function firstOf(b IntBag) returns Integer
	return b.cursor().item()
end 'firstOf'

function main() returns ExitCode
	return (firstOf(GoodBag.create(7)) + firstOf(BadBag.create(1))) as ExitCode
end 'main'
```
```maxoncstderr
error E3127: specs/associated-types/error.held-position-nested-binding-disagreement.maxon:67:39: cannot widen 'BadBag' into 'b', which is declared at the existential type 'Bag' with its associated type 'Iter' held at 'Cursor', and that holding's own 'Item' bound to 'Integer' — 'BadBag' binds 'Iter' to 'TextCur', which binds 'Item' to 'String'. A dispatch through this value is emitted against the binding the site claims and would reach an impl written for the other one. Write the binding the conformer declares, or widen a conformer that binds 'Item' to 'Integer'
```

<!-- test: a-holding-written-in-an-instance-inline-in-an-alias-declares-the-binding -->
<!-- skip: language difference: a call through a value of a bare interface of a requirement that names one of its associated types is refused (E3120), since an agreed binding would be a search over conformers, whose answer would change when a module is added (docs/DIFFERENCES.md: Associated types held at an interface) -->
⭐⭐ **A HOLDING IS DECLARED BY AN INSTANCE WRITTEN INLINE, NOT ONLY BY A TOP-LEVEL ALIAS.** The only site in this
program that writes `Bag with (Integer, IntegerCursor)` sits inside the arguments of `Bags`, and it is its own
instantiation site, so it declares that `Iter` is held at `Cursor`. `total` takes the bare `Bag`: its shared body
is compiled once against that holding while `UpBag` and `DownBag` bind `Iter` to two different cursors, so the
dispatch is typed from the holding and each loop walks the cursor its own bag handed back. With no holding the two
bindings would be the disagreement E3119 refuses. **It answers 0, 10 and 600.**
```maxon
typealias Integer = int(i64.min to i64.max)

interface Cursor uses Element
	function current() returns Element
	function advance(mutates self) throws IterationError
end 'Cursor'

interface Bag uses Element, Iter
	function createIterator() returns Iter throws IterationError
end 'Bag'

type UpCursor implements Cursor with Integer
	var pos as Integer
	let limit as Integer

	static function create(limit Integer) returns Self throws IterationError
		if limit < 1 'empty'
			throw IterationError.exhausted
		end 'empty'
		return Self{pos: 1, limit: limit}
	end 'create'

	function current() returns Integer
		return self.pos
	end 'current'

	function advance() throws IterationError
		if self.pos >= self.limit 'atTheLast'
			throw IterationError.exhausted
		end 'atTheLast'
		self.pos = self.pos + 1
	end 'advance'
end 'UpCursor'

type DownCursor implements Cursor with Integer
	var pos as Integer

	static function create(start Integer) returns Self throws IterationError
		if start < 1 'empty'
			throw IterationError.exhausted
		end 'empty'
		return Self{pos: start}
	end 'create'

	function current() returns Integer
		return self.pos * 100
	end 'current'

	function advance() throws IterationError
		if self.pos <= 1 'atTheLast'
			throw IterationError.exhausted
		end 'atTheLast'
		self.pos = self.pos - 1
	end 'advance'
end 'DownCursor'

type UpBag implements Bag with (Integer, UpCursor)
	let limit as Integer

	static function create(limit Integer) returns Self
		return Self{limit: limit}
	end 'create'

	function createIterator() returns UpCursor throws IterationError
		return try UpCursor.create(self.limit)
	end 'createIterator'
end 'UpBag'

type DownBag implements Bag with (Integer, DownCursor)
	let start as Integer

	static function create(start Integer) returns Self
		return Self{start: start}
	end 'create'

	function createIterator() returns DownCursor throws IterationError
		return try DownCursor.create(self.start)
	end 'createIterator'
end 'DownBag'

typealias IntegerCursor = Cursor with Integer

typealias Bags = Array with (Bag with (Integer, IntegerCursor))

function total(source Bag) returns Integer
	var sum = 0 as Integer
	for item in source 'walk'
		sum = sum + item
	end 'walk'
	return sum
end 'total'

function main() returns ExitCode
	let bags = Bags.create(0)
	print("{bags.count()}\n")
	print("{total(UpBag.create(4))}\n")
	print("{total(DownBag.create(3))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
10
600
```

<!-- test: error.a-binding-written-in-an-instance-inline-disagrees-with-the-conformers -->
<!-- skip: language difference: a call through a value of a bare interface of a requirement that names one of its associated types is refused (E3120), since an agreed binding would be a search over conformers, whose answer would change when a module is added (docs/DIFFERENCES.md: Associated types held at an interface) -->
<!-- positions: moved -->
⭐⭐ **E3125 JUDGES AN INSTANCE WRITTEN INLINE, AT ITS OWN BASE NAME.** The conformer binds `Element` to `Integer` and
`Seq with Text` is written inside the arguments of `TextSeqs`. That instance is its own instantiation site, so the
false claim is refused once, at `Seq` and not at the enclosing alias, exactly as the same claim is when `TextSeqs`
names `Seq with Text` directly.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Text = int(0 to 255)

interface Seq uses Element
	function current() returns Element
	function advance(mutates self) throws IterationError
end 'Seq'

type Upto implements Seq with Integer
	var pos as Integer
	let limit as Integer

	static function create(limit Integer) returns Self
		return Self{pos: 1, limit: limit}
	end 'create'

	function current() returns Integer
		return self.pos
	end 'current'

	function advance() throws IterationError
		if self.pos >= self.limit 'atTheLast'
			throw IterationError.exhausted
		end 'atTheLast'
		self.pos = self.pos + 1
	end 'advance'
end 'Upto'

typealias TextSeqs = Array with (Seq with Text)

function total(source Seq) returns Integer
	var sum = 0 as Integer
	for item in source 'walk'
		sum = sum + item
	end 'walk'
	return sum
end 'total'

function main() returns ExitCode
	let seqs = TextSeqs.create(0)
	print("{seqs.count()}\n")
	print("{total(Upto.create(3))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3125: <fragment>:30:34: this use of 'Seq' binds its associated type 'Element' to 'Text', but 'Upto' binds it to 'Integer' — an interface this program DISPATCHES through has exactly one binding per associated type (E3119's rule), so a use site does not choose one, it states the one the conformances already settled. Write the binding the conformers declare, or give the two readings different interfaces
```


### An INHERITED requirement is substituted by the conformance to the interface that DECLARED it

⭐⭐ **CONFORMING TO A DESCENDANT MUST NOT DESTROY THE ANCESTOR'S BINDING.** `Element` is *Cursor's*
`uses` name, so a requirement that mentions it means whatever this type's conformance to **Cursor**
bound it to — including when the requirement arrives in `BiCursor`'s slot list through `extends`.
`BiCursor` declares no `uses` of its own, so a `collectInterfaceMethods` that substituted every slot under
the ROOT entry's bindings would compare the inherited `current() returns Element` raw — `E3016 …
current() returns Pos (expected current() returns Element)` against a program that must compile and run.

<!-- test: associated-types.extends.inherited-requirement-substituted-by-a-sibling-conformance -->
```maxon
interface Cursor uses Element
	function current() returns Element
end 'Cursor'

interface BiCursor extends Cursor
	function retreat(mutates self)
end 'BiCursor'

typealias Pos = int(0 to 100)

type Walker implements Cursor with Pos, BiCursor
	var pos as Pos

	static function create(p Pos) returns Self
		return Self{pos: p}
	end 'create'

	function current() returns Pos
		return pos
	end 'current'

	function retreat(mutates self)
		pos = try pos - 1 otherwise panic("out of range")
	end 'retreat'
end 'Walker'

function main() returns ExitCode
	var w = Walker.create(8)
	w.retreat()
	print("{w.current()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```


### …and the clause may be written in either order

The lookup is a SEARCH of the whole `implements` clause and not a look-behind, because an author may
write the descendant first, so an order-dependent answer here would be a defect.

<!-- test: associated-types.extends.the-sibling-conformance-may-be-written-after-the-descendant -->
```maxon
interface Cursor uses Element
	function current() returns Element
end 'Cursor'

interface BiCursor extends Cursor
	function retreat(mutates self)
end 'BiCursor'

typealias Pos = int(0 to 100)

type Walker implements BiCursor, Cursor with Pos
	var pos as Pos

	static function create(p Pos) returns Self
		return Self{pos: p}
	end 'create'

	function current() returns Pos
		return pos
	end 'current'

	function retreat(mutates self)
		pos = try pos - 1 otherwise panic("out of range")
	end 'retreat'
end 'Walker'

function main() returns ExitCode
	var w = Walker.create(8)
	w.retreat()
	print("{w.current()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```


### …and the NEGATIVE CONTROL: the ancestor conformance alone

The case above with `, BiCursor` struck — the `BiCursor` interface still declared and `retreat()` still
present, so the only thing removed is a CONFORMANCE. It does not depend on the inherited-requirement
substitution, which is what attributes a future regression to the `extends` half rather than to conformance
generally.

<!-- test: associated-types.extends.the-ancestor-conformance-alone-still-answers -->
```maxon
public interface Cursor uses Element
	function current() returns Element
end 'Cursor'

public interface BiCursor extends Cursor
	function retreat(mutates self)
end 'BiCursor'

typealias Pos = int(0 to 100)

type Walker implements Cursor with Pos
	var pos as Pos

	static function create(p Pos) returns Self
		return Self{pos: p}
	end 'create'

	function current() returns Pos
		return pos
	end 'current'

	function retreat(mutates self)
		pos = try pos - 1 otherwise panic("out of range")
	end 'retreat'
end 'Walker'

function main() returns ExitCode
	var w = Walker.create(8)
	w.retreat()
	print("{w.current()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```


### …and a name NO entry of the clause binds still denotes itself

⚖ The binding comes from a conformance, never from an inheritance of ARITY: `implements BiCursor` writes
no conformance to `Cursor` at all, so `Element` is bound by nothing and the requirement is compared as
written — the same sentence the `implements BiCursor with Pos` spelling one file over gets
(`error.inherited-uses-name-unparenthesized-is-still-a-signature-error`), and
`Parser.conformanceUsesArity` records why.

<!-- test: error.extends.no-sibling-conformance-leaves-the-inherited-name-unbound -->
<!-- positions: moved -->
```maxon
interface Cursor uses Element
	function current() returns Element
end 'Cursor'

interface BiCursor extends Cursor
	function retreat(mutates self)
end 'BiCursor'

typealias Pos = int(0 to 100)

type Walker implements BiCursor
	var pos as Pos

	static function create(p Pos) returns Self
		return Self{pos: p}
	end 'create'

	function current() returns Pos
		return pos
	end 'current'

	function retreat()
		pos = pos - 1
	end 'retreat'
end 'Walker'

function main() returns ExitCode
	var w = Walker.create(8)
	w.retreat()
	print("{w.current()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: <fragment>:12:6: Partial interface implementation: type 'Walker' has 1 method(s) with wrong signature:
  - current() returns Pos (expected current() returns Element)
```


### …and a GENUINELY wrong signature still says so — naming the SUBSTITUTED type

⛔ **THE CASE THAT PINS "CORRECT VERDICT, WRONG SENTENCE".** The substitution is made ONCE, at collection,
so the copy `signatureMatches` decides on and the copy `formatInterfaceMethodSignature` prints come from one
substitution (`collectInterfaceMethods`' header). A fix that reached the comparison and missed the message
would leave this program rejected — correctly — while telling its author the requirement is
`returns Element`, a name their program cannot satisfy and no positive test can see. So the assertion here
is the SENTENCE, not the code.

⚠ **BOTH LINES ARE THE COMPILER'S OUTPUT, AND THE DUPLICATION IS KNOWN.** `Cursor`'s slot is reached
by two entries of one clause, and each entry reports its own verdict; what this case pins is that the two
agree, both naming the substituted `Pos`. De-duplicating a rejection the way
`recordWitnessSlotImpl` de-duplicates an ACCEPTANCE is a separate question, and it needs a home on
`Project` beside that map.

<!-- test: error.extends.wrong-signature-under-an-inherited-binding-names-the-substituted-type -->
<!-- positions: moved -->
```maxon
interface Cursor uses Element
	function current() returns Element
end 'Cursor'

interface BiCursor extends Cursor
	function retreat(mutates self)
end 'BiCursor'

typealias Pos = int(0 to 100)

type Walker implements Cursor with Pos, BiCursor
	var pos as Pos

	static function create(p Pos) returns Self
		return Self{pos: p}
	end 'create'

	function current() returns String
		return "no"
	end 'current'

	function retreat()
		pos = pos - 1
	end 'retreat'
end 'Walker'

function main() returns ExitCode
	var w = Walker.create(8)
	w.retreat()
	print("{w.current()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: <fragment>:12:6: Partial interface implementation: type 'Walker' has 1 method(s) with wrong signature:
  - current() returns String (expected current() returns Pos)
```


### …and a clause that disagrees with itself about an inherited name is refused

⚖ `Child` redeclares `Parent`'s `uses Element`, and the clause binds the name twice: `Child with Whole`
and `Parent with Real`. The clause entry is consulted before the declaring entry, so the two routes to
`Parent`'s slot compare different requirements, and one `current()` cannot satisfy both.

<!-- test: error.extends.a-clause-binding-one-inherited-name-two-ways-is-refused -->
<!-- positions: moved -->
```maxon
interface Parent uses Element
	function current() returns Element
end 'Parent'

interface Child extends Parent uses Element
	function retreat(mutates self)
end 'Child'

typealias Whole = int(0 to 100)

typealias Real = float(f64.min to f64.max)

type Walker implements Child with Whole, Parent with Real
	var pos as Whole

	static function create(p Whole) returns Self
		return Self{pos: p}
	end 'create'

	function current() returns Whole
		return pos
	end 'current'

	function retreat()
		pos = pos - 1
	end 'retreat'
end 'Walker'

function main() returns ExitCode
	var w = Walker.create(8)
	w.retreat()
	print("{w.current()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: <fragment>:13:6: Partial interface implementation: type 'Walker' has 1 method(s) with wrong signature:
  - current() returns Whole (expected current() returns Real)
```


### An interface-scoped `typealias` in a requirement is EXPANDED, not name-matched

⭐⭐ **AN INTERFACE'S `typealias` IS LOCAL SHORTHAND, NOT PART OF ITS REQUIREMENT SURFACE.**
`interface Holder uses Element` declaring `typealias ElementArray = Array with Element` requires, of
`absorb`, a parameter of the type that alias's RIGHT-HAND SIDE names under this conformance's bindings —
`Array with <whatever Element was bound to>` — and NOT a parameter spelled `ElementArray`. A requirement
rendered as the unresolved name `Holder.ElementArray`, against a conformer's own alias rendered as a
resolved instance, compares a name against a type and refuses EVERY conformer:

```
E3016 … - absorb(value Array with Element) returns void (expected absorb(value Holder.ElementArray) returns void)
```

⛔ **NAME-MATCHING THE ALIAS WOULD MAKE THE SPELLING LOAD-BEARING**: `stdlib/Set.maxon` and `stdlib/List.maxon`
conform through `InitableFromArrayLiteral` only because two files independently wrote the member name
`ElementArray`. And a conformer cannot avoid inventing a name: `value Array with Element` in a parameter list
is **E2010**, and `var items as Array with Element` in a field is **E3005 … Define a typealias first** — so
name-matching would force every conformer to guess the interface's private spelling, and refuse it with a
diagnostic naming a type its program never wrote.

⚖ **USER RULING: conformance is decided on the UNDERLYING TYPE.**

<!-- test: w61.interface-scoped-alias-in-a-requirement -->
```maxon
typealias Num = int(0 to 1000)

public interface Holder uses Element
	export typealias ElementArray = Array with Element
	function absorb(mutates self, value ElementArray)
end 'Holder'

public interface Maker
	static function spawn() returns Self
end 'Maker'

public type Bag uses Element implements Holder with Element, Maker where Element implements Copyable
	typealias ElementArray = Array with Element
	var items = ElementArray.create(0)

	static function spawn() returns Self
		return Self{}
	end 'spawn'

	function absorb(mutates self, value ElementArray)
		items = value.clone()
	end 'absorb'

	function count() returns Num
		return try items.count() as Num otherwise panic("out of range")
	end 'count'
end 'Bag'

function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```


### …and the case the ruling turns on: the conformer names its alias something else

⭐⭐ **`stdlib/Set.maxon`'s SHAPE WITH THE COINCIDENCE REMOVED.** The conformer writes
`typealias NumStore = Array with Num` and binds `Holder with Num`; nothing but the underlying type is
shared with the interface's own `ElementArray`. This is the ONE program that separates name-matching from
right-hand-side expansion — it is what the ruling requires — so it is also
the case a regression toward name-matching would land on first.

<!-- test: w61.conformer-names-the-alias-differently -->
```maxon
typealias Num = int(0 to 1000)

interface Holder uses Element
	typealias ElementArray = Array with Element
	function absorb(mutates self, value ElementArray)
end 'Holder'

typealias NumStore = Array with Num

type Crate implements Holder with Num
	var items = NumStore.create(0)

	static function create() returns Self
		return Self{}
	end 'create'

	function absorb(mutates self, value NumStore)
		items = value.clone()
	end 'absorb'

	function count() returns Num
		return try items.count() as Num otherwise panic("out of range")
	end 'count'
end 'Crate'

function main() returns ExitCode
	var c = Crate.create()
	var v = NumStore.create(0)
	v.push(4)
	v.push(9)
	c.absorb(v)
	print("{c.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```


### …and an alias over a CONCRETE type, in an interface with no `uses` at all

The half that says this is about ALIASES and not about associated types. `interface Sink` binds nothing, so
the substitution has nothing to do and the EXPANSION is the whole of the work — which is why the check's
fast path asks two questions rather than one (`collectInterfaceMethods`). The conformer spells the same
`Bytes` the interface does, in its own body: an alias is a brand, and `write(data Bytes)` is the signature
the requirement names (`nominal-generic-alias.md`). `single` hands `main` a `Bytes` under that brand.

<!-- test: w61.interface-alias-over-a-concrete-type -->
```maxon
typealias Byte = int(0 to 255)

interface Sink
	export typealias Bytes = Array with Byte
	function write(mutates self, data Bytes)
end 'Sink'

type Log implements Sink
	typealias Bytes = Array with Byte
	var kept = Bytes.create(0)

	static function create() returns Self
		return Self{}
	end 'create'

	static function single(v Byte) returns Bytes
		var b = Bytes.create(0)
		b.push(v)
		return b
	end 'single'

	function write(mutates self, data Bytes)
		kept = data.clone()
	end 'write'

	function count() returns Byte
		return try kept.count() as Byte otherwise panic("out of range")
	end 'count'
end 'Log'

function main() returns ExitCode
	var l = Log.create()
	l.write(Log.single(7))
	print("{l.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```


### …and the expansion descends into a NESTED instance argument

`typealias Nested = Array with (Array with Element)` expands as far as it is written — the substitution
recurses through the inner instance rather than stopping at the outer one. It is the case that says the
expansion works on the alias's TYPE and not on a one-level spelling.

<!-- test: w61.expansion-descends-into-a-nested-instance-argument -->
```maxon
typealias Num = int(0 to 1000)

interface Holder uses Element
	typealias Nested = Array with (Array with Element)
	function absorb(mutates self, value Nested)
end 'Holder'

typealias NumStore = Array with Num

typealias NumStoreStore = Array with NumStore

type Crate implements Holder with Num
	var items = NumStoreStore.create(0)

	static function create() returns Self
		return Self{}
	end 'create'

	function absorb(mutates self, value NumStoreStore)
		items = value.clone()
	end 'absorb'

	function count() returns Num
		return try items.count() as Num otherwise panic("out of range")
	end 'count'
end 'Crate'

function main() returns ExitCode
	var c = Crate.create()
	var outer = NumStoreStore.create(0)
	var inner = NumStore.create(0)
	inner.push(3)
	outer.push(inner)
	c.absorb(outer)
	print("{c.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```


### …and an alias naming ANOTHER alias of the same interface is still refused, at the parse

⚖ **WHY THE EXPANSION NEEDS NO FIXPOINT.** An interface alias's arguments are read by the
same `readGenericInstanceAlias` a file-scope one is, and a bare member name is not resolvable there — so the
expansion can only ever descend into instances spelled INLINE, which are strictly smaller than their parent.
The refusal below is committed so that a change which makes this shape legal has to decide the fixpoint
deliberately rather than discover it as a hang.

<!-- test: error.w61.interface-alias-naming-another-interface-alias -->
<!-- positions: moved -->
```maxon
typealias Num = int(0 to 1000)

interface Holder uses Element
	typealias ElementArray = Array with Element
	typealias Nested = Array with ElementArray
	function absorb(mutates self, value Nested)
end 'Holder'

type Crate implements Holder with Num
	static function create() returns Self
		return Self{}
	end 'create'

	function absorb(value Num)
		print("{value}\n")
	end 'absorb'
end 'Crate'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: specs/associated-types/error.w61.interface-alias-naming-another-interface-alias.maxon:6:32: Unknown type 'Holder.ElementArray'
```


### …and a genuinely wrong signature under an EXPANDED alias names the EXPANDED type

⛔ **The expanded-alias twin of the inherited-binding message case, and it pins the same hazard.** The
expansion is made at the ONE substitution site (`collectInterfaceMethods`), for the verdict and the
diagnostic alike. A rule that expanded for the comparison and not for the
message would leave this program correctly rejected while telling its author the requirement is
`Holder.ElementArray` — a type their program cannot write, and one no positive case can see.

<!-- test: error.w61.wrong-signature-under-an-expanded-alias-names-the-expanded-type -->
<!-- positions: moved -->
```maxon
typealias Num = int(0 to 1000)

typealias Other = int(0 to 7)

interface Holder uses Element
	typealias ElementArray = Array with Element
	function absorb(mutates self, value ElementArray)
end 'Holder'

typealias OtherStore = Array with Other

type Crate implements Holder with Num
	var items = OtherStore.create(0)

	static function create() returns Self
		return Self{}
	end 'create'

	function absorb(value OtherStore)
		items = value.clone()
	end 'absorb'
end 'Crate'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: <fragment>:12:6: Partial interface implementation: type 'Crate' has 1 method(s) with wrong signature:
  - absorb(value OtherStore) returns void (expected absorb(value Array with Num) returns void)
```

<!-- test: conformers-binding-an-associated-type-differently-are-each-dispatched-through-a-receiver-claiming-theirs -->
Two conformers bind one associated type to different types, and every dispatch site claims the binding it reaches, so each conformer's witness table is built against its own binding.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Sink uses Item
	function put(x Item) returns Integer
end 'Sink'

type A implements Sink with Integer
	var base as Integer

	static function create() returns Self
		return Self{base: 0}
	end 'create'

	function put(x Integer) returns Integer
		return try x + self.base otherwise panic("out of range")
	end 'put'
end 'A'

type B implements Sink with String
	var base as Integer

	static function create() returns Self
		return Self{base: 0}
	end 'create'

	function put(x String) returns Integer
		return try (x.count() as Integer) + self.base otherwise panic("out of range")
	end 'put'
end 'B'

typealias IntegerSink = Sink with Integer

typealias StringSink = Sink with String

function useA(s IntegerSink) returns Integer
	return s.put(3)
end 'useA'

function useB(s StringSink) returns Integer
	return s.put("ab")
end 'useB'

function main() returns ExitCode
	print("{try useA(A.create()) + useB(B.create()) otherwise panic("out of range")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5
```

<!-- test: a-float-binding-beside-a-string-binding-is-built-from-its-own-conformer -->
A conformer binding the associated type to a float is widened to the unclaimed interface beside a conformer binding it to `String`, and its table is built against its own float binding.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Sink uses Item
	function put(x Item) returns Integer
	function tag() returns Integer
end 'Sink'

type A implements Sink with FullRangeFloat
	var base as FullRangeFloat

	static function create() returns Self
		return Self{base: 0.5}
	end 'create'

	function put(x FullRangeFloat) returns Integer
		return trunc(x + self.base)
	end 'put'

	function tag() returns Integer
		return 1
	end 'tag'
end 'A'

type B implements Sink with String
	var base as Integer

	static function create() returns Self
		return Self{base: 2}
	end 'create'

	function put(x String) returns Integer
		return try (x.count() as Integer) + self.base otherwise panic("out of range")
	end 'put'

	function tag() returns Integer
		return 10
	end 'tag'
end 'B'

typealias StringSink = Sink with String

function useB(s StringSink) returns Integer
	return s.put("ab")
end 'useB'

function tagOf(s Sink) returns Integer
	return s.tag()
end 'tagOf'

function main() returns ExitCode
	print("{try useB(B.create()) + tagOf(A.create()) + tagOf(B.create()) otherwise panic("out of range")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
15
```

<!-- test: an-unclaimed-dispatch-of-another-requirement-does-not-read-a-float-bound-associated-result -->
A conformer binds the associated type to a float, and the only dispatch through the unclaimed `Giver` is `tag()`, which has no associated type in it. The table the widening builds still holds `give`, whose result is the float the conformer bound.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Giver uses Element
	function give() returns Element
	function tag() returns Integer
end 'Giver'

type Runner implements Giver with FullRangeFloat
	let base as Integer

	static function create() returns Self
		return Self{base: 0}
	end 'create'

	function give() returns FullRangeFloat
		return 1.5
	end 'give'

	function tag() returns Integer
		return 7
	end 'tag'
end 'Runner'

function tagOf(g Giver) returns Integer
	return g.tag()
end 'tagOf'

function main() returns ExitCode
	print("{tagOf(Runner.create())}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: error.an-unclaimed-dispatch-of-a-float-bound-associated-result-is-refused -->
<!-- skip: language difference: a call through a value of a bare interface of a requirement that names one of its associated types is refused (E3120) at the call, where maxon refuses the conformer's binding, since an agreed binding would be a search over conformers, whose answer would change when a module is added (docs/DIFFERENCES.md: Associated types held at an interface) -->
Dispatching an associated-type result through a receiver that does not say which binding it holds types the result before any conformer is known, so it cannot be the float a conformer bound.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Giver uses Element
	function give() returns Element
	function tag() returns Integer
end 'Giver'

type Runner implements Giver with FullRangeFloat
	let base as Integer

	static function create() returns Self
		return Self{base: 0}
	end 'create'

	function give() returns FullRangeFloat
		return 1.5
	end 'give'

	function tag() returns Integer
		return 7
	end 'tag'
end 'Runner'

function giveBare(g Giver) returns FullRangeFloat
	return g.give()
end 'giveBare'

function tagOf(g Giver) returns Integer
	return g.tag()
end 'tagOf'

function main() returns ExitCode
	print("{tagOf(Runner.create())}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3120: <fragment>:9:6: 'Runner' binds 'Giver's associated type 'Element' to 'FullRangeFloat', and 'Element' is the RETURN type of one of 'Giver's requirements. A dispatch's result type flows on into the code around it — which instruction the arithmetic picks, and whether the value is OWNED and released — and no dispatch through it holds a receiver that says which binding it is, so that is chosen while the interface is still only a NAME. Declare such a receiver at 'Giver with <binding>', which settles the result type at the site; or bind it to an `int`, a ranged typealias or a payload-free enum; or take the value as a PARAMETER instead, where the binding IS resolved
```

<!-- test: a-conformance-declared-by-an-extension-binds-its-own-associated-type -->
`A` declares `implements Named` on the type and its `Sink` conformance on an `extension`, so its `Sink` binding is in a later declaration than its first.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Named
	function code() returns Integer
end 'Named'

interface Sink uses Item
	function put(x Item) returns Integer
end 'Sink'

type A implements Named
	var base as Integer

	static function create() returns Self
		return Self{base: 0}
	end 'create'

	function code() returns Integer
		return 100
	end 'code'
end 'A'

extension A implements Sink with Integer
	function put(x Integer) returns Integer
		return try x + self.base otherwise panic("out of range")
	end 'put'
end 'A'

type B implements Sink with String
	var base as Integer

	static function create() returns Self
		return Self{base: 0}
	end 'create'

	function put(x String) returns Integer
		return try (x.count() as Integer) + self.base otherwise panic("out of range")
	end 'put'
end 'B'

typealias IntegerSink = Sink with Integer

typealias StringSink = Sink with String

function useA(s IntegerSink) returns Integer
	return s.put(3)
end 'useA'

function useB(s StringSink) returns Integer
	return s.put("ab")
end 'useB'

function main() returns ExitCode
	print("{try useA(A.create()) + useB(B.create()) otherwise panic("out of range")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5
```

<!-- test: error.an-extension-declared-binding-is-checked-against-the-receivers-claim -->
<!-- positions: moved -->
The same split declaration, widened into a receiver claiming the other binding.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Named
	function code() returns Integer
end 'Named'

interface Sink uses Item
	function put(x Item) returns Integer
end 'Sink'

type A implements Named
	var base as Integer

	static function create() returns Self
		return Self{base: 0}
	end 'create'

	function code() returns Integer
		return 100
	end 'code'
end 'A'

extension A implements Sink with Integer
	function put(x Integer) returns Integer
		return try x + self.base otherwise panic("out of range")
	end 'put'
end 'A'

type B implements Sink with String
	var base as Integer

	static function create() returns Self
		return Self{base: 0}
	end 'create'

	function put(x String) returns Integer
		return try (x.count() as Integer) + self.base otherwise panic("out of range")
	end 'put'
end 'B'

typealias IntegerSink = Sink with Integer

typealias StringSink = Sink with String

function useA(s IntegerSink) returns Integer
	return s.put(3)
end 'useA'

function useB(s StringSink) returns Integer
	return s.put("ab")
end 'useB'

function main() returns ExitCode
	print("{useB(A.create()) + useB(B.create())}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3127: <fragment>:54:10: cannot widen 'A' into 's', which is declared at the existential type 'Sink' with its associated type 'Item' bound to 'String' — 'A' binds 'Item' to 'Integer'. A dispatch through this value is emitted against the binding the site claims and would reach an impl written for the other one. Write the binding the conformer declares, or widen a conformer that binds 'Item' to 'String'
```


<!-- test: error.two-files-binding-one-associated-type-to-their-own-same-named-alias -->
<!-- skip: language difference: modules do not depend on each other in a cycle, as in Go, so a program whose modules name each other is E2012, where maxon resolves them; the shared part goes to a third module (docs/DIFFERENCES.md: Modules do not depend on each other in a cycle) -->
<!-- positions: moved -->
E3119 compares two conformers' bindings as the declarations their own files mean, not as the names they
spell. `alpha/a.maxon` and `beta/b.maxon` each declare an unmarked `Num` — one over `int`, one over
`float` — and each binds `Taker`'s `Element` to its own. The two bindings are two types, so the dispatch
in `useIt`, compiled once for both conformers, is refused exactly as `float` beside `Integer` is.
```maxon
// --- file: main.maxon
export interface Taker uses Element
	function take(e Element) returns ExitCode
end 'Taker'

function useIt(t Taker) returns ExitCode
	return t.take(20)
end 'useIt'

function main() returns ExitCode
	return useIt(makeInt()) + useIt(makeFloat())
end 'main'

// --- file: alpha/a.maxon
typealias Num = int(i64.min to i64.max)

type IntRunner implements Taker with Num
	let base as Num

	static function create(base Num) returns Self
		return Self{base: base}
	end 'create'

	function take(e Num) returns ExitCode
		return (self.base + e) as ExitCode
	end 'take'
end 'IntRunner'

export function makeInt() returns Taker
	return IntRunner.create(11)
end 'makeInt'

// --- file: beta/b.maxon
typealias Num = float(f64.min to f64.max)

typealias Count = int(0 to 100)

type FloatRunner implements Taker with Num
	let base as Count

	static function create(base Count) returns Self
		return Self{base: base}
	end 'create'

	function take(e Num) returns ExitCode
		return (self.base + (20 if e > 19.0 else 0)) as ExitCode
	end 'take'
end 'FloatRunner'

export function makeFloat() returns Taker
	return FloatRunner.create(0)
end 'makeFloat'
```
```maxoncstderr
error E3119: beta/<fragment>:38:6: 'FloatRunner' binds 'Taker's associated type 'Element' to 'beta.Num', but 'IntRunner' binds it to 'alpha.Num' — and 'Element' is written as a parameter or return type of a requirement this program DISPATCHES THROUGH A RECEIVER THAT DOES NOT SAY WHICH BINDING IT HOLDS. A witness dispatch is compiled ONCE for every conformer, with no per-conformer specialization, so the shared body would be compiled against one of those two types and hand the other conformer's impl bits it reads as something else. Declare that receiver at 'Taker with <binding>', which settles it for that dispatch; or bind the associated type to the same type in both conformances; or give the two conformers different interfaces
```
