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
`Comparable` and nothing else, so a bare `t.hash()` is **`E2015 'bool' has no method named 'hash': the methods of 'bool' are the
members that the standard library's and the program's `extension bool` declare`**. That makes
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
error E2015: <fragment>:22:11: Unsupported: 'int' has no method named 'quadrupled': the methods of 'int' are the members that the standard library's and the program's `extension int` declare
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

<!-- test: error.a-cast-to-self-that-no-try-covers -->
`Self` in a static is the alias the call names, whose range the body does not know, so the cast may fail whatever it is given.
```maxon
typealias Index = int(0 to 3)

extension int
	static function made() returns Self
		return ('a' + 1) as Self
	end 'made'

	static function of(v Count) returns Self
		return v as Self
	end 'of'
end 'int'

function main() returns ExitCode
	print("{Index.made()} {Index.of(98)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/extension-over-primitive/error.a-cast-to-self-that-no-try-covers.maxon:6:20: the value may not fit Self, whose range is that of the type the call names; handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/extension-over-primitive/error.a-cast-to-self-that-no-try-covers.maxon:10:12: the value may not fit Self, whose range is that of the type the call names; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.every-operator-over-an-integer-receiver-is-held-to-its-place -->
Each operator over the receiver is E2004, the receiver returned as an alias is no value of it, and its conversion to an alias
is held to the alias through a cast, a tuple, a `let` and a branch.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

extension int
	function quotient() returns Word
		return 10 / self
	end 'quotient'

	function shifted() returns Index
		return self shr 1
	end 'shifted'

	function flipped() returns Index
		return not self
	end 'flipped'

	function rest() returns Index
		return self mod 4
	end 'rest'

	function masked() returns Index
		return self and 3
	end 'masked'

	function joined() returns Index
		return self or 1
	end 'joined'

	function plain() returns Index
		return self
	end 'plain'

	function converted() returns Index
		return self as Index
	end 'converted'

	function both() returns (Index, Index)
		return (self, self) as (Index, Index)
	end 'both'

	function bound() returns Index
		let x = self
		return x as Index
	end 'bound'

	function branched(b bool) returns Index
		return (self as Index) if b else 0
	end 'branched'
end 'int'

function main() returns ExitCode
	print("{(98 as Count).masked()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/extension-over-primitive/error.every-operator-over-an-integer-receiver-is-held-to-its-place.maxon:8:13: Cannot operate on int and Self: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E2004: specs/extension-over-primitive/error.every-operator-over-an-integer-receiver-is-held-to-its-place.maxon:12:15: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E2004: specs/extension-over-primitive/error.every-operator-over-an-integer-receiver-is-held-to-its-place.maxon:16:10: Cannot complement Self: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E2004: specs/extension-over-primitive/error.every-operator-over-an-integer-receiver-is-held-to-its-place.maxon:20:15: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E2004: specs/extension-over-primitive/error.every-operator-over-an-integer-receiver-is-held-to-its-place.maxon:24:15: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E2004: specs/extension-over-primitive/error.every-operator-over-an-integer-receiver-is-held-to-its-place.maxon:28:15: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E3005: specs/extension-over-primitive/error.every-operator-over-an-integer-receiver-is-held-to-its-place.maxon:32:3: Cannot return 'Self' from function declared to return 'Index' — a member of an extension of `int` is compiled ONCE for every integer type, so its `Self` is none of them in particular: convert the value first, with 'try <value> as Index otherwise ...', which fails where the receiver's value is outside 'Index'
error E3057: specs/extension-over-primitive/error.every-operator-over-an-integer-receiver-is-held-to-its-place.maxon:36:15: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/extension-over-primitive/error.every-operator-over-an-integer-receiver-is-held-to-its-place.maxon:40:10: the value may not fit (Index, Index): an element may lie outside the range of its element there; handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/extension-over-primitive/error.every-operator-over-an-integer-receiver-is-held-to-its-place.maxon:45:12: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/extension-over-primitive/error.every-operator-over-an-integer-receiver-is-held-to-its-place.maxon:49:16: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.a-guard-of-an-integer-receiver-reaches-no-closure-and-no-changed-receiver -->
A guard says nothing of the receiver in a closure where it was of another value, after a call that changes the receiver, or of
the argument of an `async` call; and a precondition on the receiver is proven at each call.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Make = function() returns Index

function run(f Make) returns Index
	return f()
end 'run'

function idx(v Index) returns Index
	return v
end 'idx'

extension int
	function later(limit Word) returns Index
		if limit > 2 or limit < 0 then return 0
		return run(function() gives self as Index)
	end 'later'

	function grow(mutates self)
		print("grow {self}\n")
	end 'grow'

	function bump(mutates self) returns Index
		if self < 0 or self > 3 then return 0
		self.grow()
		return self as Index
	end 'bump'

	function started() returns Index
		let p = async idx(self as Index)
		return await p
	end 'started'
end 'int'

extension int
	function near() returns Index
		requires self >= 0
		requires self < 4

		return self as Index
	end 'near'
end 'int'

function main() returns ExitCode
	let w = 98 as Word
	var n = 1 as Count
	print("{w.later(1)} {n.bump()} {n} {w.started()} {w.near()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/extension-over-primitive/error.a-guard-of-an-integer-receiver-reaches-no-closure-and-no-changed-receiver.maxon:19:36: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/extension-over-primitive/error.a-guard-of-an-integer-receiver-reaches-no-closure-and-no-changed-receiver.maxon:29:15: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/extension-over-primitive/error.a-guard-of-an-integer-receiver-reaches-no-closure-and-no-changed-receiver.maxon:33:26: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3976: specs/extension-over-primitive/error.a-guard-of-an-integer-receiver-reaches-no-closure-and-no-changed-receiver.maxon:50:58: this call of 'near' does not prove 'self < 4' of its precondition 'requires self < 4', where 'self' is 'w': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
```

<!-- test: an-integer-receiver-fits-where-a-guard-or-an-arm-narrows-it -->
A guard and a precondition narrow the receiver as they do a parameter, so its conversion to an alias, a loop bound or an index
needs no try, for a receiver of any alias, called on the value, through a bound and through an interface value.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Four = FixedArray with 4 Count

interface Low
	function low() returns Index
end 'Low'

extension int implements Low
	function low() returns Index
		if self > 3 or self < 0 then return 3
		return self as Index
	end 'low'
end 'int'

extension int
	function classed() returns Index
		if self >= 0 and self <= 3 then return self as Index
		if self >= 4 and self <= 6 then return (self as Word) - 3
		return 0
	end 'classed'

	function steps() returns Count
		let t = Four.create(value: 7)
		if self < 0 or self > 4 then return 1000
		var n = 0 as Count
		for i in 0 upto self as Count 'each'
			n = n xor t.get(i as ElementIndex)
		end 'each'
		return n
	end 'steps'

	function within() returns Index
		requires self >= 1
		requires self <= 3

		return self as Index
	end 'within'
end 'int'

function viaBound(v T) uses T returns Index where T implements Low
	return v.low()
end 'viaBound'

function viaValue(v Low) returns Index
	return v.low()
end 'viaValue'

function main() returns ExitCode
	let w = 98 as Word
	let b = u64.max as Full
	print("{viaBound(w)} {viaValue(w)} {viaBound(b)} {viaBound('a' - 95)} {viaBound('a' + 1)}\n")
	print("{w.classed()} {(3 as Word).classed()} {(-98 as Word).classed()} {(6 as Word).classed()} {b.classed()}\n")
	print("{w.steps()} {(3 as Word).steps()} {(4 as Word).steps()}\n")
	print("{(2 as Full).within()} {(3 as Word).within()} {1.within()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 3 3 2 3
0 3 0 3 0
1000 7 0
2 3 1
```

<!-- test: a-constant-receiver-is-the-word-its-number-takes -->
A constant that a method is called on is a value of the 64-bit word its number takes, as a bare number in a literal is: the
signed one up to `i64.max`, the unsigned one past it. A float constant is a value of the float. That is the `Self` the call
binds, so another number given as `Self` is held to it, and the comparison is of the numbers.
```maxon
let Big = u64.max - 5

let Neg = 0 - 7

let F = 1.5

extension Comparable
	function atMost(other Self) returns bool
		return self.compare(other) != Ordering.greaterThan
	end 'atMost'
end 'Comparable'

function main() returns ExitCode
	print("{5.atMost(7)} {7.atMost(5)} {Neg.atMost(-9)} {-3.atMost(4)}\n")
	print("{Big.atMost(3)} {Big.atMost(u64.max)} {Big.atMost(9223372036854775808)} {Big.compare(3)} {Big.equals(3)}\n")
	print("{1.5.atMost(2.0)} {2.5.atMost(1.0)} {F.atMost(2.0)} {F.atMost(1.0)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true false false true
false true false greaterThan false
true false true false
```

<!-- test: error.a-number-given-as-self-of-a-constant-receiver-is-held-to-its-word -->
A number given as `Self` of a constant receiver is held to the receiver's word, as an operand of the other's word is.
```maxon
let Big = u64.max - 5

extension Comparable
	function atMost(other Self) returns bool
		return self.compare(other) != Ordering.greaterThan
	end 'atMost'
end 'Comparable'

function main() returns ExitCode
	print("{Big.atMost(-1)}\n")
	print("{5.atMost(Big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/extension-over-primitive/error.a-number-given-as-self-of-a-constant-receiver-is-held-to-its-word.maxon:11:14: The constant receiver 'Big' of 'atMost' takes the word int(0 to 18446744073709551615), which binds 'Self', and the argument '-1' of 'other' is outside it; no integer type holds both a negative number and one above i64.max, so no 'Self' takes both: compare them with an operator, which takes each as its own number
error E3005: specs/extension-over-primitive/error.a-number-given-as-self-of-a-constant-receiver-is-held-to-its-word.maxon:12:12: The constant receiver '5' of 'atMost' takes the signed word int(-9223372036854775808 to 9223372036854775807), which binds 'Self', and the argument 'Big' of 'other' is outside it; cast the receiver to a type that holds both, as '(5 as Full).atMost(Big)' with 'typealias Full = int(0 to u64.max)' does
```

### Programs of the adversarial reviews

<!-- test: error.r01-recv -->
A program of the review of constant fits, `review-num2/r01_recv.maxon`, is refused: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

let Big = u64.max - 5

let Neg = 0 - 7

extension int
	function twin() returns Self
		return try self + 1 otherwise panic("twin out of range")
	end 'twin'

	function near() returns Index
		requires self >= 0
		requires self < 4

		return self
	end 'near'

	function asFull() returns Full
		if self < 0 then return 0
		return self
	end 'asFull'

	function half() returns Self
		return self / 2
	end 'half'
end 'int'

extension Comparable
	function atMost(other Self) returns bool
		return self.compare(other) != Ordering.greaterThan
	end 'atMost'
end 'Comparable'

extension Equatable
	function same(other Self) returns bool
		return self.equals(other)
	end 'same'
end 'Equatable'

function main() returns ExitCode
	print("{Big.twin()} {Neg.twin()} {2.near()} {Big.asFull()} {Neg.asFull()}\n")
	print("{Big.half()} {Neg.half()} {Big.same(Big)} {Big.same(5)} {Neg.atMost(-9)}\n")
	print("{Big.toString()} {Neg.toString()} {Big.hash() == Big.hash()}\n")
	let w = Big.twin()
	print("{w + 1}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/extension-over-primitive/error.r01-recv.maxon:14:19: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E3005: specs/extension-over-primitive/error.r01-recv.maxon:21:3: Cannot return 'Self' from function declared to return 'Index' — a member of an extension of `int` is compiled ONCE for every integer type, so its `Self` is none of them in particular: convert the value first, with 'try <value> as Index otherwise ...', which fails where the receiver's value is outside 'Index'
error E3005: specs/extension-over-primitive/error.r01-recv.maxon:26:3: Cannot return 'Self' from function declared to return 'Full' — a member of an extension of `int` is compiled ONCE for every integer type, so its `Self` is none of them in particular: convert the value first, with 'try <value> as Full otherwise ...', which fails where the receiver's value is outside 'Full'
error E2004: specs/extension-over-primitive/error.r01-recv.maxon:30:15: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E3057: specs/extension-over-primitive/error.r01-recv.maxon:51:12: the result of '+' may be above the maximum of int(1 to 18446744073709551615), 18446744073709551615; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: r02-compare -->
A program of the review of constant fits, `review-num2/r02_compare.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
let Big = u64.max - 5

function main() returns ExitCode
	print("{Big.compare(3)} {Big.equals(3)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
greaterThan false
```

<!-- test: r08-compare-full -->
A program of the review of constant fits, `review-num2/r08_compare_full.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Full = int(0 to u64.max)

let Big = u64.max - 5

extension Comparable
	function atMost(other Self) returns bool
		return self.compare(other) != Ordering.greaterThan
	end 'atMost'
end 'Comparable'

function pick(n Full) returns Full
	return n
end 'pick'

function main() returns ExitCode
	let a = pick(u64.max - 5)
	let b = pick(5)
	print("{a.atMost(b)} {b.atMost(a)}\n")
	print("{Big.atMost(3)} {Big.atMost(u64.max)}\n")
	var arr = [pick(u64.max), pick(1), pick(9223372036854775808)]
	arr.sort()
	let x0 = try arr.get(0) otherwise 0
	let x1 = try arr.get(1) otherwise 0
	let x2 = try arr.get(2) otherwise 0
	print("{x0} {x1} {x2}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
false true
false true
1 9223372036854775808 18446744073709551615
```

<!-- test: r14-doors -->
A program of the review of constant fits, `review-num2/r14_doors.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Full = int(0 to u64.max)

typealias Word = int(i64.min to i64.max)

let Big = u64.max - 5

let Neg = 0 - 7

function id(x T) uses T returns T where T implements Copyable
	return x.clone()
end 'id'

function pairOf(a T, b T) uses T returns T where T implements Copyable
	return b.clone()
end 'pairOf'

function main() returns ExitCode
	let i1 = id(Big)
	let i2 = id(Neg)
	print("{i1} {i2}\n")
	let p1 = pairOf(Big, b: 3)
	print("{p1}\n")
	let m = match Big as Full 'm'
		18446744073709551610 gives "big"
		default gives "other"
	end 'm'
	print("{m}\n")
	let n = match Neg 'n'
		-7 gives "neg seven"
		default gives "other"
	end 'n'
	print("{n}\n")
	var xs = [1 as Full]
	xs.push(Big)
	let x1 = try xs.get(1) otherwise 0
	print("{x1}\n")
	let isBig = Big > 7
	let isBig2 = Neg < 7
	print("{isBig} {isBig2}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551610 -7
3
big
neg seven
18446744073709551610
true true
```

<!-- test: error.r18-mutself -->
A program of the review of constant fits, `review-num2/r18_mutself.maxon`, is refused: the 'mutates' parameter 'self' changes its argument, so pass a variable, or a field or an element of one.
```maxon
let Big = u64.max - 5

let Five = 5

extension int
	function grow(mutates self)
		print("grow {self}\n")
	end 'grow'
end 'int'

extension Comparable
	function reset(mutates self, other Self)
		print("reset\n")
	end 'reset'
end 'Comparable'

function main() returns ExitCode
	Five.grow()
	Big.grow()
	Five.reset(3)
	Big.reset(3)
	print("{Five} {Big}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/extension-over-primitive/error.r18-mutself.maxon:19:2: the 'mutates' parameter 'self' changes its argument, so pass a variable, or a field or an element of one
error E2013: specs/extension-over-primitive/error.r18-mutself.maxon:20:2: the 'mutates' parameter 'self' changes its argument, so pass a variable, or a field or an element of one
error E2013: specs/extension-over-primitive/error.r18-mutself.maxon:21:2: the 'mutates' parameter 'self' changes its argument, so pass a variable, or a field or an element of one
error E2013: specs/extension-over-primitive/error.r18-mutself.maxon:22:2: the 'mutates' parameter 'self' changes its argument, so pass a variable, or a field or an element of one
```

<!-- test: r20-constfloat -->
A program of the review of constant fits, `review-num2/r20_constfloat.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
let S = "abc"

let Ch = 'q'

extension Comparable
	function atMost(other Self) returns bool
		return self.compare(other) != Ordering.greaterThan
	end 'atMost'
end 'Comparable'

function main() returns ExitCode
	print("{S.atMost("b")} {Ch.atMost('a')} {true.atMost(false)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true false false
```

<!-- test: error.r03-extint -->
A program of the review of constant fits, `review-num2/r03_extint.maxon`, is refused: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic.
```maxon
typealias Full = int(0 to u64.max)

let Big = u64.max - 5

extension int
	function twin() returns Self
		return try self + 1 otherwise panic("twin out of range")
	end 'twin'

	function asFull() returns Full
		if self < 0 then return 0
		return self
	end 'asFull'

	function half() returns Self
		return self / 2
	end 'half'

	function neg() returns bool
		return self < 0
	end 'neg'
end 'int'

function main() returns ExitCode
	print("{Big.twin()}\n")
	print("{Big.asFull()}\n")
	print("{Big.half()}\n")
	print("{Big.neg()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/extension-over-primitive/error.r03-extint.maxon:8:19: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E3005: specs/extension-over-primitive/error.r03-extint.maxon:13:3: Cannot return 'Self' from function declared to return 'Full' — a member of an extension of `int` is compiled ONCE for every integer type, so its `Self` is none of them in particular: convert the value first, with 'try <value> as Full otherwise ...', which fails where the receiver's value is outside 'Full'
error E2004: specs/extension-over-primitive/error.r03-extint.maxon:17:15: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
```

<!-- test: error.r04-extint-var -->
A program of the review of constant fits, `review-num2/r04_extint_var.maxon`, is refused: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic.
```maxon
typealias Full = int(0 to u64.max)

let Big = u64.max - 5

extension int
	function twin() returns Self
		return try self + 1 otherwise panic("twin out of range")
	end 'twin'

	function neg() returns bool
		return self < 0
	end 'neg'

	function show() returns String
		return "{self}"
	end 'show'
end 'int'

function main() returns ExitCode
	let x = Big as Full
	print("{x.twin()} {x.neg()} {x.show()}\n")
	print("{(u64.max - 5).neg()} {u64.max.neg()} {u64.max.show()}\n")
	print("{Big.show()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/extension-over-primitive/error.r04-extint-var.maxon:8:19: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
```

<!-- test: r05-misc -->
A program of the review of constant fits, `review-num2/r05_misc.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Full = int(0 to u64.max)

typealias Word = int(i64.min to i64.max)

typealias Small = int(0 to 10)

let Big = u64.max - 5

let Neg = 0 - 7

let Seven = 7

function takeFull(f Full) returns Full
	return f
end 'takeFull'

function takeSmall(s Small) returns Small
	return s
end 'takeSmall'

function main() returns ExitCode
	print("{Big.toString()} {takeFull(Big)} {takeSmall(Seven)}\n")
	let t = (Big, Neg, 3)
	print("{t.0} {t.1} {t.2}\n")
	let a = [Big, 3, 4]
	let a0 = try a.get(0) otherwise 1
	let a1 = try a.get(1) otherwise 1
	print("{a0} {a1}\n")
	let n = [Neg, 3]
	let n0 = try n.get(0) otherwise 1
	print("{n0}\n")
	var count = 0 as Full
	for i in Big to u64.max 'each'
		count = try count + i otherwise 0
	end 'each'
	print("{count}\n")
	var c2 = 0 as Word
	for i in u64.max - 2 to u64.max 'two'
		c2 = c2 + 1
	end 'two'
	print("{c2}\n")
	let s = match Seven 'm'
		7 gives "seven"
		default gives "other"
	end 'm'
	print("{s}\n")
	let cmp = Big > Seven
	print("{cmp} {Big == u64.max - 5} {Big + 5 == u64.max} {Big mod 7} {Big / 3}\n")
	print("{Big - 5 - Neg}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551610 18446744073709551610 7
18446744073709551610 -7 3
18446744073709551610 3
-7
0
3
seven
true true true 3 6148914691236517203
18446744073709551612
```

<!-- test: r06-builtins -->
A program of the review of constant fits, `review-num2/r06_builtins.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Full = int(0 to u64.max)

let Big = u64.max - 5

let Hi = 9223372036854775808

function main() returns ExitCode
	let s1 = Big.toString()
	let s2 = (Big as Full).toString()
	let s3 = u64.max.toString()
	let s4 = (u64.max - 1).toString()
	let s5 = "{Big}"
	let s6 = Hi.toString()
	print("{s1} {s2} {s3} {s4} {s5} {s6}\n")
	let h1 = Big.hash()
	let h2 = (Big as Full).hash()
	print("{h1 == h2}\n")
	let c = Big.clone()
	print("{c}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551610 18446744073709551610 18446744073709551615 18446744073709551614 18446744073709551610 9223372036854775808
true
18446744073709551610
```

<!-- test: r07-tostring-rt -->
A program of the review of constant fits, `review-num2/r07_tostring_rt.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Full = int(0 to u64.max)

typealias Hint = int(0 to 1000)

function pick(n Full) returns Full
	return n
end 'pick'

function grow(mutates x Full, by Full)
	x = try x + by otherwise 0
end 'grow'

function main() returns ExitCode
	var v = pick(u64.max - 5)
	let s = v.toString()
	print("{s} {v}\n")
	var w = 9223372036854775800 as Full
	grow(w, by: 10 as Full)
	let t = w.toString()
	print("{t} {w}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551610 18446744073709551610
9223372036854775810 9223372036854775810
```

<!-- test: r16-iface -->
A program of the review of constant fits, `review-num2/r16_iface.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
let Big = u64.max - 5

function show(x Stringable) returns String
	return x.toString()
end 'show'

function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a.compare(b) == Ordering.greaterThan then return a.clone()
	return b.clone()
end 'larger'

function main() returns ExitCode
	print("{show(Big)} {show(5)}\n")
	let l = larger(Big, b: 3)
	print("{l}\n")
	let t = (Big, 3)
	let l2 = larger(t.0, b: 3)
	print("{l2}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551610 5
18446744073709551610
18446744073709551610
```

<!-- test: error.review3-p06 -->
Each call that does not prove its function's precondition is refused, one error for each, and a constant receiver is named by its own text.
```maxon
typealias Index = int(0 to 3)
typealias Full = int(0 to u64.max)
typealias Small = int(-5 to 5)

let Big = u64.max - 5
let NegOne = -1

extension int
	function within() returns Index
		requires self >= 1
		requires self <= 3

		return self as Index
	end 'within'

	function atLeastOne() returns Full
		requires self >= 1

		return self as Full
	end 'atLeastOne'
end 'int'

function f1() returns Full
	return (0 - 1).atLeastOne()
end 'f1'

function f2(s Small) returns Index
	let t = (s, 2 as Small)
	return t.0.within()
end 'f2'

function f3() returns Full
	return 0.atLeastOne()
end 'f3'

function f4() returns Full
	return (0 as Small).atLeastOne()
end 'f4'

function f5(a Array with Small) returns Index
	return (try a.get(0) otherwise 2).within()
end 'f5'

function f6() returns Full
	return Big.atLeastOne()
end 'f6'

function f7() returns Full
	return i64.min.atLeastOne()
end 'f7'

function main() returns ExitCode
	print("{f1()} {f2(0)} {f3()} {f4()} {f5([0 as Small])} {f6()} {f7()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3976: specs/extension-over-primitive/error.review3-p06.maxon:25:27: this call of 'atLeastOne' does not prove 'self >= 1' of its precondition 'requires self >= 1', where 'self' is '0 - 1': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
error E3976: specs/extension-over-primitive/error.review3-p06.maxon:30:19: this call of 'within' does not prove 'self >= 1' of its precondition 'requires self >= 1', where 'self' is 't.0': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
error E3976: specs/extension-over-primitive/error.review3-p06.maxon:34:21: this call of 'atLeastOne' does not prove 'self >= 1' of its precondition 'requires self >= 1', where 'self' is '0': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
error E3976: specs/extension-over-primitive/error.review3-p06.maxon:38:32: this call of 'atLeastOne' does not prove 'self >= 1' of its precondition 'requires self >= 1', where 'self' is '0 as Small': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
error E3976: specs/extension-over-primitive/error.review3-p06.maxon:42:42: this call of 'within' does not prove 'self >= 1' of its precondition 'requires self >= 1', where 'self' is 'try a.get(0) otherwise 2': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
error E3976: specs/extension-over-primitive/error.review3-p06.maxon:50:27: this call of 'atLeastOne' does not prove 'self >= 1' of its precondition 'requires self >= 1', where 'self' is 'i64.min': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
```

<!-- test: error.review3-p13 -->
A constant receiver binds 'Self' to its word, and an argument of 'Self' outside that word is refused with the word, the constant that chose it and the cast that chooses another where one exists.
```maxon
let Big = u64.max - 5

extension Comparable
	function atMost(other Self) returns bool
		return self.compare(other) != Ordering.greaterThan
	end 'atMost'
end 'Comparable'

extension int
	function below(other Self) returns bool
		return self < other
	end 'below'
end 'int'

function main() returns ExitCode
	print("{Big.atMost(-1)}\n")
	print("{(-1).atMost(Big)}\n")
	print("{5.atMost(Big)}\n")
	print("{Big.below(-1)}\n")
	print("{(-1).below(Big)}\n")
	print("{5.below(Big)}\n")
	print("{1.5.atMost(2)}\n")
	print("{2.atMost(1.5)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/extension-over-primitive/error.review3-p13.maxon:17:14: The constant receiver 'Big' of 'atMost' takes the word int(0 to 18446744073709551615), which binds 'Self', and the argument '-1' of 'other' is outside it; no integer type holds both a negative number and one above i64.max, so no 'Self' takes both: compare them with an operator, which takes each as its own number
error E3005: specs/extension-over-primitive/error.review3-p13.maxon:18:15: The constant receiver '-1' of 'atMost' takes the word int(-9223372036854775808 to 9223372036854775807), which binds 'Self', and the argument 'Big' of 'other' is outside it; no integer type holds both a negative number and one above i64.max, so no 'Self' takes both: compare them with an operator, which takes each as its own number
error E3005: specs/extension-over-primitive/error.review3-p13.maxon:19:12: The constant receiver '5' of 'atMost' takes the signed word int(-9223372036854775808 to 9223372036854775807), which binds 'Self', and the argument 'Big' of 'other' is outside it; cast the receiver to a type that holds both, as '(5 as Full).atMost(Big)' with 'typealias Full = int(0 to u64.max)' does
error E3005: specs/extension-over-primitive/error.review3-p13.maxon:20:14: The constant receiver 'Big' of 'below' takes the word int(0 to 18446744073709551615), which binds 'Self', and the argument '-1' of 'other' is outside it; no integer type holds both a negative number and one above i64.max, so no 'Self' takes both: compare them with an operator, which takes each as its own number
error E3005: specs/extension-over-primitive/error.review3-p13.maxon:21:15: The constant receiver '-1' of 'below' takes the word int(-9223372036854775808 to 9223372036854775807), which binds 'Self', and the argument 'Big' of 'other' is outside it; no integer type holds both a negative number and one above i64.max, so no 'Self' takes both: compare them with an operator, which takes each as its own number
error E3005: specs/extension-over-primitive/error.review3-p13.maxon:22:12: The constant receiver '5' of 'below' takes the signed word int(-9223372036854775808 to 9223372036854775807), which binds 'Self', and the argument 'Big' of 'other' is outside it; cast the receiver to a type that holds both, as '(5 as Full).below(Big)' with 'typealias Full = int(0 to u64.max)' does
error E3009: specs/extension-over-primitive/error.review3-p13.maxon:24:12: The constant receiver '2' of 'atMost' is an integer, which binds 'Self' to the signed word int(-9223372036854775808 to 9223372036854775807), and the argument '1.5' of 'other' is a float; give the receiver a float type, as a float literal or a cast to a float typealias does
```

<!-- test: error.review3-member-of-other-family -->
A member of an extension of float is no method of an int, and the refusal says where an int's methods come from.
```maxon
extension float
	function shown() returns String
		return "{self}"
	end 'shown'
end 'float'

function main() returns ExitCode
	print("{2.shown()}\n")
	print("{true.hash()}\n")
	print("{true.equals(false)}\n")
	print("{2.5.compare(1.0)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/extension-over-primitive/error.review3-member-of-other-family.maxon:9:12: Unsupported: 'int' has no method named 'shown': the methods of 'int' are the members that the standard library's and the program's `extension int` declare
```

<!-- test: error.review3-bool-has-no-hash -->
The standard library's extension of bool declares no hash, and the refusal says where a bool's methods come from rather than listing them.
```maxon
extension float
	function shown() returns String
		return "{self}"
	end 'shown'
end 'float'

function main() returns ExitCode
	print("{true.hash()}\n")
	print("{true.equals(false)}\n")
	print("{2.5.compare(1.0)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/extension-over-primitive/error.review3-bool-has-no-hash.maxon:9:15: Unsupported: 'bool' has no method named 'hash': the methods of 'bool' are the members that the standard library's and the program's `extension bool` declare
```

<!-- test: review3-negative-false-branch -->
A comparison of 'Self' or a 64-bit pattern with a negative constant narrows the branch where the value is above the constant or apart from it, which holds of every unsigned number, and narrows nothing where it is below it or equal to it.
```maxon
typealias Index = int(0 to 3)

typealias Full = int(0 to u64.max)

typealias Near = int(-9 to 9)

extension int
	function small() returns Index
		if self <= -1 then return 0
		if self > 3 then return 0
		return self as Index
	end 'small'

	function apart() returns Index
		if self < -1 or self > 3 then return 0
		return try self as Index otherwise 3
	end 'apart'
end 'int'

function viaWord(x Word64) returns Index
	if not (x > -1) then return 0
	if x > 3 then return 0
	return x as Index
end 'viaWord'

function main() returns ExitCode
	let w = 2 as Word64
	let top = u64.max as Word64
	print("{(2 as Full).small()} {(-5 as Near).small()} {w.small()} {top.small()} {(3 as Count).apart()}\n")
	print("{viaWord(w)} {viaWord(top)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 0 2 0 3
2 0
```

<!-- test: review3-p01 -->
A program of the review of constant fits, `review-num3/p01_float_recv.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Real = float(0.0 to 10.0)
typealias R = float(f64.min to f64.max)

let F = 1.5
let G = F

interface Shower
	function shown() returns String
end 'Shower'

extension float implements Shower
	function shown() returns String
		return "<{self}>"
	end 'shown'

	function twice() returns R
		return self * 2.0
	end 'twice'

	function plus(x R, y R) returns R
		return self + x + y
	end 'plus'
end 'float'

function viaIface(x Shower) returns String
	return x.shown()
end 'viaIface'

function viaBound(x T) uses T returns String where T implements Shower
	return x.shown()
end 'viaBound'

function viaStr(x Stringable) returns String
	return x.toString()
end 'viaStr'

function main() returns ExitCode
	let r = try 2.5 as Real otherwise 0.0
	let f = 0.0 - 7.25
	let nz = 0.0 - 0.0
	print("{F.twice()} {G.twice()} {1.25.twice()} {r.twice()} {f.twice()}\n")
	print("{F.plus(1.0, y: 2.0)} {r.plus(0.5, y: 0.25)} {r.plus(f, y: f)} {f.plus(f, y: f)}\n")
	print("{viaIface(F)} {viaIface(G)} {viaIface(r)} {viaIface(f)} {viaIface(2.0)} {viaIface(nz)}\n")
	print("{viaBound(F)} {viaBound(r)} {viaBound(f)} {viaBound(nz)}\n")
	print("{viaStr(F)} {viaStr(G)} {viaStr(r)} {viaStr(nz)} {nz}\n")
	print("{F.shown()} {r.shown()} {f.shown()}\n")
	let c = function() gives f.plus(f, y: F)
	print("{c()}\n")
	let arr = [F as Shower, r as Shower, f as Shower]
	for i in 0 upto arr.count() 'e'
		print("{arr.get(i).shown()} ")
	end 'e'
	print("\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3.0 3.0 2.5 5.0 -14.5
4.5 3.25 -12.0 -21.75
<1.5> <1.5> <2.5> <-7.25> <2.0> <0.0>
<1.5> <2.5> <-7.25> <0.0>
1.5 1.5 2.5 0.0 0.0
<1.5> <2.5> <-7.25>
-13.0
<1.5> <2.5> <-7.25> 
```

<!-- test: error.review3-p02 -->
A program of the review of constant fits, `review-num3/p02_pattern_cast_neg.maxon`, is refused: operator '<=' requires both operands to be the same type: 'Word64' and 'FullRangeInt' are different typealiases.
```maxon
typealias Index = int(0 to 3)

// A negative constant written through a cast to a signed type, beside a 64-bit pattern.
function f(x Word64) returns Index
	if x >= 0 and x <= (-1 as FullRangeInt) then return x as Index
	return 0
end 'f'

function main() returns ExitCode
	print("{f(9223372036854775808 as Word64)} {f(2 as Word64)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/extension-over-primitive/error.review3-p02.maxon:6:18: operator '<=' requires both operands to be the same type: 'Word64' and 'FullRangeInt' are different typealiases — cast one side with 'as'
```

<!-- test: error.review3-p03 -->
A program of the review of constant fits, `review-num3/p03_pattern_var_neg.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)
typealias Small = int(-5 to 5)
typealias Full = int(0 to u64.max)

// A 64-bit pattern, and an unsigned range, compared with a signed value that may be negative.
function f(x Word64, y Small) returns Index
	if x <= (y as Word64) and x >= 0 then return x as Index
	return 0
end 'f'

function g(x Full, y Small) returns Index
	if (x as FullRangeInt) <= y then return x as Index
	return 0
end 'g'

function h(x Word64) returns Index
	let m = -1
	if x >= 0 and x <= m then return x as Index
	return 0
end 'h'

function main() returns ExitCode
	print("{f(9223372036854775808 as Word64, y: -1)} {f(2 as Word64, y: 3)}\n")
	print("{g(9223372036854775808 as Full, y: -1)} {g(2 as Full, y: 3)}\n")
	print("{h(9223372036854775808 as Word64)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/extension-over-primitive/error.review3-p03.maxon:8:49: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3005: specs/extension-over-primitive/error.review3-p03.maxon:13:25: operator '<=' requires both operands to be the same type: 'FullRangeInt' and 'Small' are different typealiases — cast one side with 'as'
error E3057: specs/extension-over-primitive/error.review3-p03.maxon:19:37: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.review3-p04 -->
A program of the review of constant fits, `review-num3/p04_self_neg.maxon`, is refused: type mismatch: 'cannot compare Self with FullRangeInt'.
```maxon
typealias Index = int(0 to 3)

let NegOne = -1
let NegTwo = NegOne - 1

extension int
	// Self beside a negative constant written through a cast.
	function viaCast() returns Index
		if self >= 0 and self <= (-1 as FullRangeInt) then return self as Index
		return 0
	end 'viaCast'

	// Self beside a constant of a constant.
	function viaNamed() returns Index
		if self >= 0 and self <= NegTwo then return self as Index
		return 0
	end 'viaNamed'

	// Self beside a negative local.
	function viaLocal() returns Index
		let m = -1
		if self >= 0 and self <= m then return self as Index
		return 0
	end 'viaLocal'
end 'int'

function main() returns ExitCode
	let p = 9223372036854775808 as Word64
	print("{p.viaCast()} {(2 as Word64).viaCast()}\n")
	print("{p.viaNamed()}\n")
	print("{p.viaLocal()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/extension-over-primitive/error.review3-p04.maxon:10:25: type mismatch: 'cannot compare Self with FullRangeInt'
error E3057: specs/extension-over-primitive/error.review3-p04.maxon:16:52: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/extension-over-primitive/error.review3-p04.maxon:23:47: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.review3-p05 -->
A program of the review of constant fits, `review-num3/p05_neg_forms.maxon`, is refused: no 64-bit word holds both Full and -1: one may be negative and the other is past i64.max.
```maxon
typealias Index = int(0 to 3)
typealias Full = int(0 to u64.max)

// An unsigned range (no pattern) beside a negative constant.
function a(x Full) returns Index
	if x <= -1 then return x as Index
	return 0
end 'a'

// A pattern beside -1 cast to the pattern.
function b(x Word64) returns Index
	if x >= 0 and x <= (-1 as Word64) then return try x as Index otherwise 1
	return 0
end 'b'

// A pattern beside a branching constant that may be negative.
function c(x Word64, k bool) returns Index
	if x >= 0 and x <= (-1 if k else -2) then return x as Index
	return 0
end 'c'

// A pattern equal to a negative constant.
function d(x Word64) returns Index
	if x == -1 then return x as Index
	return 0
end 'd'

// An unsigned range equal to i64.min.
function e(x Full) returns Index
	if x == i64.min then return x as Index
	return 0
end 'e'

function main() returns ExitCode
	print("{a(18446744073709551615 as Full)} {a(2 as Full)}\n")
	print("{b(9223372036854775808 as Word64)}\n")
	print("{c(9223372036854775808 as Word64, k: true)}\n")
	print("{d(18446744073709551615 as Word64)}\n")
	print("{e(9223372036854775808 as Full)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/extension-over-primitive/error.review3-p05.maxon:7:7: no 64-bit word holds both Full and -1: one may be negative and the other is past i64.max; cast one with 'as <Alias>' to a range that is not negative, or that stays within i64.max
error E3005: specs/extension-over-primitive/error.review3-p05.maxon:13:25: Value -1 is outside the range of 'Word64' (bits(64))
error E3005: specs/extension-over-primitive/error.review3-p05.maxon:19:18: no 64-bit word holds both Word64 and int(-2 to -1): one may be negative and the other is past i64.max; cast one with 'as <Alias>' to a range that is not negative, or that stays within i64.max
error E3057: specs/extension-over-primitive/error.review3-p05.maxon:25:27: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3005: specs/extension-over-primitive/error.review3-p05.maxon:31:7: no 64-bit word holds both Full and -9223372036854775808: one may be negative and the other is past i64.max; cast one with 'as <Alias>' to a range that is not negative, or that stays within i64.max
```

<!-- test: review3-p07 -->
A program of the review of constant fits, `review-num3/p07_cast_const.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)
typealias Full = int(0 to u64.max)
typealias Small = int(-5 to 5)
typealias Real = float(0.0 to 10.0)
typealias Byte8 = bits(8)
typealias W32 = bits(32)

extension int
	function within() returns Index
		requires self >= 1
		requires self <= 3

		return self as Index
	end 'within'
end 'int'


function near(x Small) returns Small
	requires x >= 1

	return x
end 'near'

function nearB(x Byte8) returns Byte8
	requires x >= 1
	requires x <= 3

	return x
end 'nearB'

function nearW(x Full) returns Full
	requires x >= 1

	return x
end 'nearW'

function main() returns ExitCode
	print("{3.within()} {(2 as Small).within()} {(1 as Index).within()}\n")
	print("{near(2 as Small)}\n")
	print("{nearB(2 as Byte8)} {nearB(3 as Byte8)}\n")
	print("{nearW(u64.max as Full)}\n")
	print("{(2 as W32).within()} {('a' - 96).within()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 2 1
2
2 3
18446744073709551615
2 1
```

<!-- test: error.review3-p08 -->
A program of the review of constant fits, `review-num3/p08_match_pattern_neg.maxon`, is refused: Value -3 is outside the range of 'Word64' (bits(64)).
```maxon
typealias Index = int(0 to 3)


function g(x Word64) returns Index
	return match x 'm'
		-3 to -1 gives x as Index
		default gives 0
	end 'm'
end 'g'

function h(x Word64) returns Index
	while x <= -1 'w'
		return try x as Index otherwise 3
	end 'w'
	return 0
end 'h'

function k(x Word64) returns Index
	requires x <= -1

	return x as Index
end 'k'

function main() returns ExitCode
	print("{g(18446744073709551615 as Word64)} {h(18446744073709551615 as Word64)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/extension-over-primitive/error.review3-p08.maxon:7:3: Value -3 is outside the range of 'Word64' (bits(64))
error E3005: specs/extension-over-primitive/error.review3-p08.maxon:7:9: Value -1 is outside the range of 'Word64' (bits(64))
```

<!-- test: review3-p09 -->
A program of the review of constant fits, `review-num3/p09_self_cmp_values.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Full = int(0 to u64.max)
typealias Small = int(-5 to 5)
typealias B32 = bits(32)

let Big = u64.max - 5

extension int
	function cmps() returns String
		return "{self < 0} {self <= -1} {self == -1} {self > -2} {self >= 3} {self == u64.max}"
	end 'cmps'

	function cmpOther(other Self) returns String
		return "{self < other} {self == other}"
	end 'cmpOther'
end 'int'

function main() returns ExitCode
	print("full max: {(18446744073709551615 as Full).cmps()}\n")
	print("word64 max: {(18446744073709551615 as Word64).cmps()}\n")
	print("b32 max: {(4294967295 as B32).cmps()}\n")
	print("signed -1: {(-1 as FullRangeInt).cmps()}\n")
	print("small -1: {(-1 as Small).cmps()}\n")
	print("const Big: {Big.cmps()}\n")
	print("const u64.max: {u64.max.cmps()}\n")
	print("const -1: {(-1).cmps()}\n")
	print("const i64.min: {i64.min.cmps()}\n")
	print("other: {(18446744073709551615 as Full).cmpOther(1 as Full)} {(-1 as Small).cmpOther(1 as Small)} {Big.cmpOther(3)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
full max: false false false true true true
word64 max: false true true true true true
b32 max: false false false true true false
signed -1: true true true true false false
small -1: true true true true false false
const Big: false false false true true false
const u64.max: false false false true true true
const -1: true true true true false false
const i64.min: true true false false false false
other: false false true false false false
```

<!-- test: review3-p10 -->
A program of the review of constant fits, `review-num3/p10_generic_consts.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
let Big = u64.max - 5
let F = 1.5
let NZ = -0.0

function viaBound(x T) uses T returns String where T implements Stringable
	return x.toString()
end 'viaBound'

function same(a T, b T) uses T returns bool where T implements Equatable
	return a.equals(b)
end 'same'

function order(a T, b T) uses T returns String where T implements Comparable
	return "{a.compare(b)}"
end 'order'

function hashOf(x T) uses T returns HashValue where T implements Hashable
	return x.hash()
end 'hashOf'

function main() returns ExitCode
	print("{viaBound(Big)} {viaBound(u64.max)} {viaBound(-3)} {viaBound(F)} {viaBound(NZ)} {viaBound(i64.min)}\n")
	print("{same(Big, b: Big)} {same(F, b: 1.5)} {same(NZ, b: 0.0)}\n")
	print("{order(Big, b: 3)} {order(3, b: Big)} {order(F, b: 2.0)} {order(-1, b: 1)}\n")
	print("{Big.compare(3)} {u64.max.compare(Big)} {F.compare(2.0)} {NZ.compare(0.0)} {NZ.equals(0.0)}\n")
	print("{hashOf(Big) == hashOf(Big as Word64)} {hashOf(u64.max) == (18446744073709551615 as Word64).hash()} {hashOf(-1) == (-1 as FullRangeInt).hash()}\n")
	print("{NZ} {NZ.toString()} {(NZ as Stringable).toString()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551610 18446744073709551615 -3 1.5 -0.0 -9223372036854775808
true true true
greaterThan lessThan lessThan lessThan
greaterThan greaterThan lessThan equalTo true
true true true
-0.0 -0.0 -0.0
```

<!-- test: review3-p11 -->
A program of the review of constant fits, `review-num3/p11_float_conv_paths.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias R = float(f64.min to f64.max)
typealias Reals = Array with R
typealias Real = float(0.0 to 10.0)

let F = 1.5

interface Scaler
	function scaled(a R, b R, c R, d R, e R, f R, g R, h R, i R, j R) returns R
	function lerp(to R, t R) returns R
end 'Scaler'

extension float implements Scaler
	function scaled(a R, b R, c R, d R, e R, f R, g R, h R, i R, j R) returns R
		return self * 1000.0 + a + b * 2.0 + c * 3.0 + d * 4.0 + e * 5.0 + f * 6.0 + g * 7.0 + h * 8.0 + i * 9.0 + j * 10.0
	end 'scaled'

	function lerp(to R, t R) returns R
		return self + (to - self) * t
	end 'lerp'

	function mixed(n Count, x R, s String, y R) returns String
		return "{self}|{n}|{x}|{s}|{y}"
	end 'mixed'

end 'float'

function viaIface(s Scaler) returns R
	return s.scaled(1.0, b: 1.0, c: 1.0, d: 1.0, e: 1.0, f: 1.0, g: 1.0, h: 1.0, i: 1.0, j: 1.5) + s.lerp(10.0, t: 0.5)
end 'viaIface'

function viaBound(s T) uses T returns R where T implements Scaler
	return s.scaled(1.0, b: 1.0, c: 1.0, d: 1.0, e: 1.0, f: 1.0, g: 1.0, h: 1.0, i: 1.0, j: 1.5) + s.lerp(10.0, t: 0.5)
end 'viaBound'

function lerpAsync(x R) returns String
	return "{x.lerp(4.0, t: 0.25)}"
end 'lerpAsync'

function two() returns R
	return 2.0
end 'two'

function main() returns ExitCode
	let x = two()
	let r = try 2.5 as Real otherwise 0.0
	print("{viaIface(x)} {viaBound(x)} {viaIface(F)} {viaBound(F)} {viaIface(r)} {viaBound(r)}\n")
	print("{x.scaled(1.0, b: 1.0, c: 1.0, d: 1.0, e: 1.0, f: 1.0, g: 1.0, h: 1.0, i: 1.0, j: 1.5)} {F.lerp(3.5, t: 0.5)}\n")
	print("{x.mixed(7, x: 0.25, s: "hey", y: -1.5)} {F.mixed(8, x: 1.25, s: "yo", y: x)}\n")
	let p = async lerpAsync(x)
	let q = async lerpAsync(F)
	print("{await p} {await q}\n")
	let c = function(t R) gives x.lerp(F, t: t)
	print("{c(0.5)}\n")
	var out = Reals.filled(8, value: 0.0)
	parallel (i, o) in out.enumerated() 'each'
		o = x.lerp(F, t: 0.125) + r.lerp(0.0, t: 0.5)
	end 'each'
	for o in out 'pr'
		print("{o} ")
	end 'pr'
	print("\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2066.0 2066.0 1565.75 1565.75 2566.25 2566.25
2060.0 2.5
2.0|7|0.25|hey|-1.5 1.5|8|1.25|yo|2.0
2.5 2.125
1.75
3.1875 3.1875 3.1875 3.1875 3.1875 3.1875 3.1875 3.1875 
```

<!-- test: review3-p12 -->
A program of the review of constant fits, `review-num3/p12_iface_extension.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
let Big = u64.max - 5
let F = 1.5
let NZ = -0.0

extension Stringable
	function shout() returns String
		return "{self.toString()}!"
	end 'shout'
end 'Stringable'

extension Comparable
	function atMost(other Self) returns bool
		return self.compare(other) != Ordering.greaterThan
	end 'atMost'
end 'Comparable'


typealias Big64 = int(0 to u64.max)

function main() returns ExitCode
	print("{Big.shout()} {F.shout()} {NZ.shout()} {(-3).shout()} {u64.max.shout()} {2.25.shout()}\n")
	print("{Big.atMost(3)} {F.atMost(2.0)} {NZ.atMost(0.0)} {u64.max.atMost(Big)} {(-1).atMost(0)} {Big.atMost(u64.max)}\n")
	let t = (Big, F)
	print("{t.0.shout()} {t.1.shout()} {t.0} {t.1}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551610! 1.5! -0.0! -3! 18446744073709551615! 2.25!
false true true false true true
18446744073709551610! 1.5! 18446744073709551610 1.5
```

<!-- test: error.review3-p14 -->
A program of the review of constant fits, `review-num3/p14_mutates_advice.maxon`, is refused: argument type mismatch for 'x': expected 'Small', got 'Index': the parameter writes the place it is given, which a cast does not make.
```maxon
typealias Small = int(-5 to 5)
typealias Index = int(0 to 3)
typealias Full = int(0 to u64.max)

function bump(mutates x Small)
	if x < 5 then x = x + 1
end 'bump'

function main() returns ExitCode
	var i = 2 as Index
	var f = 2 as Full
	var w = 2 as Word64
	var a = [1 as Full]
	bump(i)
	bump(f)
	bump(w)
	bump(a.get(0))
	print("{i} {f}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/extension-over-primitive/error.review3-p14.maxon:15:2: argument type mismatch for 'x': expected 'Small', got 'Index': the parameter writes the place it is given, which a cast does not make; declare the variable or field it names as Small, or pass a Small variable and copy it back
error E3005: specs/extension-over-primitive/error.review3-p14.maxon:16:2: argument type mismatch for 'x': expected 'Small', got 'Full': the parameter writes the place it is given, which a cast does not make; declare the variable or field it names as Small, or pass a Small variable and copy it back
error E3005: specs/extension-over-primitive/error.review3-p14.maxon:17:2: argument type mismatch for 'x': expected 'Small', got 'Word64': the parameter writes the place it is given, which a cast does not make; declare the variable or field it names as Small, or pass a Small variable and copy it back
error E3005: specs/extension-over-primitive/error.review3-p14.maxon:18:2: argument type mismatch for 'x': expected 'Small', got 'Full': the parameter writes the place it is given, which a cast does not make; declare the variable or field it names as Small, or pass a Small variable and copy it back
```

<!-- test: review3-p15 -->
A program of the review of constant fits, `review-num3/p15_branch_box.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
let Big = u64.max - 5
let F = 1.5

function show(x Stringable) returns String
	return x.toString()
end 'show'

function viaBound(x T) uses T returns String where T implements Stringable
	return x.toString()
end 'viaBound'

function pick(b bool) returns String
	return "{show(1.5 if b else 2.5)} {show(Big if b else u64.max)} {show(-1 if b else 7)} {show(F if b else -0.0)}"
end 'pick'

function pickBound(b bool) returns String
	return "{viaBound(1.5 if b else 2.5)} {viaBound(Big if b else u64.max)} {viaBound(-1 if b else 7)}"
end 'pickBound'

function recv(b bool) returns String
	return "{(1.5 if b else 2.5).toString()} {(Big if b else u64.max).toString()} {(-1 if b else 7).toString()}"
end 'recv'

function main() returns ExitCode
	print("{pick(true)} | {pick(false)}\n")
	print("{pickBound(true)} | {pickBound(false)}\n")
	print("{recv(true)} | {recv(false)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1.5 18446744073709551610 -1 1.5 | 2.5 18446744073709551615 7 -0.0
1.5 18446744073709551610 -1 | 2.5 18446744073709551615 7
1.5 18446744073709551610 -1 | 2.5 18446744073709551615 7
```

<!-- test: error.review3-p16 -->
A program of the review of constant fits, `review-num3/p16_mixed_sign_const.maxon`, is refused: no 64-bit word holds both -1 and 18446744073709551610: one may be negative and the other is past i64.max.
```maxon
let Big = u64.max - 5

function show(x Stringable) returns String
	return x.toString()
end 'show'

extension int
	function txt() returns String
		return "{self}"
	end 'txt'
end 'int'

function pick(b bool) returns String
	return "{show(-1 if b else Big)} {(-1 if b else Big).txt()} {(-1 if b else Big).toString()}"
end 'pick'

function main() returns ExitCode
	print("{pick(true)} | {pick(false)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/extension-over-primitive/error.review3-p16.maxon:15:40: no 64-bit word holds both -1 and 18446744073709551610: one may be negative and the other is past i64.max; cast one with 'as <Alias>' to a range that is not negative, or that stays within i64.max
```

<!-- test: review3-p17 -->
A program of the review of constant fits, `review-num3/p17_float_map.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias R = float(f64.min to f64.max)
typealias Full = int(0 to u64.max)
typealias Tally = int(0 to 1000)
typealias RMap = Map with R, Tally
typealias FMap = Map with Full, Tally

let F = 1.5
let Big = u64.max - 5

function hashBox(x Hashable) returns HashValue
	return x.hash()
end 'hashBox'

function main() returns ExitCode
	var m = RMap.create()
	m.upsert(F, value: 1)
	m.upsert(2.5, value: 2)
	m.upsert(0.0 - 7.25, value: 3)
	m.upsert(-0.0, value: 4)
	print("{m.count()} {try m.get(1.5) otherwise 99} {try m.get(F) otherwise 99} {try m.get(-7.25) otherwise 99} {try m.get(0.0) otherwise 99}\n")
	var k = FMap.create()
	k.upsert(Big, value: 5)
	k.upsert(u64.max, value: 6)
	print("{k.count()} {try k.get(Big) otherwise 99} {try k.get(18446744073709551610 as Full) otherwise 99} {try k.get(u64.max) otherwise 99}\n")
	print("{hashBox(F) == F.hash()} {hashBox(2.5) == (2.5).hash()} {hashBox(Big) == (Big as Full).hash()} {hashBox(-0.0) == hashBox(0.0)}\n")
	print("{F.equals(1.5)} {F.compare(-0.0)} {(-0.0).equals(0.0)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 1 1 3 4
2 5 5 6
true true true true
true greaterThan true
```

<!-- test: review3-p18 -->
A program of the review of constant fits, `review-num3/p18_self_convert.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Full = int(0 to u64.max)
typealias Small = int(-5 to 5)
typealias B8 = bits(8)

let Big = u64.max - 5

extension int
	function conv() returns String
		let a = try self as Full otherwise 0
		let b = try self as FullRangeInt otherwise 0
		let c = self as Word64
		let d = try self as Small otherwise 0
		let e = try self as B8 otherwise 0
		return "{a} {b} {c} {d} {e}"
	end 'conv'
end 'int'

function main() returns ExitCode
	print("{(-1).conv()}\n")
	print("{Big.conv()}\n")
	print("{i64.min.conv()}\n")
	print("{u64.max.conv()}\n")
	print("{(18446744073709551615 as Word64).conv()}\n")
	print("{(9223372036854775808 as Word64).conv()}\n")
	print("{(255 as B8).conv()}\n")
	print("{(-5 as Small).conv()}\n")
	print("{3.conv()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 -1 18446744073709551615 -1 0
18446744073709551610 0 18446744073709551610 0 0
0 -9223372036854775808 9223372036854775808 0 0
18446744073709551615 0 18446744073709551615 0 0
18446744073709551615 -1 18446744073709551615 0 0
9223372036854775808 -9223372036854775808 9223372036854775808 0 0
255 255 255 0 255
0 -5 18446744073709551611 -5 0
3 3 3 3 3
```

<!-- test: review3-p19 -->
A program of the review of constant fits, `review-num3/p19_pattern_convert.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Small = int(-5 to 5)
typealias Index = int(0 to 3)

function plain(w Word64) returns String
	let b = w as FullRangeInt
	let d = try w as Small otherwise 0
	return "{b} {d}"
end 'plain'

extension int
	function viaSelf() returns String
		let b = try self as FullRangeInt otherwise 0
		let d = try self as Small otherwise 0
		return "{b} {d}"
	end 'viaSelf'
end 'int'

function main() returns ExitCode
	let w = 18446744073709551615 as Word64
	print("{plain(w)} | {w.viaSelf()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
-1 0 | -1 0
```

<!-- test: error.review3-p20 -->
A program of the review of constant fits, `review-num3/p20_reinterpret_span.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)
typealias Four = FixedArray with 4 Count

function f(w Word64) returns Index
	let b = w as FullRangeInt
	if b <= 3 then return b as Index
	return 0
end 'f'

extension int
	function g() returns Index
		let b = try self as FullRangeInt otherwise 0
		if b <= 3 then return b as Index
		return 0
	end 'g'
end 'int'

function main() returns ExitCode
	var t = Four.create(value: 7)
	let w = 18446744073709551615 as Word64
	let i = f(w)
	let j = w.g()
	print("{i} {j}\n")
	print("{t.get(i as ElementIndex)} {t.get(j as ElementIndex)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/extension-over-primitive/error.review3-p20.maxon:7:26: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/extension-over-primitive/error.review3-p20.maxon:14:27: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: review3-p21 -->
A program of the review of constant fits, `review-num3/p21_misc_recv.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
let Big = u64.max - 5
let FM = 1.7976931348623157e308
let Fm = 0.0 - 1.7976931348623157e308

interface Shower
	function shown() returns String
end 'Shower'

extension float implements Shower
	function shown() returns String
		return "<{self}>"
	end 'shown'
end 'float'

extension int
	function txt() returns String
		return "[{self}]"
	end 'txt'
end 'int'

function viaIface(x Shower) returns String
	return x.shown()
end 'viaIface'

function main() returns ExitCode
	let c = function() gives "{Big.txt()} {FM.shown()} {(-1).txt()}"
	print("{c()}\n")
	print("{FM.shown()} {Fm.shown()} {viaIface(FM)} {viaIface(Fm)} {4.9e-324.shown()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[18446744073709551610] <179769313486231570000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000.0> [-1]
<179769313486231570000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000.0> <-179769313486231570000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000.0> <179769313486231570000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000.0> <-179769313486231570000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000.0> <0.000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000005>
```

<!-- test: review3-p22 -->
A program of the review of constant fits, `review-num3/p22_float_iface_mixed.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias R = float(f64.min to f64.max)

let F = 1.5

interface Mixer
	function mixed(n Count, x R, s String, y R, m Count, z R) returns String
end 'Mixer'

extension float implements Mixer
	function mixed(n Count, x R, s String, y R, m Count, z R) returns String
		return "{self}|{n}|{x}|{s}|{y}|{m}|{z}"
	end 'mixed'
end 'float'

extension String implements Mixer
	function mixed(n Count, x R, s String, y R, m Count, z R) returns String
		return "{self}|{n}|{x}|{s}|{y}|{m}|{z}"
	end 'mixed'
end 'String'

function viaIface(v Mixer) returns String
	return v.mixed(7, x: 0.25, s: "hey", y: -1.5, m: 9, z: 3.75)
end 'viaIface'

function viaBound(v T) uses T returns String where T implements Mixer
	return v.mixed(7, x: 0.25, s: "hey", y: -1.5, m: 9, z: 3.75)
end 'viaBound'

function two() returns R
	return 2.0
end 'two'

function main() returns ExitCode
	let x = two()
	print("{viaIface(x)} {viaIface(F)} {viaIface("str")}\n")
	print("{viaBound(x)} {viaBound(F)} {viaBound("str")}\n")
	let arr = [x as Mixer, "s" as Mixer, F as Mixer]
	for v in arr 'e'
		print("{v.mixed(1, x: 2.0, s: "t", y: 3.0, m: 4, z: 5.0)} ")
	end 'e'
	print("\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2.0|7|0.25|hey|-1.5|9|3.75 1.5|7|0.25|hey|-1.5|9|3.75 str|7|0.25|hey|-1.5|9|3.75
2.0|7|0.25|hey|-1.5|9|3.75 1.5|7|0.25|hey|-1.5|9|3.75 str|7|0.25|hey|-1.5|9|3.75
2.0|1|2.0|t|3.0|4|5.0 s|1|2.0|t|3.0|4|5.0 1.5|1|2.0|t|3.0|4|5.0 
```
