---
feature: parsable-interface
status: stable
keywords: [Parsable, interface, fromString, parsing, error, throws, static, int, float, bool]
category: interfaces
---

# Parsable Interface

## Documentation

### Overview

The `Parsable` interface provides a standardized way for types to be constructed from string input. Types implementing `Parsable` provide a static `fromString` method that throws `ParseError` when the text is not a value of the type.

### Builtin Type Parsing

Builtin types (`int`, `float`, `bool`) support `fromString` as static methods. These throw `ParseError.invalidFormat` on invalid input, and `ParseError.outOfRange` when the text is a number the type cannot hold.

```maxon
let n = try int.fromString("42") otherwise 0

let f = try float.fromString("3.14") otherwise 0.0

let b = try bool.fromString("true") otherwise false
```

### Implementing Parsable

User-defined types implement `Parsable` by providing a static `fromString` method that:
- Takes a `String` input
- Returns `Self` (the implementing type)
- Throws `ParseError`, the library's enum with the members `invalidFormat` and `outOfRange`

A `fromString` that throws any other error does not implement `Parsable` (E3016).

```maxon
typealias Amount = int(i64.min to i64.max)

type Money implements Parsable
	var cents as Amount

	static function fromString(input String) returns Self throws ParseError
		if input.byteLength() == 0 'empty'
			throw ParseError.invalidFormat
		end 'empty'
		if input.startsWith("-") 'negative'
			throw ParseError.outOfRange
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
```maxon

typealias Integer = int(i64.min to i64.max)

// Type can implement Parsable with throwing static method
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
```maxon

typealias Integer = int(i64.min to i64.max)

// Parsable.fromString returns struct on success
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
	return try v.n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: parsable.throws-on-invalid-input -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Parsable.fromString throws error on invalid input
type Value implements Parsable
	export var n as Integer

	static function fromString(input String) returns Self throws ParseError
		if input.byteLength() == 0 'check'
			throw ParseError.invalidFormat
		end 'check'
		return Value{n: input.byteLength() as Integer}
	end 'fromString'
end 'Value'

function main() returns ExitCode
	let v = try Value.fromString("") otherwise 'err'
		return 42
	end 'err'
	return try v.n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: parsable.multiple-error-conditions -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Parsable can throw different errors for different conditions
type Money implements Parsable
	export var cents as Integer

	static function fromString(input String) returns Self throws ParseError
		if input.byteLength() == 0 'empty'
			throw ParseError.invalidFormat
		end 'empty'
		if input.startsWith("-") 'negative'
			throw ParseError.outOfRange
		end 'negative'
		return Money{cents: input.byteLength() as Integer}
	end 'fromString'
end 'Money'

function main() returns ExitCode
	let price = try Money.fromString("-50") otherwise 'err'
		return 99
	end 'err'
	return try price.cents as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
99
```

<!-- test: parsable.otherwise-fallthrough -->
```maxon

typealias Integer = int(i64.min to i64.max)

// otherwise blocks execute code when error occurs, then continue execution
type Value implements Parsable
	export var n as Integer

	static function fromString(input String) returns Self throws ParseError
		if input.startsWith("x") 'check'
			throw ParseError.invalidFormat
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
	result = try result + v2.n otherwise panic("out of range") // adds 0
	// Third call succeeds
	let v3 = try Value.fromString("world") otherwise Value.create(0)
	result = try result + v3.n otherwise panic("out of range") // adds 5
	return try result as ExitCode otherwise panic("out of range")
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

<!-- test: error.a-fromstring-throwing-another-error-does-not-implement-parsable -->
A `fromString` that throws `ArrayError` does not implement `Parsable`, whose `fromString` throws `ParseError` (E3016). The error is a library enum that conforms to `Error` and every throwing `Array` accessor throws it, so the signature, not the error, is what is refused.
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
	return try v.n as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3016: <fragment>:7:6: Partial interface implementation: type 'Value' has 1 method(s) with wrong signature:
  - static fromString(input String) returns Value throws ArrayError (expected static fromString(input String) returns Value throws ParseError)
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
	print("{try trunc(check) otherwise panic("out of range")}\n")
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
A float printed, parsed back and printed again gives two identical lines, and `a == b` is true: the printer emits the shortest decimal that reads back as the same double, and `float.fromString` reads that decimal exactly. `1.7976931348623157`, the significand of the largest float, is a value a reader that sums digit by digit gets one unit in the last place wrong, so it tests the reader, which alone makes `b` move.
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
`float.fromString` of an integer part wider than an i64: `18446744073709551617` is 2^64 + 1, and the answer is the nearest double, 2^64, not a wrapped small number. The printed digits are `18446744073709552` followed by zeros, not 2^64's exact expansion: the printer gives the shortest decimal that reads back as the same double.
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
`Byte` is a library alias, named by an identifier like any type, so `Byte.fromString("41")` goes through the ordinary qualified-call path and parses the text, as `int.fromString` does.
```maxon
function main() returns ExitCode
	let n = try Byte.fromString("41") otherwise 0
	let next = n + 1
	return try next as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: parsable.byte-user-type-outranks-primitive -->
A user's own `type byte` with a `static function fromString` is an ordinary type: `byte.fromString("41")` calls the user's function, which returns 7, and not the library's parser.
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

<!-- test: another-files-bare-byte-alias-is-the-library-alias-past-a-file-private-author-type -->
A declaration a file cannot see never counts in its name resolution, so `b/`'s bare `Byte` is the library's alias while `a/` keeps its own unmarked `type Byte`.
```maxon
// --- file: a/a.maxon
typealias Integer = int(i64.min to i64.max)

type Byte
	export let n as Integer

	static function fromString(_ String) returns Integer
		return 7
	end 'fromString'
end 'Byte'

export function runA()
	print("a {Byte.fromString("41")}\n")
end 'runA'

// --- file: b/b.maxon
export function runB()
	let n = try Byte.fromString("41") otherwise 0
	print("b {n}\n")
end 'runB'

// --- file: main.maxon
function main() returns ExitCode
	a.runA()
	b.runB()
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
A parameter may be named for a primitive type, so `function f(float Box)` puts a value in scope under the name `float`. `float.fromString("9")` is then a method call on that value, which returns its `n`, and not the library's parser.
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
An unknown static on a primitive type, here `int.frobnicate`, is E2073 in the author's own words: a primitive's statics come from extensions on it, and none of that name exists.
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
An unknown static on `Byte`, which is a library alias and no primitive type's name, is an undefined function (`E3004`), where `int.frobnicate` is `E2073`.
```maxon
function main() returns ExitCode
	let n = try Byte.frobnicate("41") otherwise 0
	return n
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:19: call to undefined function 'Byte.frobnicate'
```

<!-- test: error.unknown-static-of-a-user-type-named-byte-is-an-ordinary-undefined-function -->
A user's `type byte` is answered in its own terms: a member it lacks is an undefined function.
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
A call of `int.fromString` with no argument is refused (E3036) as a call with the wrong number of arguments.
```maxon
function main() returns ExitCode
	let n = try int.fromString() otherwise 0
	return n
end 'main'
```
```maxoncstderr
error E3036: specs/parsable-interface/error.minted-callee-arity-names-the-source-spelling.maxon:3:18: 'int.fromString' expects 1 to 2 argument(s) but 0 were provided
```

<!-- test: error.a-static-of-an-integer-alias-is-named-as-written-with-the-arguments-the-author-writes -->
A call of `fromString` on an alias of an integer names the function as the call writes it, never as `Self.fromString`, and
counts what the author writes: the text, and `base` that may be left out, so the range is 1 to 2.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Port = int(0 to 65535)

function main() returns ExitCode
	let a = try Integer.fromString() otherwise 0
	let b = try Port.fromString("80", base: 10, extra: 1) otherwise 0
	return 0
end 'main'
```
```maxoncstderr
error E3036: <fragment>:7:22: 'Integer.fromString' expects 1 to 2 argument(s) but 0 were provided
error E3036: <fragment>:8:19: 'Port.fromString' expects 1 to 2 argument(s) but 3 were provided
```

<!-- test: error.minted-callee-missing-try-names-the-source-spelling -->
A call of `int.fromString` without `try` is E3057: the call throws, and the refusal names the function the author wrote.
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
