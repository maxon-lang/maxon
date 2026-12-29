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

- `Iterator` (for `range()`): `implements Iterable with FullRangeInt`
- `string`: `implements Iterable with character` (grapheme cluster)
- `ByteView`: `implements Iterable with byte` (byte value)
- `UTF16View`: `implements Iterable with FullRangeInt` (UTF-16 code unit)
- `CodepointView`: `implements Iterable with FullRangeInt` (Unicode codepoint)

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

let result = p.sum() // Call sum() method on instance p
```

### Error: Missing Type Binding

A type that implements an interface with `uses` writes one `with` argument for each name. Leaving the `with` off
is refused at the interface it names, and the message gives the spelling that fits:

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
error E2056: specs/associated-types/docs-example-3.maxon:8:24: 'HasElement' declares 1 type parameter(s) and is given 0: write 'HasElement with Element'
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

### A Value of the Interface Says Which Types It Holds

A value declared at the bare interface holds a value of any type that implements it, so a call of a requirement that names an associated type says nothing about what it takes or returns, and is refused (`E3120`). Declare the value with the types it binds, `Taker with Integer`, and the call is typed from them. A value is put in such a declaration only when the type it holds binds the same types (`E3127`).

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

function useIt(t Taker with Integer) returns Integer
	return t.take(11)
end 'useIt'

function main() returns ExitCode
	return try useIt(Runner.create(20)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
31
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
	let y = try trunc(p.getSecond()) as Integer otherwise panic("out of range")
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
		return try cp as ExitCode otherwise panic("cp is not an exit code")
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
error E2056: specs/associated-types/missing-type-binding-error.maxon:9:25: 'NeedsElement' declares 1 type parameter(s) and is given 0: write 'NeedsElement with Element'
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
error E3016: specs/associated-types/wrong-return-type-error.maxon:11:6: Partial interface implementation: type 'WrongType' has 1 method(s) with wrong signature:
  - make() returns Integer (expected make() returns Float)
```


<!-- test: wrong-param-type-error -->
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
error E3016: specs/associated-types/wrong-param-type-error.maxon:11:6: Partial interface implementation: type 'WrongParam' has 1 method(s) with wrong signature:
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

The cases below probe the substitution of associated types: what a program that must compile still does, and what it
must be refused for. Each names the shape it pins.

### A conformance may bind an associated type to the CONFORMER'S OWN type parameter

`type ArrayIterator uses Element implements BidirectionalIterator with Element` is how every generic
container in `stdlib/` declares its conformance, so this is the shape the feature exists for and not a corner.

The impl method's `held() returns T` is the interface requirement's `held() returns T`: the conformance is
accepted, and the program runs (exit 42).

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
The `stdlib` containers are written in exactly this shape. A greedy reader eats `Beta` as an argument.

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

`Plain` declares no associated type and is written bare, so the comma after it opens the SIBLING `Duo` — whose
own two `uses` names then take BOTH of the arguments. Every interface here is declared below the type, so the
arity of each comes from the whole-program sweep. Without that sweep `Duo` would truncate at `Score` and `Weight`
would be read as an interface, so what it pins is that a FORWARD `Plain` ends its own entry while a FORWARD
`Duo` takes its two arguments, in a single `implements` list.

⚠ **A `with` AFTER A FORWARD `Plain` IS THE SAME REFUSAL AS AFTER ONE DECLARED ABOVE:** the arity of a forward
interface is its declared count, 0 here, never an unresolved default of 1. The case after this one pins it.

<!-- test: forward-interface-with-no-uses-clause -->
```maxon

typealias Score = int(i64.min to i64.max)

typealias Weight = float(f64.min to f64.max)

type Both implements Plain, Duo with (Score, Weight)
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

<!-- test: error.a-with-after-a-forward-interface-with-no-uses-clause-is-refused -->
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
```maxoncstderr
error E2055: <fragment>:7:22: Type 'Plain' has no associated types
```


### An argument an interface declares no `uses` name for is REFUSED, parenthesized or not

An interface with no `uses` takes no `with`: the argument has no associated type to bind, and it is never
dropped (`E2055`, wherever the `with` is written). The length of an unparenthesized list is decided by the
interface's `uses` arity, so a trailing comma still belongs to the outer `implements` list; the case here is
the refused program.

<!-- test: error.an-unparenthesized-argument-for-an-interface-with-no-uses-is-refused -->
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
```maxoncstderr
error E2055: <fragment>:9:21: Type 'NoUses' has no associated types
```


### A requirement typed by a GENERIC INSTANCE is checked by the instance's identity, not by its kind

A requirement typed by a generic instance stores that instance as its identity, and only the same instance
meets it. The hazard is a false ACCEPT: compared by kind, `Array with Integer` and `Array with String` would
satisfy each other, and this program would compile and run where it must report E3016.

<!-- test: conformance-requirement-typed-by-a-generic-instance -->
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
error E3016: specs/associated-types/conformance-requirement-typed-by-a-generic-instance.maxon:13:6: Partial interface implementation: type 'Sack' has 1 method(s) with wrong signature:
  - take(xs StrArray) returns Integer (expected take(xs IntArray) returns Integer)
```


### …and TWO ALIAS SPELLINGS of ONE instance do NOT conform — the comparison reads the spelled alias

The instance identity says whether two requirements name the same LAYOUT; the alias spelled on each side
says whether they name the same TYPE, and a conformance compares the brands (`nominal-generic-alias.md`).
`IntArray` and `AlsoIntArray` are two brands of one instance, so `take(xs AlsoIntArray)` does not implement
`take(xs IntArray)`, and the diagnostic prints the two spellings rather than the instance mint.

<!-- test: error.two-alias-spellings-of-one-generic-instance-do-not-conform -->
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
error E3016: specs/associated-types/error.two-alias-spellings-of-one-generic-instance-do-not-conform.maxon:13:6: Partial interface implementation: type 'Sack' has 1 method(s) with wrong signature:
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


### ⚖ A surplus is REFUSED in either spelling, and what refuses it depends on the interface's `uses`

**Parentheses make the list explicit, so its LENGTH is something the author asserted and can be wrong
about.** Without them the length is decided by the interface's `uses` arity and a trailing comma
legitimately belongs to the outer `implements` list — which is why the parser consumes exactly `arity` items
there. No argument is ever dropped: an interface with no `uses` takes no `with` at all (`E2055`), and any
other count that is not the interface's own, a parenthesized list longer than its `uses` names included,
is `E2056`.

Without the refusal, `implements One with (Integer, Float)` against `interface One uses A` would bind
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
`with (A, B)` moves, and only at arity one. A list longer than the names of an
interface with two or more is `E2056`, and any list against an interface with none is `E2055`.

⚠ **AND THE SURPLUS TYPO IS STILL CAUGHT AT ARITY ONE**, by the check that has the last word about it:
`A` is the tuple, so a `get()` that returns `Integer` disagrees with the requirement — and the sentence
names both types rather than a count.

<!-- test: error.surplus-parenthesized-conformance-argument -->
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
error E3016: specs/associated-types/error.surplus-parenthesized-conformance-argument.maxon:11:6: Partial interface implementation: type 'Holder' has 1 method(s) with wrong signature:
  - get() returns Integer (expected get() returns (Integer, Float))
```


### The SAME program as `an-unparenthesized-argument-for-an-interface-with-no-uses-is-refused`, written with parentheses

An interface with NO `uses` clause at all takes no `with`, so `with (Integer)` is refused as `with Integer`
is, with the same `E2055`.

<!-- test: error.a-where-clause-after-a-conformance-argument-is-not-part-of-its-spelling -->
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
error E2055: <fragment>:9:21: Type 'NoUses' has no associated types
```

A parenthesized list longer than the two or more `uses` names of an interface is refused at the interface
named in `implements`, as `E2056`, whose text names the spelling that fits:

<!-- test: error.surplus-parenthesized-argument-against-two-uses -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Duo uses P, Q
	function first() returns P
	function second() returns Q
end 'Duo'

type Pair implements Duo with (Integer, Integer, Integer)
	let n as Integer

	function first() returns Integer
		return n
	end 'first'

	function second() returns Integer
		return n
	end 'second'
end 'Pair'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2056: specs/associated-types/error.surplus-parenthesized-argument-against-two-uses.maxon:9:22: 'Duo' declares 2 type parameter(s) and is given 3: write 'Duo with (P, Q)'
```


### ⚠ THE FALSE-REJECT GUARD: an interface name that resolves to NOTHING has no arity to be surplus of

An interface no file declares has no arity to be surplus of: a misspelled interface with a two-argument `with (…)`
is not an arity complaint about an interface that was never found. The program's real error is that the name
resolves to nothing, and that is the only sentence it earns.

<!-- test: error.surplus-parenthesized-argument-on-unresolvable-interface -->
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
error E3015: specs/associated-types/error.surplus-parenthesized-argument-on-unresolvable-interface.maxon:11:6: type 'Holder' implements unknown interface 'Onee'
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
is refused. That distinction is the entire reason the surplus refusal removes no capability: an author who genuinely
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


### ⚖ An `extends`-INHERITED `uses` name does NOT count toward the arity, and the verdict is the same either way

The arity of `interface Sub extends Base with Integer` is its OWN `uses` names, none here, and not the names
`Base` declares: `Sub` fixes `Base`'s `Element` at `Integer` in its `extends` and binds nothing of its own, so
widening the count to `Base`'s names would accept an argument nothing then substitutes.

⚠ **`Sub` takes no `with`, so `implements Sub with (Integer)` is `E2055` at the `with`, and so is the same
program without the parentheses (the case below).** An `extends` that means to take the argument declares the
parameter and passes it on (the case after that).

<!-- test: error.surplus-parenthesized-argument-against-an-inherited-uses-name -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Base uses Element
	function get() returns Element
end 'Base'

interface Sub extends Base with Integer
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
error E2055: <fragment>:13:22: Type 'Sub' has no associated types
```


### …and the control: unparenthesized, the same program is the same arity error

The case above with two characters removed. It is refused at the same `with`, as the same `E2055`, before any
signature is compared: the argument is never dropped.

<!-- test: error.an-unparenthesized-argument-for-an-inherited-uses-name-is-refused -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Base uses Element
	function get() returns Element
end 'Base'

interface Sub extends Base with Integer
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
error E2055: <fragment>:13:22: Type 'Sub' has no associated types
```


### An extending interface passes its `uses` name on to the interface it extends

The interface that means to take the argument declares the parameter and passes it on, and implementing it
implies the parent at that argument: `Impl` meets a bound of `Base with Integer`.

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


### A bare `extends` of a generic interface is refused at its type reference

An `extends` names its parent with the arguments it passes on: an interface that declares `uses` is named with
one argument for each of them, and nothing is inherited by a child that writes the parent bare, neither by the
parent's name nor through a conformer that lists both. `interface Sub extends Base` against `Base uses Element`
is `E2056` at `Base`, and the message names the spelling that fits.

<!-- test: error.a-bare-extends-of-a-generic-interface-is-refused-at-its-type-reference -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Base uses Element
	function get() returns Element
end 'Base'

interface Sub extends Base
	function extra() returns Integer
end 'Sub'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2056: specs/associated-types/error.a-bare-extends-of-a-generic-interface-is-refused-at-its-type-reference.maxon:9:23: 'Base' declares 1 type parameter(s) and is given 0: write 'Base with Element'
```

### A bare `float` or `int` names no range, so it binds no associated type, wherever the binding is written

A type argument that names no range is refused where it is written, a binding of an associated type among them: `E2062`
for a bare `float` and `E2061` for a bare `int`, at an `implements` clause, a bound of a type or of a function, an
`extends` clause, a `where` of an interface and an extension's `implements`, as at `Taker with float` written as a type.
A range alias binds it, and a conformer bound to one widens at the interface type that names the same alias.

<!-- test: error.a-bare-float-at-an-implements-clause-binds-no-associated-type -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type FloatRunner implements Taker with float
	let base as Integer

	function take(e FullRangeFloat) returns Integer
		return self.base
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'FloatRunner'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2062: specs/associated-types/error.a-bare-float-at-an-implements-clause-binds-no-associated-type.maxon:8:40: Cannot use bare type 'float' as a type argument; use FullRangeFloat for the whole range, or a ranged typealias instead (e.g. typealias MyType = float(...))
```

<!-- test: error.a-bare-float-binding-is-one-refusal-at-the-clause-not-a-widening -->
The program of the case above that widens the conformer at `Taker with FullRangeFloat`: the one refusal is at the
clause, and the widening that follows it is a consequence of it, not a second message that contradicts itself.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type FloatRunner implements Taker with float
	let base as Integer

	function take(e FullRangeFloat) returns Integer
		return self.base
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'FloatRunner'

function useIt(t Taker with FullRangeFloat) returns Integer
	return t.take(20.0)
end 'useIt'

function main() returns ExitCode
	return try useIt(FloatRunner.create(0)) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2062: specs/associated-types/error.a-bare-float-binding-is-one-refusal-at-the-clause-not-a-widening.maxon:8:40: Cannot use bare type 'float' as a type argument; use FullRangeFloat for the whole range, or a ranged typealias instead (e.g. typealias MyType = float(...))
```

<!-- test: error.a-bare-int-at-an-implements-clause-binds-no-associated-type -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type IntRunner implements Taker with int
	let base as Integer

	function take(e FullRangeInt) returns Integer
		return self.base
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'IntRunner'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2061: specs/associated-types/error.a-bare-int-at-an-implements-clause-binds-no-associated-type.maxon:8:38: Cannot use bare type 'int' as a type argument; use FullRangeInt for the whole range, or a ranged typealias instead (e.g. typealias MyType = int(...))
```

<!-- test: error.a-bare-float-in-a-list-of-bindings-binds-no-associated-type -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Duo uses P, Q
	function both(p P, q Q) returns Integer
end 'Duo'

type Both implements Duo with (float, FullRangeInt)
	let base as Integer

	function both(p FullRangeFloat, q FullRangeInt) returns Integer
		return self.base
	end 'both'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Both'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2062: specs/associated-types/error.a-bare-float-in-a-list-of-bindings-binds-no-associated-type.maxon:8:32: Cannot use bare type 'float' as a type argument; use FullRangeFloat for the whole range, or a ranged typealias instead (e.g. typealias MyType = float(...))
```

<!-- test: error.a-bare-float-at-the-bound-of-a-type-binds-no-associated-type -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type Box uses T where T implements Taker with float
	let item as T
end 'Box'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2062: specs/associated-types/error.a-bare-float-at-the-bound-of-a-type-binds-no-associated-type.maxon:8:47: Cannot use bare type 'float' as a type argument; use FullRangeFloat for the whole range, or a ranged typealias instead (e.g. typealias MyType = float(...))
```

<!-- test: error.a-bare-float-at-the-bound-of-a-function-binds-no-associated-type -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

function run(t T) uses T returns Integer where T implements Taker with float
	return 0
end 'run'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2062: specs/associated-types/error.a-bare-float-at-the-bound-of-a-function-binds-no-associated-type.maxon:8:72: Cannot use bare type 'float' as a type argument; use FullRangeFloat for the whole range, or a ranged typealias instead (e.g. typealias MyType = float(...))
```

<!-- test: error.a-bare-float-at-an-extends-clause-binds-no-associated-type -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

interface Sub uses Other extends Taker with float
	function other(e Other) returns Integer
end 'Sub'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2062: specs/associated-types/error.a-bare-float-at-an-extends-clause-binds-no-associated-type.maxon:8:45: Cannot use bare type 'float' as a type argument; use FullRangeFloat for the whole range, or a ranged typealias instead (e.g. typealias MyType = float(...))
```

<!-- test: error.a-bare-float-at-the-where-of-an-interface-binds-no-associated-type -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

interface Holds uses Item, Inner where Inner implements Taker with float
	function inner() returns Inner
end 'Holds'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2062: specs/associated-types/error.a-bare-float-at-the-where-of-an-interface-binds-no-associated-type.maxon:8:68: Cannot use bare type 'float' as a type argument; use FullRangeFloat for the whole range, or a ranged typealias instead (e.g. typealias MyType = float(...))
```

<!-- test: error.a-bare-float-at-an-extension-implements-binds-no-associated-type -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type Plain
	let base as Integer

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Plain'

extension Plain implements Taker with float
	function take(e FullRangeFloat) returns Integer
		return self.base
	end 'take'
end 'Plain'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2062: specs/associated-types/error.a-bare-float-at-an-extension-implements-binds-no-associated-type.maxon:16:39: Cannot use bare type 'float' as a type argument; use FullRangeFloat for the whole range, or a ranged typealias instead (e.g. typealias MyType = float(...))
```

<!-- test: error.a-bare-float-in-a-typealias-of-an-interface-instance-names-no-range -->
The positions that were already refused stay so: the instance of an interface written as a type, here on the right of a
typealias, takes the same `E2062` as the clauses above.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

typealias FloatTaker = Taker with float

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2062: specs/associated-types/error.a-bare-float-in-a-typealias-of-an-interface-instance-names-no-range.maxon:8:35: Cannot use bare type 'float' as a type argument; use FullRangeFloat for the whole range, or a ranged typealias instead (e.g. typealias MyType = float(...))
```

<!-- test: associated-types.a-binding-written-through-a-range-alias-widens-at-the-same-alias -->
The control: bound through `FullRangeFloat` and through `FullRangeInt`, the conformers meet their requirement, widen at the
interface type that names the same binding, and run. Prints `21 10`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type FloatRunner implements Taker with FullRangeFloat
	let base as Integer

	function take(e FullRangeFloat) returns Integer
		return 21 if e > 19.0 else self.base
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'FloatRunner'

type IntRunner implements Taker with FullRangeInt
	let base as Integer

	function take(e FullRangeInt) returns Integer
		return 10 if e > 1 else self.base
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'IntRunner'

function useFloat(t Taker with FullRangeFloat) returns Integer
	return t.take(20.0)
end 'useFloat'

function useInt(t Taker with FullRangeInt) returns Integer
	return t.take(2)
end 'useInt'

function main() returns ExitCode
	print("{useFloat(FloatRunner.create(1))} {useInt(IntRunner.create(8))}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
21 10
```

<!-- test: associated-types.uses-name-shadowing-a-builtin -->
A `uses` parameter is an identifier, and identifiers can spell builtins. `float`, `bool` and `int` are keywords a `uses`
list cannot hold (E2010), but `ExitCode` and `String` are not, so `interface Taker uses ExitCode` is a legal program in which
`ExitCode` is a type parameter denoting whatever each conformer binds, here `Integer`: `take(e Integer)` conforms to
`take(e ExitCode)`, and the call through `Taker with Integer` takes and gives `Integer`. Returns `31`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses ExitCode
	function take(e ExitCode) returns Integer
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

function useIt(x Taker with Integer) returns Integer
	return x.take(11)
end 'useIt'

function main() returns ExitCode
	return try useIt(Runner.create(20)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

<!-- test: associated-types.assoc-bound-to-exitcode-through-type-parameter -->
An associated type bound to `ExitCode`, a 32-bit range, as a requirement's parameter, called through a constrained type
parameter. A bare bound names no associated type (`E2056`), so `Box uses T, E where T implements Taker with E` names it and
`run` takes an `E`; the instance `Box with (Runner, ExitCode)` passes an `ExitCode` to `take`. Returns `31`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type Runner implements Taker with ExitCode
	let base as Integer

	function take(e ExitCode) returns Integer
		return try base + (e as Integer) otherwise panic("out of range")
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

type Box uses T, E where T implements Taker with E
	let item as T

	function run(c E) returns Integer
		return self.item.take(c)
	end 'run'

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Box'

typealias RunnerBox = Box with (Runner, ExitCode)

function main() returns ExitCode
	return try RunnerBox.create(Runner.create(20)).run(11) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

<!-- test: associated-types.assoc-bound-to-exitcode-through-existential -->
An associated type bound to `ExitCode`, a 32-bit range, as a requirement's parameter, called through an interface value:
the value is declared `Taker with ExitCode`, so the call takes an `ExitCode` and `take` receives `11`. Returns `31`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type Runner implements Taker with ExitCode
	let base as Integer

	function take(e ExitCode) returns Integer
		return try base + (e as Integer) otherwise panic("out of range")
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

function useIt(t Taker with ExitCode, c ExitCode) returns Integer
	return t.take(c)
end 'useIt'

function main() returns ExitCode
	return try useIt(Runner.create(20), c: 11) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

<!-- test: associated-types.assoc-bound-to-float-takes-an-int-actual -->
An associated type bound to `float`, given an integer literal. `Box` constrains `T` to `Taker with Real`, so the literal
`20` handed to `take` is the float `20.0` that `take` compares with `19.0`: the program answers `40`, where an integer
`20` that stayed an integer would answer `20`. Returns `40`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type Runner implements Taker with Real
	let base as Integer

	function take(e Real) returns Integer
		return try base + (20 if e > 19.0 else 0) otherwise panic("out of range")
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

type Box uses T where T implements Taker with Real
	let item as T

	function run() returns Integer
		return self.item.take(20)
	end 'run'

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Box'

typealias RunnerBox = Box with Runner

function main() returns ExitCode
	return try RunnerBox.create(Runner.create(20)).run() as ExitCode otherwise panic("out of range")
end 'main'

typealias Real = float(f64.min to f64.max)
```
```exitcode
40
```

<!-- test: associated-types.assoc-bound-to-float-returned-through-an-alias -->
An associated type bound to a ranged float alias in a RETURN position, implemented by a method declared `returns Real`:
the requirement is `Real` itself, and the method that returns it meets it. Prints `1.5`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Real = float(-1000.0 to 1000.0)

interface Giver uses Element
	function give() returns Element
end 'Giver'

type Runner implements Giver with Real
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
The control for the case above: an associated type bound to `float` in a parameter position, given a float actual, is a
correct program and answers the same. Returns `40`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type Runner implements Taker with Real
	let base as Integer

	function take(e Real) returns Integer
		return try base + (20 if e > 19.0 else 0) otherwise panic("out of range")
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

type Box uses T where T implements Taker with Real
	let item as T

	function run() returns Integer
		return self.item.take(20.0)
	end 'run'

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Box'

typealias RunnerBox = Box with Runner

function main() returns ExitCode
	return try RunnerBox.create(Runner.create(20)).run() as ExitCode otherwise panic("out of range")
end 'main'

typealias Real = float(f64.min to f64.max)
```
```exitcode
40
```

<!-- test: error.a-conformer-binding-a-ranged-alias-is-not-widened-to-the-holding-of-its-integer -->
Two conformers bind one associated type to different types of one machine word: `Integer`, and `Score`, a ranged alias of
it. `useIt` takes a `Taker with Integer`, so `A` is accepted and `B`, which binds `Element` to `Score`, is refused where it is
widened (`E3127`): `useIt` would call `B`'s `take`, whose parameter is range-checked, with an `Integer` such as `5000`. The
refusal compares the types, not their width.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Score = int(0 to 100)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type A implements Taker with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return try base + e otherwise panic("out of range")
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'A'

type B implements Taker with Score
	let base as Integer

	function take(e Score) returns Integer
		return try base + (e as Integer) otherwise panic("out of range")
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'B'

function useIt(t Taker with Integer) returns Integer
	return t.take(5000)
end 'useIt'

function main() returns ExitCode
	return try (useIt(A.create(0)) + useIt(B.create(0))) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3127: <fragment>:39:35: cannot widen 'B' to the existential type 'Taker' with its associated type 'Element' bound to 'Integer' — 'B' binds 'Element' to 'Score'. A dispatch through this value is emitted against the binding the site claims and would reach an impl written for the other one. Write the binding the conformer declares, or widen a conformer that binds 'Element' to 'Integer'
```

<!-- test: associated-types.two-conformers-binding-the-same-type-still-compile -->
The control for the refusal above: two conformers that bind one associated type to the same type are both accepted at
`Taker with Integer`. `(5 + 10) + (6 + 10)`. Returns `31`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type A implements Taker with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return try base + e otherwise panic("out of range")
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'A'

type B implements Taker with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return try base + e otherwise panic("out of range")
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'B'

function useIt(t Taker with Integer) returns Integer
	return t.take(10)
end 'useIt'

function main() returns ExitCode
	return try (useIt(A.create(5)) + useIt(B.create(6))) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

<!-- test: a-conformer-binding-spelled-qualified-agrees-with-the-bare-declaration -->
The same agreement across two spellings. `A`, inside `alpha/`, binds `Element` to `Integer` bare; `B`, in
`beta/`, binds it to `alpha.Integer`. Both name `alpha/`'s one declaration, so the two conformers bind one
type and both are accepted at the `alpha.Taker with alpha.Integer` of `useIt`. `(5 + 10) + (6 + 10)`.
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

// --- file: beta/impl.maxon
export type B implements alpha.Taker with alpha.Integer
	let base as alpha.Integer

	export function take(e alpha.Integer) returns alpha.Integer
		return try base + e otherwise panic("out of range")
	end 'take'

	export static function create(base alpha.Integer) returns Self
		return Self{base: base}
	end 'create'
end 'B'

// --- file: main.maxon
function useIt(t alpha.Taker with alpha.Integer) returns alpha.Integer
	return t.take(10)
end 'useIt'

function main() returns ExitCode
	return try (useIt(alpha.A.create(5)) + useIt(beta.B.create(6))) as ExitCode otherwise panic("out of range")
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
Two conformers bind `Element` to `float` and to `Integer`, but every call here is made on the concrete type, so no value of the interface is ever formed and nothing is asked of the two bindings together. The program builds and answers 51. `(0 + 20) + (11 + 20)`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type FloatRunner implements Taker with Real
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

<!-- test: associated-types.disagreement-in-a-requirement-no-dispatch-reaches -->
`Tally` declares two requirements: `take`, which writes `Element` in a parameter, and `label`, which writes nothing associated. The two conformers bind `Element` differently, and the program goes through the interface only for `label` and calls `take` directly on one concrete type, so no value of the interface is asked for an `Element`. It runs and answers 51 (`20 + 11 + 20`).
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

<!-- test: associated-types.assoc-return-bound-to-a-managed-type-is-released -->
An associated type in a return position bound to a `String`, a managed value, called through a value declared `Maker with String`: the string `make()` returns is the caller's own, longer than 15 bytes so that it has a heap box, and nothing is left unreleased when the program ends. `40 + 11`. Returns `51`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Maker uses Element
	function make() returns Element
end 'Maker'

type Runner implements Maker with String
	let base as String

	function make() returns String
		return self.base.clone()
	end 'make'

	static function create(consumes base String) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

function useIt(m Maker with String) returns Count
	return m.make().byteLength() + 11
end 'useIt'

function main() returns ExitCode
	return try useIt(Runner.create("a string long enough to live on the heap")) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
51
```

<!-- test: associated-types.assoc-return-bound-to-a-machine-word-still-compiles -->
The control for the two cases around it: an associated type in a return position bound to a plain integer, called through `Maker with Integer`. `20 + 11`. Returns `31`.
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

function useIt(m Maker with Integer) returns Integer
	return try m.make() + 11 otherwise panic("out of range")
end 'useIt'

function main() returns ExitCode
	return try useIt(Runner.create(20)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

<!-- test: error.a-conformer-binding-another-type-through-extends-is-not-widened -->
`Base` declares `take(e Element)`; `Derived extends Base` redeclares `uses Element`; `A` binds it to `Integer` and `B` to `Real`, a float. `useIt` takes a `Derived with Integer`, so `A` is accepted and `B`, whose inherited `take` takes a `Real`, is refused where it is widened (`E3127`), as a conformer that disagrees about the interface's own requirements is.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Base uses Element
	function take(e Element) returns Integer
end 'Base'

interface Derived uses Element extends Base with Element
	function extra() returns Integer
end 'Derived'

type A implements Derived with Integer
	let base as Integer

	function take(e Integer) returns Integer
		return try base + e otherwise panic("out of range")
	end 'take'

	function extra() returns Integer
		return 1
	end 'extra'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'A'

type B implements Derived with Real
	let base as Integer

	function take(e Real) returns Integer
		return try base + (20 if e > 19.0 else 0) otherwise panic("out of range")
	end 'take'

	function extra() returns Integer
		return 2
	end 'extra'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'B'

function useIt(t Derived with Integer) returns Integer
	return try t.take(20) + t.extra() otherwise panic("out of range")
end 'useIt'

function main() returns ExitCode
	return try (useIt(A.create(10)) + useIt(B.create(9))) as ExitCode otherwise panic("out of range")
end 'main'

typealias Real = float(f64.min to f64.max)
```
```maxoncstderr
error E3127: specs/associated-types/error.a-conformer-binding-another-type-through-extends-is-not-widened.maxon:49:36: cannot widen 'B' to the existential type 'Derived' with its associated type 'Element' bound to 'Integer' — 'B' binds 'Element' to 'Real'. A dispatch through this value is emitted against the binding the site claims and would reach an impl written for the other one. Write the binding the conformer declares, or widen a conformer that binds 'Element' to 'Integer'
```

<!-- test: associated-types.extends-projected-associated-type-single-conformer -->
One conformer binds `Derived`'s `Element` to a float, and `Base`'s `take` is projected in through `extends`. `useIt` holds it as a `Derived with Real`, so the inherited `take(20.0)` is typed from that binding and takes the float: `(0 + 20) + 11`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Base uses Element
	function take(e Element) returns Integer
end 'Base'

interface Derived uses Element extends Base with Element
	function extra() returns Integer
end 'Derived'

type FloatRunner implements Derived with Real
	let base as Integer

	function take(e Real) returns Integer
		return try self.base + (20 if e > 19.0 else 0) otherwise panic("out of range")
	end 'take'

	function extra() returns Integer
		return 11
	end 'extra'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'FloatRunner'

function useIt(t Derived with Real) returns Integer
	return try t.take(20.0) + t.extra() otherwise panic("out of range")
end 'useIt'

function main() returns ExitCode
	return try useIt(FloatRunner.create(0)) as ExitCode otherwise panic("out of range")
end 'main'

typealias Real = float(f64.min to f64.max)
```
```exitcode
31
```

<!-- test: an-inherited-requirement-returns-the-bound-type-through-the-derived-interface -->
A base interface's requirement that returns its associated type, called through the derived interface, returns the conformer's binding.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Source uses Item
	function take(item Item) returns Item
end 'Source'

interface Sink uses Item extends Source with Item
	function extra() returns Integer
end 'Sink'

type Keeper implements Sink with Integer
	let base as Integer

	function take(item Integer) returns Integer
		return try self.base + item otherwise panic("out of range")
	end 'take'

	function extra() returns Integer
		return 1
	end 'extra'

	static function create() returns Self
		return Self{base: 0}
	end 'create'
end 'Keeper'

function useIt(t Sink with Integer) returns Integer
	return try t.take(50) + t.extra() otherwise panic("out of range")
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
The same call beside a file-scope alias that shares the associated type's name: the result is still the binding.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Item = int(0 to 3)

interface Source uses Item
	function take(item Item) returns Item
end 'Source'

interface Sink uses Item extends Source with Item
	function extra() returns Integer
end 'Sink'

type Keeper implements Sink with Integer
	let base as Integer

	function take(item Integer) returns Integer
		return try self.base + item otherwise panic("out of range")
	end 'take'

	function extra() returns Integer
		return 1
	end 'extra'

	static function create() returns Self
		return Self{base: 0}
	end 'create'
end 'Keeper'

function useIt(t Sink with Integer) returns Integer
	return try t.take(50) + t.extra() otherwise panic("out of range")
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
A derived interface that declares no `uses` of its own and fixes its base's associated type in its `extends` takes and returns that binding, through a type parameter that it alone bounds, beside a file-scope alias of the same name.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Item = int(0 to 3)

interface Source uses Item
	function take(item Item) returns Item
end 'Source'

interface Sink extends Source with Integer
	function extra() returns Integer
end 'Sink'

type Keeper implements Sink
	let base as Integer

	function take(item Integer) returns Integer
		return try self.base + item otherwise panic("out of range")
	end 'take'

	function extra() returns Integer
		return 1
	end 'extra'

	static function create() returns Self
		return Self{base: 0}
	end 'create'
end 'Keeper'

function takeThrough(t T, item Integer) uses T returns Integer where T implements Sink
	return t.take(item)
end 'takeThrough'

function extraThrough(t T) uses T returns Integer where T implements Sink
	return t.extra()
end 'extraThrough'

function small() returns bool
	let one = 1 as Item
	return one == 1
end 'small'

function main() returns ExitCode
	let taken = takeThrough(Keeper.create(), item: 50)
	let total = try taken + extraThrough(Keeper.create()) otherwise panic("out of range")
	if total == 51 and small() 'ok'
		return 0
	end 'ok'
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

<!-- test: associated-types.a-constraint-bound-float-result-cast-to-its-own-alias-is-accepted -->
A value the constraint's binding already types as `Percent` gains nothing from a cast to `Percent`, and the cast is accepted: `read` answers the `Percent` of `a.maxon` (0 to 100), not the `Percent` of `z` (0 to 1) that the program also declares. Returns `90`.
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

	static function create(consumes s S) returns Self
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
	if z.smallOk() 'ok'
		return try trunc(w.read()) as ExitCode otherwise panic("out of range")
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
```exitcode
90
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

<!-- test: associated-types.assoc-return-bound-to-a-generic-instance-is-released -->
The same through a generic instance: `Runner` binds `Element` to `IntBox`, an instance of a record that holds its value, and `make()` called through `Maker with IntBox` hands back an `IntBox` of its own. `20 + 11`. Returns `31`.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	let v as T

	static function create(consumes v T) returns Self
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
		return self.base.clone()
	end 'make'

	static function create(consumes base IntBox) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

function useIt(m Maker with IntBox) returns Integer
	return try m.make().v + 11 otherwise panic("out of range")
end 'useIt'

function main() returns ExitCode
	return try useIt(Runner.create(IntBox.create(20))) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

<!-- test: associated-types.an-associated-type-bound-to-an-interface-is-passed-as-an-interface-value -->
An associated type bound to an interface, as a requirement's parameter: `Runner` binds `Element` to `Shape`, and the call through `Taker with Shape` hands `take` a `Shape` value, whose `area()` it reads. `20 + 11`. Returns `31`.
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
		return try self.base + e.area() otherwise panic("out of range")
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

function useIt(t Taker with Shape) returns Integer
	return t.take(Sq.create(11))
end 'useIt'

function main() returns ExitCode
	return try useIt(Runner.create(20)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

### ⭐⭐ A PARAMETERIZED EXISTENTIAL CARRIES ITS ARGUMENTS INTO THE SIGNATURE, AND THE WIDENING DISCHARGES THE CLAIM

A claim written with the enclosing generic's own TYPE PARAMETER, as in `typealias TakerOfT = Taker with T` inside
`type Box uses T`, says nothing about the program on its own: it says something about each INSTANTIATION of `Box`.
It is settled where a concrete value becomes a value of the interface, which is the WIDENING: a `Box with Integer`
makes the claim `Taker with Integer`, and the value put there must bind what the claim says (`E3127`).

⚠ **A CLAIM THAT CANNOT BE RESOLVED IS REFUSED, NOT ADMITTED.** Inside the generic's own body the parameter is
still opaque, so a value put there against such a claim has no answer, and `E3127` says so, naming the position
that can be resolved.

<!-- test: associated-types.existential-parameter-bound-to-the-enclosing-generics-own-parameter -->
A generic body binds a value's associated position to its own type parameter and calls through it. `Box with Integer` makes the claim `Taker with Integer`, which is what `Runner` binds, so the value is put there and the call is the ordinary one. Returns `31`.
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
The same generic body, instantiated at `String`: the site's claim is `Taker with String` and the value put there is a `Runner`, which binds `Element` to `Integer`. The widening is where the two bindings meet, and it refuses.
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
error E3127: specs/associated-types/error.existential-parameter-claim-disagrees-with-the-widened-conformer.maxon:41:26: cannot widen 'Runner' to the existential type 'Taker' with its associated type 'Element' bound to 'String' — 'Runner' binds 'Element' to 'Integer'. A dispatch through this value is emitted against the binding the site claims and would reach an impl written for the other one. Write the binding the conformer declares, or widen a conformer that binds 'Element' to 'String'
```

<!-- test: associated-types.existential-parameter-with-a-concrete-claim-still-runs -->
The control for the cases around it, in its ordinary shape: a concrete claim that restates what the one conformer binds is accepted. Returns `31`.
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
A `return` puts a value in the interface too, and inside the generic's own body `T` is still opaque. Admitting the claim there would let a `Box with String` hand back a `Runner` that binds `Integer`. Refused, and the sentence names the position that can be resolved.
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
error E3127: specs/associated-types/error.existential-return-claim-cannot-be-resolved-in-the-declaration-view.maxon:30:3: cannot widen 'Runner' to the existential type 'Taker' with its associated type 'Element' bound to 'T' — 'Runner' binds 'Element' to 'Integer'. A dispatch through this value is emitted against the binding the site claims and would reach an impl written for the other one. Write the binding the conformer declares, or widen a conformer that binds 'Element' to 'T'
```

<!-- test: associated-types.existential-field-at-an-opaque-claim-is-filled-through-a-checked-parameter -->
The field position is the third place a value becomes a value of the interface. `Taker with T` is allowed as a field type as well as a parameter one, and the field here is filled from a parameter declared at the same `TakerOfT`, whose claim the call already settled, through a static constructor rather than an instance method. Returns `31`.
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
A direct store into the field is a put of its own, refused by `E3127`. The field is filled by a struct literal inside the generic's own body with a concrete `Runner`; nothing there fixes `T`, so, as a `return` there is, the store is refused rather than admitted for a `Box with String` whose `Runner` binds `Element` to `Integer`.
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
error E3127: specs/associated-types/error.existential-field-at-an-opaque-claim-cannot-be-filled-inside-the-shared-body.maxon:34:10: cannot widen 'Runner' to the existential type 'Taker' with its associated type 'Element' bound to 'T' — 'Runner' binds 'Element' to 'Integer'. A dispatch through this value is emitted against the binding the site claims and would reach an impl written for the other one. Write the binding the conformer declares, or widen a conformer that binds 'Element' to 'T'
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
error E3127: specs/associated-types/error.existential-field-store-through-a-concrete-instance-disagrees-with-the-claim.maxon:43:6: cannot widen 'Runner' to the existential type 'Taker' with its associated type 'Element' bound to 'String' — 'Runner' binds 'Element' to 'Integer'. A dispatch through this value is emitted against the binding the site claims and would reach an impl written for the other one. Write the binding the conformer declares, or widen a conformer that binds 'Element' to 'String'
```

<!-- test: error.a-bare-interface-value-does-not-fill-a-field-that-binds-the-associated-types -->
A value already held at the bare interface `Taker` says nothing about which conformer is inside it, so it does not fill the field `t` of `Box`, which is declared `Taker with T`: `E3005` at the store. A `Box with String` would otherwise hold a `Runner` and hand `take` a `String` where it reads an `Integer`.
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

	static function create(t Taker) returns Self
		return Self{t: t}
	end 'create'
end 'Box'

typealias StrBox = Box with String

function relay(t Taker) returns StrBox
	return StrBox.create(t)
end 'relay'

function main() returns ExitCode
	return try relay(Runner.create(31)).run() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3005: <fragment>:34:10: cannot assign a value of type 'Taker' to field 't' of 'Box', which holds 'Box.TakerOfT'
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
error E3127: specs/associated-types/error.a-generic-conformers-resolved-binding-still-has-to-match.maxon:44:27: cannot widen 'Holder with Integer' to the existential type 'Taker' with its associated type 'Element' bound to 'String' — 'Holder with Integer' binds 'Element' to 'Integer'. A dispatch through this value is emitted against the binding the site claims and would reach an impl written for the other one. Write the binding the conformer declares, or widen a conformer that binds 'Element' to 'String'
```
<!-- test: error.a-bare-interface-value-is-not-passed-where-the-associated-types-are-bound -->
The same through an argument. `relay` forwards a bare `Taker` to the parameter `Taker with String` of `StrBox.create`: `E3005` at the call. The `Runner` inside binds `Element` to `Integer`, so `take` would otherwise read a `String` as an `Integer`.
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

typealias StrBox = Box with String

function relay(t Taker) returns Integer
	return StrBox.create(0).run(t, c: "hello")
end 'relay'

function main() returns ExitCode
	return try relay(Runner.create(20)) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3005: <fragment>:36:26: argument type mismatch for 't': expected 'Taker with String', got 'Taker'
```

<!-- test: error.a-bare-interface-value-is-not-returned-where-the-associated-types-are-bound -->
A bare `Taker` is not returned as a `Taker with T` either, so it cannot be passed on to a parameter that claims its binding: `E3005` at the `return` of `pass`.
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

	function pass(t Taker) returns TakerOfT
		return t
	end 'pass'

	function use(t TakerOfT, c T) returns Integer
		return try t.take(c) + self.seed otherwise panic("out of range")
	end 'use'

	static function create(seed Integer) returns Self
		return Self{seed: seed}
	end 'create'
end 'Box'

typealias StrBox = Box with String

function main() returns ExitCode
	let b = StrBox.create(0)
	return try b.use(b.pass(Runner.create(20)), c: "hi") as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3005: <fragment>:25:3: Cannot return 'Taker' from function declared to return 'Taker with T'
```

<!-- test: associated-types.two-conformers-disagree-but-every-dispatch-site-names-its-binding -->
`String` beside `Integer`: each call goes through a value that names its own binding, so each is typed from the binding only its own conformers can arrive at (`E3127` refuses the rest). It compiles and answers 61.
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
`Bag with (Integer, Cursor with Integer)` says `Iter` is held at `Cursor` and that whatever cursor arrives yields `Integer`, so `b.cursor().item()` is typed from the site, and `TextCur`, which binds `Item` to `String`, is beside it in the same program. It answers 11 (7 from the bag, 4 from the length of `"nope"` through a direct call on the other cursor).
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
The site claims `Cursor with Integer` at a held position: `IntBag` is `Bag with (Integer, IntCursor)`. `GoodBag` binds `Iter` to a cursor yielding `Integer` and is accepted; `BadBag` binds it to `TextCur`, a cursor yielding `String`, and is refused where it is widened, with the refusal at the nested level: `Cursor`, not `Bag`, and `TextCur`, not `BadBag`.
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
		return self.s.clone()
	end 'item'

	static function create(consumes s String) returns Self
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
	return try (firstOf(GoodBag.create(7)) + firstOf(BadBag.create(1))) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3126: <fragment>:69:43: 'BadBag' binds 'Bag's associated type 'Iter' to 'TextCur', and the 'Bag with (Integer, Cursor with Integer)' it is put in here holds 'Iter' at the interface type 'Cursor with Integer' — a value widened to it has each value of a held associated type put in a value of that interface, so the binding must implement it, and 'TextCur' does not implement 'Cursor with Integer'. Declare the conformance, or hold 'Iter' at an interface that 'TextCur' implements
```

<!-- test: a-holding-written-in-an-instance-inline-in-an-alias-is-accepted -->
A holding can be written by an instance inline in the arguments of another alias: `Bags` is an `Array` of `Bag with (Integer, IntegerCursor)`, with no alias of its own for the bag. `UpBag` and `DownBag` bind `Iter` to two different cursors, and both are put in that one array, since each binds what the inline instance claims. A loop over the array hands each bag to `total`, which walks the cursor its own bag handed back: `1 + 2 + 3 + 4` and `300 + 200 + 100`. Prints `2` and `610`.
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

	function advance(mutates self) throws IterationError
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
		return try self.pos * 100 otherwise panic("out of range")
	end 'current'

	function advance(mutates self) throws IterationError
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

function total(source Bag with (Integer, IntegerCursor)) returns Integer
	var sum = 0 as Integer
	for item in source 'walk'
		sum = try sum + item otherwise panic("out of range")
	end 'walk'
	return sum
end 'total'

function main() returns ExitCode
	var bags = Bags.create(0)
	bags.push(UpBag.create(4))
	bags.push(DownBag.create(3))
	print("{bags.count()}\n")
	var sum = 0 as Integer
	for bag in bags 'each'
		sum = try sum + total(bag) otherwise panic("out of range")
	end 'each'
	print("{sum}\n")
	return 0
end 'main'
```
```stdout
2
610
```
```exitcode
0
```

<!-- test: error.a-binding-written-in-an-instance-inline-disagrees-with-the-conformers -->
The conformer binds `Element` to `Integer`, and `Seq with Text` is written inline in the arguments of `TextSeqs`. That instance claims the binding of what it holds: putting the `Upto` in the array is refused where it is widened, naming `Seq`, exactly as it is when `TextSeqs` names `Seq with Text` directly.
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

	function advance(mutates self) throws IterationError
		if self.pos >= self.limit 'atTheLast'
			throw IterationError.exhausted
		end 'atTheLast'
		self.pos = self.pos + 1
	end 'advance'
end 'Upto'

typealias TextSeqs = Array with (Seq with Text)

function total(consumes source Seq with Integer) returns Integer
	var walker = source
	var sum = 0 as Integer
	for item in walker 'walk'
		sum = try sum + item otherwise panic("out of range")
	end 'walk'
	return sum
end 'total'

function main() returns ExitCode
	var seqs = TextSeqs.create(0)
	seqs.push(Upto.create(3))
	print("{seqs.count()}\n")
	let up = Upto.create(3)
	print("{total(up)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3127: <fragment>:44:7: cannot widen 'Upto' to the existential type 'Seq' with its associated type 'Element' bound to 'Text' — 'Upto' binds 'Element' to 'Integer'. A dispatch through this value is emitted against the binding the site claims and would reach an impl written for the other one. Write the binding the conformer declares, or widen a conformer that binds 'Element' to 'Text'
```


### An INHERITED requirement is substituted by the binding passed on to the interface that DECLARED it

⭐⭐ **CONFORMING TO A DESCENDANT MUST NOT DESTROY THE ANCESTOR'S BINDING.** `Element` is *Cursor's*
`uses` name, so a requirement that mentions it means whatever the conformance binds `Cursor`'s `Element` to —
including when the requirement arrives in `BiCursor`'s slot list through `extends`. `BiCursor` declares its
own `uses Element` and passes it on (`extends Cursor with Element`), so `implements BiCursor with Pos` binds
`Cursor`'s `Element` to `Pos`, and a `collectInterfaceMethods` that substituted every slot under the ROOT
entry's bindings alone would compare the inherited `current() returns Element` raw — `E3016 …
current() returns Pos (expected current() returns Element)` against a program that must compile and run.

<!-- test: associated-types.extends.inherited-requirement-substituted-by-the-binding-passed-on -->
```maxon
interface Cursor uses Element
	function current() returns Element
end 'Cursor'

interface BiCursor uses Element extends Cursor with Element
	function retreat(mutates self)
end 'BiCursor'

typealias Pos = int(0 to 100)

type Walker implements BiCursor with Pos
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

A clause may conform to the descendant and to the ancestor both. The two routes to `Cursor`'s `Element` agree,
and the answer is a SEARCH of the whole `implements` clause and not a look-behind, because an author may
write the descendant first, so an order-dependent answer here would be a defect.

<!-- test: associated-types.extends.the-sibling-conformance-may-be-written-after-the-descendant -->
```maxon
interface Cursor uses Element
	function current() returns Element
end 'Cursor'

interface BiCursor uses Element extends Cursor with Element
	function retreat(mutates self)
end 'BiCursor'

typealias Pos = int(0 to 100)

type Walker implements BiCursor with Pos, Cursor with Pos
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

The case above conforming to `Cursor` alone — the `BiCursor` interface still declared and `retreat()` still
present, so the only thing removed is the CONFORMANCE to `BiCursor`. It does not depend on the inherited-requirement
substitution, which is what attributes a future regression to the `extends` half rather than to conformance
generally.

<!-- test: associated-types.extends.the-ancestor-conformance-alone-still-answers -->
```maxon
public interface Cursor uses Element
	function current() returns Element
end 'Cursor'

public interface BiCursor uses Element extends Cursor with Element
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


### …and a bare `extends` leaves the name unbound, so it is refused where it is written

⚖ The binding comes from an argument, never from an inheritance of ARITY: `interface BiCursor extends Cursor`
passes `Cursor`'s `Element` nothing, and `implements BiCursor` writes no conformance to `Cursor`, so nothing
would bind `Element` and the requirement could only be compared as written. The `extends` is refused where it
is written, at `Cursor`, as `E2056`, and its message names the spelling that fits.

<!-- test: error.extends.a-bare-extends-leaves-the-inherited-name-unbound -->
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
```maxoncstderr
error E2056: specs/associated-types/error.extends.a-bare-extends-leaves-the-inherited-name-unbound.maxon:6:28: 'Cursor' declares 1 type parameter(s) and is given 0: write 'Cursor with Element'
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
```maxon
interface Cursor uses Element
	function current() returns Element
end 'Cursor'

interface BiCursor uses Element extends Cursor with Element
	function retreat(mutates self)
end 'BiCursor'

typealias Pos = int(0 to 100)

type Walker implements Cursor with Pos, BiCursor with Pos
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
error E3016: specs/associated-types/error.extends.wrong-signature-under-an-inherited-binding-names-the-substituted-type.maxon:12:6: Partial interface implementation: type 'Walker' has 2 method(s) with wrong signature:
  - current() returns String (expected current() returns Pos)
  - retreat() does not declare 'mutates self' (expected retreat(mutates self), as BiCursor declares it)
```


### …and a clause that disagrees with itself about an inherited name is refused

⚖ `Child` declares `uses Element` and passes it to `Parent`, and the clause binds the name twice: `Child with Whole`
and `Parent with Real`. A type implements an interface once, at one binding, and the two routes to `Parent`
bind it at `Whole` and at `Real`, so the clause is refused where it adds the second (E3995).

<!-- test: error.extends.a-clause-binding-one-inherited-name-two-ways-is-refused -->
```maxon
interface Parent uses Element
	function current() returns Element
end 'Parent'

interface Child uses Element extends Parent with Element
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
error E3995: specs/associated-types/error.extends.a-clause-binding-one-inherited-name-two-ways-is-refused.maxon:14:42: 'Walker' implements 'Parent' twice, as 'Parent with Whole' through 'Child with Whole' and as 'Parent with Real' directly, and a type implements an interface once, at one binding: bind it alike in both, or implement only one of them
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
error E3016: specs/associated-types/error.w61.wrong-signature-under-an-expanded-alias-names-the-expanded-type.maxon:13:6: Partial interface implementation: type 'Crate' has 1 method(s) with wrong signature:
  - absorb(value OtherStore) returns void (expected absorb(mutates self, value Array with Num) returns void)
```

<!-- test: conformers-binding-an-associated-type-differently-are-each-dispatched-through-a-receiver-claiming-theirs -->
Two conformers bind one associated type to different types, and every call site claims the binding it reaches, so each is typed from its own binding.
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
		return try trunc(x + self.base) otherwise panic("out of range")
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
The result of `give` is the associated type. Called through a value of the bare `Giver`, nothing says what it is, so it cannot be the float a conformer bound: the call is refused, and the call of `tag`, whose result does not name the associated type, is not.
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
error E3120: <fragment>:26:11: 'Giver.give' names the associated type 'Element', and a value of the bare 'Giver' holds a value of any type that implements it, whatever that type binds 'Element' to, so nothing here says what the call takes or gives: declare the value at 'Giver with <binding>', which says it
```

<!-- test: error.dispatched-associated-type-bound-to-a-string-beside-an-int -->
`IntRunner` binds `Taker`'s `Element` to `Integer` and `TextRunner` binds it to `String`. `useIt` calls `take` through the bare `Taker`, which holds either, so nothing says what `take` is handed: the call is refused (`E3120`), where a `Taker with Integer` would say it.
```maxon
typealias Integer = int(i64.min to i64.max)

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

function useIt(t Taker) returns Integer
	return t.take(20)
end 'useIt'

function main() returns ExitCode
	return try (useIt(IntRunner.create(0)) + useIt(TextRunner.create(11))) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3120: <fragment>:33:11: 'Taker.take' names the associated type 'Element', and a value of the bare 'Taker' holds a value of any type that implements it, whatever that type binds 'Element' to, so nothing here says what the call takes or gives: declare the value at 'Taker with <binding>', which says it
```

<!-- test: error.dispatched-associated-type-bound-to-a-float-beside-an-int -->
`IntRunner` binds `Taker`'s `Element` to `Integer` and `FloatRunner` binds it to `FullRangeFloat`. `useIt` calls `take` through the bare `Taker`, which holds either, so nothing says whether the argument is a word or a float: the call is refused (`E3120`), where a `Taker with Integer` would say it.
```maxon
typealias Integer = int(i64.min to i64.max)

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

type FloatRunner implements Taker with FullRangeFloat
	let base as Integer

	function take(e FullRangeFloat) returns Integer
		return try base + (20 if e > 19.0 else 0) otherwise panic("out of range")
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'FloatRunner'

function useIt(t Taker) returns Integer
	return t.take(20)
end 'useIt'

function main() returns ExitCode
	return try (useIt(IntRunner.create(11)) + useIt(FloatRunner.create(0))) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3120: <fragment>:33:11: 'Taker.take' names the associated type 'Element', and a value of the bare 'Taker' holds a value of any type that implements it, whatever that type binds 'Element' to, so nothing here says what the call takes or gives: declare the value at 'Taker with <binding>', which says it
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
error E3127: specs/associated-types/error.an-extension-declared-binding-is-checked-against-the-receivers-claim.maxon:55:10: cannot widen 'A' to the existential type 'Sink' with its associated type 'Item' bound to 'String' — 'A' binds 'Item' to 'Integer'. A dispatch through this value is emitted against the binding the site claims and would reach an impl written for the other one. Write the binding the conformer declares, or widen a conformer that binds 'Item' to 'String'
```


<!-- test: error.a-same-named-alias-in-another-file-is-another-binding -->
Two files each export a `Num`, one over `int` and one over `float`, and each binds `Taker`'s `Element` to its own. A binding is the declaration its name means, not the name: the two are two types, so `useIt`, which takes `Taker with alpha.Num`, accepts the `Taker` of `alpha` and refuses the one of `beta` where it is passed, exactly as a binding of another type is.
```maxon
// --- file: shared/t.maxon
export interface Taker uses Element
	function take(e Element) returns ExitCode
end 'Taker'

// --- file: main.maxon
function useIt(t shared.Taker with alpha.Num) returns ExitCode
	return t.take(20)
end 'useIt'

function main() returns ExitCode
	return try useIt(alpha.makeInt()) + useIt(beta.makeFloat()) otherwise panic("out of range")
end 'main'

// --- file: alpha/a.maxon
export typealias Num = int(i64.min to i64.max)

type IntRunner implements shared.Taker with Num
	let base as Num

	static function create(base Num) returns Self
		return Self{base: base}
	end 'create'

	function take(e Num) returns ExitCode
		return try (self.base + e) as ExitCode otherwise panic("out of range")
	end 'take'
end 'IntRunner'

export function makeInt() returns shared.Taker with Num
	return IntRunner.create(11)
end 'makeInt'

// --- file: beta/b.maxon
export typealias Num = float(f64.min to f64.max)

typealias Count = int(0 to 100)

type FloatRunner implements shared.Taker with Num
	let base as Count

	static function create(base Count) returns Self
		return Self{base: base}
	end 'create'

	function take(e Num) returns ExitCode
		return (self.base + (20 if e > 19.0 else 0)) as ExitCode
	end 'take'
end 'FloatRunner'

export function makeFloat() returns shared.Taker with Num
	return FloatRunner.create(0)
end 'makeFloat'
```
```maxoncstderr
error E3005: specs/associated-types/error.a-same-named-alias-in-another-file-is-another-binding.maxon:13:38: argument type mismatch for 't': expected 'Taker with alpha.Num', got 'Taker with beta.Num'
```
