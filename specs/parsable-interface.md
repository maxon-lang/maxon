---
feature: parsable-interface
status: stable
keywords: [Parsable, interface, fromString, parsing, error, throws, static, int, float, bool, byte]
category: interfaces
---

# Parsable Interface

## Documentation

### Overview

The `Parsable` interface provides a standardized way for types to be constructed from string input. Types implementing `Parsable` provide a static `fromString` method that can throw parsing errors.

### Builtin Type Parsing

Builtin types (`int`, `float`, `bool`, `byte`) support `fromString` as static methods. These throw `ParseError.invalidFormat` on invalid input.

```maxon
let n = try int.fromString("42") otherwise 0

let f = try float.fromString("3.14") otherwise 0.0

let b = try bool.fromString("true") otherwise false

let y = try byte.fromString("255") otherwise 0
```

### Implementing Parsable

User-defined types implement `Parsable` by providing a static `fromString` method that:
- Takes a `String` input
- Returns `Self` (the implementing type)
- Throws a specific error type on parse failure

```maxon
typealias Amount = int(i64.min to i64.max)

enum MoneyParseError implements Error
	InvalidFormat = 1
	NegativeValue = 2
end 'MoneyParseError'

type Money implements Parsable
	var cents as Amount

	static function fromString(input String) returns Self throws MoneyParseError
		if input.byteLength() == 0 'empty'
			throw MoneyParseError.InvalidFormat
		end 'empty'
		if input.startsWith("-") 'negative'
			throw MoneyParseError.NegativeValue
		end 'negative'
		return Money{cents: input.byteLength()}
	end 'fromString'
end 'Money'
```

### Using Parsable Types

Use `otherwise` to handle parsing errors:

```maxon
let price = try Money.fromString("4299") otherwise (e) 'err'
	print("Failed to parse\n")
	return  // must return or assign to price
end 'err'
```

## Tests

<!-- test: parsable.interface-definition -->
```maxon
// Parsable interface can be defined
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: parsable.type-implements-parsable -->
<!-- skip: language difference: the library's Parsable has fromString throw its own ParseError, where maxon's throws Error, and a throws of an interface is E3113, so a type of the program implements it by throwing the library's ParseError (docs/DIFFERENCES.md: A throws names an enum or a union, so the library's Parsable has fromString throw ParseError) -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Type can implement Parsable with throwing static method
public enum ParseError implements Error
	Invalid = 1
end 'ParseError'

public type Value implements Parsable
	var n as Integer

	static function fromString(input String) returns Self throws ParseError
		return Value{n: input.byteLength() as Integer}
	end 'fromString'
end 'Value'

function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: parsable.successful-parse -->
<!-- skip: language difference: the library's Parsable has fromString throw its own ParseError, where maxon's throws Error, and a throws of an interface is E3113, so a type of the program implements it by throwing the library's ParseError (docs/DIFFERENCES.md: A throws names an enum or a union, so the library's Parsable has fromString throw ParseError) -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Parsable.fromString returns struct on success
enum ParseError implements Error
	Invalid = 1
end 'ParseError'

type Value implements Parsable
	export var n as Integer

	static function fromString(input String) returns Self throws ParseError
		return Value{n: input.byteLength() as Integer}
	end 'fromString'
end 'Value'

function main() returns ExitCode
	let v = try Value.fromString("hello") otherwise 'err'
		return 0
	end 'err'
	return v.n
end 'main'
```
```exitcode
5
```

<!-- test: parsable.throws-on-invalid-input -->
<!-- skip: language difference: the library's Parsable has fromString throw its own ParseError, where maxon's throws Error, and a throws of an interface is E3113, so a type of the program implements it by throwing the library's ParseError (docs/DIFFERENCES.md: A throws names an enum or a union, so the library's Parsable has fromString throw ParseError) -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Parsable.fromString throws error on invalid input
enum ParseError implements Error
	Empty = 1
end 'ParseError'

type Value implements Parsable
	export var n as Integer

	static function fromString(input String) returns Self throws ParseError
		if input.byteLength() == 0 'check'
			throw ParseError.Empty
		end 'check'
		return Value{n: input.byteLength() as Integer}
	end 'fromString'
end 'Value'

function main() returns ExitCode
	let v = try Value.fromString("") otherwise 'err'
		return 42
	end 'err'
	return v.n
end 'main'
```
```exitcode
42
```

<!-- test: parsable.multiple-error-conditions -->
<!-- skip: language difference: the library's Parsable has fromString throw its own ParseError, where maxon's throws Error, and a throws of an interface is E3113, so a type of the program implements it by throwing the library's ParseError (docs/DIFFERENCES.md: A throws names an enum or a union, so the library's Parsable has fromString throw ParseError) -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Parsable can throw different errors for different conditions
enum MoneyParseError implements Error
	InvalidFormat = 1
	NegativeValue = 2
end 'MoneyParseError'

type Money implements Parsable
	export var cents as Integer

	static function fromString(input String) returns Self throws MoneyParseError
		if input.byteLength() == 0 'empty'
			throw MoneyParseError.InvalidFormat
		end 'empty'
		if input.startsWith("-") 'negative'
			throw MoneyParseError.NegativeValue
		end 'negative'
		return Money{cents: input.byteLength() as Integer}
	end 'fromString'
end 'Money'

function main() returns ExitCode
	let price = try Money.fromString("-50") otherwise 'err'
		return 99
	end 'err'
	return price.cents
end 'main'
```
```exitcode
99
```

<!-- test: parsable.otherwise-fallthrough -->
<!-- skip: language difference: the library's Parsable has fromString throw its own ParseError, where maxon's throws Error, and a throws of an interface is E3113, so a type of the program implements it by throwing the library's ParseError (docs/DIFFERENCES.md: A throws names an enum or a union, so the library's Parsable has fromString throw ParseError) -->
```maxon

typealias Integer = int(i64.min to i64.max)

// otherwise blocks execute code when error occurs, then continue execution
enum ParseError implements Error
	Invalid = 1
end 'ParseError'

type Value implements Parsable
	export var n as Integer

	static function fromString(input String) returns Self throws ParseError
		if input.startsWith("x") 'check'
			throw ParseError.Invalid
		end 'check'
		return Value{n: input.byteLength() as Integer}
	end 'fromString'

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Value'

function main() returns ExitCode
	var result = 0 as Integer
	// First call succeeds - handler not executed
	let v = try Value.fromString("hello") otherwise Value.create(0)
	result = result + v.n // adds 5
	// Second call fails - use default value
	let v2 = try Value.fromString("xbad") otherwise Value.create(0)
	result = result + v2.n // adds 0
	// Third call succeeds
	let v3 = try Value.fromString("world") otherwise Value.create(0)
	result = result + v3.n // adds 5
	return result
end 'main'
```
```exitcode
10
```

<!-- test: error.missing-throws -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Implementation must throw if interface requires it
type Value implements Parsable
	var n as Integer

	static function fromString(input String) returns Self
		return Value{n: input.byteLength() as Integer}
	end 'fromString'
end 'Value'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/parsable-interface/error.missing-throws.maxon:6:6: Partial interface implementation: type 'Value' has 1 method(s) with wrong signature:
  - static fromString(input String) returns Value (expected static fromString(input String) returns Value throws ParseError)
```

<!-- test: error.throws-non-error-type -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Implementation must throw a type that conforms to Error
enum NotAnError
	Bad = 1
end 'NotAnError'

type Value implements Parsable
	var n as Integer

	static function fromString(input String) returns Self throws NotAnError
		return Value{n: input.byteLength() as Integer}
	end 'fromString'
end 'Value'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/parsable-interface/error.throws-non-error-type.maxon:10:6: Partial interface implementation: type 'Value' has 1 method(s) with wrong signature:
  - static fromString(input String) returns Value throws NotAnError (expected static fromString(input String) returns Value throws ParseError)
```

<!-- test: parsable.throws-a-compiler-synthesized-error-enum -->
<!-- skip: language difference: the library's Parsable has fromString throw its own ParseError, where maxon's throws Error, and a throws of an interface is E3113, so a type of the program implements it by throwing the library's ParseError (docs/DIFFERENCES.md: A throws names an enum or a union, so the library's Parsable has fromString throw ParseError) -->
The POSITIVE control for the case above, and it is not a formality: an impl may narrow an abstract
`throws Error` to `ArrayError` — the error every throwing `Array` accessor throws, which four committed
cases already propagate. The compiler SYNTHESIZES that enum rather than reading it, because `stdlib/Array.maxon` is
not a listed module, and **a synthesized seed owes every clause the declaration it stands in for writes**:
`stdlib/Array.maxon:6` is `export enum ArrayError implements Error`, so the synthesized seed carries
`conformingInterfaces: ["Error"]` explicitly.

The program is legal and exits 5. A seed that left the list empty would have the conformance check refuse
it with `E3016: … throws 'ArrayError' which does not conform to Error` — a legal program rejected by the
very rule that exists to reject an illegal one. `__DivisionByZeroError` is the same shape and is seeded the same way.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias IntegerArray = Array with Integer

type Value implements Parsable
	export var n as Integer

	static function fromString(input String) returns Self throws ArrayError
		let digits = IntegerArray.create(0)
		digits.push((input.byteLength() + 4) as Integer)
		let first = try digits.get(0)
		return Value{n: first}
	end 'fromString'
end 'Value'

function main() returns ExitCode
	let v = try Value.fromString("x") otherwise panic("fromString cannot fail on a one-element array")
	return v.n as ExitCode
end 'main'
```
```exitcode
5
```

<!-- test: parsable.int-fromstring -->
```maxon
function main() returns ExitCode
	let n = try int.fromString("42") otherwise 0
	return try n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: parsable.int-fromstring-negative -->
```maxon
function main() returns ExitCode
	let n = try int.fromString("-7") otherwise 0
	return try n + 10 otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: parsable.int-fromstring-invalid -->
```maxon
function main() returns ExitCode
	let n = try int.fromString("abc") otherwise 99
	return try n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
99
```

<!-- test: parsable.float-fromstring -->
```maxon
function main() returns ExitCode
	let f = try float.fromString("3.14") otherwise 0.0
	let check = f * 100.0
	print("{trunc(check)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
314
```

<!-- test: parsable.float-fromstring-negative -->
```maxon
function main() returns ExitCode
	let f = try float.fromString("-2.5") otherwise 0.0
	return try trunc(f) + 10 otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

`float.fromString` and `"{x}"` are the two ends of ONE conversion — `stdlib/Builtins.maxon`'s
`__float_bitsFromText`, read forwards and backwards, so print-then-parse returns the value it started
from. These two cases pin that, and each fails against a naive `intPart + Σ digit/10^k` reader.

<!-- test: parsable.float-fromstring-round-trips-interpolation -->
Print a float, parse the text back, print it again. The shortest-round-trip printer emits the
shortest decimal that reads back as the SAME double — a claim only an exact reader can honour, so
the two lines being identical and `a == b` being true is the whole convergence in one program.

⚠ **THE VALUE IS ONE A NAIVE READER GETS WRONG.** Most 17-digit decimals round-trip through a naive
`Σ digit/10^k` too, so most of them pin nothing: `3.14159`, `0.30000000000000004`,
`0.12345678901234567`, `0.9999999999999999` and `2.2250738585072014` all read back exactly that way.
`1.7976931348623157` — `f64.max`'s significand — is one that does not: the naive accumulation
lands on `1.7976931348623155`, one ULP low. The LITERAL is read by the compiler's own copy of the
exact reader either way, so `a` is fixed and `b` alone moves, which is what makes this a test of
the READER rather than of the printer.
```maxon
function main() returns ExitCode
	let a = 1.7976931348623157
	let text = "{a}"
	let b = try float.fromString(text) otherwise 0.0
	print("{text}\n")
	print("{b}\n")
	if a == b 'exact'
		return 0
	end 'exact'
	return 1
end 'main'
```
```exitcode
0
```
```stdout
1.7976931348623157
1.7976931348623157
```

<!-- test: parsable.float-fromstring-past-the-i64-integer-part -->
An integer part wider than an i64. The replaced reader accumulated it in an `int` and WRAPPED —
`18446744073709551617` is 2^64 + 1, so its naive `intPart` came back as 1 and the answer was `1.0`.
The exact reader builds the magnitude in limbs and rounds it to the nearest double, 2^64.

⚠ The printed digits are `18446744073709552` followed by zeros, NOT 2^64's exact expansion
`…551616`. Both name the same double and the printer answers with the SHORTEST decimal that reads
back as it (17 significant digits here) — so this line also pins that the two ends agree about which
double is meant rather than about which digits spell it.
```maxon
function main() returns ExitCode
	let f = try float.fromString("18446744073709551617.0") otherwise 0.0
	print("{f}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709552000.0
```

<!-- test: parsable.bool-fromstring-true -->
```maxon
function main() returns ExitCode
	let b = try bool.fromString("true") otherwise false
	if b 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: parsable.bool-fromstring-false -->
```maxon
function main() returns ExitCode
	let b = try bool.fromString("false") otherwise true
	if b 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: parsable.byte-fromstring -->
<!-- skip: language difference: there is no byte type, so byte names nothing here and a member read after it is an undefined name (docs/DIFFERENCES.md: sizeof) -->
**THE SECOND DOOR.** `byte` is not a keyword in
the compiler — there is no `TokenKind.byte` at all — so `byte.fromString(…)` needs no `parsePrimary` arm and
flows through the ordinary qualified-call path. The mangled callee there, `byte.fromString`, is declared by
no file, and reading it that way would be `E3004: call to undefined function 'byte.fromString'`, a WRONG
ANSWER rather than a missing feature. Recognizing the primitive TYPE NAME rather than its token kind is
what makes one rule serve both doors.
```maxon
function main() returns ExitCode
	let n = try byte.fromString("41") otherwise 0
	return n + 1
end 'main'
```
```exitcode
42
```

<!-- test: parsable.byte-user-type-outranks-primitive -->
**A USER DECLARATION OUTRANKS THE PRIMITIVE READING, and this is the case that makes the clause
load-bearing.** `type int` is refused at its own name (`E2010: Expected identifier but got 'int'`), so
`int.`/`float.`/`bool.` can never be contested — but `byte` is an ordinary identifier here, and a `type
byte` with its own `static function fromString` is a working program.
Minting `__byte_fromString` ahead of it would silently re-point its call at the stdlib
body: a wrong answer with no diagnostic, which no exit code in the rest of this file could see. The
precedence is asked as `declaresCallee` of the same mangled name the ordinary path builds, so the two
readings of one call site cannot come to disagree about what "the user declared it" means.
```maxon
type byte
	export let n as Integer

	static function fromString(_ String) returns Integer
		return 7
	end 'fromString'
end 'byte'

function main() returns ExitCode
	return try byte.fromString("41") as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
7
```

<!-- test: another-files-bare-byte-is-the-library-byte-past-a-file-private-author-byte -->
<!-- skip: language difference: modules are Go's, so an unmarked declaration is its module's alone and an export reaches the tree of its module's parent, where maxon's unmarked declaration reaches its directory's subtree and its export the whole project (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
A declaration a file cannot see never counts in its name resolution, so `b/`'s bare `byte` is the library's while `a/` keeps its own unmarked `type byte`.
```maxon
// --- file: a/a.maxon
typealias Integer = int(i64.min to i64.max)

type byte
	export let n as Integer

	static function fromString(_ String) returns Integer
		return 7
	end 'fromString'
end 'byte'

export function runA()
	print("a {byte.fromString("41")}\n")
end 'runA'

// --- file: b/b.maxon
export function runB()
	let n = try byte.fromString("41") otherwise 0
	print("b {n}\n")
end 'runB'

// --- file: main.maxon
function main() returns ExitCode
	runA()
	runB()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a 7
b 41
```

<!-- test: parsable.bound-keyword-outranks-primitive-static -->
**AND THE KEYWORD QUALIFIERS HAVE THE SAME CONTEST AFTER ALL — NOT THROUGH A `type`, THROUGH A BINDING.**
The case above turns on `byte` being an identifier, and the reason `int`/`float`/`bool`
look uncontestable is that no user TYPE may be declared under a keyword. That argument covers
declarations and not bindings: the language admits a keyword-named PARAMETER, so `function f(float Box)` puts a VALUE
in scope under the name `float`, and `float.fromString(…)` is then a method call on that value — the
identical token shape `primitiveStaticCallAt` claims.

⚠ **THE ARM ORDER IS WHAT DECIDES IT, AND NOTHING ELSE DOES.** Both readings route to `parseDottedPrimary`,
which asks the scope BEFORE the type reading — so the binding wins, and the primitive arm changes no answer here.
That is a property of an ORDERING inside one routine, which is exactly the kind a green suite cannot see:
hoist the primitive test above the scope test and this call silently stops calling the user's method and
starts calling `stdlib/Builtins.maxon`'s parser, with no diagnostic anywhere. Pinned as an exit code so the
re-point is loud. (Either way of getting it wrong fails: the primitive reading of `float.fromString` is
THROWING, so it cannot even be written without `try`.)
```maxon
type Box
	export let n as Integer

	static function create(n Integer) returns Box
		return Self{n: n}
	end 'create'

	function fromString(_ String) returns Integer
		return self.n
	end 'fromString'
end 'Box'

function f(float Box) returns ExitCode
	return try float.fromString("9") as ExitCode otherwise panic("out of range")
end 'f'

function main() returns ExitCode
	return f(Box.create(7))
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
7
```

<!-- test: error.unknown-primitive-static -->
**AN UNKNOWN STATIC ON A PRIMITIVE NAMES WHAT THE AUTHOR WROTE — NEVER THE MANGLED SYMBOL.** Rewriting
unconditionally reports `E2004: Undefined function '__int_frobnicate'`, naming a symbol the author never
typed. The compiler rules that class out, so the check that decides whether to rewrite is the same check
that keeps the author's spelling in the message.

⚠ **IT IS THE PARSER'S REFUSAL AND IT HAS TO BE.**
`isBuiltinConformanceImplName` declares every callee under `int.`/`float.`/`bool.` to be the compiler's own.
Remove this refusal and the RESERVED-CALLEE gate catches the call instead, telling an author who wrote
`int.frobnicate` that *"the `__` prefix names a compiler intrinsic"* — the right code, describing a program
they do not have. Narrow that gate to the `__` prefix as well and there is no diagnostic at all: the same
qualifier makes `int.frobnicate` an `isSignaturelessCompilerCallee`, `SemanticCheck.validateCall` returns
for exactly those before its E3004, and `let n = int.frobnicate("41")` reaches the backend —
`panic … resolveCallFixups: call to unknown function 'int.frobnicate'`. See the `byte` twin below for what
happens where none of that applies.
```maxon
function main() returns ExitCode
	let n = try int.frobnicate("41") otherwise 0
	return n
end 'main'
```
```maxoncstderr
error E2073: <fragment>:3:18: 'int' has no static method named 'frobnicate' — a primitive type's statics come from `extension` declarations on it, and none of that name exists
```

<!-- test: error.unknown-byte-static-is-refused-like-the-other-primitives -->
<!-- skip: language difference: there is no byte type, so byte names nothing here and a member read after it is an undefined name (docs/DIFFERENCES.md: sizeof) -->
**THE `byte` TWIN: ONE WORDING AND ONE CODE FOR EVERY PRIMITIVE.** `byte` is an ordinary identifier, not a
keyword, but the compiler's primitive name all the same, so an unresolved member of it is refused in the
primitives' own words and not left to `SemanticCheck`'s E3004.
```maxon
function main() returns ExitCode
	let n = try byte.frobnicate("41") otherwise 0
	return n
end 'main'
```
```maxoncstderr
error E2073: <fragment>:3:19: 'byte' has no static method named 'frobnicate' — a primitive type's statics come from `extension` declarations on it, and none of that name exists
```

<!-- test: error.unknown-static-of-a-user-type-named-byte-is-an-ordinary-undefined-function -->
**THE CONTROL: A USER'S `type byte` STAYS ANSWERABLE IN ITS OWN TERMS.** A declaration outranks the primitive
reading, so a member that user type lacks is the authority's "no such function", not the primitive refusal.
```maxon
typealias Integer = int(i64.min to i64.max)

type byte
	export let n as Integer

	static function fromString(_ String) returns Integer
		return 7
	end 'fromString'
end 'byte'

function main() returns ExitCode
	return byte.frobnicate("41")
end 'main'
```
```maxoncstderr
error E3004: <fragment>:13:14: call to undefined function 'byte.frobnicate'
```

<!-- test: error.minted-callee-arity-names-the-source-spelling -->
**THE MINT MUST NOT REACH THE AUTHOR'S DIAGNOSTICS.** `int.fromString` links
to `__int_fromString`, so every message that quotes a callee must know the difference or it would
report the right error code about a program the reader does not have: `'__int_fromString' expects 1
argument(s) but 0 were provided`.

⚠⚠ **AND THE ANSWER IS THE CALL SITE'S, NEVER THE NAME'S.** `stdlib/Builtins.maxon` declares
`__int_fromString` AND CALLS it (`__byte_fromString`'s first line) having genuinely written those bytes, so
a name-keyed rewrite would rename the author's own diagnostic in their own file. `MaxonOp.call`/`tryCall`
therefore carry a `CalleeMint`, and `SemanticCheck`'s `callDiagnosticNoun` reads it. A broken call in that
stdlib file reports `'__int_fromString' expects 1 argument(s) but 0 were provided` — the mangled
name, in the file whose author wrote it. That half CANNOT be pinned by a fragment (the exemption is an
identity compare against the real `<stdlibDir>/Builtins.maxon`, which no spec file can be), so it is
recorded here rather than tested.
```maxon
function main() returns ExitCode
	let n = try int.fromString() otherwise 0
	return n
end 'main'
```
```maxoncstderr
error E3036: specs/parsable-interface/error.minted-callee-arity-names-the-source-spelling.maxon:3:18: 'Self.fromString' expects 2 argument(s) but 0 were provided
```

<!-- test: error.minted-callee-missing-try-names-the-source-spelling -->
**E3057 IS THE SAME LEAK AT THE MISTAKE PEOPLE ACTUALLY MAKE** — forgetting the `try` on a throwing call —
so it is pinned beside the arity one rather than trusted to share its door. Both nouns come from the single
`callDiagnosticNoun` door; without it, this would say `throwing function requires try: '__int_fromString'`.

⚠ `byte.fromString` gets the identical treatment through the identical door — it is minted by the same
routine at the same site — so the two doors cannot diverge on the noun either.
```maxon
function main() returns ExitCode
	let n = int.fromString("42")
	return try n as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3057: specs/parsable-interface/error.minted-callee-missing-try-names-the-source-spelling.maxon:3:14: throwing function requires try: 'fromString'
```

<!-- test: error.int-from-string-is-a-full-range-int -->
`int.fromString` returns a `FullRangeInt`, which a parameter of another alias refuses.
```maxon
typealias Score = int(0 to u64.max)

function show(v Score)
	print("{v}\n")
end 'show'

function main() returns ExitCode
	show(try int.fromString("5") otherwise 0)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:9:2: Value -9223372036854775808 is outside the range of 'Score' (int(0 to 18446744073709551615)) — 'Score' does not hold every value of 'int(-9223372036854775808 to 9223372036854775807)': cast it with 'as Score', which fails or converts a value outside 'Score', or give it a type that 'Score' holds
```

<!-- test: parsable.int-fromstring-refuses-a-value-past-the-int-range -->
A digit string whose value does not fit a 64-bit `int` is not a number: it is refused instead of wrapping around to a small one, and both ends of the range still read.

```maxon
function show(text String)
	let n = try int.fromString(text) otherwise 'refused'
		print("{text}: refused\n")
		return
	end 'refused'
	print("{text}: {n}\n")
end 'show'

function main() returns ExitCode
	show("9223372036854775807")
	show("-9223372036854775808")
	show("9223372036854775808")
	show("-9223372036854775809")
	show("18446744073709551637")
	show("99999999999999999999999")
	return 0
end 'main'
```
```stdout
9223372036854775807: 9223372036854775807
-9223372036854775808: -9223372036854775808
9223372036854775808: refused
-9223372036854775809: refused
18446744073709551637: refused
99999999999999999999999: refused
```
```exitcode
0
```

<!-- test: parsable.int-fromstring-refuses-a-second-or-a-trailing-minus -->
`int.fromString` takes one optional leading `-` and then digits; a second minus, a minus after a digit, and a lone minus are all refused rather than read as a number.

```maxon
function show(text String)
	let n = try int.fromString(text) otherwise 'refused'
		print("{text}: refused\n")
		return
	end 'refused'
	print("{text}: {n}\n")
end 'show'

function main() returns ExitCode
	show("-5")
	show("--5")
	show("---5")
	show("-5-")
	show("5-")
	show("5-5")
	show("-")
	show("")
	return 0
end 'main'
```
```stdout
-5: -5
--5: refused
---5: refused
-5-: refused
5-: refused
5-5: refused
-: refused
: refused
```
```exitcode
0
```
