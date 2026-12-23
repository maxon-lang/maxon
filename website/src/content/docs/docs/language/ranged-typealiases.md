---
title: Ranged Type Aliases
description: Named numeric subranges that move domain constraints into the type system.
sidebar:
  order: 3
---

A `typealias` gives a type a name. Over `int` and `float` it also gives the type a **range**, which moves a
domain rule — a port is 0 to 65535, a percentage is 0 to 100 — into the type system, where the compiler
checks it.

## Declaration

```maxon
typealias Port = int(0 to 65535)

typealias Percentage = float(0.0 to 100.0)

typealias Temperature = int(-273 to 1000)

typealias Score = int(0 upto 100) // 0 to 99
```

`to` makes the upper bound inclusive and `upto` makes it exclusive.

**Type-qualified bounds.** `u8`, `u16`, `u32`, `u64`, `i8`, `i16`, `i32`, `i64`, `f32` and `f64` each
have `.min` and `.max`:

```maxon
typealias FileHandle = int(0 to u32.max)

typealias SmallSigned = int(i8.min to i8.max)

typealias Offset = int(0 to i64.max)
```

- When both bounds are type-qualified they name the same type: `i8.min to i32.max` is **E3005**
  (`Mismatched type bounds`). A qualified bound may pair with a literal (`0 to u32.max`).
- A range cannot reach both below zero and above `i64.max`: `int(-1 to u64.max)` is refused. Use
  `i64.min to i64.max` or `0 to u64.max`.
- A lower bound above `i64.max` (`int(9223372036854775808 to u64.max)`) is **E3005**, and so is an empty
  range whose lower bound is non-negative and whose upper bound is negative (`int(0 to -1)`).
- An upper bound above `i64.max` makes the range unsigned (see [Integers](/docs/language/types/#integers)).
- `typealias X = i64` is **E2003**; the sized names exist only as bounds.

`.min` and `.max` are also integer expressions anywhere a literal is valid: `let limit = u16.max`.

**Primitives in `with` clauses.** A generic type argument must be an alias, never a bare `int` or
`float` (**E2061**):

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally // not Array with int
```

## Aliases Are Distinct Types

**Every typealias declaration is its own type**, even when two aliases spell the same range. A value of one
alias reaches a place declared with another — a parameter, an assignment, an `otherwise` fallback, a `match`
arm, a struct field, a union payload, a generic argument, an array element (`push`, `set`, `insert`,
`from [..]`) — through the cast you write:

```maxon
typealias Age = int(0 to 150)

typealias Year = int(0 to 3000)

function takesYear(y Year) returns Year
	return y
end 'takesYear'

function yearOfAge(a Age) returns Year
	// return takesYear(a) // E3005: argument type mismatch for 'y': expected 'Year', got 'Age' — cast the argument with 'as Year'
	return takesYear(a as Year) // the cast converts
end 'yearOfAge'

function main() returns ExitCode
	print("{yearOfAge(30)}\n") // 30
	return 0
end 'main'
```

- `as` converts in both directions. A widening cast (the source range fits the target) emits no check;
  a narrowing cast can fail with `ArithmeticError`, so it is covered by a `try` (`try x as Age otherwise ...`) or
  proven by the range analysis, and shares that `try` only with failures of the same error type.
- A value with **no** alias fits any alias of its kind whose range admits it, checked at compile time at
  each use: a literal, a plain `let` constant, a loop counter between two literal bounds, and a value
  computed from them (see [Variables](/docs/language/variables/)). A named value also fits an unnamed slot. Two
  *different* names conflict unless one implements the other (next section).
- An **E3005** between two integer-range types (a ranged integer alias or `ExitCode`) ends with the cast
  that fixes it where the expected type holds every value of the other: `— cast the argument with 'as Year'`
  at an argument, a builtin's included, and at an array element stored by `push`, `set` or `from [..]`, and
  `— cast the value with 'as Year'` at a store (a variable, global, field, tuple element, struct literal
  or union payload). The hint ends only a diagnostic whose two sides are not told apart by a module or a
  `(declared in <file>)` note. Where the expected type does not hold every value of the other (a `Year` where an `Age` is needed,
  a number of an unnamed range past the alias's, an integer past 2^53 where a float is needed), the cast
  fails or converts a value outside it, and the diagnostic ends with both ways out instead:
  `— 'Age' does not hold every value of 'Year': cast it with 'as Age', which fails or converts a value
  outside 'Age', or give it a type that 'Age' holds`. `maxon fix` writes the cast only in the first case.
- A value keeps its alias wherever it is held: a local or global initialized by a cast has the cast's alias,
  and each tuple element keeps its own, so `(Tally, Tally)` and `(Score, Score)` are two types. Float
  aliases follow these rules exactly as integer aliases do — through locals, parameters, fields, captures
  and array elements — and a `float` alias value at an `int` alias place is **E3005**, as `Age` at a `Year`
  place is.
- Two declarations of one alias name, in two directories, are two types too, even over the same range. An
  operator, an argument, a store or a join that mixes them is **E3005** (**E2028** for a join) until one side
  is cast; `as` between them converts, and `return` converts as it does for any two aliases. The rule holds
  for every alias form — ranged, function, generic-instance and tuple — and for the elements of a container
  instance: `Array with Score` over two `Score` declarations is two types.
- An `Array` is indexed by the standard library's `ElementIndex`: `get`, `set`, `resize` and the capacity of `create(n)` take one.
  `count()` returns a `Count`, which implements `ElementIndex`, so a count goes wherever an index is taken
  and an `ElementIndex` goes where a `Count` is declared only by cast. The index must be an `ElementIndex`
  or an alias that implements it; any other alias, or a non-integer such as a `String`, is **E3005** —
  cast it, or declare it `implements ElementIndex`.
  A program's own array record that declares `get`, `set` or `resize` with a first parameter that is not an
  integer alias has an ordinary method: the call is served from that declaration, not the array surface.

**`return` converts.** `return x` in a function declared `returns T` behaves as `return x as T` — the one
implicit conversion between aliases. A widening return emits no check, a narrowing one keeps its check,
and `main` may return any integer alias without spelling `ExitCode`. A different struct, a union where a
scalar is declared, or a lossy float where an integer is declared is still refused.

## Subtypes With `implements`

A ranged alias may name a parent alias after its range. It is then a **subtype** of the parent, and of every
alias the parent implements:

```maxon
typealias BlockId = int(0 to u64.max) implements ElementIndex

typealias LoopHead = int(0 to u64.max) implements BlockId

typealias VarId = int(0 to u64.max) implements ElementIndex

typealias Row = int(0 to 1000)

typealias RowArray = Array with Row

function takesBlock(b BlockId) returns BlockId
	return b
end 'takesBlock'

function main() returns ExitCode
	var rows = RowArray.create(0)
	rows.push(4)
	rows.push(9)
	let head = 1 as LoopHead
	let r = rows.get(head) // a LoopHead is an ElementIndex
	let other = 3 as VarId
	print("{r} {takesBlock(head)} {other}\n") // 9 1 3
	// takesBlock(other) // E3005: argument type mismatch for 'b': expected 'BlockId', got 'VarId' — cast the argument with 'as BlockId'
	return 0
end 'main'
```

- A subtype goes wherever an ancestor is declared, with no cast. Casting it to an ancestor retypes the value
  as the ancestor: `let hi = xs.count() as ElementIndex` is an `ElementIndex`.
- The relation is one way: an ancestor value needs a cast to become the subtype, and that cast keeps its
  run-time range check. Two subtypes of one parent are two different types.
- The subtype's range lies inside the parent's, over the same primitive and signedness (**E3178**). Its own
  range is what its values are checked against.
- A parent is a ranged typealias (**E2003** otherwise), and may be qualified (`typealias Id = int(0 to 9)
  implements shapes.Index`). A chain that returns to itself is **E3091**.
- `implements` applies to `int` and `float` ranges. An alias of an alias, `typealias X = Y`, is **E2015**.

**Joins.** The arms of a `match` or a ternary that give two different aliases have the type of their nearest
common ancestor; arms with no common ancestor are refused.

## Construction

A literal needs no cast when it flows into a place already declared with an alias — the literal is
checked against that alias directly:

```maxon
typealias Port = int(0 to 65535)

function open(p Port) returns Port
	return p
end 'open'

function main() returns ExitCode
	print("{open(8080)}\n")
	// open(70000) // E3005: Value 70000 is outside the range of 'Port' (int(0 to 65535))
	return 0
end 'main'
```

A literal cast is how a type is fixed where nothing declares one (a cast to the type the destination already declares is accepted, and does nothing): an unannotated
`var` (`var p = 8080 as Port`), a `let` some use of which needs the alias, a field default whose type the
cast gives (`var port = 8080 as Port`), an array-literal element, an argument or field of a generic type parameter, an operator operand, and a value
joined by `if`/`else`, `gives` or `otherwise`.

Write `value as Alias` to convert a value of another alias.

## Arithmetic

Arithmetic keeps the alias of its operands. Two operands of one alias give that alias; an unnamed operand
(a literal, a loop counter) adopts the named one, and so does an ancestor (`block + offset` over a
`BlockId` and an `ElementIndex` is a `BlockId`); two aliases with no common ancestor are **E3005** until
one side is cast. The same rule governs comparisons, and a [top-level initializer](/docs/language/variables/#top-level-bindings)
refuses the same pairs. A shift takes the alias of its left operand.

Two subtypes of one parent make a *mixed* expression. It lands in any destination one of its operands'
aliases satisfies — a parameter, a field, an `otherwise` or `match` merge — computed into a temporary of the
destination's alias, so the result is range-checked there. Anywhere else its type is the operands' nearest
common ancestor, and a diagnostic names that ancestor.
Unary `-`, `not`, `or` and `xor` keep the operand's alias only where its range is closed under the operator: a full-width unsigned alias (`int(0 to u64.max)`) keeps it under `not`, `or` and `xor`, a `bits(64)` pattern keeps it under all four and wraps modulo 2^64, and a range symmetric about zero keeps it under `-`. Unary `-` over a full-width unsigned alias is **E3218**: the negation of any value above 0 is outside `int(0 to u64.max)`, so write the wrapping negation over a `bits(64)` alias, or convert the value to a signed alias first with `as`. Over any other alias the result is an unnamed signed value carrying the range it computes (`-b` over `int(0 to 100)` is `[-100, 0]`), and it needs `as` to reach an alias slot. `and` always keeps the alias.

```maxon
typealias Score = int(0 to 100)

typealias Meters = int(0 to 1000)

function main() returns ExitCode
	let a = 30 as Score
	let b = 12 as Score
	let m = 5 as Meters
	let sum = a + b // Score
	let bumped = a + 1 // Score: the literal adopts the alias
	let mixed = a + (m as Score) // cast one side
	// let bad = a + m // E3005: 'Score' and 'Meters' are different typealiases
	print("{sum} {bumped} {mixed} {m}\n")
	return 0
end 'main'
```

The alias is a name, not a proof: `a + b` over two `Score`s is not a `Score`. Where the context expects an
integer type (an assignment, an argument, a `return`, a field), the result is that type and the operation is
checked against its range; anywhere else (a `let`'s initializer, an operand, a comparison, an interpolation) the
result is an anonymous range, the exact interval of the operation over its operands' ranges, so `let t = a + b`
holds the whole sum.

## Range Checks

An operation that can leave its range is checked at compile time, by a range analysis over each function. One it
proves cannot fail needs nothing and compiles to no check. One it cannot prove is **E3057**, which names how it
can fail and a condition that would rule it out, and is covered by a `try` (see [Checked Arithmetic](#arithmetic)):
there is no run-time range panic for an operation a program wrote.

- A value the compiler can compute — a literal, a constant expression — that is out of range is a
  compile error, **E3005** (`Value 101 is outside the range of 'Percent' (int(0 to 100))`).
- Arithmetic whose result goes to a place declared with an alias (a call argument, a `return`, an assignment to a
  ranged `var`, a field) is checked there: `s = s + 200` of a `Score` can leave `0 to 100`, so it needs a `try`
  or an `if` that rules the failure out. The operands need not fit the alias; only the result must.
- An anonymous range goes into an alias only if the alias holds all of it; otherwise it is **E3005** and asks for
  a cast, `try value as Score`, which can fail like any operation. A `return` converts an integer to the declared
  type with no cast where the range analysis proves that it fits, and the value that may not fit is **E3057**.
- `+`, `-` and `*` over a full-unsigned alias (`int(0 to u64.max)`) fail where the result carries past `u64.max`
  or borrows below 0. The analysis omits the failure where it proves the result fits: an identity operand
  (`x + 0`, `x * 1`), constants that do not wrap, a counted loop's interval, or a dominating comparison
  (`if b <= a` before `a - b`).
- `/` and `mod` by a value that may be 0 can fail with `divisionByZero`, and `shl` and `shr` by a negative count with
  `negativeShift`.

**Reassigning a ranged `var` is a checked place**, so the check names the assignment that can leave the range:

```maxon
typealias Score = int(0 to 100)

function bump(start Score) returns Score throws ArithmeticError
	var s = start
	s = try s + 200 // can leave 0 to 100: covered by try, so a failure goes to the caller
	return s
end 'bump'
```

**`ExitCode`** is the stdlib alias `main` returns. Its range follows the target: `int(0 to u32.max)` on
Windows and `int(0 to 255)` on Linux, macOS and WASI. Each target checks a value going into it against its own range: a literal outside it is a compile error,
and a computed value not proven inside it is **E3057** until it is converted with
`try code as ExitCode otherwise panic("…")`. That `try` is not **E3944** on a target where the conversion
cannot fail, as long as it can fail on another, so one program builds for every target, and a value of
`ExitCode` is taken to lie anywhere in `0` to `u32.max` on every target. A program's own `typealias ExitCode` may be `main`'s
declared return type when it is an integer alias whose range lies within the builtin's; any other is
**E3002**. A `main` that declares a parameter is **E3225**, reported beside E3002 when both apply.

Integers are plain values: `var pos = start` copies, and advancing `pos` never changes `start`, so a ranged
alias makes a safe loop cursor:

```maxon
function skipSpaces(src ByteArray, startPos Count) returns Count
	var pos = startPos
	while pos < src.count() 'scan'
		let b = src.get(pos)
		if b != 32 'notSpace'
			break
		end 'notSpace'
		pos = pos + 1
	end 'scan'
	return pos
end 'skipSpaces'
```

## Naming Aliases

Name an alias for its **purpose** — `Tally`, `BytePos`, `Coord`, `Milliseconds` — and declare it in the
module it belongs to. The standard library follows the
same pattern and exports a small set of cross-cutting aliases:

| Alias | Definition | Purpose |
|-------|-----------|---------|
| `ExitCode` | target-dependent (see above) | process exit codes |
| `Byte` | `int(0 to u8.max)` | one byte; `ByteArray` is `Array with Byte` |
| `HashValue` | `int(0 to u32.max)` | `Hashable.hash()` results |
| `Codepoint` | `int(0 to 1114111)` | Unicode codepoints (see [Character Literals](/docs/language/overview/#character-literals) for the surrogate block) |
| `Count` | `int(0 to u64.max) implements ElementIndex` | a collection's `count()` |
| `SourceLineNumber` | `int(1 to i32.max)` | caller line numbers (`__line__`) |
| `FullRangeFloat` | `float(f64.min to f64.max)` | general floating-point values |

Because every alias is its own type, a quantity crossing from one module's alias to another's is cast at
the crossing.

Where a standard-library alias fits, use it; where none fits, give your own alias a name of its own,
distinct from the library's. A program's declaration of a library name is
what the bare name means in every author file — the library's stays reachable as `stdlib.Name` — so the two
are two types and every value crossing between them needs a cast.

A directory declares a ranged alias once, exported or not: two directories may each declare one name over
different ranges, or one over `int` and the other over `float`, and a bare name means the reading file's own
directory's declaration. A bare name that reaches several directories' declarations, none nearer, is
ambiguous (see [Bare Names and Ambiguity](/docs/language/namespaces/#bare-names-and-ambiguity)).

## Generic-Instance and Function-Type Aliases Are Brands

An alias over a generic instance or a function type follows the same rule. `typealias Xs = Array with
Integer` and `typealias Ys = Array with Integer` are one instance (one layout, one method set) under two
**brands**: an `Xs` does not flow into a `Ys` slot unless you write `xs as Ys`, which re-brands the value at
no cost, and `return` re-brands implicitly.

- A type written with arguments carries the brands of those arguments, wherever it is written: on a parameter, a field, a
  payload, a result, a variable declared without a value, a closure's parameter or result and the target of a cast. So
  `Array with Xs` is not `Array with Ys`, a `Pair with (Xs, Ys)` is not a `Pair with (Ys, Xs)`, and a typealias of an
  instance meets the instance written out argument by argument. An instance written out whose arguments carry no brand
  (`Array with Integer`) has none, so any value of its shape fits it. A `Table` is held to the brands of its key type and
  its element type alike.
- A bound, the head of a conformance, an `extends` and a place of an interface carry the brands of the arguments they
  write. A type that implements an interface has at it the brand that its head writes, so with
  `type YSrc implements Source with Ys` a `YSrc` is **E3005** where `where S implements Source with Xs` binds it, where a
  `Source with Xs` (or a typealias of it) is wanted, and where it is joined with one. What counts is what the head writes,
  read at the instance (`type Box uses T implements Source with T` gives the brand of `T`), never the arguments that the
  type itself is written with. In a generic body a member called on a value of a bounded parameter is seen through the
  bound, and a method meets a requirement only with the brands that the head gives it (**E3016**). A member that an
  extension of the interface adds is seen the same way, on a conformer as on a bounded parameter, and the extension's
  `where` is held at those brands. A call that infers a bounded parameter holds the bound at every brand that its
  arguments bring it.
- A head, an `extends` and a bound count by the brands of their arguments alone, however they are written: with
  `typealias SA = Source with Xs` and `typealias SB = Source with Xs`, a type that `implements SA` meets `SB` as a place
  and as a bound, since it is no value of either and none can be re-branded to the other. A value whose own type is the
  interface's instance keeps the brand of its typealias.

- A `[...]` literal with no head carries no brand and fits either. An `Alias from` head names the literal's brand
  wherever the literal stands (an element, an argument, a field, a parameter's default), so `Ys from [1]` where an
  `Xs` is wanted is **E3005**; `return` re-brands it as it does any value.
- An element stored into a branded slot must carry the slot's brand, in a literal as in `push`: with
  `typealias Rows = Array with Xs`, both `Rows from [ys]` and `rows.push(ys)` for a `Ys` value are
  **E3005**.
- A brand travels with the value: through a tuple element (`(Xs, Item)` and `(Ys, Item)` are two types),
  a destructuring, a merge, a read of a `var`, and a module-level or `static` `let`, which carries the brand of its
  value. The arms of a merge holding two brands are refused.
- A literal passed to an array or map parameter has each element (each key and value of a map) held to the brand that the
  parameter's type writes for it, through a typealias or written out (`Array with Xs`, `Map with (String, Xs)`), or that
  the instance binds its type parameter to (`Array with Element`).
- An unbranded `var` takes the brand of the first branded value stored into it, and keeps it: a later
  store of another brand is **E3005** (see [Variables](/docs/language/variables/#rules)). One declared without a value (`var a as Xs`) has the
  brand of its written type, and a field that writes a default and no type has that of its default's value.
- Comparing values of two brands (`xs == ys`) is **E3005**: a `Self` parameter, as `equals`' operand is,
  takes the receiver's brand. Inside a generic type, a parameter spelled with the bare base (`other Box`)
  fits every brand of the instance.
- A closure literal or a declared function carries no brand and fits any function alias of its shape. The parameters and
  result that a closure writes carry their brands, so its body, a call of it where it is written and a call of a `let`
  bound to it are held to them.
- A function alias declared **inside a type or extension body** carries no brand either, in both
  directions: `Array.SortComparator` spells the shared body's signature over the type's own parameters,
  and a brand is a file-scope name an author chose to distinguish two shapes. A value of any other alias
  of that shape flows into it, and a value of it flows into any other alias of that shape.
- Two **file-scope** function aliases of one shape still refuse each other — including two
  directory-qualified ones, `api.Score` and `legacy.Score`, which are file-scope declarations wearing
  their directory and can be written in a type position.
- A function alias is declared once per directory, so two directories declaring one name have two
  brands and two types, whatever their shapes: each directory's declarations mean its own, and a value of
  one reaches a door declared with the other only through `as`. Two declarations of one generic-instance alias over the
  same instance are two brands in the same way.
- A call's result wears the alias its callee's `returns` clause names, bare or directory-qualified, as the
  file that declares the callee resolves it: a caller's own declaration of that name is another brand.
- An `await` gives what the call would: the reply of a message carries the brand that its `returns` clause names,
  and the result of an [`async` call](/docs/language/async/#starting-a-coroutine) the brand of the call's. The promise keeps it in a local, a tuple,
  a collection, a field or a payload, so it does not go where a `Promise with Ys` of another brand is wanted without
  `as`: `(await reply) as Ys` re-brands the value, and `reply as Promise with Ys` the promise.
- The payloads of a service's `request` and `Message` unions, and of the error of a send that gives its arguments
  back, carry the brands of the message's parameters.
- A member seen through an instance carries that instance's brands. With `typealias XsBox = Box with Xs`, what
  `Box uses T` declares as a `T` is an `Xs` through an `XsBox`: a field, a parameter, a result, an item of a tuple, a
  payload, an element of a collection (`Slots with Xs`, `Map with (String, Xs)`) and an error, also through a typealias
  of a generic interface. A tuple's `Idx` items are `IntPool.Idx` through `IntPool`, and a payload of `IntPool.request`
  is that instance's. A written `Self` (a result, a parameter, a field, a payload, an element of `Array with Self`), or a
  result that is the type at its own parameters in order, is of what the member is seen through. A result that is the
  generic type at other arguments or in another order (`flip() returns Pair with (B, A)`) carries the brands of those
  arguments, read at the instance. A function value's type gives no brand.
- An error that is an instance of a generic type keeps the brand its `throws` writes. `throw` does not re-brand as
  `return` does: an error of another brand thrown is **E3005** until `as` re-brands it, one that a `try` would pass on is
  **E3059**, and a `try` block that names its error takes one brand of it (**E3991**).
- A handle and an owner of a generic service that declares a typealias in its body are of the typealias it was spawned
  through (`IntPool`), so a [typealias of the service's body](#typealiases-in-generic-types) that a message gives or
  takes is `IntPool.Idx`, as a method's is. Those spawned through two typealiases of one instance do not merge: a
  conditional of them is **E2028**, a `match`'s arms or a store **E3005**, until `h as Pool.handle with Count` writes the
  type of neither. So are those of two typealiases that write different brands for an argument of the service
  (`Box with Xs`, `Box with Ys`). A service of which neither holds has nothing to tell apart, so its handles are one,
  whichever typealias they were spawned through. A typealias that names a handle (`typealias AHandle = Pool.handle with Count`) is a
  brand like any other, which a spawned handle fits.
- A field read and a `match` payload binding wear the alias the field or payload was declared with, as its declaring file resolves it: with `held(v Xs)`, the
  binding `v` in `held(v) then …` is an `Xs`.
- A bare reference that reaches two `export`ed declarations, with none in the reading file's directory or
  the root, is ambiguous: an error, resolved by qualifying with the directory namespace.
- A diagnostic names each type as source would qualify it: the standard library's as `stdlib.Name`,
  another directory's as `dir.Name`, the root's bare. In the two sides of one mismatch, each
  part spelled as its counterpart is told apart, however the rest of the sides read: by its module (`stdlib.Byte`, `dir.Byte`, the root's bare), by
  `(declared in <file>)` where two files of one module declare it, by the declaring function or type for a type parameter
  (for example, `T (type parameter of 'convert')`), and by `(built in)` for a compiler-provided type, so
  `'__ManagedMemory with stdlib.Byte'` stands beside `'__ManagedMemory with Byte'` and beside `'__ManagedMemory (the view of Bytes)'`. A slice of an array is always named as the
  view (`ArrayView with Int`), never by the alias of the array it was cut from. The same rule applies inside
  generic arguments and function signatures. For example, if a program declares its own `Count`, a diagnostic
  can show `clientOf(message Api.Message) returns Count` beside the required
  `clientOf(message Api.Message) returns stdlib.Count`. A view of a buffer prints as
  `__ManagedMemory with <element>`, noted `(the view of 'Name')` where two views read alike.
- The base of a generic-instance alias is read as [Generic Types](/docs/language/composite-types/#generic-types) says: a directory-qualified
  base (`typealias Good = lib.Pair with (Integer, Integer)`) names that directory's type, and a bare base that a
  `typealias` wins for the reading file is **E2055**.
- Casting to a **different** instance (`Array with Byte` to `Array with Integer`) is **E3131**: the
  elements have different layouts, so build a new container instead. A cast between two instances whose
  elements are same-named declarations of one layout — the same underlying type, range and domain;
  `implements` aside — re-brands the container in place.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Handler = function(Integer) returns Integer

typealias Callback = function(Integer) returns Integer

function runHandler(f Handler) returns Integer
	return f(10)
end 'runHandler'

function runCallback(f Callback) returns Integer
	return f(20)
end 'runCallback'

function main() returns ExitCode
	let addThree = function(n Integer) gives try n + 3 otherwise 0
	print("{runHandler(addThree)} {runCallback(addThree)}\n") // 13 23
	return 0
end 'main'
```

## Typealiases in Generic Types

A scalar alias (an `int` or `float` range, or `bits(n)`) declared inside the body of a generic type, or of an
extension of one, is a type that every instance has, and its values carry the instance they came through: a
value of `IntPool.Idx` does not fit a place of `NamePool.Idx`, **E3005**, until `as NamePool.Idx` casts it. A
value that came through no instance (a literal, or a cast to the bare `Pool.Idx`) fits every instance:

```maxon
typealias Small = int(0 to 100)

type Pool uses T
	export typealias Idx = int(0 to 15)
	export var item as T
	export var slot as Idx

	static function create(consumes item T, slot Idx) returns Self
		return Self{item: item, slot: slot}
	end 'create'

	function slotOf() returns Idx
		return self.slot
	end 'slotOf'

	function moveTo(mutates self, next Idx)
		self.slot = next
	end 'moveTo'
end 'Pool'

typealias IntPool = Pool with Small

typealias NamePool = Pool with String

function main() returns ExitCode
	let ints = IntPool.create(7, slot: 3)
	var names = NamePool.create("a", slot: 0)
	names.moveTo(2 as Pool.Idx)
	names.moveTo(ints.slotOf() as NamePool.Idx)
	return 0
end 'main'
```

```maxon error
function main() returns ExitCode
	let ints = IntPool.create(7, slot: 3)
	var names = NamePool.create("a", slot: 0)
	names.moveTo(ints.slotOf()) // error E3005: expected 'NamePool.Idx', got 'IntPool.Idx'
	return 0
end 'main'
```

A typealias of an instance names every typealias of its generic type at that instance, in a type and at the head of an
expression: where `Pool uses T` declares `typealias Items = Array with T`, `IntPool.Items` is `Array with Small`, what `Items`
is inside `Pool with Small`. A member that is not scalar carries no instance of its own, so `IntPool.Items` and the `Items` of
another alias of the same instance are one type. Through the generic type's bare name such a member would be over parameters
that nothing names: `Pool.Items` is **E2015**.

```maxon
typealias Small = int(0 to 100)

type Pool uses T
	export typealias Items = Array with T
	export var held as Items

	static function create() returns Self
		return Self{held: Items.create(0)}
	end 'create'
end 'Pool'

typealias IntPool = Pool with Small

function count(items IntPool.Items) returns Count
	return items.count()
end 'count'

function main() returns ExitCode
	var ints = IntPool.Items.create(0)
	ints.push(7)
	var pool = IntPool.create()
	pool.held = ints.clone()
	print("{count(pool.held)}\n")
	return 0
end 'main'
```

A ranged alias declared in a type or extension body is a nominal type by the same rule as a file-scope
one: a value of any other alias, over the same range or not, crosses into it with a cast.

A type has one member of each name. When two `extension` bodies of the program declare the same nested
typealias for one type, in one file or two, over one instance or two, and for each conformer of an
[interface extension](/docs/language/composite-types/#interface-extensions) that both reach, the later declaration is
**E3061**, naming the file of the one kept: the
declaration in the file whose absolute path, with `/` separators, sorts first byte by byte, and within a file
the one written first. A conditional extension declares the member only for the conformers its `where`
clause admits, and only the program's own extensions are compared.

A `type` or `interface` body declares each nested typealias once: a second declaration of the name in the
same body, whatever its form (generic instance, ranged, function or tuple), is
**E3061** at its name.

Inside the `type` or `extension` body that declares it, a nested typealias is spelled by its bare name in a
type position, a static call (`Items.create()`) and a construction (`Items from [ ... ]`) alike. Inside the
declaring type it shadows a file-scope typealias of the same name at each of them.
Outside the body, the typealias is spelled `Owner.Alias` at each of those positions, a type, a static call
(`Outer.Items.create(2)`) and a construction alike, and an interface extension's typealias is spelled through a
conformer (`Digits.Items`), at that conformer's binding.

A nested typealias follows the rule a method does (see [Static Methods](/docs/language/composite-types/#static-methods)). An `extension` of a
type that declares a nested typealias the type's own body declares is
**E3061** at the extension's declaration, in any file and
for a standard-library type too, where the program can name the library's ([Visibility](/docs/language/namespaces/#visibility)). An [interface extension](/docs/language/composite-types/#interface-extensions)'s nested typealias is a
default: a conforming type whose body declares the same member keeps its own, and the extension's methods,
compiled for that type, read it.

A nested typealias that an `extension` declares under the name of one an `extension` of a lower
[layer](/docs/language/namespaces/#bare-names-and-ambiguity) also declares for the same type (`Array.ElementArray`, `Array.SortComparator`,
`Iterable.ElementTransform`) is a separate member, one per declaring layer. An extension body, in every file,
spells the bare name for the member its own layer declares, else for the one the nearest layer below it
declares, and callers of a method see the member that method's layer reads; the library's bodies and methods
keep the library's member. Two layers' members that are different types stay different types: a value of one
where the other is expected is **E3005**. A member without
a visibility modifier is spelled from its declaring directory only: an extension body in another
directory naming it is **E3008**.

A per-instance **function** alias is unbranded: it spells the shared body's signature over the type's own
parameters. `Array.sortBy` takes an `Array.SortComparator`, so a field declared with your own `typealias RowComparator =
function(Row, Row) returns Ordering` passes straight through: `rows.sortBy(self.compare)` compiles with no
cast and no wrapping closure.
