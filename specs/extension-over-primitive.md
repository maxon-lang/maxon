---
feature: extension-over-primitive
status: stable
keywords: [extension, primitive, int, float, bool, byte, self, conformance, dispatch]
category: type-system
---

# An `extension` whose target is a PRIMITIVE

## Documentation

`extension` takes a **type name**, and three of Maxon's types are spelled with a KEYWORD — `int`,
`float`, `bool` (and `byte`). An extension over one of those is an ordinary type extension: the target
is its own sole conformer, its methods become that primitive's methods, and a `Self` inside the body
means the primitive: for `int`, the integer type of the receiver the method is called on.

```maxon
extension int implements Hashable
	export function hash() returns HashValue
		return ((self as Word64) and 0xFFFFFFFF) as HashValue
	end 'hash'
end 'int'
```

### The target is a keyword, and the keyword's spelling IS its name

Every other extension target arrives as an `identifier` token. A primitive target does not — `int` is
lexed as `TokenKind.int` — so the header reader admits the four primitive keywords and reads the name
off the token's own bytes. There is **one** header reader, shared by the pre-scan, the fold and the real
parse, so the four keywords are admitted in exactly one place.

### `Self` on a primitive extension is the PRIMITIVE, not a struct

`equals(other Self)`, `compare(other Self)` and `clone() returns Self` are the shapes that force this.
A `Self` resolved through the ordinary named-type road would produce a reference to a struct type no
registry holds — an `extension float` block declaring its `__self` as a *named* Float rather than the
float primitive breaks `"{self}"` interpolation. `Self` here is the primitive's
own type, in parameter and return position alike.

For `int` that is the type of the receiver. Every member of an extension of `int` is generic over `Self`, a type
parameter bounded by the integers alone, and a call binds it to its receiver's type: `port.itself()` is a `Port`, and
`other Self` takes a `Port`. The body is checked once for every integer type. It may compare a `Self` with another or
with an integer constant (the comparison that the receiver's own type has outside the extension, so `self > 0` holds for `u64.max`),
`match` on it, count a range with it as a bound, write it in an interpolation, convert into it and out of it with `as`, and pass
it on. Arithmetic, bitwise and shift operators and negation on a `Self` are `E2004`: convert it first, with `try self as FullRangeInt otherwise ...`, or take
its bits with `self as Word64`.

### ⭐ An extension adds members and never redeclares one

The compiler synthesizes a conformance surface for the primitives — `hash`, `equals`, `compare` come from a
generated impl, and `toString` and `clone` are lowered **inline**, calling no symbol at all. An `extension int`
that declares one of those names redeclares a member `int` already has, and is refused with E3006.

A primitive that lacks a member takes the declaration as a new one: `bool` has no `hash`, so an `extension bool`
may declare it, and the direct call and the witness reach the same body.

## Tests

<!-- test: an-extension-adds-a-method-to-int -->
The base case: a new method, no conformance, an `int` receiver.
```maxon
typealias Integer = int(i64.min to i64.max)

extension int
	function doubled() returns Integer
		let own = self
		let value = try own as Integer otherwise panic("out of range")
		return try value * 2 otherwise panic("overflow")
	end 'doubled'
end 'int'

function main() returns ExitCode
	let n = 21
	return try n.doubled() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: an-extension-adds-a-method-to-float -->
`trunc` rather than `as Integer`: a float→int CAST is `E3009 Cannot cast from float to int` in the compiler with no
extension anywhere in sight, so the cast form would have tested that rule instead of this one.
```maxon
extension float
	function tripled() returns Real
		return self * 3.0
	end 'tripled'
end 'float'

function main() returns ExitCode
	let x = 4.0
	return try trunc(x.tripled()) as ExitCode otherwise panic("out of range")
end 'main'

typealias Real = float(f64.min to f64.max)
```
```exitcode
12
```

<!-- test: an-extension-adds-a-method-to-bool -->
```maxon
typealias Integer = int(i64.min to i64.max)

extension bool
	function asCount() returns Integer
		if self 'yes'
			return 7
		end 'yes'
		return 3
	end 'asCount'
end 'bool'

function main() returns ExitCode
	let t = true
	let f = false
	return try (t.asCount() + f.asCount()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: self-in-return-position-on-a-primitive-extension -->
⭐ `returns Self` on a primitive extension. `Self` is the receiver's own integer type, so the returned value is
an `int` of the receiver's type. The body converts first: arithmetic on `Self` is refused.
```maxon
typealias Integer = int(i64.min to i64.max)

extension int
	function twin() returns Self
		let own = self
		let value = try own as Integer otherwise panic("out of range")
		let next = try value + 1 otherwise panic("overflow")
		return try next as Self otherwise panic("out of range")
	end 'twin'
end 'int'

function main() returns ExitCode
	let n = 40
	return try n.twin().twin() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: self-in-parameter-position-on-a-primitive-extension -->
```maxon
typealias Integer = int(i64.min to i64.max)

extension int
	function plus(other Self) returns Integer
		let own = self
		let left = try own as Integer otherwise panic("out of range")
		let right = try other as Integer otherwise panic("out of range")
		return try left + right otherwise panic("overflow")
	end 'plus'
end 'int'

function main() returns ExitCode
	let n = 20
	return try n.plus(22) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-match-on-self-compares-in-the-receivers-own-type -->
⭐ A `match` on a `Self` of an extension of `int` is a comparison with each pattern, made in the instance's own word: a pattern
past the largest `i64` is reached by a receiver past it (`10 to max` holds `u64.max`), and a constant that the receiver's type
does not hold (`-1` for a `Wide`, `100000` for a `Port`) matches no value of it. A range open at one end ends at the instance's
own bound. A `bits(64)` receiver reads its pattern as a signed word beside a negative constant, as a comparison does.
```maxon
typealias Wide = int(0 to u64.max)

typealias Port = int(0 to 65535)

typealias Signed = int(-100 to 100)

typealias Mask = bits(64)

extension int
	function sizeOf() returns String
		return match self 'size'
			0 gives "zero"
			1 to 9 gives "digit"
			-5 to -1 gives "slightly negative"
			100000 gives "big constant"
			10 to max gives "large"
			min to -6 gives "very negative"
			default gives "never"
		end 'size'
	end 'sizeOf'

	function band() returns String
		var label = "none"
		match self 'arms'
			1 or
			2 then label = "low" and fallthrough
			3 then label = "{label}-mid"
			-1 then label = "minus one"
			default then label = "other"
		end 'arms'
		return label
	end 'band'
end 'int'

function main() returns ExitCode
	let big = u64.max as Wide
	let half = 9223372036854775808 as Wide
	let seven = 7 as Wide
	let zero = 0 as Wide
	let port = 80 as Port
	let neg = -3 as Signed
	let floor = -100 as Signed
	let mask = u64.max as Mask
	print("{big.sizeOf()}|{half.sizeOf()}|{seven.sizeOf()}|{zero.sizeOf()}|{port.sizeOf()}|{neg.sizeOf()}|{floor.sizeOf()}|{mask.sizeOf()}\n")
	print("{big.band()}|{(2 as Wide).band()}|{(3 as Port).band()}|{(-1 as Signed).band()}|{mask.band()}\n")
	return 0
end 'main'
```
```stdout
large|large|digit|zero|large|slightly negative|very negative|slightly negative
other|low-mid|none-mid|minus one|minus one
```

<!-- test: a-for-over-self-counts-the-values-of-the-receivers-own-type -->
⭐ A bound of a counted range may be a `Self` of an extension of `int`, and its variable is a value of the receiver's own type: it
is compared and written in that type, and counts past the largest `i64` for a receiver that holds them. The other bound is a
`Self` or a constant. A constant that the receiver's type does not hold is cut to what it holds: a loop that starts below the
type's lowest value starts at it, one that ends above its highest value ends there, and one that no value of the type lies in runs
no pass.
```maxon
typealias Wide = int(0 to u64.max)

typealias Port = int(0 to 65535)

typealias Signed = int(-100 to 100)

extension int
	function below() returns String
		var out = ""
		var steps = 0 as Count
		for i in 0 upto self 'count'
			steps = try steps + 1 otherwise panic("steps")
			if steps > 3 then break 'count'
			out = "{out}{i},"
		end 'count'
		return "{out}[{steps}]"
	end 'below'

	function through() returns String
		var out = ""
		var steps = 0 as Count
		for i in -2 to self 'count'
			steps = try steps + 1 otherwise panic("steps")
			if steps > 6 then break 'count'
			out = "{out}{i},"
		end 'count'
		return "{out}[{steps}]"
	end 'through'

	function from(other Self) returns String
		var out = ""
		var steps = 0 as Count
		for i in self to other 'count'
			steps = try steps + 1 otherwise panic("steps")
			if steps > 3 then break 'count'
			out = "{out}{i},"
		end 'count'
		return "{out}[{steps}]"
	end 'from'

	function capped() returns String
		var first = 0 as Count
		for i in self upto 70000 'count'
			first = try first + 1 otherwise panic("steps")
			if first > 3 then break 'count'
		end 'count'
		var second = 0 as Count
		for i in 65534 upto self 'other'
			second = try second + 1 otherwise panic("steps")
			if second > 3 then break 'other'
		end 'other'
		return "{first}/{second}"
	end 'capped'
end 'int'

function main() returns ExitCode
	let big = u64.max as Wide
	let almost = 18446744073709551613 as Wide
	let two = 2 as Wide
	let port = 80 as Port
	let neg = -2 as Signed
	let pos = 1 as Signed
	print("{big.below()} {two.below()} {port.below()} {neg.below()} {pos.below()}\n")
	print("{big.through()} {two.through()} {neg.through()} {pos.through()} {(3 as Port).through()}\n")
	print("{almost.from(big)} {big.from(big)} {big.from(almost)} {neg.from(pos)}\n")
	print("{big.capped()} {port.capped()} {(65535 as Port).capped()} {pos.capped()}\n")
	return 0
end 'main'
```
```stdout
0,1,2,[4] 0,1,[2] 0,1,2,[4] [0] 0,[1]
0,1,2,3,4,5,[7] 0,1,2,[3] -2,[1] -2,-1,0,1,[4] 0,1,2,3,[4]
18446744073709551613,18446744073709551614,18446744073709551615,[3] 18446744073709551615,[1] [0] -2,-1,0,[4]
0/4 4/0 1/1 4/0
```

<!-- test: a-parallel-loop-over-self-runs-the-values-of-the-receivers-own-type -->
A parallel loop takes the same bounds as a `for`, and runs the values of the receiver's own type that they hold, up to the largest
`u64` for a receiver that holds it.
```maxon
typealias Wide = int(0 to u64.max)

typealias Port = int(0 to 65535)

enum Check implements Error
	over
end 'Check'

extension int
	function spread(limit Self) returns String throws Check
		parallel i in 0 upto self 'check'
			if i >= limit then throw Check.over
		end 'check'
		return "pass"
	end 'spread'

	function tail(stop Self) returns String throws Check
		parallel i in self to u64.max 'check'
			if i == stop then throw Check.over
		end 'check'
		return "pass"
	end 'tail'
end 'int'

function main() returns ExitCode
	let nine = 9 as Wide
	let port = 8 as Port
	let near = 18446744073709551613 as Wide
	let last = u64.max as Wide
	let small = 5 as Wide
	let a = try nine.spread(nine) otherwise "over"
	let b = try port.spread(8) otherwise "over"
	let c = try port.spread(7) otherwise "over"
	let d = try near.tail(last) otherwise "over"
	let e = try near.tail(small) otherwise "over"
	print("{a} {b} {c} {d} {e}\n")
	return 0
end 'main'
```
```stdout
pass pass over over pass
```

<!-- test: a-requires-line-of-a-member-of-an-extension-of-int-compares-self -->
⭐ A `requires` line compares a `Self`, the receiver or a parameter, with a constant or another place as it compares any integer: the
call proves it from the range of the argument it passes, whose own type may go past the largest `i64`, and the body knows it.
```maxon
typealias Wide = int(0 to u64.max)

typealias Port = int(0 to 65535)

extension int
	function positive() returns String
		requires self > 0
		return "{self}"
	end 'positive'

	function pick(other Self) returns Self
		requires other > 0
		return other
	end 'pick'
end 'int'

function main() returns ExitCode
	let big = u64.max as Wide
	let one = 1 as Wide
	let port = 80 as Port
	print("{big.positive()} {port.positive()} {big.pick(one)} {port.pick(port)} {big.pick(big)}\n")
	return 0
end 'main'
```
```stdout
18446744073709551615 80 1 80 18446744073709551615
```

<!-- test: error.a-call-that-does-not-prove-a-requires-line-of-self-is-refused -->
The call proves a `requires` line of a `Self` from the type of its argument: a receiver of a type that holds 0 does not prove `self > 0`.
```maxon
typealias Wide = int(0 to u64.max)

extension int
	function positive() returns String
		requires self > 0
		return "{self}"
	end 'positive'
end 'int'

function main() returns ExitCode
	let zero = 0 as Wide
	print("{zero.positive()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3976: specs/extension-over-primitive/error.a-call-that-does-not-prove-a-requires-line-of-self-is-refused.maxon:13:23: this call of 'positive' does not prove 'self > 0' of its precondition 'requires self > 0', where 'self' is 'zero': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
```

<!-- test: error.the-variable-of-a-range-over-self-takes-no-arithmetic -->
The variable of a counted range over a `Self` is a `Self`: it is compared, converted and written, and takes no arithmetic, which
depends on the range of the receiver's type.
```maxon
extension int
	function next() returns Count
		var last = 0 as Count
		for i in 0 upto self 'count'
			last = try (i + 1) as Count otherwise panic("range")
		end 'count'
		return last
	end 'next'
end 'int'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/extension-over-primitive/error.the-variable-of-a-range-over-self-takes-no-arithmetic.maxon:6:18: Cannot operate on Self and int: 'i' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try i as FullRangeInt otherwise ...', or take its bits with 'i as Word64'
```

<!-- test: error.a-bound-of-another-integer-type-beside-self-in-a-counted-range-is-refused -->
A bound of a counted range that is a `Self` has the other bound a `Self` or a constant: an integer of another type, which the
receiver's own type may not hold, is converted first.
```maxon
extension int
	function tally(limit Count) returns Count
		var steps = 0 as Count
		for i in limit upto self 'pass'
			steps = try steps + 1 otherwise panic("steps")
		end 'pass'
		return steps
	end 'tally'
end 'int'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/extension-over-primitive/error.a-bound-of-another-integer-type-beside-self-in-a-counted-range-is-refused.maxon:5:12: an operand of Count does not fit Self; cast it with 'as Self'
```

<!-- test: error.a-pattern-above-i64-max-in-a-match-on-self-needs-an-alias -->
A pattern past the largest `i64` is a literal that needs an alias that holds it, as a comparison with one does: it is written with
`as`, which a pattern is not, so a receiver past `i64.max` is matched by a range that ends at the instance's own bound.
```maxon
extension int
	function top() returns bool
		return match self 'last'
			18446744073709551615 gives true
			default gives false
		end 'last'
	end 'top'
end 'int'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2011: specs/extension-over-primitive/error.a-pattern-above-i64-max-in-a-match-on-self-needs-an-alias.maxon:5:4: Integer literal '18446744073709551615' is above i64.max, so it needs an alias whose range admits it: write '18446744073709551615 as <alias>'
```

<!-- test: a-declared-conformance-supplies-a-protocol-the-primitive-lacks -->
⭐⭐ **A DECLARATION CAN EXTEND THE SYNTHESIZED SURFACE.**
`bool` has no intrinsic `Hashable` at all: `IrInterface.isIntrinsicBuiltinConformance` grants it
`Comparable` and nothing else, so a bare `t.hash()` is **`E2015 'bool' has no method named 'hash' — a
builtin-typed receiver supplies `compare`, `toString`, `clone``**. That makes
this the case where the declared body is not competing with a compiler answer but is the *only* one,
and it is the sharper test of the witness road: the table cannot be inherited from a synthesized impl,
because there is none to inherit. Both roads are compared in one program, so a split is a differing line rather than two green runs nobody put side by side.
```maxon
extension bool implements Hashable
	function hash() returns HashValue
		return 9 if self else 4
	end 'hash'
end 'bool'

type Box uses T where T implements Hashable
	export var a as T

	static function create(a T) returns Self where T implements Copyable
		return Self{a: a.clone()}
	end 'create'

	function digest() returns HashValue
		return self.a.hash()
	end 'digest'
end 'Box'

typealias BoolBox = Box with bool

function main() returns ExitCode
	let t = true
	let b = BoolBox.create(t)
	print("direct={t.hash()} witness={b.digest()}")
	return 0
end 'main'
```
```stdout
direct=9 witness=9
```

<!-- test: error.an-extension-may-not-redeclare-a-member-the-primitive-already-has -->
<!-- skip: language difference: extensions and the conformances they declare are scoped as Hylo scopes them, so what an extension adds is judged where it is seen (E4006 for a method of an extension the call does not see, E3941 for a second conformance seen at one place), where maxon sees every extension of the program and refuses by the member (E3008, E3006) (docs/DIFFERENCES.md: extension) -->
`int` already has the synthesized `hash`, so the extension's declaration is a duplicate and is refused at the
redeclared name.
```maxon
extension int implements Hashable
	function hash() returns HashValue
		return 77
	end 'hash'
end 'int'

function main() returns ExitCode
	let n = 5
	return n.hash()
end 'main'
```
```maxoncstderr
error E3006: <fragment>:3:11: Duplicate method 'hash' in type 'int'
```

<!-- test: an-extension-on-a-primitive-may-not-declare-storage -->
<!-- skip: language difference: a syntax error is the parser's generic error, not a dedicated diagnostic, so maxon's E2015 for a var or let declared in an extension body is the parser's E2010 here (docs/DIFFERENCES.md: A syntax error is the grammar's) -->
An extension adds behaviour, never storage — there is no layout for a field to join. The primitive
target does not relax that, and the refusal is the same one every other extension body gets.
```maxon
typealias Integer = int(i64.min to i64.max)

extension int
	var extra as Integer
end 'int'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:5:2: Unsupported: a `var` declaration in an `extension` body — an extension adds methods to types other declarations named and declares no storage of its own, so there is no type for this binding to belong to; declare it as a field of the `type` body
```

<!-- test: error.byte-is-not-an-extendable-primitive -->
<!-- skip: language difference: there is no byte type, so byte names no type to extend here and an extension of it is an unknown type (E3011), where maxon refuses the extension as E2015 (docs/DIFFERENCES.md: sizeof) -->
⭐ **`byte` is admitted by `namesAPrimitiveType` and is NOT an extendable target, and the difference is
the point.** That predicate names the set with STATICS (`byte.fromString`); this door needs the set with
VALUES. `byte` names no type in the compiler — a byte-sized value is an `int` range (`typealias Byte = int(0 to
u8.max)`) reaching every receiver door tagged `integer` — so an `extension byte` body would publish
`byte.<method>` symbols nothing could ever dispatch: a silent declaration. **Refused with a position rather than compiled to nothing.**
```maxon
typealias Integer = int(i64.min to i64.max)

extension byte
	function widened() returns Integer
		return 1
	end 'widened'
end 'byte'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:4:11: Unsupported: `extension byte` — `byte` is the qualifier of a static (`byte.fromString`) and names no type of its own, so it has no values for these methods to be dispatched on; a byte-sized value is an `int` range (`typealias Byte = int(0 to u8.max)`), so extend `int`
```

<!-- test: error.self-in-a-primitive-extension-has-no-fields -->
⭐ A primitive **is** its value. `self` in these bodies is the `int` itself, so there is nothing for a
field access to read. Reaching for one is a positioned refusal, mirroring the enum arm.
```maxon
typealias Integer = int(i64.min to i64.max)

extension int
	function peek() returns Integer
		return self.v
	end 'peek'
end 'int'

function main() returns ExitCode
	let n = 5
	return try n.peek() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2015: <fragment>:6:10: Unsupported: a field access through `self` in a method of `extension int` — a primitive IS its value and declares no fields, so `self` here is the int itself and has no members to read
```

<!-- test: error.an-interface-extension-publishes-nothing-onto-a-primitive -->
<!-- skip: language difference: an extension of an interface reaches every conformer, an integer type too (docs/DIFFERENCES.md: `extension`) -->
⭐⭐ **THE BOUNDARY OF PRIMITIVE EXTENSIONS, PINNED SO IT CANNOT DRIFT INTO A WRONG ANSWER.** A
primitive may be an extension TARGET, and this case's `extension int implements Doubler` is accepted and
conformance-checked. It may NOT be an interface CONFORMER: `ProgramSignatures.conformersOf` builds its
list by walking `structNamesInDeclOrder`, so `int` is in no interface's conformer set and an
`extension Doubler` body is expanded onto every declared conforming `type` and onto no primitive.
⚠ **The guarantee worth pinning is that this is a REFUSAL rather than silence** — the same shape
`conformersOf` already documents for `enum` and `union`. A capability the compiler does not have, stated by
a case instead of by a comment nobody reruns.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Doubler
	function doubled() returns Integer
end 'Doubler'

extension int implements Doubler
	function doubled() returns Integer
		return self * 2
	end 'doubled'
end 'int'

extension Doubler
	function quadrupled() returns Integer
		return self.doubled() * 2
	end 'quadrupled'
end 'Doubler'

function main() returns ExitCode
	let n = 5
	return n.quadrupled() as ExitCode
end 'main'
```
```maxoncstderr
error E2015: <fragment>:22:11: Unsupported: 'int' has no method named 'quadrupled' — a builtin-typed receiver supplies `hash`, `equals`, `compare`, `toString`, `clone`
```

<!-- test: error.an-alias-that-a-cast-made-is-a-distinct-type-for-the-self-at-full-range-int -->
`Self` at a receiver of FullRangeInt takes a FullRangeInt: a value of an alias that its range holds is another type, which the
refusal says (the cast to FullRangeInt is the way across), where it does not claim that FullRangeInt lacks a value of the alias.
```maxon
typealias Score = int(-5 to 5)

extension int
	function same(other Self) returns bool
		return self == other
	end 'same'
end 'int'

function main() returns ExitCode
	let neg = -1 as FullRangeInt
	print("{neg.same(3 as Score)}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/extension-over-primitive/error.an-alias-that-a-cast-made-is-a-distinct-type-for-the-self-at-full-range-int.maxon:12:14: argument type mismatch for 'other': expected 'FullRangeInt', got 'Score' — 'FullRangeInt' holds every value of 'Score', but the two are distinct types: cast it with 'as FullRangeInt'
```
