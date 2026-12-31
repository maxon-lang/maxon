# Maxon Quick Reference

## Types

| Type | Description | Example |
|------|-------------|---------|
| `int` | 64-bit signed integer | `42`, `-17` |
| `float` | Floating-point, 64-bit | `3.14`, `-2.5` |
| `float32` | Floating-point, 32-bit, through a typealias `float32(lo to hi)` | `3.14`, `-2.5` |
| `bool` | Boolean | `true`, `false` |
| `character literal` | Grapheme cluster | `'A'`, `'é'` |
| `string literal` | UTF-8 string | `"hello"` |
| `byte string literal` | ByteArray from string | `b"hello"` |
| `cstring` | NUL-terminated UTF-8 pointer, nameable only in sources of the `stdlib/` and `runtime/` the running compiler compiles with and of the `maxon-bin/` of the checkout that built it or pins it as its seed (E3185 elsewhere) | `s.cstr()` |

## Ranged Type Aliases

All numeric types in type positions require a `typealias` with range constraints (`bool` is exempt):

```maxon
typealias Port = int(0 to 65535) // inclusive upper bound

typealias Idx = int(0 upto 100) // exclusive upper bound (0-99)

typealias Pct = float(0.0 to 100.0)

typealias FullInt = int(i64.min to i64.max) // type.min/type.max for full range

typealias Handle = int(0 to u32.max) // full u32 range

typealias Tally = int(0 to u64.max) // unsigned QUANTITY — doors refuse a negative
```

An upper bound above `i64.max` makes a range unsigned: it compares, divides, range-checks and prints
unsigned. An integer literal reaches `u64.max`; one above `i64.max` needs a type that admits it
(`18446744073709551615 as Tally`, or a `Tally` parameter), and is **E2011** anywhere else.

`+`, `-` and `*` over a quantity of `int(0 to u64.max)` are range-checked where they are computed: a carry
past `u64.max`, a borrow (`a.count() - b.count()` with `b` larger) or an overflowing product fails with
`ArithmeticError.overflow`, so the operation is covered by a `try` (E3057 otherwise) unless the range analysis proves it
safe, and a constant expression that leaves the range is **E3005**. Unary `-` over one is **E3218**. Arithmetic meant to
wrap modulo 2^64, and bit work with `shl`, is written over a `bits(64)` alias.

A raw bit pattern is a different thing from a quantity and has its own spelling. `bits(n)` admits
every value `n` bits can hold, so `bits(64)` is unguarded — which is what an address, a hash or a
mask needs — while any narrower width is checked like a narrow range. Legal widths: 1, 2, 4, 8, 16,
32, 64 (any other is E3148).

```maxon
typealias Hash = bits(64) // every pattern is a value; no door check

typealias Flags = bits(32) // narrower than 64: checked like a narrow range

typealias Nibble = bits(4) // four bits, stored in a byte
```

Range identifiers as expressions:
```maxon
function main() returns ExitCode
	let x = u16.max // 65535 — usable anywhere a literal is valid
	if x == u16.max then return 0 // comparisons, arithmetic, etc.
	return 1
end 'main'
```

Construction and range checks:
```maxon
typealias Port = int(0 to 65535)

function toPort(n Count) returns Port
	return try n as Port otherwise 0 // a value that may be out of range is converted under a `try`
end 'toPort'

function main() returns ExitCode
	let p = 8080 as Port // a literal that fits is converted at compile time
	_ = toPort(70000)
	return 0
end 'main'
```

A constant that does not fit (`70000 as Port`) is a compile error; a value that may not fit is converted under a `try`, which gives the
failure to the `otherwise`.

Subtypes: an alias that `implements` another widens to it, and to its ancestors, with no cast:
```maxon
typealias BlockId = int(0 to u64.max) implements ElementIndex // indexes any Array

typealias LoopHead = int(0 to 1000) implements BlockId // range fits the parent's (E3178)
```
An ancestor narrows to a subtype only by cast; two subtypes of one parent are different types. A result of
arithmetic takes the type of the place it goes to, and is otherwise an unnamed range
([Arithmetic](LANGUAGE_REFERENCE.md#arithmetic)). `Array` indexes are `ElementIndex`; `count()` is a `Count`,
which implements `ElementIndex`.

Every typealias declaration is its own type — two files declaring one name over one range included — and
`as` converts between them.

A number is stored everywhere (locals, fields, elements, payloads and module-level bindings) in the smallest of 1, 2, 4 and 8 bytes that holds its range, a `bool` in 1. All arithmetic uses 64-bit operations regardless of storage type.

Standard library aliases: `ExitCode`, `HashValue`, `Codepoint`, `NetworkPort`, `Count`, `FullRangeInt` (`int(i64.min to i64.max)`), `FullRangeFloat` (`float(f64.min to f64.max)`) and `FullRangeFloat32` (`float32(f32.min to f32.max)`). Each module also defines its own domain-specific numeric aliases (e.g. `String`'s `BytePos` and `GraphemeIndex`, `Json`'s `JsonFloat`) — declare a local typealias for your own domain.

## Literals

```maxon
function main() returns ExitCode
	// Integers
	let decimal = 42
	let hex = 0xFF
	let binary = 0b1010
	let octal = 0o777
	let separated = 1_000_000 // with separators
	// Floats (must have decimal point)
	let pi = 3.14
	// Characters
	let letter = 'A'
	let newline = '\n'
	let quote = '\''
	// Strings
	let name = "Ada"
	let n = 7
	let f = 2.5
	let greeting = "Hello, {name}!" // interpolation with {}
	let padded = "{n:04}" // format specifier: zero-pad to width 4
	let places = "{f:.2}" // format specifier: 2 decimal places
	let quoted = "{name:q}" // quoted and escaped as a Maxon literal (String or Character); "{name:8q}" pads the quoted text
	let escapes = "Line1\nLine2" // escape sequences: \n \t \r \0 \\ \" \{ \} \xNN \uXXXX
	// Byte strings (ByteArray, one byte per char)
	let data = b"data" // chars up to U+00FF encode as a single Latin-1 byte
	let raw = b"\xFF\x00" // \xNN for raw bytes; chars above U+00FF are rejected (E1004)
	print("{greeting} {padded} {places} {quoted} {escapes} {data.count()} {raw.count()}\n")
	print("{decimal} {hex} {binary} {octal} {separated} {pi} {letter} {newline} {quote}\n")
	return 0
end 'main'
```

## Operators

| Precedence | Operators |
|------------|-----------|
| Highest | `.` `()` |
| Unary | `-` `not` |
| Cast | `as` (`-x as Small` is `(-x) as Small`) |
| Multiplicative | `*` `/` `mod` |
| Additive | `+` `-` |
| Shift | `shl` `shr` |
| Comparison | `==` `!=` `<` `>` `<=` `>=` |
| AND | `and` |
| XOR | `xor` |
| OR | `or` |
| Range | `to` `upto` |
| Lowest | `if`...`else` (conditional) |

`and`, `or`, `xor`, `not` are context-dependent: logical on `bool`, bitwise on `int`.
Bool `and`/`or` short-circuit: `false and _` skips the right side; `true or _` skips the right side. Integer `and`/`or` always evaluate both.
`==` on a record type requires the type to implement `Equatable` (error E3005 if not).
`==`/`!=` on Equatable types — including generic collections like `Array`/`ByteArray` — compare by content (dispatch to `equals()`); two distinct arrays with equal elements are `==`.
There is no identity operator: a record has one owner, so two names never reach one record.
Integer `+`, `-`, `*`, `/`, `mod`, unary `-`, `not`, `shl` and `as` can fail with an `ArithmeticError` (`overflow`, `divisionByZero`, `negativeShift`) and are covered by a `try`, or the compiler refuses them (E3057): `try a / b otherwise 0`, or give the operands ranges that rule the failure out, or guard with an `if` the range analysis can read (`if b != 0`). A `try` over operations that cannot fail is E3944 (it says nothing can fail there). A constant-0 divisor is a compile error (E3103). Float `/` never fails (`1.0 / 0.0` is infinity); `mod` takes integers only.
`shl`, `shr` work on integers only. `shr` fills by the **left** operand's signedness — arithmetic (sign-fill) on a signed operand, logical (zero-fill) on an unsigned one (`int(0 to u64.max)`) or a `bits(n)` pattern. The count is not masked. A `shl` that moves bits out fails with `overflow` over a quantity (an integer alias or an unnamed range), drops them over a `bits(n)` pattern, and between two constants of no alias must fit between `i64.min` and `u64.max` (`1 shl 64` gives E3005); `shr` never fails for a large count. A **negative** count is an error (E2054 when constant, `ArithmeticError.negativeShift` otherwise, covered by a `try`). See [Shift Operators](LANGUAGE_REFERENCE.md#shift-operators).

## Conditional Expression

```text
<true_value> if <condition> else <false_value>
```

Binds looser than all binary operators. Condition must be `bool`. Both arms must produce the same type.

```maxon
function pick(a Count, b Count, c Count, d Count, flag bool) returns Count
	let x = try a + b if flag else c * d otherwise 0 // (a + b) if flag else (c * d)
	return x
end 'pick'

function main() returns ExitCode
	let enabled = true
	let s = 80
	let label = "yes" if enabled else "no"
	// Chaining (right-associative)
	let tier = "gold" if s > 90 else "silver" if s > 70 else "bronze"
	// Inside string interpolation
	print("Status: {"on" if enabled else "off"} {label} {tier} {pick(1, b: 2, c: 3, d: 4, flag: true)}\n")
	return 0
end 'main'
```

## Variables

**`let` is a read-only place; `var` is a place the function may change.** A `let` local, field or parameter is not
reassigned and is not written through either: a store into a field of it, a `mutates` method call on it or passing it
to a `mutates` parameter is E2013. Use `var` where the value changes. A `var` that is never reassigned is not an error
of the compiler, and a local that nothing reads is a lint rule (E3219), which `maxon lint` checks and `build` leaves out.

```maxon
typealias Coord = int(0 to 1000)

type Origin
	export var x as Coord
	export var y as Coord
	static let zero = Origin{x: 0, y: 0} // struct literal: own type only
	static let MAX = 100 as Coord // compile-time constant
	static let data = [10 as Coord, 20 as Coord, 30 as Coord] // array literal
end 'Origin'

type Point
	export var x as Coord
	export var y as Coord

	static function create(x Coord, y Coord) returns Point
		return Point{x: x, y: y}
	end 'create'
end 'Point'

let MAX_SIZE = 1024 // top-level constant (outside functions)

function bump(mutates p Point) // the caller sees the change and passes no marker
	p.x = 99
end 'bump'

function sideEffect() returns Count
	return 1
end 'sideEffect'

function main() returns ExitCode
	let x = 42 // a constant: fits any alias its value fits
	var y = 10 as Count // a var names its alias (E2004 without the cast)
	y = 11
	_ = sideEffect() // discard: no binding
	// x = 1 // E2013: 'x' is a let and cannot be reassigned
	var a = Point.create(1, y: 2)
	var b = a.clone() // an independent deep copy (the type must be Copyable)
	b.x = 5 // a.x is unchanged: a and b are two records
	bump(a)
	let m = a // a is a var: its record MOVES into m; reading a afterwards is E3102
	a = Point.create(9, y: 9) // assigning a makes it usable again
	print("{x} {y} {m.x} {a.x} {b.x} {MAX_SIZE}\n")
	return 0
end 'main'
```

**Ownership:** a record, union, `String` or collection has one owner. Binding it (`let b = a`), assigning it, storing
it in a field, passing it to a `consumes` parameter and returning it **move** it, and reading the old name afterwards
is E3102; a number, `bool`, enum or other scalar is copied. `a.clone()` is a deep copy that every `Copyable` type has
(a type that is `noncopyable` has none: E3918). Every other access is a borrow that cannot outlive the call or match
that made it: a `let` parameter is a read-only borrow, a `mutates` parameter a writable one, and moving a borrow
anywhere is E3900 (E3901 for a part of a value that stays in use): `clone()` is the fix. Reading an element of a
collection lends it, so a copy is written `.clone()` where one is meant. A `var x as T` with no value must be assigned
on every path before it is read (E3902).

**Parameter conventions:** a parameter is `let` (no marker), `mutates` (written; the caller sees the change) or `consumes`
(the callee owns it). A method's receiver is `self`, `mutates self`, `consumes self` or `destructs self`. A place passed
`mutates` or `consumes` overlaps no other argument of the call (E3186). A temporary is not changed: a `mutates self` method
on a call's result is E2013, so bind it to a `var` first. Where a call that throws fails, its `mutates` argument has what
the function last gave it.

**Read-only data:** a constant (a `let` bound to a literal or another constant), a `freeze` result and the contents of a
frozen value (see "Frozen values") are read, never written: a write through them is E3197. The initializer of a
module-level `let` or a `static let` calls nothing but a literal factory (E3220):
[Constant Data](LANGUAGE_REFERENCE.md#constant-data).

**Auto-conformance:** the compiler gives a record `Cloneable` and `Equatable` where its fields have them; numbers,
`String` and `Array` have both. A type that holds a value that cannot be dropped declares a destructor and is
`noncopyable`; see MEMORY_MANAGEMENT.md.

**Self-field shadowing:** inside an instance method, a local, parameter, match binding or loop variable cannot have the
name of a field of the type (E3006).

## Tuples

```maxon
typealias Score = int(0 to 1000)

function minMax(a Score, b Score) returns (Score, Score) // tuple as a function result
	return (a, b)
end 'minMax'

function main() returns ExitCode
	let t = (10, 20) // tuple literal
	let first = t.0 // 10
	let second = t.1 // 20
	let (lo, hi) = minMax(3, b: 7) // destructuring declaration (creates new variables)
	var x = 0 as Score
	var y = 0 as Score
	(x, y) = minMax(3, b: 7) // tuple assignment (assigns to existing variables): x = 3, y = 7
	(x, _) = minMax(4, b: 8) // discard individual elements with _
	print("{first} {second} {lo} {hi} {x} {y}\n")
	return 0
end 'main'
```

**Tuple assignment rules:**
- All named targets must already exist as `var` (mutable) variables
- `let` variables cannot be targets (E2013)
- Name count must match tuple element count (E3005)
- `_` discards the element without binding

**A function returns what it makes:** one value, or a tuple of several. A function that can find nothing or can fail
`throws`, a question of whether something is there is a `bool` predicate, and a `mutates` parameter is for a value that
the caller already has. A tuple of up to four integers, `bool`s or enums costs no allocation and comes back in registers;
one with a managed element costs a box where the call is not inlined.

## Functions

```maxon
typealias Amount = int(0 to 1000000)

typealias Amounts = Array with Amount

function add(a Amount, b Amount) returns Amount throws ArithmeticError
	return try a + b // the sum may leave Amount's range
end 'add'

function greet(name String, title String = "Mr.") // string default
	print("Hello, {title} {name}\n")
end 'greet'

function process(items Amounts = [10, 20, 12]) returns Count // array default
	return items.count()
end 'process'

// Any literal expression is supported as a default value:
// integers, floats, bools, strings, arrays, enum cases,
// struct construction, character literals, byte string literals
// Caller-location defaults: legal ONLY as a parameter default, expanded at
// the CALL SITE, so each caller supplies its own. Use both or neither --
// a line number whose file is unknown names a line in no particular file.
function check(ok bool, from String = __file__, at SourceLineNumber = __line__) returns bool
	printError("{from}:{at}\n") // the CALLER's file and line
	return ok
end 'check'

function main() returns ExitCode
	// Calling: first arg positional, rest named.
	// The first arg may be named only when its parameter has a default
	// (E2052 otherwise); omitting a label on the second-or-later arg is E2053.
	greet("Smith", title: "Dr.")
	_ = check(true)
	print("{process()}\n")
	return 0
end 'main'
```

`__line__` is a `SourceLineNumber` (`int(1 to i32.max)`), `__file__` a `String` relative to the compile root,
`/`-separated (never absolute). An explicitly passed argument wins; the default is not expanded at all. Anywhere but
a parameter's whole default, including a struct field default, either is E2060.

**Parameter passing:** a parameter is `let` (a read-only borrow), `mutates` (a writable borrow: the callee's writes
reach the caller's place, which must be a `var`, a `mutates` parameter or a field of one) or `consumes` (the callee owns
the value; a place passed there moves). The marker comes before the name (`mutates total Tally`). Passing a `let` to a
`mutates` parameter is E2013. A parameter that is not `mutates` may have a default.

**Discarded results:** `_ = f()` discards a result, and `_ =` takes a value something made (`_ = x` of an existing value
is E3067). The rules that a pure function's result must be used (E3064) and an impure one's discarded on purpose (E3065)
are lint rules, which `maxon lint` checks and `build` and `check` leave out.

**One declaration per name:** a function name is declared once per directory, a method name once per type, and a
requirement name once per interface; a second declaration is E3006. Give each function its own name, or use a default
parameter for an optional argument.

**Discarding parameters:** use `_` as a parameter name for one the function does not read: `function onClick(_ MouseEvent)`.

**Lazy parameters:** `lazy` in place of a convention runs the argument only where the callee reads the parameter. It is
read at most once on each path (E3985), and the argument holds no `try`, `await` or closure (E3984) and moves nothing of
the caller's (E3983). Its value ends with the statement that reads the parameter: bind a `.clone()` of it to keep it
(E3927). See [Lazy Parameters](LANGUAGE_REFERENCE.md#lazy-parameters).

```maxon
function report(verbose bool, lazy message String)
	if verbose then print("{message}\n")
end 'report'

function describe() returns String
	print("describing\n")
	return "details"
end 'describe'

function main() returns ExitCode
	report(false, message: describe()) // describe() does not run
	report(true, message: describe())
	return 0
end 'main'
```

```stdout
describing
details
```

**Generic functions:** a free function or `static` method declares type parameters with `uses` and constrains them
with `where T implements Bound`; a call infers them from its arguments (two aliases give their nearest common ancestor,
E3180 when there is none). Each inferred type compiles its own copy. Numbers, their aliases, `String`, `bool` and
`Character` are `Equatable` and `Comparable`. Generic code is checked once: it may copy or drop a value of a type
parameter only under a bound (`Copyable`, `Droppable`), as `a.clone()` below.

```maxon
function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	return a.clone() if a > b else b.clone()
end 'larger'

function main() returns ExitCode
	print("{larger(3, b: 7)} {larger("pear", b: "apple")}\n") // 7 pear
	return 0
end 'main'
```

## Closures

```maxon
typealias Score = int(0 to 1000)

function main() returns ExitCode
	let x = 3 as Score
	let addX = function(n Score) gives try n + x otherwise 0 // single expression body
	let double = function(n Score) gives try n * 2 otherwise 0
	print("{addX(1)} {double(4)}\n")
	return 0
end 'main'
```

A closure captures when it is made, and never copies on its own: a scalar is copied; a local that owns its value (a
record, `String`, array) is **moved** into the closure, so reading it afterwards is E3102 (clone it first if you still
need it); a borrow (a `let` or `mutates` parameter, `self`, a match binding, a loop variable) is borrowed by the
closure. A closure that holds a borrow does not escape: storing it in a field, element or payload, returning it, passing
it to `consumes` or to a parameter that stands for a type parameter is E3925; capture an owned `clone()` instead. A
closure does not capture a promise, or a local that holds one (E3141). A closure whose function type says `mutates captures` changes what it
captured (a counter it owns, or a `var` it borrows); every other closure reads its captures, and writing one is E3210.

Closure parameters that the body does not read are written `_`: `function(_ Count) gives 42`.

A closure passed where the parameter is declared with a function type may omit its parameter types, which
come from that function type in order: `scores.sortBy(function(a, b) gives b.compare(a))`. An extra untyped
parameter is E2003; an omitted type anywhere else is E2015.

Inside an instance method, a closure may reference `self` (and `self.field`, `self.method(...)`) like any other
borrowed capture.

### Function Types

Function values can be referenced by name (no parens), stored in variables, passed
as arguments, and returned. Function types are written with the `function`
keyword and must be named via `typealias`; the `returns` clause is omitted for
void. The literal `function(...) returns T` form is legal only as the right-hand
side of a `typealias` — anywhere else, reference the alias by name. A function type has no `throws`: a function that
throws is not a value (E3101), and neither is a generic or built-in function or a method; pass a closure that calls it.

```maxon
typealias Score = int(0 to 1000)

typealias UnaryOp = function(Score) returns Score

function double(n Score) returns Score
	return try n * 2 otherwise 0
end 'double'

function apply(f UnaryOp, x Score) returns Score
	return f(x)
end 'apply'

function pickDouble() returns UnaryOp
	return double // function reference
end 'pickDouble'

function main() returns ExitCode
	let f = pickDouble()
	let n = f(21) // 42
	print("{n} {apply(double, x: 4)}\n")
	return 0
end 'main'
```

Function-typed values can also live in collections — e.g.
`typealias HandlerMap = Map with (String, UnaryOp)` lets the caller dispatch by
key.

**A convention is part of a function type.** A parameter's convention (`mutates`, `consumes`) is written
before its type, and `mutates captures` at the end marks a type whose closures change what they captured. Unmarked, a
function type is read-only. A function value that writes beyond what its type declares is E3210.

```maxon
typealias Step = function(mutates Count) returns Count // the callee writes the Count it is handed

typealias Tallier = function(Count) returns Count mutates captures // the closure writes what it captured

interface Grows
	function grow(mutates self, by Count) // a conformer may write the receiver
end 'Grows'
```

## Visibility

An unmarked declaration is visible to its directory. Maxon has three visibility tiers:

- **default** (no keyword) — visible to every file in the declaring directory and to no other, a subdirectory's included. That holds for top-level declarations, methods, static members, nested typealiases and fields.
- **`export`** — visible to the tree rooted at the declaring directory's parent (the whole project for a declaration of the root or of a directory directly under it).
- **`public`** — visible everywhere, and declared API surface.

At most one modifier may be written.

No surface a declaration exposes — a signature, a `let` or `var`'s type, a marked field (its default's type where it writes none), a union payload, a typealias's target, an `implements`, `where` or `extends` clause, an enum's backing record — may name a type less visible than the declaration; the tiers order default < `export` < `public`, and naming a narrower type is **E3167**. `maxon lint` refuses an `export` that nothing outside its module's directory names (**E3092**) and, in a program with no such `export`, an unexported declaration that nothing live names (**E3219**).

```maxon
export typealias Score = int(0 to 100) // visible to the tree rooted at this directory's parent

export function publicFunc() returns Score // visible to other directories
	return 1
end 'publicFunc'

function packageFunc() returns Score // visible to this directory
	return 2
end 'packageFunc'

export type Point // visible to the tree rooted at this directory's parent
	export var x as Score
end 'Point'

type FeatureState // visible to this directory
	var n as Score
end 'FeatureState'

export enum Color // visible to the tree rooted at this directory's parent
	red
end 'Color'

export union Result // visible to the tree rooted at this directory's parent
	ok
	failed
end 'Result'

typealias FeatureScore = int(0 to 100) // visible to this directory

export let sharedLimit = 0 // visible to the tree rooted at this directory's parent

let featureLimit = 0 // visible to this directory
```

**Another module's names are always qualified**, by the module's path from the root: `geometry.area()`,
`7 as geometry.Length`, `net.http.parse()`. The root module's own declarations are `export.X`, and `stdlib.X` is a
built-in. A bare name is a local, a field, a type parameter, the module's own declaration, a built-in or, last, a
public declaration of the standard library; a bare name that only another module declares is unknown (`E3004` for a
call, `E3011` for a type, `E2004` for a value), and the message names the qualified spellings. Where the visibility
of the declaration keeps it from the reader, it is **E3008** at the name. Two nameable type declarations of one name in
one directory are refused at the declaration (**E3061** for two typealiases, **E3006** otherwise). A directory that
cannot be written as a qualifier is **E3182**. A type that is not visible hides its members too: a file that writes
its name gets the one **E3008** at that name, and a value reached without the name being written is refused at its
field or method use. Modules do not depend on each other in a cycle (E2012).

## Conditional Compilation

```maxon
function main() returns ExitCode
	#if os(Windows)
		print("windows\n")
	#elseif os(Linux)
		print("linux\n")
	#else
		print("neither\n")
	#endif
	#if arch(x64)
		// x64-specific code
		print("x64\n")
	#endif
	return 0
end 'main'
```

A directive stands on a line of its own at the indentation of the code around it, and the code of a branch one tab deeper.
Conditions: `os(Windows)`, `os(Linux)`, `os(Macos)`, `os(Wasi)`, `arch(x64)`, `arch(arm64)`, `arch(wasm32)`, `testing(...)`, `rcSanitize(...)`, `leakReport(...)`, `debugstream(...)` and `bootstrap(...)`; any other function is E2064, and a malformed condition is E2065. (`os(Wasi)` and `arch(wasm32)` are true in a build for `wasm32-wasi`, and false in every other.) Boolean operators: `not`, `and`, `or` (precedence: `or` < `and` < `not`), plus parentheses for grouping. Can appear at top-level, inside function bodies, and inside `type`, `enum`, `union`, `interface`, and `extension` bodies. Nested `#if` blocks are supported. `#elseif condition` adds an arm before the `#else`: the first arm whose condition holds is compiled, and a condition after it is not read. An `#if` with no `#endif`, or an `#elseif`, `#else` or `#endif` with no `#if`, is E2063.

## Control Flow

All blocks (`if`, `else`, `while`, `for`, `try...otherwise`) must contain at least one statement — empty blocks are a compile error (E3082). A block's label may not be the label of a block that encloses it or the name of the function, method or type that holds it (E2081).

The examples below are statements of a function body.

### If
```maxon
function main() returns ExitCode
	let condition = true
	let other = false
	if condition 'label'
		print("a\n")
	end 'label' else if other 'label2'
		print("b\n")
	end 'label2' else 'label3'
		print("c\n")
	end 'label3'
	if not condition then return 1 // single-line if: one statement after `then`, no label, no else
	return 0
end 'main'
```

### While
```maxon
function main() returns ExitCode
	var n = 0 as Count
	var done = false
	let skip = false
	while n < 3 'loop'
		n = n + 1
		if done then break
		if skip then continue
		for i in 1 to 2 'inner'
			if i == 2 then break 'loop' // labeled break
			if i == 1 then continue 'loop' // labeled continue
		end 'inner'
	end 'loop'
	return 0
end 'main'
```

A label may name the construct that a bare `break` or `continue` already leaves. It is needed to reach an outer loop,
including from inside a `match` arm, where a bare `break` leaves the `match`.

### For (iterator)
```maxon
function main() returns ExitCode
	let array = [1, 2, 3]
	let text = "abc"
	let pairs = [(1, 2)]
	for item in array 'loop'
		print("{item}\n")
	end 'loop'
	for char in text 'loop' // grapheme clusters
		print("{char}\n")
	end 'loop'
	// Ranges
	for i in 1 to 5 'loop' // inclusive: 1, 2, 3, 4, 5
		print("{i}\n")
	end 'loop'
	for i in 1 upto 5 'loop' // exclusive: 1, 2, 3, 4
		print("{i}\n")
	end 'loop'
	for c in 'a' to 'z' 'loop' // character range
		print("{c}\n")
	end 'loop'
	// With the index of each element
	for (i, item) in array.enumerated() 'loop'
		print("{i}: {item}\n")
	end 'loop'
	// Discard loop variable when only side effects matter
	for _ in array 'loop'
		print("x\n")
	end 'loop'
	for (key, _) in pairs 'loop' // discard value, keep key
		print("{key}\n")
	end 'loop'
	return 0
end 'main'
```

A plain `for x in xs` lends each element read-only: changing the variable or its fields is E2013. `for mutates x in xs`
lends each element of an array to change, where the function may change the array (a `var`, a `mutates` parameter or a
field of a mutable `self`); the loop holds the array while the body runs, so a body that changes the array itself is
E3186.

```maxon
typealias Nums = Array with Count

function main() returns ExitCode
	var xs = Nums from [1, 2, 3]
	for mutates x in xs 'each'
		x = 0
	end 'each'
	print("{try xs.get(0) otherwise 0}\n")
	return 0
end 'main'
```

### Match Statement
```maxon
function main() returns ExitCode
	let value = 3
	match value 'label'
		1 then print("one\n")
		2 or
		3 then print("two or three\n") // one alternative per line
		4 to 10 then print("range\n") // range pattern: 4 to 10 inclusive
		11 upto 20 then print("near\n") // range pattern: 11 to 19 (exclusive upper)
		21 then print("x\n") and fallthrough
		42 then break // exit match early
		default then print("other\n")
	end 'label'
	return 0
end 'main'
```

Alternatives: `a or` / newline / `b then …` — one per line, chain continues after a trailing `or`.

Range patterns are SCALAR only: `a to b` (inclusive), `a upto b` (exclusive upper), `a to max` (open upper), `min to b` / `min upto b` (open lower). A range over enum or union CASES is refused — name them with `or`.

Block-opening statements (`if`, `while`, `for`, nested `match`, and the multi-line `try ... end` / `try ... otherwise 'label' ... end` block forms) are rejected in match arms with E2049. Single-statement `try` forms — bare propagation, `otherwise panic`, `otherwise ignore`, `otherwise return/break/continue/throw`, and `otherwise <expr>` — are all permitted.

All matches must be exhaustive. For non-enum/non-union matches (int, float, string, char), a `default` arm is required (E2026 otherwise). Enum and union matches must cover all cases explicitly. An arm covering several cases names each with `or`, one alternative per line. A bare alternative extracts nothing, but may cover cases that have associated values. Use `default throws` or `default panic("message")` for non-exhaustive matching (see below). A plain `match` borrows its subject; an arm that moves a payload out needs `match consumes x`. An arm names a case bare (`circle(r)`), not qualified with its type (E3075).

### Match Expression
```maxon
function main() returns ExitCode
	let value = 2
	let result = match value 'label'
		1 gives "one"
		2 gives "two"
		default gives "other"
	end 'label'
	print("{result}\n")
	return 0
end 'main'
```

### Default Throws / Default Panic (non-exhaustive enum match)
```maxon
enum ShapeError implements Error
	unsupported
end 'ShapeError'

union Shape
	circle(r Count)
	square(s Count)
	triangle(t Count)
end 'Shape'

function drawCircle(r Count)
	print("circle {r}\n")
end 'drawCircle'

function drawSquare(s Count)
	print("square {s}\n")
end 'drawSquare'

// Statement form: throws an error for unmatched cases.
// The enclosing function must declare 'throws ErrorType'.
function draw(shape Shape) throws ShapeError
	match shape 'which'
		circle(r) then drawCircle(r)
		square(s) then drawSquare(s)
		default throws ShapeError.unsupported
	end 'which'
end 'draw'

// Statement form: terminates with an error message
function drawOrStop(shape Shape)
	match shape 'which'
		circle(r) then drawCircle(r)
		square(s) then drawSquare(s)
		default panic("unsupported shape")
	end 'which'
end 'drawOrStop'

// Expression form: also throws for unmatched cases
function describe(shape Shape) returns String throws ShapeError
	let desc = match shape 'kind'
		circle(r) gives "circle"
		square(s) gives "square"
		default throws ShapeError.unsupported
	end 'kind'
	return desc
end 'describe'
```

`default throws` and `default panic("message")` are the only forms of `default` allowed on enum and union matches (E2046). For non-enum/non-union matches, `default` with arbitrary code is still valid.

In a match *expression*, individual arms may also use `pattern panic("message")` or `pattern throws ErrorType.case` in place of `gives <expr>`. The arm terminates instead of producing a value, so the expression's result type is inferred only from the `gives` arms.

## Type Declarations

```maxon
typealias Coord = int(0 to 1000)

interface Describable
	function describe() returns String
end 'Describable'

type Point implements Hashable, Equatable, Describable // interface conformance
	export var x as Coord // exported mutable field
	export var y as Coord
	export let name = "point" // exported, read-only, with a default
	var internal = 0 as Coord // visible to this directory
	static let MAX = 100 as Coord // static immutable constant

	function hash() returns HashValue // interface method
		var hasher = Hasher.create()
		hasher.combine(x as HashDigest)
		hasher.combine(y as HashDigest)
		return hasher.finalize()
	end 'hash'

	function equals(other Point) returns bool
		return x == other.x and y == other.y
	end 'equals'

	function magnitude() returns FullRangeFloat // regular method (FullRangeFloat is a ranged float typealias)
		let fx = x as FullRangeFloat
		let fy = y as FullRangeFloat
		return sqrt(fx * fx + fy * fy)
	end 'magnitude'

	function move(mutates self, dx Coord) // a method that writes the receiver says so
		self.x = dx
	end 'move'

	function describe() returns String // Describable conformance
		return "{name}({x}, {y})"
	end 'describe'

	static function create(x Coord, y Coord) returns Point // factory
		return Point{x: x, y: y}
	end 'create'

	static function origin() returns Point // static method
		return Point{x: 0, y: 0}
	end 'origin'
end 'Point'

function main() returns ExitCode
	// Instantiation
	var p = Point.create(10, y: 20)
	let o = Point.origin()
	p.move(5)
	// Static field access
	print("{p.describe()} {o.magnitude()} {Point.MAX}\n")
	return 0
end 'main'
```

A method that writes `self` is declared `mutates self` and called on a `var` (a `let` receiver is E2013); a method that
ends its receiver is `consumes self`. There are no `static var` or file-scope `var` declarations: state that threads
share lives in a service.

**Field initialization rules.** Every field must be initialized at construction — via a
default, the literal, or `self.field = expr` on every path of a static factory.
A field with no default that is neither in the literal nor assigned on every path is **E3086**.

```maxon
typealias Tally = int(0 to u64.max)

type Counter
	export var value as Tally // no default
	export var version = 0 as Tally // default

	static function create(initial Tally) returns Self
		self.value = initial // proof of initialization
		return Self{} // OK: value proven; version defaulted
	end 'create'
end 'Counter'
```

Literals can only construct from within the type's own methods (E3076); external code
calls a factory. A field either names its type or takes it from its default:

- `var x as Type` — no default; the field must be provided in the literal or
  via `self.field = expr` in a factory.
- `var x = true` / `var x = "text"` — a `bool` or `String` field with that default.
- `var x = Type.member` / `var x = Type.member(...)` — an enum case or static
  factory, typed `Type` (e.g. `var items = IntArray.create(0)`).
- `var x = expression as Type` — any default whose outermost node is a cast,
  typed `Type` (e.g. `var count = 0 as Tally`). A bare number default
  (`var x = 0`) is **E2004**, and `var x as Type = expression` is **E2010**.

A default is re-evaluated at every struct literal that omits the field.

A `type` or a `union` may say `is noncopyable` after its name (`type Socket is noncopyable`), which takes `Copyable`
from it, and a method of either may be a destructor (`function close(destructs self)`): a value of a type with a
destructor cannot be dropped, so it is ended by calling one (E3919 otherwise). A generic type is named with its
arguments.

A type may contain itself, directly or through other types, whenever a value of it can exist: in a union with a case
that holds none of it, in an `Array` or another collection, or in an interface or
function value. Where making one needs another first (`var next as Node` inside `Node`) it is E4014. A list of any
length is freed and cloned in constant stack; a tree takes a stack frame per level along its other children.

## Interfaces

```maxon
typealias Slot = int(0 to u64.max)

typealias Amount = int(0 to 1000)

typealias Pairs = Array with Amount

interface Container uses Element // associated type
	function get(index Slot) returns Element
end 'Container'

type IntBox implements Container with Amount // specify associated type
	var items as Pairs

	static function create(consumes items Pairs) returns IntBox
		return IntBox{items: items}
	end 'create'

	function get(index Slot) returns Amount
		return try items.get(index as ElementIndex) otherwise 0
	end 'get'
end 'IntBox'

interface Drawable
	function draw() returns Amount
end 'Drawable'

type Sq implements Drawable
	var side as Amount

	static function create(side Amount) returns Sq
		return Sq{side: side}
	end 'create'

	function draw() returns Amount
		return side
	end 'draw'
end 'Sq'

// Interface-typed parameter: an interface value, which owns any type implementing the interface; accepts any type implementing the interface (an interface value)
function render(item Drawable) returns Amount
	return item.draw()
end 'render'

// Bound a generic function by an interface: one compiled copy per type
function drawIt(item T) uses T returns Amount where T implements Drawable
	return item.draw()
end 'drawIt'

// Where clauses: constrain type parameters to require interface conformance
type Pair uses A, B where A implements Hashable and Equatable // multiple interfaces with 'and'
	var a as A
	var b as B
end 'Pair'

// Interface extensions: add methods to all conforming types
extension Container
	function first() returns Element
		return self.get(0)
	end 'first'
end 'Container'

// Conditional extensions: restrict by associated type constraints
extension Iterable where Element implements Equatable
	function same(element Element) returns bool
		return true
	end 'same'
end 'Iterable'

type Wrapper uses T
	var inner as T
end 'Wrapper'

// Conditional conformance: add interface conformance when constraints are met
extension Wrapper implements Drawable where T implements Stringable
	function draw() returns Amount
		return try inner.toString().count() as Amount otherwise 0
	end 'draw'
end 'Wrapper'

function main() returns ExitCode
	let box = IntBox.create(Pairs from [5, 6])
	print("{render(Sq.create(4))} {drawIt(Sq.create(3))} {box.first()}\n")
	return 0
end 'main'
```

An interface is the type of a value as well as a bound. A value of `Drawable` holds a value of any type that implements it,
owns it and moves like a record; a call of a requirement runs the method of the type it holds. A function generic over
`T implements Drawable` is compiled once for each type. A requirement may lend a place (`returns borrowed String`). A
ranged typealias declared inside a generic type is refused (E2015): declare it outside the type. The standard library
declares `Array`'s conditional `Hashable`, `Equatable` and `Cloneable`; two overlapping conditional conformances of one
type are refused (E3941). An `extension` names its type alone (`extension Wrapper`) or is `extension int`: it extends every instance of a generic
type, and a `with`, a tuple or `Self` after `extension` is a syntax error.

## Enums

Enums define a fixed set of named constants with optional raw values (int, float, string, char, struct, function). Enums auto-implement `Equatable` and `Hashable`, and support direct `==` and `!=` comparison, `.rawValue`, `.name`, `.ordinal`, `.allCases`, `.allCaseNames`, `fromRawValue()`, and `fromName()`. Enums do NOT support associated values -- use `union` for that.

### Simple / Raw-Value Enums

```maxon
// Integer (auto-increment from 0)
enum Color
	red // 0
	green // 1
	blue // 2
end 'Color'

// Explicit integer values (mixed with auto-increment)
enum HttpStatus
	ok = 200
	notFound = 404
	serverError = 500
end 'HttpStatus'

// Float-backed
enum Threshold
	low = 0.1
	medium = 0.5
	high = 0.9
end 'Threshold'

// String-backed
enum ContentType
	json = "application/json"
	html = "text/html"
end 'ContentType'

export enum Permission
	none = 0
	read = 1
	write = 2
end 'Permission'

function main() returns ExitCode
	let s = HttpStatus.notFound
	if s == HttpStatus.notFound 'check' // direct comparison allowed (enums support == and !=)
		print("not found\n")
	end 'check'
	let result = match s 'handle'
		ok gives 1
		notFound gives 2
		serverError gives 3
	end 'handle'
	// rawValue, name, ordinal, allCases, allCaseNames, fromRawValue, fromName
	let code = s.rawValue // 404
	let name = s.name // "notFound"
	let pos = s.ordinal // 1 (declaration position, not raw value)
	for status in HttpStatus.allCases 'loop' // iterate all cases
		print("{status.name}\n")
	end 'loop'
	for n in HttpStatus.allCaseNames 'loop' // iterate case names as Strings
		print("{n}\n")
	end 'loop'
	let s2 = try HttpStatus.fromRawValue(200) otherwise HttpStatus.ok // HttpStatus.ok
	let s3 = try HttpStatus.fromName("notFound") otherwise HttpStatus.ok // HttpStatus.notFound
	print("{result} {code} {name} {pos} {s2.name} {s3.name}\n")
	return 0
end 'main'
```

### String- and Char-Backed Enums

```maxon
enum Status
	active = "ACTIVE"
	closed = "CLOSED"
end 'Status'

enum Letter
	a = 'a'
	b = 'b'
end 'Letter'

function main() returns ExitCode
	let st = Status.active
	let raw = st.rawValue // "ACTIVE" (String; Character for char-backed)
	if st.rawValue == "ACTIVE" 'check' // == / != compares against the String/Character peer
		print("{raw} {Letter.a.rawValue}\n")
	end 'check'
	let s4 = try Status.fromRawValue("CLOSED") otherwise Status.active // Status.closed
	print("{s4.name}\n")
	return 0
end 'main'
```

`.rawValue` reconstructs the declared backing literal from the runtime ordinal; `fromRawValue` takes the backing literal type (`String` / `Character`).

### Implicit Coercion to a Numeric Primitive

A simple or int/float-backed enum case coerces implicitly to a numeric primitive (`int` or `float`) wherever that type is expected — a function/method argument, a collection element, or a `return` value — using the case's backing value, with no `.rawValue` or cast. Extends the `Byte == EnumCase` comparison rule to value positions. String/char/function/struct-backed enums are excluded (their runtime value is the ordinal — use `.rawValue`).

```maxon
enum JsonByte
	lBracket = 0x5B
end 'JsonByte'

function main() returns ExitCode
	var out = ByteArray.create(0)
	out.push(JsonByte.lBracket) // coerces to Byte — no .rawValue
	return 0
end 'main'
```

### Struct-Backed Enums

```maxon
typealias Cycles = int(0 to 50)

type OpMeta
	export let latency as Cycles
	export let isMemory as bool
end 'OpMeta'

enum Instruction
	add = OpMeta{latency: 1, isMemory: false}
	load = OpMeta{latency: 4, isMemory: true}
end 'Instruction'

function main() returns ExitCode
	// Access backing struct via .rawValue
	let lat = Instruction.load.rawValue.latency // 4
	let mem = Instruction.load.rawValue.isMemory // true
	print("{lat} {mem}\n")
	return 0
end 'main'
```

All cases must use the same struct type. Field values must be compile-time constants (integers, floats, booleans), enum member references (e.g., `Priority.high`), top-level constants, or nested struct literals.

### Function-Backed Enums

```maxon
typealias Operand = int(0 to 1000)

function doubleFn(x Operand) returns Operand
	return try x * 2 otherwise 0
end 'doubleFn'

function tripleFn(x Operand) returns Operand
	return try x * 3 otherwise 0
end 'tripleFn'

enum Op
	doubleOp = doubleFn
	tripleOp = tripleFn
end 'Op'

function main() returns ExitCode
	let f = Op.doubleOp.rawValue // function reference, callable as f(21)
	print("{f(21)}\n")
	return 0
end 'main'
```

All cases must share the same function signature, which becomes the enum's backing type. Functions may be declared later in the same file or in another file. Runtime storage is the case ordinal; `.rawValue` lowers to a select chain over the ordinal that recovers the function pointer. `fromRawValue()` is not available for function-backed enums.

## Unions

Unions define a fixed set of named cases with optional associated values. Unions do NOT implement `Equatable` or `Hashable`, do not support `==`/`!=` comparison. Use `match` to inspect union values. Unions support `.name`, `.ordinal`, and the static `.allCaseNames` property (an `Array with String` of case names). They do not support `.allCases` directly (cases may carry associated values), but a union with a payload case, and every union the compiler makes, exposes a synthesized `.unionCases` companion enum — `U.unionCases` is a simple int-backed enum with one bare case per variant, providing `.allCases`, `.fromRawValue`, etc. for symmetric (de)serialization.

Unions can also have a per-variant struct backing — see [Struct-Backed Unions](#struct-backed-unions) below.

```maxon
typealias Amount = int(0 to 1000)

typealias ErrorCode = int(0 to 1000)

// Associated values
union Result
	success(value Amount)
	failure(code ErrorCode, message String)
	pending
end 'Result'

union Direction
	north
	south

	function opposite() returns Direction
		return match self 'c'
			north gives Direction.south
			south gives Direction.north
		end 'c'
	end 'opposite'
end 'Direction'

function main() returns ExitCode
	let r = Result.success(42)
	let r2 = Result.failure(404, message: "Not found")
	// Pattern matching
	match r 'handle'
		success(v) then print("{v}\n")
		failure(c, msg) then print("{c}: {msg}\n")
		pending then print("waiting\n")
	end 'handle'
	// A payload binding is a `let`; `mutates` lends the payload to change
	var box = Result.success(10)
	match box 'bump'
		success(mutates v) then v = 42
		failure(c, _) then print("{c}\n")
		pending then print("waiting\n")
	end 'bump'
	box = Result.failure(500, message: "gone") // a new case is assigned whole
	// Create from name; a case that carries a payload takes it after the name
	let c = Result.fromName("success", 42)
	print("{Direction.north.opposite().name}\n")
	return 0
end 'main'
```

Union values cannot be compared with `==` or `!=` (error E3066). Use `match` to inspect them. This prevents bugs when new cases are added.

An arm that writes `case(mutates p)` changes that payload in place: its subject is a place the function may change (E2013), and the arm does not use the subject (E3186).

### Struct-Backed Unions

Like enums, each union variant can be tagged with a compile-time struct. Associated values and backing struct coexist: payload via `match`, metadata via `.rawValue`.

```maxon
typealias Cycles = int(0 to 50)

typealias VarSlot = int(0 to 100)

typealias MachineWord = int(0 to 1000)

type OpMeta
	export let latency as Cycles
	export let isMemory as bool
end 'OpMeta'

union MirOp
	movImm(dest VarSlot, value MachineWord) = OpMeta{latency: 1, isMemory: false}
	load(dest VarSlot, addr VarSlot) = OpMeta{latency: 4, isMemory: true}
	store(addr VarSlot, src VarSlot) = OpMeta{latency: 3, isMemory: true}
end 'MirOp'

function main() returns ExitCode
	let lat = MirOp.load(1, addr: 2).rawValue.latency // 4
	print("{lat}\n")
	return 0
end 'main'
```

Same rules as struct-backed enums: every variant must provide a backing value of the same struct type, all field values are compile-time constants.

## Missing Values

A lookup that can miss throws. Use `try … otherwise` to handle a miss or `contains` to ask only about presence.
To store a missing age, name both states in a union.

```maxon
typealias Age = int(0 to 150)

typealias Ages = Map with (String, Age)

union RecordedAge
	known(years Age)
	unreported
end 'RecordedAge'

function main() returns ExitCode
	var ages = Ages.create()
	ages.upsert("ann", value: 30)
	let age = try RecordedAge.known(ages.get("ann")) otherwise RecordedAge.unreported
	match age 'age'
		known(years) then print("{years}\n")
		unreported then print("unknown\n")
	end 'age'
	print("{ages.contains("bob")} {ages.contains("ann")}\n")
	return 0
end 'main'
```

```stdout
30
false true
```

## Error Handling

```maxon
enum FileError implements Error
	notFound
	permissionDenied
end 'FileError'

enum ParseError implements Error
	syntax
end 'ParseError'

enum AppError implements Error
	failed
end 'AppError'

function exists(path String) returns bool
	return path.count() > 0
end 'exists'

// Throwing function: it declares the error type it throws
function readFile(path String) returns String throws FileError
	if not exists(path) 'c'
		throw FileError.notFound
	end 'c'
	return "contents"
end 'readFile'

function parseJson(text String) returns String throws ParseError
	if text.isEmpty() then throw ParseError.syntax
	return text.clone()
end 'parseJson'

function mayFail() returns Count throws FileError
	throw FileError.permissionDenied
end 'mayFail'

function next() returns Count throws FileError
	return 1
end 'next'

function inner() returns Count throws FileError
	return 2
end 'inner'

function outer() returns Count throws AppError
	let v = try inner() otherwise throw AppError.failed
	return v
end 'outer'

function propagate() returns String throws FileError
	let content = try readFile("x") // propagates to caller
	return content
end 'propagate'

function parseConfig() returns Count throws AppError
	return 1
end 'parseConfig'

function value(item Count) returns Count throws FileError
	return item
end 'value'

function loop() returns Count
	var total = 0 as Count
	for i in 1 to 3 'each'
		let v = try next() otherwise break
		let p = try value(i) otherwise continue
		total = total + 1
	end 'each'
	return total
end 'loop'

function main() returns ExitCode
	// Handle with default value
	let content = try readFile("x") otherwise ""
	// Ignore error
	try mayFail() otherwise ignore
	// Panic on unreachable error
	let a = try next() otherwise panic("unreachable")
	// Single statement on error path (return/break/continue/throw)
	let value = try mayFail() otherwise return 1
	// Block handler
	try mayFail() otherwise 'handler'
		print("Failed\n")
	end 'handler'
	// Block with error binding
	try mayFail() otherwise (e) 'handler2'
		print("Error: {e}\n")
	end 'handler2'
	// Multi-call try block
	try 'work'
		let a = readFile("a.txt")
		let b = readFile("b.txt")
	end 'work' otherwise (e) 'h'
		match e 'k'
			notFound then print("missing\n")
			permissionDenied then print("denied\n")
		end 'k'
	end 'h'
	// Terminal forms: the body either succeeds or terminates the construct
	try 'work2'
		let config = parseConfig()
	end 'work2' otherwise panic("config bundled with binary")
	try 'work3'
		let config = readFile("c")
	end 'work3' otherwise (e) panic("config: {e}")
	// Conditional try
	if let value = try mayFail() 'ok'
		print("{value}\n")
	end 'ok' else (e) 'err'
		print("Error\n")
	end 'err'
	return 0
end 'main'
```

An error type is an enum or a union that implements `Error` (a `throws` clause naming anything else is E3113). A call that can
fail is made under a `try`, which passes the failure to the caller (a function that throws that error) or handles it with
`otherwise`; `main` cannot throw (E3054). Integer arithmetic that can fail throws an `ArithmeticError` the same way (see
Operators). A `try` expression and an `if try` cover the failures of one error type, whatever their handler: a call's `throws`,
`ArithmeticError` for arithmetic and a narrowing cast, `ArrayError` for an unproven access. Several operations of one type are
fine (`try a * b + c as Port otherwise 0`); a second type is E3991, so `try parse(s) as Byte otherwise 0` is refused: write
`let n = try parse(s)` and then `try n as Byte otherwise 0`, or `try (try parse(s) otherwise 0) as Byte otherwise 0`. A `try`
block whose handler names no error takes every error. A `try` that covers nothing that can fail is E3944. The `(e)` of a handler names the one error its block
fails with and must be matched (E3084), unless the handler is terminal (`otherwise (e) panic(...)`). A `match` arm names a
case bare, `notFound`, not `FileError.notFound` (E3075). `panic("message")` and `panic("expected {a}, got {b}")` end the
program with the message and its source location and are unrecoverable.

## Frozen Values

Data is owned (see Variables), lent under the parameter conventions, and shared between threads in two ways. State
that threads share lives in a service and is reached by messages (see Async/Await). Data that many threads only read is
**frozen**: an immutable value with its own type, `frozen with T`.

| Written | Means |
|---|---|
| `freeze(x)` | takes `x` and gives a `frozen with T`; `T` must be `Droppable` and hold only what crosses between threads (E3910, E3017, E3171) |
| `share(f)` | another owner of the frozen value `f` names; the count goes up by 1 |
| `thaw(f)` | an owned, mutable deep copy of the contents; `T` must be `Copyable` |
| `exchange(place, value: v)` | moves `v` into a `mutates` place and gives back what was there |

```maxon
typealias Amount = int(0 to 1000)

type Declaration
	export var name as String
	export var weight as Amount

	static function create(consumes name String, weight Amount) returns Declaration
		return Declaration{name: name, weight: weight}
	end 'create'
end 'Declaration'

typealias Declarations = Array with Declaration

function describe(d Declaration) returns String // only reads: takes an owned value or a frozen one
	return "{d.name}"
end 'describe'

function rename(mutates d Declaration) // writes: takes a mutable place only
	d.name = "renamed"
end 'rename'

function main() returns ExitCode
	var list = Declarations.create(0)
	list.push(Declaration.create("a", weight: 1))
	let shared = freeze(list) // consumes list: reading list afterwards is E3102
	let again = share(shared) // another owner of the same frozen value
	var copy = thaw(again) // an owned, mutable deep copy
	copy.push(Declaration.create("b", weight: 2))
	print("{shared.count()} {copy.count()}\n")
	if copy.count() > 0 'first'
		rename(copy.get(0)) // a write goes to the thawed copy; rename(shared.get(0)) is E3197
	end 'first'
	return 0
end 'main'
```

- The contents of a frozen value are lent, never given: reading a field, calling a method whose receiver is `let`,
  reading an element and passing the frozen value to a `let` parameter of the type it holds all work. Assigning through
  it, a `mutates` argument, a `mutates self` or `consumes self` method, or a `consumes` parameter is **E3197**; taking a
  part out of it is E3901. Its elements are its contents: a `for mutates` over it, or a change through a loop's variable
  or through what `get` lends from it, is **E3197**, as is a `mutates` match binding over it.
- A frozen value and its contents are different types: a value where `frozen with T` is wanted, or the reverse, is E3005
  (a conditional or match that joins frozen and fresh data is E3005 too).
- `clone()` of a frozen value is a `share`; `thaw` gives a mutable copy. There is one count per frozen value, so no cycle
  of frozen values can exist.
- `freeze` and `share` need `Droppable` contents; a promise, an open file handle or a service owner does not cross.

## Async/Await

```maxon
typealias Tally = int(0 to u64.max)

typealias Amount = int(0 to 1000000)

service Counter has stopPolicy Drain
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, by Amount)
		self.total = try self.total + (by as Tally) otherwise 0
	end 'add'

	export function get() returns Tally
		return self.total
	end 'get'
end 'Counter'

function compute(n Amount) returns Amount
	sleep(1)
	return n
end 'compute'

function mayFail(ok bool) returns Amount throws ArithmeticError
	sleep(1)
	return try 5 / (1 if ok else 0)
end 'mayFail'

typealias IntPromise = Promise with Amount

typealias IntPromiseArray = Array with IntPromise

function main() returns ExitCode
	let promise = async compute(1) // a coroutine of the current green thread
	let result = await promise // wait for the result
	let p1 = async compute(2)
	let p2 = async compute(3)
	let r1 = await p1
	let r2 = await p2
	let p = async mayFail(true) // throwing async functions are awaited under `try`
	let value = try await p otherwise 0
	var arr = IntPromiseArray.create(0)
	arr.push(async compute(1))
	arr.push(async compute(2))
	while arr.count() > 0 'each'
		let q = arr.pop()
		let r = await q
		print("{r}\n")
	end 'each'
	let counter = spawn Counter.create()
	try counter.add(5) otherwise ignore
	let total = try await counter.get() otherwise 0
	counter.stop()
	print("{result} {r1} {r2} {value} {total}\n")
	return 0
end 'main'
```

- `async` starts a coroutine of the CURRENT green thread — not a new thread. It overlaps waiting, not execution. It may start any function, one that never waits too. Parallel work on the processors is a `parallel` loop or a service.
- Every wait PARKS: the waiter gives its machine back to the scheduler and whoever completes the wait readies it. A coroutine hands over at `await` points, `sleep` calls, `Scheduler.yield()` and I/O. A green thread that has held its processor for 10 ms is also preempted, and may resume on another OS thread.
- Throwing async functions require `try await` (not plain `await`: E3057), except inside a `try` block or a `test` body. `await` of what is not a promise is E3005.
- A coroutine is lent what it is passed instead of sharing it: a scalar is copied and a `consumes` argument moves in; a place passed to a `let` parameter is the coroutine's to read until the promise is awaited, so the caller may read it but changing it, moving it or passing it `mutates` meanwhile is E3943; a place handed to a `mutates` parameter, an element or a field of `self` too, lends the variable it is rooted at to be written, and any use of it before the await is E3102. A temporary at a `let` parameter, and one that an argument lies in or borrows, moves into the coroutine too, which drops it, so its type must be Droppable (E2015); `await async f(x)` takes what `f(x)` takes, a value that is not Droppable too; one that the result may lie in or borrow stays the statement's, so a promise bound over it is E3927.
- Every promise held in a local is linear: awaited, cancelled (`p.cancel()`, which waits for a started coroutine and drops what it gave, so it is E3017 where the result or the error cannot be dropped: await it and end the value; `p.requestCancel()` asks any promise's coroutine to end early and leaves the promise to be awaited), returned or passed to a `consumes` parameter along every path out of its scope. Dropping it, overwriting it or an early exit before the `await` is E3213; awaiting it twice is E3142. An `async` call may give a result that holds a borrow (a view, a record or tuple that holds one, an iterator): its await borrows what the direct call's result would (E3186, E3927), and so does an error that holds one. An `async` call that was lent a place, or whose result is a borrowed place or whose result or error holds a borrow, makes a TIED promise: it is bound by a local and awaited in the scope of what it borrows, and never returned, stored or passed on (E3212). A closure does not capture a promise, or a local that holds one (E3141).
- A promise leaves an array only by a door that removes it (`pop`, `remove`, `swapRemove`, `drain`): an await of `get(i)` or of a `for` variable is E3901. `promises.awaitAny()` gives the index of the first finished promise. Both `Array.awaitAny` and `Slots.awaitAny` need a `var` local or a `mutates` parameter or receiver.
- `async` passes any number of arguments and starts any call: of a function, a method, a closure or a built-in. A type bound to its green thread (a `MachinePin`) or a value that can hold a `Reply` is refused as an argument, as what the call is made on, as a temporary that an argument is made from, and as what a lazy argument reads (E3217, E3222), in generic code at the instance. The argument of a lazy parameter runs in the coroutine; one that reads a lazy parameter of the function around the call is E3984.

### Services

A `service` is a `type` whose export instance methods are its **messages**; it owns its state, handles one message at a
time, and is the unit of shared state. `spawn T.create()` starts it through a static factory and gives its **owner**, a
`T.owner`; `o.handle` is a `T.handle`, one word that owns nothing, that any thread may send through.

**Ending a service.** The owner is linear: end it with `o.stop()` on every path out of its scope, or move it on (E3919).

- The declaration's stop policy says what a stop does with the messages still queued: `service T has stopPolicy Drain`
  runs them, `service T has stopPolicy Discard` drops them, and
  [a policy of your own](LANGUAGE_REFERENCE.md#a-stop-policy-of-your-own) decides for each.
- `o.stop()` in a task returns once the service has ended; in a service's own code it returns at once.
- `h.requestStop()`, on any handle, asks for the end and waits for nothing. The owner still calls `stop()`.
- `_ = spawn T.create()` is a one-shot, stopped once it has run what it was sent.
- A state that holds a value that cannot be dropped implements `Ends`, whose `finish` ends it (E3956).

The process exits when `main` returns. See [Owners and Handles](LANGUAGE_REFERENCE.md#owners-and-handles) and
[Stopping a Service](LANGUAGE_REFERENCE.md#stopping-a-service).


**How a service ends** is said on its declaration: `service Log has stopPolicy Drain` runs the queued messages at a stop,
`service Cache has stopPolicy Discard` drops them, a type that implements `StopPolicy with Store.Message`, named as
`has stopPolicy SavesOnly` or `has stopPolicy self.field`, says of each whether it runs, and every service names one
(E3908). `o.stop()` gives that end and waits for it:
in `main` or a test it returns once the service has ended; in a message, factory or `finish` it returns at once, the next
line cannot rely on the child's end (`child.notifyStopped(...)` tells it), and the stopping service ends only after the
child. `requestStop()`, on a handle or the owner (`self.handle.requestStop()` in a message), asks for the end and returns
at once; the owner still calls `stop()`. `_ = spawn W.f()` starts and stops a service, and in `main` waits for its end.
`stop()` hangs on a service whose message never returns; `Process.exit` is the way out. A stop policy **may drop** a
message where it is `Discard` or your own. To have the queued work of such a service done, await a reply before stopping
it. Each of its messages that takes a value that cannot be dropped has a second body (E3958), which runs instead where a stop drops the message and ends the
value; a posted message that a stop drops runs none, holding only values that can be dropped:

```maxon
service Greeter has stopPolicy Discard
	static function create() returns Self
		return Self{}
	end 'create'

	export function greet(consumes client TcpClient)
		var connection = client
		try connection.send("hello\n") otherwise ignore
		try connection.close() otherwise ignore
	end 'greet' unrun 'dropped'
		try client.close() otherwise ignore
	end 'dropped'
end 'Greeter'
```

- A send is a throwing call: `try h.m(x) otherwise …`, `try await h.m(x)` for a reply. A send fails with `serviceStopped` once the service has stopped, and with `cancelled` where a task's cancelled coroutine would park at the send; a mailbox has no capacity, and the runtime slows a sender of a service that is behind, or a message's `has backlogPolicy` clause says what becomes of its work (`Keep`, `Latest`, `DropNewest`, …, the library's `services` module). The `await` of a reply of a service whose stop policy may drop a message may fail with `serviceStopped`, a case of its error.
- A message takes and gives only what crosses between threads (E3217, E3140): owned values move in, frozen values are shared. A value that cannot be dropped is taken `consumes` (E3966). A message that returns or throws, sent as a statement, is E3190; `_ = try h.m(x)` discards its reply.
- A service's state holds no promise (E3216) and implements `Ends` where it holds a value that cannot be dropped (E3956). A message or a factory that waits on another party is E3221. A service declares no `stop` of its own, and no message named `requestStop`, `stopped`, `notifyStopped`, `post`, `mostQueued` or `isStopRequested` (E3973); a factory is called by a spawn alone, and only its body makes a state, `Self{...}` (E3972); a state is never copied (E3918), passed on, replied, thrown, frozen or boxed (E3217, E3140, E3171), nor held by another state (E3972); an `extension` of a service adds no message, factory or `finish`, and no extension adds a conformance to `Ends`, a backlog policy or a stop policy, or a policy's `admit`, `shed` or `atStop` (E3994); `spawn` of a `type` is E3134.
- `self.handle` (a message's handle to its own service) and `reply.later()` are written in a service only.
- `h.isStopRequested()` (every handle and the owner) is a `bool`, `true` for good once `stop()` or `requestStop()` was called on the service, though queued messages may still run. It never waits: a long message tests `self.handle.isStopRequested()` to stop itself, as on Go's `ctx.Err()`. `h.stopped()` is the promise of the end.

### Parallel loops

`parallel` is a `for` whose iterations run at once on the processors: `parallel i in a upto b`, `parallel x in xs` and `parallel (i, x) in xs.enumerated()` over an `Array`. The body may write only its own element and what it declares (E3962); `break`, `return` and a jump out are E3961; it reads what is around it, which must cross between threads (E3963). A body that throws makes the loop throw the error of the lowest failing index, whose type may hold no promise and no OS handle (E3963), and must be droppable (E3919, since the loop drops the other iterations' errors), where a handler names it or the caller takes it. A `has workers n` clause before the label caps how many chunks run at once.

```maxon
typealias Nums = Array with Count

function main() returns ExitCode
	var squares = Nums.filled(8, value: 0)
	parallel (i, s) in squares.enumerated() 'fill'
		s = i as Count
	end 'fill'
	parallel x in squares has workers 2 'double'
		x = try x * 2 otherwise 0
	end 'double'
	return 0
end 'main'
```

## Arrays

```maxon
typealias Amount = int(0 to 1000)

typealias Amounts = Array with Amount

function byValue(a Amount, b Amount) returns Ordering
	return a.compare(b)
end 'byValue'

function operate(mutates arr Amounts) returns Amount
	let n = arr.count() // length
	let a = try arr.get(0) otherwise 0 // access (throws ArrayError unless the index is proven)
	try arr.set(0, value: 100) otherwise ignore // modify (throws)
	arr.push(42) // append
	let top = arr.pop() // remove last (an array just pushed to is not empty)
	arr.insert(0, value: 99) // insert at index
	let gone = arr.remove(0) // remove at index (throws where the index is not proven inside)
	arr.reserve(100) // allocate capacity
	let f = try arr.first() otherwise 0 // first element (throws)
	let l = try arr.last() otherwise 0 // last element (throws)
	arr.sort() // in-place stable sort (Element is Comparable)
	arr.sortUnstable() // in-place unstable sort
	arr.sortBy(byValue) // sort with comparator: function(Element, Element) returns Ordering
	arr.sortUnstableBy(byValue) // unstable sort with comparator
	arr.clear() // remove all
	return top
end 'operate'

function main() returns ExitCode
	var arr = Amounts from [1, 2, 3] // array literal
	// create(n) makes n zero elements; create(n, zeroed: false) is empty, with room for n
	let empty = Amounts.create(0)
	print("{operate(arr)} {empty.count()}\n")
	return 0
end 'main'
```

Reading an element lends it (the array still owns it): a value that owns nothing (a number) is read as a value, and a
copy of a record or `String` is written `.clone()`. A `try` over an access the range analysis proves inside the
collection is E3944; guard with `if i < arr.count()` or `for i in 0 upto arr.count()` and the access needs none. `slice`
of an array is a view (see [Views](#views-and-clone)). `swapRemove(at)` removes in O(1).

## Maps and Sets

`Map with (K, V)` is a hash table and `Set with T` a hash set; keys and elements are `Hashable` and `Equatable`. Both
take what they store (`consumes`), so a caller that goes on using a key writes `key.clone()`, and both walk in an
unspecified order. See [Map](STDLIB_REFERENCE.md#map) and [Set](STDLIB_REFERENCE.md#set).

```maxon
typealias Score = int(0 to 100)

typealias Scores = Map with (String, Score)

typealias Cities = Set with String

function main() returns ExitCode
	var scores = Scores.create()
	scores.upsert("ann", value: 90) // insert or replace
	try scores.insert("bob", value: 80) otherwise ignore // throws where the key is present
	let ann = try scores.get("ann") otherwise 0 // lends the value; throws where the key is missing
	let had = scores.remove("bob")
	var seen = Cities from ["Oslo"]
	seen.insert("Oslo") // a present element changes nothing
	for (name, score) in scores 'each'
		print("{name} {score}\n")
	end 'each'
	print("{ann} {had} {scores.count()} {seen.contains("Oslo")} {seen.count()}\n")
	return 0
end 'main'
```

```stdout
ann 90
90 true 1 true 1
```

## Tables

`Table with (K, T)` is a grow-only array whose elements are named by keys. `K` is a typealias of its own,
`int(0 to i64.max) implements TableKey`. `push` gives a key, and `get` and `set` need no `try`: they take only a key that
the compiler knows is the table's, and refuse any other (E3057) until `try table.check(k)` has proved it.
`table.side(value)` makes a `SideTable`, one more value for each key.
[`SlotMap`](STDLIB_REFERENCE.md#slotmap) is the keyed store that removes elements. See
[Table](STDLIB_REFERENCE.md#table).

```maxon
typealias NodeKey = int(0 to i64.max) implements TableKey

typealias Nodes = Table with (NodeKey, String)

function main() returns ExitCode
	var nodes = Nodes.create()
	let a = nodes.push("root")
	var marks = nodes.side(false)
	marks.set(a, value: true)
	for k in nodes.keys() 'each'
		print("{nodes.get(k)} {marks.get(k)}\n")
	end 'each'
	return 0
end 'main'
```

```stdout
root true
```

## Strings

There is no string concatenation operator and no `StringBuilder`. Build strings by interpolation: an interpolation
assigned back to the String it starts with, `s = "{s}{x}"`, appends in place.

```maxon
function main() returns ExitCode
	var s = "Hello, world"
	let sub = "world"
	let prefixed = s.startsWith("Hello")
	let n = s.count() // grapheme count
	let b = s.byteLength() // byte count
	let e = s.isEmpty() // check empty
	let ends = s.endsWith("world")
	let has = s.contains("lo")
	let hasChar = s.containsCharacter('x')
	let at = try s.findFirst("o") otherwise s.startIndex() // find index (throws StringError.notFound)
	let lower = s.toLower()
	let upper = s.toUpper()
	let replaced = s.replace("l", with: "L")
	let first = s.replaceFirst("l", with: "L")
	let parts = s.split(",") // split by delimiter: an array of copies
	let part = s.slice(s.startIndex(), endIndex: s.endIndex()).clone() // slice and trim lend a view; .clone() keeps a copy
	s = "{s} more" // an interpolation assigned back to its own String appends in place
	let trimmed = s.trim() // a view with whitespace removed from both ends
	let trimmedStart = s.trimStart()
	let trimmedEnd = s.trimEnd()
	let digits = s.trim(CharacterSet.decimalDigits) // remove matching chars from both ends
	for c in s 'chars' // grapheme clusters
		print("{c}")
	end 'chars'
	for by in s.bytes() 'bytes' // bytes
		print("{by}")
	end 'bytes'
	for cp in s.codepoints() 'cp' // codepoints
		print("{cp}")
	end 'cp'
	return 0
end 'main'
```

## Views and `.clone()`

A String's `trim`, `slice` and `sliceBytes` and an array's `slice` give a view: the same storage, with no copy. A view
is read and passed to a `let` parameter, and what it borrows is not changed while the view is still to be read (E3186).
To keep one, copy it: `.clone()` for a String view, `toArray()` for an array view. See
[Values That Hold a Borrow](LANGUAGE_REFERENCE.md#values-that-hold-a-borrow).

```maxon
typealias Words = Array with String

function main() returns ExitCode
	var line = "  one two  "
	let trimmed = line.trim() // a view of line
	var kept = trimmed.clone() // a String of its own
	line = "three" // trimmed is not read again, so line may change
	kept = "{kept}!"
	let words = ["a", "b", "c"] as Words
	let head = try words.slice(0, endIndex: 2) otherwise panic("three words") // a view of words
	let copy = head.toArray()
	print("{kept} {line} {head.count()} {copy.count()}\n")
	return 0
end 'main'
```

```stdout
one two! three 2 2
```

## Builtin Functions

### Compiler Intrinsics

For floats, `trunc` returns a `FullRangeInt`. Handle overflow unless a constant or the declared range proves
the result fits. An integer keeps its value and type.

```maxon
function main() returns ExitCode
	let x = 2.5 as FullRangeFloat
	let a = abs(x) // absolute value
	let b = sqrt(x) // square root
	let c = floor(x) // round toward negative infinity
	let d = ceil(x) // round toward positive infinity
	let e = round(x) // round to nearest (banker's rounding)
	let f = try trunc(x) otherwise return 1
	let lo = min(1, 2) // minimum of two values (two integers give an integer)
	let hi = max(1, 2) // maximum of two values
	let size = sizeof(FullRangeFloat) // size of a type in bytes (compile-time constant)
	print("{a} {b} {c} {d} {e} {f} {lo} {hi} {size}\n")
	return 0
end 'main'
```

`min` and `max` take positional arguments (naming a builtin's argument is E2067). `countof(TypeName)` gives the elements a fixed-size container type holds (`FixedArray`). `__line__` and `__file__` are the caller's line and file, ONLY as a parameter's whole default (E2060 elsewhere).

### Standard Library

```maxon
function main() returns ExitCode
	print("hello\n") // print to stdout
	printError("fail\n") // print to stderr
	sleep(100) // sleep current green thread (milliseconds)
	panic("invariant violated") // terminate with the message and its location (unrecoverable)
end 'main'
```

### Math Library (`Math.*`)

All accept and return `FullRangeFloat` (full-range float). Static methods on the `Math` type.

```maxon
function main() returns ExitCode
	let x = 2.5 as FullRangeFloat
	let e = 3.0 as FullRangeFloat
	let s = Math.sin(x) // sine (radians)
	let c = Math.cos(x) // cosine (radians)
	let t = Math.tan(x) // tangent (radians)
	let a = Math.atan(x) // arc tangent
	let a2 = Math.atan2(x, x: e) // two-argument arc tangent
	let ex = Math.exp(x) // e^x
	let l = Math.log(x) // natural logarithm (ln)
	let l2 = Math.log2(x) // base-2 logarithm
	let l10 = Math.log10(x) // base-10 logarithm
	let p = Math.pow(x, exponent: e) // base raised to exponent
	print("{s} {c} {t} {a} {a2} {ex} {l} {l2} {l10} {p}\n")
	return 0
end 'main'
```

## Type Conversions

```maxon
typealias Port = int(0 to 65535)

function main() returns ExitCode
	// Implicit: int -> float in arithmetic
	// Implicit: 'A' -> 65 (char literal to codepoint when used with int)
	// Explicit with 'as' — a bare `int`/`float` target is rejected (E3005);
	// route every primitive cast through a named ranged typealias.
	// A cast the value may not fit is covered by a `try`; a constant that does not fit is a compile error.
	// A cast of a cast (x as A as B, (x as A) as B) is E2079: cast to B, or bind `let a = x as A` first.
	let f = 5 as FullRangeFloat
	let by = 255 as Byte
	let port = 8080 as Port
	let wide = 70000 as Count
	let narrow = try wide as Port otherwise 0
	// Float to int (no direct cast)
	let g = 2.5 as FullRangeFloat
	let t = try trunc(g) otherwise return 1
	let r = round(g) // nearest
	let fl = floor(g) // down
	let c = ceil(g) // up
	print("{f} {by} {port} {narrow} {t} {r} {fl} {c}\n")
	return 0
end 'main'
```

## Standard Interfaces

| Interface | Methods |
|-----------|---------|
| `Hashable` | `hash() -> HashValue` |
| `Equatable` | `equals(other) -> bool` |
| `Comparable` | `compare(other) -> Ordering` |
| `Cloneable` | `clone() -> Self` (every `Copyable` type has `clone()`; a type does not declare it) |
| `Stringable` | `toString() -> String` |
| `FormattedStringable` | `toString(format) -> String` |
| `Iterator uses E` | `current() -> E`, `advance(mutates self) throws IterationError` |
| `BidirectionalIterator uses E` | extends `Iterator with E`; adds `retreat(mutates self) throws IterationError` |
| `Iterable uses E, Iter` | `createIterator() -> Iter` |
| `Error` | (marker for throwable enums) |

`Copyable` and `Droppable` are structural bounds every type has unless it opts out (`is noncopyable`, a destructor).

## File I/O

```maxon
function main() returns ExitCode
	let path = FilePath from "sample.txt"
	try File.writeText(path, content: "hello") otherwise ignore // string
	let text = try File.readText(path) otherwise "" // UTF-8 string
	let bytes = try File.readBinary(path) otherwise ByteArray.create(0) // ByteArray
	try File.writeBinary(path, content: bytes) otherwise ignore // bytes
	let there = File.exists(path) // bool
	let info = try File.info(path) otherwise panic("no file") // throws FileAccessError
	let size = info.size // FileSize — bytes
	let modified = info.modifiedTime // Timestamp: seconds and nanoseconds
	let created = info.createdTime // a union: absent where the platform has none
	let accessed = info.accessedTime
	let dir = info.isDirectory // bool
	let ro = info.isReadOnly // bool
	try File.delete(path) otherwise ignore // throws FileDeleteError
	print("{text} {there} {size} {dir} {ro}\n")
	return 0
end 'main'
```

`Timestamp` is a record of seconds and nanoseconds (`Timestamp.create(seconds, nanos:)`, `unixSeconds()`,
`unixNanos()`); `info.createdTime` is a `FileCreatedTime`, `time(stamp)` or `notReported`, since not every platform
records one.

## Command Line

### Commands
```bash
maxon build <file|dir>       # Compile a file or a directory to an executable
maxon build [target]         # Build a target of the .maxproj file in the current directory
maxon check <file|dir>       # Report a program's diagnostics and compile no executable
maxon lint [--fix] [file|dir|target] # check, with the lint rules too; --fix first repairs what has one repair
maxon run [task]             # Run a task of the .maxtasks file in the current directory, or list them
maxon execute <file|dir> [args] # Compile (or reuse a cached build) and run; args are the PROGRAM's
maxon <file>.maxon [args]    # The same, with no word — what a `#!/usr/bin/env maxon` script arrives as
maxon test [dir]             # Run a PROJECT's unit tests (its *.maxtest files)
maxon test <file>.maxtest    # Run one test file's tests alone
maxon fmt <file|dir>...      # Re-print sources in canonical layout, in place
maxon init [dir]             # Scaffold a new project
maxon-dev spec-test              # Run spec fragment tests (the COMPILER's own suite)
```

`maxon lsp` serves the Language Server Protocol on standard input and output, `maxon dap` the Debug Adapter Protocol,
and `maxon mcp` the Model Context Protocol. `maxon build --coverage` and `maxon coverage run|report` measure which
lines and branch arms a program runs, `maxon profile run` where its CPU time goes, and `maxon build --heap-profile` and `maxon heap run|report` which stacks allocate its heap. `maxon build --target=wasm32-wasi` writes a WebAssembly component (see [CLI_REFERENCE.md](CLI_REFERENCE.md#targets)), which Wasmtime runs.
See [CLI_REFERENCE.md](CLI_REFERENCE.md#commands) for every command and flag.

### Unit tests
A `test` is a top-level declaration, legal only in a `*.maxtest` file. It implicitly
`throws TestFailure`, and its body needs no `try`: a throwing call there fails the test on error.

```maxon
function totalCost(price Count, quantity Count) returns Count
	return try price * quantity otherwise 0
end 'totalCost'

test 'ten items take the bulk discount'
	Expect.equal(totalCost(250, quantity: 10), expected: 2500)
end 'ten items take the bulk discount'
```

Matchers: `equal` `notEqual` `greaterThan` `lessThan` `atLeast` `atMost` `close` `isTrue`
`isFalse` `contains` `startsWith` `endsWith` `isEmpty` `fail`. Every one takes an optional
`message:`. Floats have no `equal` — use `close(…, within:)`.

Exit codes: `0` all passed · `1` a failure **or no tests found** · `2` the run could not happen.
Full flags and a worked example: `docs/CLI_REFERENCE.md`.

### Options (compile/build)
| Option | Description |
|--------|-------------|
| `--output=PATH` | Output executable path |
| `--target=ARCH-OS` | Compile for another target: `x64-windows`, `x64-linux`, `arm64-linux`, `arm64-macos`, `wasm32-wasi` (default: the host) |
| `--define=NAME=VALUE` | Replace a top-level `String` constant's written-out default |
| `--emit-ir` | Also write the lowered IR beside the executable, as `<output>.ir` |
| `--no-debug-info` | Do not write the `<output>.mxdbg` debug-info sidecar (`build`, `run` and `test` write it by default) |
| `--timings` | Print the time of each stage of the compile |

### Test Options (spec-test)
| Option | Description |
|--------|-------------|
| `--filter=PATTERN` | Run the cases whose `<spec>/<test>` label contains PATTERN, a case-sensitive substring. Repeatable: the run takes every case any pattern selects, and a pattern that selects nothing refuses the run |
| `--target=ARCH-OS` | Compile the cases for another target |
| `--network` | Also run the cases marked `<!-- network: live -->` |

