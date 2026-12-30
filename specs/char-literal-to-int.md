---
feature: char-literal-to-int
status: experimental
keywords: [character, literal, int, coercion, codepoint]
category: type-system
---

# Character Literal to Integer Coercion

## Documentation

When a character literal appears in a binary operation where the other operand is an integer type (int, byte, short), the compiler automatically converts the character literal to its Unicode codepoint value at compile time.

### Comparison

```maxon
for cp in "hello-world".codepoints() 'chars'
	if cp == '-' 'dash'
		print("found dash (cp={cp})\n")
	end 'dash'
end 'chars'
```

### Arithmetic

```maxon
let digit = 53 // codepoint for '5'

let value = digit - '0' // '0' coerced to 48, result is 5
```

## Tests

<!-- test: char-literal-eq-codepoint -->
### Compare codepoint with character literal using ==

```maxon
function main() returns ExitCode
	let cp = 45
	if cp == '-' 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: char-literal-ne-codepoint -->
### Compare codepoint with character literal using !=

```maxon
function main() returns ExitCode
	let cp = 45
	if cp != '.' 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: char-literal-ge-le-codepoint -->
### Compare codepoint with character literal using >= and <=

```maxon
function main() returns ExitCode
	let cp = 53
	if cp >= '0' 'ge'
		if cp <= '9' 'le'
			return 0
		end 'le'
	end 'ge'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: char-literal-arithmetic -->
### Subtract character literal from codepoint

```maxon
function main() returns ExitCode
	let cp = 53
	let digit = cp - '0'
	return digit
end 'main'
```
```exitcode
5
```

<!-- test: char-literal-escape-coercion -->
### Escape sequence character literal coerced to int

```maxon
function main() returns ExitCode
	let cp = 10
	if cp == '\n' 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: char-literal-lhs-coercion -->
### Character literal on left-hand side of comparison

```maxon
function main() returns ExitCode
	let cp = 45
	if '-' == cp 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: char-literal-both-sides-still-character -->
### Two character literals compared stay as Character

```maxon
function main() returns ExitCode
	if 'A' == 'A' 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: char-literal-codepoint-iteration -->
### Character literal comparison during codepoint iteration

```maxon
function main() returns ExitCode
	var count = 0 as ExitCode
	for cp in "a-b-c".codepoints() 'chars'
		if cp == '-' 'dash'
			count = try count + 1 otherwise panic("out of range")
		end 'dash'
	end 'chars'
	return count
end 'main'
```
```exitcode
2
```

<!-- test: char-literal-coerces-across-a-closure-body -->
### A character literal parsed before a closure still converts after it

⛔⛔ **A CLOSURE IN THE RIGHT OPERAND LEAVES THE LEFT LITERAL'S CONVERSION ALONE.** A character literal in arithmetic is its code point.
The left operand `'0'` is written before a closure that sits in the right operand, and the closure holds a character literal of
its own (`n + '0'`); each literal is converted where it is written, so neither disturbs the other, on one line:

  • `'0' + apply(function(n Integer) gives n + 1, x: 1)` is 48 + 2.
  • `'A' + apply(function(n Integer) gives n + '0', x: 1)` is 65 + 49: the closure's literal is its own.

The three answers below are `a=50 b=114 c=51`. The third case has the literal AFTER the closure.

```maxon

typealias Integer = int(i64.min to i64.max)

typealias Fn1 = function(Integer) returns Integer

function apply(f Fn1, x Integer) returns Integer
	return f(x)
end 'apply'

function main() returns ExitCode
	let a = try '0' + apply(function(n Integer) gives try n + 1 otherwise panic("out of range"), x: 1) otherwise panic("out of range")
	let p0 = 0
	let p1 = 1
	let b = try 'A' + apply(function(n Integer) gives try n + '0' otherwise panic("out of range"), x: 1) otherwise panic("out of range")
	let c = try apply(function(n Integer) gives try n + 2 otherwise panic("out of range"), x: 1) + '0' otherwise panic("out of range")
	print("a={a} b={b} c={c} pad={p0}{p1}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a=50 b=114 c=51 pad=01
```

<!-- test: a-character-literal-in-arithmetic-fits-a-parameter-of-another-alias -->
A character literal used in integer arithmetic is a constant of its code point, fitted where it is used, so a parameter of
another alias takes it with no cast.
```maxon
typealias Score = int(0 to u64.max)

function show(v Score)
	print("{v}\n")
end 'show'

function main() returns ExitCode
	show('a' + 1)
	return 0
end 'main'
```
```stdout
98
```
```exitcode
0
```

<!-- test: error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter -->
Arithmetic over a character literal is a constant like any other: every operator folds, and the parameter takes the value only
where its alias holds it.
```maxon
typealias Index = int(0 to 3)

let base = 97

enum Ascii
	letter = 97
end 'Ascii'

function show(v Index)
	print("{v}\n")
end 'show'

function main() returns ExitCode
	show('a' + 1)
	show(1 + 'a')
	show('a' + 0)
	show(1 - 'a')
	show('a' - 1)
	show('a' * 2)
	show(2 * 'a')
	show('a' / 2)
	show('a' mod 50)
	show('a' shl 1)
	show('a' shr 1)
	show('a' and 127)
	show('a' or 2)
	show('a' xor 1)
	show(-('a' + 1))
	show(not ('a' + 0))
	show('a' + 1 + 1)
	show(1 + ('a' + 1))
	show(('a' + 0) + ('b' + 0))
	show(1 + 2 + 'a')
	show('\n' + 1)
	show('a' + sizeof(int))
	show('a' + base)
	show('a' + Ascii.letter.rawValue)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:15:2: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:16:2: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:17:2: Value 97 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:18:2: Value -96 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:19:2: Value 96 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:20:2: Value 194 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:21:2: Value 194 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:22:2: Value 48 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:23:2: Value 47 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:24:2: Value 194 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:25:2: Value 48 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:26:2: Value 97 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:27:2: Value 99 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:28:2: Value 96 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:29:2: Value -98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:30:2: Value -98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:31:2: Value 99 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:32:2: Value 99 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:33:2: Value 195 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:34:2: Value 100 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:35:2: Value 11 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:36:2: Value 105 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:37:2: Value 194 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-parameter.maxon:38:2: Value 194 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.arithmetic-of-a-code-point-outside-the-alias-of-an-index -->
The range analysis takes an index of a fixed array as proven by its alias, so the constant is fitted to the alias first.
```maxon
typealias Index = int(0 to 3)

typealias Four = FixedArray with 4 Count

function pick(table Four, v Index) returns Count
	return table.get(v as ElementIndex)
end 'pick'

function main() returns ExitCode
	let table = Four.create(value: 7)
	print("{pick(table, v: 'a' + 1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-an-index.maxon:12:10: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.arithmetic-of-a-code-point-outside-the-alias-of-a-result-a-field-or-a-variable -->
A result, a field in a literal or in a store, and a variable each hold the constant to their alias.
```maxon
typealias Index = int(0 to 3)

function make() returns Index
	return 'a' + 1
end 'make'

type Holder
	export var i as Index

	static function create() returns Self
		return Self{i: 'a' + 1}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.i = 'a' + 1
	var x = make()
	x = 'a' + 1
	var late as Index
	late = 'a' + 1
	print("{h.i} {x} {late}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-result-a-field-or-a-variable.maxon:5:2: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-result-a-field-or-a-variable.maxon:12:15: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-result-a-field-or-a-variable.maxon:18:4: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-result-a-field-or-a-variable.maxon:20:2: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-result-a-field-or-a-variable.maxon:22:2: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.a-cast-of-arithmetic-of-a-code-point-outside-the-alias -->
A cast that names the alias is refused in a body, in a constant, in a `static let` and in the default of a field.
```maxon
typealias Index = int(0 to 3)

let held = ('a' + 1) as Index

type Holder
	static let first = ('a' + 1) as Index

	export var i = ('a' + 1) as Index

	static function create() returns Self
		return Self{}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let cast = ('a' + 1) as Index
	print("{cast} {held} {Holder.first} {Holder.create().i}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.a-cast-of-arithmetic-of-a-code-point-outside-the-alias.maxon:4:22: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.a-cast-of-arithmetic-of-a-code-point-outside-the-alias.maxon:7:31: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.a-cast-of-arithmetic-of-a-code-point-outside-the-alias.maxon:12:10: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.a-cast-of-arithmetic-of-a-code-point-outside-the-alias.maxon:17:23: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.arithmetic-of-a-code-point-outside-the-alias-of-a-default-argument-a-message-or-an-async-call -->
A default is fitted to its parameter where the function declares it, and so is the argument of an `async` call and of a message.
```maxon
typealias Index = int(0 to 3)

function give(v Index = 'a' + 1) returns Index
	return v
end 'give'

service Keeper has stopPolicy Discard
	var i as Index

	static function create() returns Self
		return Self{i: 0}
	end 'create'

	export function keep(v Index) returns Index
		return v
	end 'keep'
end 'Keeper'

function main() returns ExitCode
	let p = async give('a' + 1)
	print("{await p} {give()}\n")
	let k = spawn Keeper.create()
	print("{try await k.keep('a' + 1) otherwise 0}\n")
	k.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-default-argument-a-message-or-an-async-call.maxon:4:25: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-default-argument-a-message-or-an-async-call.maxon:21:16: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-default-argument-a-message-or-an-async-call.maxon:24:22: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.arithmetic-of-a-code-point-outside-the-alias-of-an-element-or-a-payload -->
An element of an array, a map, a tuple and a fixed array, the payload of a union and the parameter of a generic type are places too.
```maxon
typealias Index = int(0 to 3)

typealias Indexes = Array with Index

typealias IndexMap = Map with String, Index

typealias Pair = (Index, Index)

typealias Four = FixedArray with 4 Index

union Box
	full(v Index)
	empty
end 'Box'

type Cell uses T
	export var held as T

	static function create(consumes v T) returns Self
		return Self{held: v}
	end 'create'
end 'Cell'

typealias IndexCell = Cell with Index

function ofArray(a Indexes) returns Count
	return a.count()
end 'ofArray'

function ofMap(m IndexMap) returns Count
	return m.count()
end 'ofMap'

function ofPair(p Pair) returns Index
	return p.0
end 'ofPair'

function main() returns ExitCode
	print("{ofArray(['a' + 1, 1])}\n")
	print("{ofMap(["k": 'a' + 1])}\n")
	print("{ofPair(('a' + 1, 1))}\n")
	var a = Indexes.create(0)
	a.push('a' + 1)
	var f = Four.create(value: 0)
	f.set(0 as ElementIndex, value: 'a' + 1)
	print("{Four.create(value: 'a' + 1).count()}\n")
	let b = Box.full('a' + 1)
	let c = IndexCell.create('a' + 1)
	match b 'b'
		full(v) then print("{v} {c.held} {a.count()}\n")
		empty then break
	end 'b'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-an-element-or-a-payload.maxon:40:19: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-an-element-or-a-payload.maxon:41:22: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-an-element-or-a-payload.maxon:42:18: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-an-element-or-a-payload.maxon:44:4: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-an-element-or-a-payload.maxon:46:4: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-an-element-or-a-payload.maxon:47:15: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-an-element-or-a-payload.maxon:48:26: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-an-element-or-a-payload.maxon:49:20: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.arithmetic-of-a-code-point-outside-the-alias-in-a-branch-or-a-closure -->
An arm of a merge and of a match, the fallback of a `try` and the body of a closure are each fitted where they stand.
```maxon
typealias Index = int(0 to 3)

typealias Make = function() returns Index

enum Bad implements Error
	bad
end 'Bad'

function fails() returns Index throws Bad
	throw Bad.bad
end 'fails'

function run(f Make) returns Index
	return f()
end 'run'

function show(v Index)
	print("{v}\n")
end 'show'

function pick(b Index) returns Index
	return match b 'b'
		0 gives 'a' + 1
		default gives 0
	end 'b'
end 'pick'

function main() returns ExitCode
	let b = pick(0)
	show('a' + 1 if b == 0 else 0)
	show(0 if b == 0 else 'a' + 1)
	show(try fails() otherwise 'a' + 1)
	show(run(function() gives 'a' + 1))
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-in-a-branch-or-a-closure.maxon:23:9: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-in-a-branch-or-a-closure.maxon:31:2: Value 98 is outside the range of 'Index' (int(0 to 3)) — 'Index' does not hold every value of 'int(0 to 98)': cast it with 'as Index', which fails or converts a value outside 'Index', or give it a type that 'Index' holds
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-in-a-branch-or-a-closure.maxon:32:2: Value 98 is outside the range of 'Index' (int(0 to 3)) — 'Index' does not hold every value of 'int(0 to 98)': cast it with 'as Index', which fails or converts a value outside 'Index', or give it a type that 'Index' holds
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-in-a-branch-or-a-closure.maxon:33:2: Value 98 is outside the range of 'Index' (int(0 to 3)) — 'Index' does not hold every value of 'int(0 to 98)': cast it with 'as Index', which fails or converts a value outside 'Index', or give it a type that 'Index' holds
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-in-a-branch-or-a-closure.maxon:34:28: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: arithmetic-of-a-code-point-fits-every-place-that-holds-it -->
The same constants where the place holds them: an alias of the program, a `let` that names none, a divisor, a raw value, and a
condition that the range analysis decides by the value.
```maxon
typealias Score = int(0 to 200)

let after = 'a' + 1

enum Code
	first = 'a' + 1
	second
end 'Code'

enum Named
	first = after
	second
end 'Named'

function show(v Score)
	print("{v}\n")
end 'show'

function main() returns ExitCode
	show('a' + 1)
	show('a' - 1)
	show(98 mod 'a')
	show('a' shl 1)
	let held = 'a' + 1
	show(held)
	show(after)
	show(('a' + 1) as Score)
	print("{Code.first.rawValue} {Code.second.rawValue} {Named.second.rawValue}\n")
	if 'a' + 1 == 98 then print("equal\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
98
96
1
194
98
98
98
98 99 99
equal
```

<!-- test: error.arithmetic-of-a-code-point-outside-the-alias-of-a-generic-argument-a-key-or-a-counter -->
A parameter of a type parameter that another argument binds, the key and the value of a map, a constant of the file and the sum
with a counter whose loop is all constants are held to the alias too.
```maxon
typealias Index = int(0 to 3)

typealias ByIndex = Map with Index, Index

let big = 'a' + 1

function idx(v Index) returns Index
	return v
end 'idx'

function pick(a T, b T) uses T returns T where T implements Copyable
	return b.clone()
end 'pick'

function picked() returns Index
	return pick(1 as Index, b: 'a' + 1)
end 'picked'

function named() returns Index
	return idx(big)
end 'named'

function keyed(mutates m ByIndex)
	m.insert('a' + 1, value: 1)
end 'keyed'

function valued(mutates m ByIndex)
	m.insert(1, value: 'a' + 1)
end 'valued'

function asked(m ByIndex) returns bool
	return m.contains('a' + 1)
end 'asked'

function counted()
	for i in 0 to 5 'each'
		print("{(i + 'a') as Index}\n")
	end 'each'
end 'counted'

function main() returns ExitCode
	var m = ByIndex.create()
	keyed(m)
	valued(m)
	counted()
	print("{picked()} {named()} {asked(m)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-generic-argument-a-key-or-a-counter.maxon:17:9: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-generic-argument-a-key-or-a-counter.maxon:21:9: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-generic-argument-a-key-or-a-counter.maxon:25:4: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-generic-argument-a-key-or-a-counter.maxon:29:4: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-generic-argument-a-key-or-a-counter.maxon:33:11: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.arithmetic-of-a-code-point-outside-the-alias-of-a-generic-argument-a-key-or-a-counter.maxon:38:14: Value 97 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.a-constant-of-a-code-point-of-another-module-outside-the-alias -->
A constant of another module is the value it folds to: an exported `let`, a `static let`, and arithmetic over them.
```maxon
// --- file: lib/lib.maxon
export typealias Index = int(0 to 3)

export let BASE = 'a' + 1

export type Holder
	export static let top = 'a' + 2

	export var i as Index

	export static function create() returns Self
		return Self{i: 'a' - 96}
	end 'create'
end 'Holder'

export function idx(v Index = 'a' - 94) returns Index
	return v
end 'idx'
// --- file: main.maxon
function main() returns ExitCode
	print("{lib.idx(lib.BASE)}\n")
	print("{lib.idx('a' + 1)}\n")
	print("{lib.idx(lib.Holder.top)}\n")
	print("{lib.idx(lib.BASE - 1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.a-constant-of-a-code-point-of-another-module-outside-the-alias.maxon:22:14: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.a-constant-of-a-code-point-of-another-module-outside-the-alias.maxon:23:14: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.a-constant-of-a-code-point-of-another-module-outside-the-alias.maxon:24:14: Value 99 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.a-constant-of-a-code-point-of-another-module-outside-the-alias.maxon:25:14: Value 97 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: a-constant-of-a-code-point-of-another-module-fits-where-its-value-does -->
The same constants where the place holds them: a default, a field's cast, an argument, and an index a precondition bounds.
```maxon
// --- file: lib/lib.maxon
export typealias Index = int(0 to 3)

typealias Four = FixedArray with 4 Count

export let BASE = 'a' + 1

export let LOW = 'a' - 95

export type Holder
	export static let top = 'a' + 2

	export var i = ('a' - 96) as Index

	export static function create() returns Self
		return Self{}
	end 'create'
end 'Holder'

export function idx(v Index = 'a' - 94) returns Index
	return v
end 'idx'

export function at(i Count) returns Count requires i < 4
	return Four.create(value: 7).get(i as ElementIndex)
end 'at'
// --- file: main.maxon
function main() returns ExitCode
	print("{lib.idx()} {lib.idx(lib.LOW)} {lib.BASE} {lib.Holder.top} {lib.Holder.create().i} {lib.at('a' - 95)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 2 98 99 1 7
```

<!-- test: error.a-code-point-that-does-not-prove-a-precondition -->
A call proves a `requires` clause with the value of its argument, and a literal in the line is its code point.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Four = FixedArray with 4 Count

function small(i Count) returns Count requires i < 4
	return i
end 'small'

function near(i Word) returns Index requires i >= 'b' requires i <= 'a' + 3
	return i - 'a'
end 'near'

function early(i Word) returns Index requires i >= 'a' - 1 requires i <= 100
	return i - 'a'
end 'early'

function smallCode() returns Count
	return small('a' + 1)
end 'smallCode'

function nearCode() returns Index
	return near('a' + 0)
end 'nearCode'

function indexed(t Four) returns Count
	return t.get('a' + 1)
end 'indexed'

function main() returns ExitCode
	print("{early(97)} {smallCode()} {nearCode()} {indexed(Four.create(value: 7))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.a-code-point-that-does-not-prove-a-precondition.maxon:17:11: the result of '-' may be below the minimum of Index, 0; handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3976: specs/char-literal-to-int/error.a-code-point-that-does-not-prove-a-precondition.maxon:21:14: this call of 'small' does not prove 'i < 4' of its precondition 'requires i < 4', where 'i' is ''a' + 1': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
error E3976: specs/char-literal-to-int/error.a-code-point-that-does-not-prove-a-precondition.maxon:25:13: this call of 'near' does not prove 'i >= 'b'' of its precondition 'requires i >= 'b'', where 'i' is ''a' + 0': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
error E3005: specs/char-literal-to-int/error.a-code-point-that-does-not-prove-a-precondition.maxon:29:19: Value 98 is outside the range of the indices of 'FixedArray with 4' (int(0 to 3))
```

<!-- test: a-code-point-bounds-a-precondition-an-invariant-and-a-loop -->
A literal beside an integer in a `requires` clause, in the invariant of a loop, in a condition and in the bounds of a loop is its
code point.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Four = FixedArray with 4 Count

function near(i Word) returns Index requires i >= 'a' and 'a' + 3 >= i
	return i - 'a'
end 'near'

function walked(t Four) returns Count
	var sum = 0 as Count
	var i = ('a' + 0) as Word
	while i < 'a' + 4 requires i >= 'a' 'loop'
		sum = sum xor t.get((i - 'a') as ElementIndex)
		i = i + 1
	end 'loop'
	return sum
end 'walked'

function main() returns ExitCode
	print("{near('a' + 0)} {near('d' + 0)} {near(98)}\n")
	let t = Four.create(value: 7)
	print("{walked(t)} {t.get('a' - 95)}\n")
	for j in 'a' to 'a' + 3 'each'
		print("{t.get(j - 'a')}")
	end 'each'
	print("\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 3 1
0 7
7777
```

<!-- test: error.a-character-literal-beside-another-in-a-precondition -->
Two character literals are no numbers to each other in a precondition, as in any comparison, nor is one beside a constant that
is a Character or an enum, negated, or of several code points.
```maxon
typealias Word = int(i64.min to i64.max)

enum Wide
	zero = 0
	big = 98
end 'Wide'

let letter = 'a'

let top = Wide.big

function ordered(i Word) returns Word requires 'a' < 'b'
	return i
end 'ordered'

function apart(i Word) returns Word requires i >= 'b' - 'a'
	return i
end 'apart'

function apartOnTheLeft(i Word) returns Word requires i >= 0 and 'a' + 'b' >= i
	return i
end 'apartOnTheLeft'

function constant(i Word) returns Word requires i >= letter
	return i
end 'constant'

function movedConstant(i Word) returns Word requires i >= letter + 1
	return i
end 'movedConstant'

function besideConstant(i Word) returns Word requires i < 'z' + letter
	return i
end 'besideConstant'

function besideEnum(i Word) returns Word requires i < 'z' + top
	return i
end 'besideEnum'

function negated(i Word) returns Word requires i >= -'a'
	return i
end 'negated'

function cluster(i Word) returns Word requires i >= 'e\u0301'
	return i
end 'cluster'

function main() returns ExitCode
	print("{ordered(1)} {apart(1)} {apartOnTheLeft(1)} {constant(1)} {movedConstant(1)}\n")
	print("{besideConstant(1)} {besideEnum(1)} {negated(1)} {cluster(1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3975: specs/char-literal-to-int/error.a-character-literal-beside-another-in-a-precondition.maxon:13:52: a 'requires' clause compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': ''a' < 'b'' says something else; state it in that form, or test it with 'if' in the body
error E3975: specs/char-literal-to-int/error.a-character-literal-beside-another-in-a-precondition.maxon:17:48: a 'requires' clause compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i >= 'b' - 'a'' says something else; state it in that form, or test it with 'if' in the body
error E3975: specs/char-literal-to-int/error.a-character-literal-beside-another-in-a-precondition.maxon:21:76: a 'requires' clause compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': ''a' + 'b' >= i' says something else; state it in that form, or test it with 'if' in the body
error E3975: specs/char-literal-to-int/error.a-character-literal-beside-another-in-a-precondition.maxon:25:51: a 'requires' clause compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i >= letter' says something else; state it in that form, or test it with 'if' in the body
error E3975: specs/char-literal-to-int/error.a-character-literal-beside-another-in-a-precondition.maxon:29:56: a 'requires' clause compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i >= letter + 1' says something else; state it in that form, or test it with 'if' in the body
error E3975: specs/char-literal-to-int/error.a-character-literal-beside-another-in-a-precondition.maxon:33:57: a 'requires' clause compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i < 'z' + letter' says something else; state it in that form, or test it with 'if' in the body
error E3975: specs/char-literal-to-int/error.a-character-literal-beside-another-in-a-precondition.maxon:37:53: a 'requires' clause compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i < 'z' + top' says something else; state it in that form, or test it with 'if' in the body
error E3975: specs/char-literal-to-int/error.a-character-literal-beside-another-in-a-precondition.maxon:41:50: a 'requires' clause compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i >= -'a'' says something else; state it in that form, or test it with 'if' in the body
error E3975: specs/char-literal-to-int/error.a-character-literal-beside-another-in-a-precondition.maxon:45:50: a 'requires' clause compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i >= 'e\u0301'' says something else; state it in that form, or test it with 'if' in the body
```

<!-- test: error.a-character-literal-beside-a-constant-of-an-enum-is-refused-where-its-line-stands -->
A literal beside a constant of an enum, of the module or of another, is a Character, and its line is refused once, at the line:
no call of the function reports it again. Beside a sum that reads the constant as a number, it is its code point.
```maxon
// --- file: lib/lib.maxon
export enum Wide
	zero = 0
	big = 98
end 'Wide'

export let top = Wide.big

// --- file: main.maxon
typealias Word = int(i64.min to i64.max)

let top = lib.Wide.big

function own(i Word) returns Word requires i >= 'a' + top
	return i
end 'own'

function other(i Word) returns Word requires i >= 'a' + lib.top
	return i
end 'other'

function onTheRight(i Word) returns Word requires top <= 'a'
	return i
end 'onTheRight'

function summed(i Word) returns Word requires i + top >= 'a'
	return i
end 'summed'

function main() returns ExitCode
	print("{own(0)} {other(0)} {onTheRight(0)} {summed(0)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3975: specs/char-literal-to-int/error.a-character-literal-beside-a-constant-of-an-enum-is-refused-where-its-line-stands.maxon:15:46: a 'requires' clause compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i >= 'a' + top' says something else; state it in that form, or test it with 'if' in the body
error E3975: specs/char-literal-to-int/error.a-character-literal-beside-a-constant-of-an-enum-is-refused-where-its-line-stands.maxon:19:48: a 'requires' clause compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i >= 'a' + lib.top' says something else; state it in that form, or test it with 'if' in the body
error E3975: specs/char-literal-to-int/error.a-character-literal-beside-a-constant-of-an-enum-is-refused-where-its-line-stands.maxon:23:55: a 'requires' clause compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'top <= 'a'' says something else; state it in that form, or test it with 'if' in the body
```

<!-- test: a-code-point-past-the-basic-plane-bounds-a-precondition -->
A literal beside a number, a parameter, a count or a sum of one is its code point, whatever plane it is of.
```maxon
typealias Word = int(i64.min to i64.max)

typealias Words = Array with Word

function below(i Word) returns Word requires i < '🎉' and 'a' - 98 <= i requires 'b' + i >= 'a' - 1
	return '🎉' - i
end 'below'

function counted(xs Words) returns Word requires xs.count() > 'a' - 95
	return xs.get('a' - 95)
end 'counted'

function main() returns ExitCode
	let xs = [4 as Word, 5, 6]
	print("{below(127880)} {below(-1)}\n")
	if xs.count() > 2 then print("{counted(xs)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 127882
6
```

### Programs of the adversarial reviews

<!-- test: error.c1 -->
A program of the review of constant fits, `review-char/c1.maxon`, is refused: Value 8 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Indexes = Array with Index

typealias IndexSet = Set with Index

typealias IndexList = List with Index

typealias ByIndex = Map with Index, Index

typealias Mark = Position with Index

function id(v Index) returns Index
	return v
end 'id'

function pick(a T, b T) uses T returns T where T implements Copyable
	return b.clone()
end 'pick'

function two(v Index = 1, w Index = sizeof(int)) returns Index
	return v + 0 if w == 0 else 1
end 'two'

interface Show
	function show(v Index) returns Index
end 'Show'

type P implements Show
	var a as Index

	static function create(a Index) returns Self
		return Self{a: a}
	end 'create'

	function show(v Index) returns Index
		return v
	end 'show'
end 'P'

extension P
	function ext(v Index) returns Index
		return v
	end 'ext'
end 'P'

function viaIface(s Show) returns Index
	return s.show('a' + 1)
end 'viaIface'

function bound(s T) uses T returns Index where T implements Show
	return s.show('a' + 1)
end 'bound'

function main() returns ExitCode
	let p = P.create(1)
	_ = p.ext('a' + 1)
	_ = p.show('a' + 1)
	_ = pick(1 as Index, b: 'a' + 1)
	let f = function(v Index) gives v
	_ = f('a' + 1)
	let o = Mark.at(1)
	let s = IndexSet from ['a' + 1]
	let l = IndexList from ['a' + 1]
	let xs = Indexes from ['a' + 1]
	var arr = Indexes.filled(3, value: 1)
	arr.set(0, value: 'a' + 1)
	arr.insert(0, value: 'a' + 1)
	_ = arr.contains('a' + 1)
	var i = 1 as Index
	i = 'a' - 94 + 90
	let w = id(1) if i == 0 else 'a' + 0
	let (u, v) = (1 as Index, ('a' + 1) as Index)
	for j in 0 upto 'a' + 1 'loop'
		_ = id(j)
	end 'loop'
	_ = two(w: 'a' + 1)
	var m = ByIndex.create()
	m.insert('a' + 1, value: 1)
	m.insert(1, value: 'a' + 1)
	_ = m.has('a' + 1)
	print("{i} {w} {u} {v}\n")
	return 0
end 'main'

union Position uses T
	at(value T)
	outside
end 'Position'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.c1.maxon:22:37: Value 8 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c1.maxon:49:11: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c1.maxon:53:11: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c1.maxon:58:8: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c1.maxon:59:8: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c1.maxon:60:6: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c1.maxon:62:7: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c1.maxon:64:25: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c1.maxon:65:26: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c1.maxon:66:25: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c1.maxon:68:6: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c1.maxon:69:6: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c1.maxon:70:10: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c1.maxon:72:2: Value 93 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c1.maxon:74:38: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c1.maxon:76:7: Value 97 is outside the range of 'Index' (int(0 to 3)) — 'Index' does not hold every value of 'int(0 to 97)': cast it with 'as Index', which fails or converts a value outside 'Index', or give it a type that 'Index' holds
error E3005: specs/char-literal-to-int/error.c1.maxon:78:6: Value 98 is outside the range of 'Index' (int(0 to 3))
error E4006: specs/char-literal-to-int/error.c1.maxon:82:8: Type 'Map' has no method named 'has'
```

<!-- test: error.c2 -->
A program of the review of constant fits, `review-char/c2.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Promises = Array with Promise with Index

typealias Four = FixedArray with 4 Count

enum Bad implements Error
	bad
	worse
end 'Bad'

type Steps implements Iterator with Index
	var at as Index

	static function create(at Index) returns Self
		return Self{at: at}
	end 'create'

	export function current() returns Index
		return 'a' + 1
	end 'current'

	export function advance(mutates self) throws IterationError
		at = 'a' + 1
		throw IterationError.exhausted
	end 'advance'
end 'Steps'

service Keeper has stopPolicy Discard
	var i as Index

	static function create(i Index) returns Self
		return Self{i: i}
	end 'create'

	export function keep(v Index) returns Index
		i = 'a' + 1
		return v
	end 'keep'
end 'Keeper'

function nap(v Index) returns Index
	return v
end 'nap'

function fails(v Index) returns Index throws Bad
	if v == 2 then throw Bad.worse
	return v
end 'fails'

function main() returns ExitCode
	var held = Promises.create(0)
	held.push(async nap('a' + 1))
	let k = spawn Keeper.create(1)
	k.keep('a' + 1)
	k.stop()
	var s = Steps.create(1)
	for x in Steps.create('a' + 1) 'each'
		print("{x}\n")
	end 'each'
	print("{nap('a' + 1)} {('a' + 1) as Index}\n")
	let r = try fails('a' + 1) otherwise 'a' + 2
	let q = try fails('a' + 1) otherwise (e) 'h'
		return 1
	end 'h'
	if let z = try fails('a' + 1) 'ok'
		print("{z}\n")
	end 'ok'
	_ = s.current()
	print("{r} {q}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.c2.maxon:21:3: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c2.maxon:25:3: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c2.maxon:38:3: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c2.maxon:54:18: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c2.maxon:56:4: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c2.maxon:59:17: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c2.maxon:62:10: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c2.maxon:63:14: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c2.maxon:64:14: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.c2.maxon:67:17: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.c3 -->
A program of the review of constant fits, `review-char/c3.maxon`, is refused: Value 18446744073709551518 is outside the range of 'Word' (int(-9223372036854775808 to 9223372036854775807)).
```maxon
typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pattern = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Sgn = int(-128 to 127)

typealias Real = float(0.0 to 1.0)

let top = u64.max

let low = i64.min

let letter = 'a'

let after = 'a' + 1

function word(v Word)
	print("w {v}\n")
end 'word'

function full(v Full)
	print("f {v}\n")
end 'full'

function pat(v Pattern)
	print("p {v}\n")
end 'pat'

function pat8(v Pat8)
	print("p8 {v}\n")
end 'pat8'

function byt(v Byt)
	print("b {v}\n")
end 'byt'

function sgn(v Sgn)
	print("s {v}\n")
end 'sgn'

function real(v Real)
	print("r {v}\n")
end 'real'

function main() returns ExitCode
	word(u64.max - 'a')
	pat8('a' + 200)
	byt('a' + 200)
	byt('é')
	byt('€' - 8300)
	byt('€')
	sgn('a' + 31)
	sgn('a' - 300)
	sgn(-('a' + 0) - 40)
	byt(not ('a' + 0))
	word(i64.min - 'a')
	full(u64.max + 'a')
	full(u64.max * 'a')
	word('a' shl 60)
	full('a' shl 60)
	word('a' shl 64)
	byt('a' mod ('a' - 'a'))
	byt('a' / ('b' - 98))
	real('a' + 1)
	real('a' + 1.5)
	real('a' * 0.5)
	word(-(i64.min + ('a' - 'a')))
	byt(i64.min mod ('`' - 'a'))
	word(i64.min / ('`' - 'a'))
	pat(u64.max + 'a')
	byt(letter)
	byt('😀')
	print("{top} {low} {after}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.c3.maxon:53:2: Value 18446744073709551518 is outside the range of 'Word' (int(-9223372036854775808 to 9223372036854775807))
error E3005: specs/char-literal-to-int/error.c3.maxon:54:2: Value 297 is outside the range of 'Pat8' (bits(8))
error E3005: specs/char-literal-to-int/error.c3.maxon:55:2: Value 297 is outside the range of 'Byt' (int(0 to 255))
error E3005: specs/char-literal-to-int/error.c3.maxon:56:2: argument type mismatch for 'v': expected 'Byt', got 'Character'
error E3005: specs/char-literal-to-int/error.c3.maxon:58:2: argument type mismatch for 'v': expected 'Byt', got 'Character'
error E3005: specs/char-literal-to-int/error.c3.maxon:59:2: Value 128 is outside the range of 'Sgn' (int(-128 to 127))
error E3005: specs/char-literal-to-int/error.c3.maxon:60:2: Value -203 is outside the range of 'Sgn' (int(-128 to 127))
error E3005: specs/char-literal-to-int/error.c3.maxon:61:2: Value -137 is outside the range of 'Sgn' (int(-128 to 127))
error E3005: specs/char-literal-to-int/error.c3.maxon:62:2: Value -98 is outside the range of 'Byt' (int(0 to 255))
error E3005: specs/char-literal-to-int/error.c3.maxon:63:15: the constant expression overflows 64 bits
error E3005: specs/char-literal-to-int/error.c3.maxon:64:15: the constant expression overflows 64 bits
error E3005: specs/char-literal-to-int/error.c3.maxon:65:15: the constant expression overflows 64 bits
error E3005: specs/char-literal-to-int/error.c3.maxon:66:11: the constant shift loses bits outside the 64-bit range. To drop bits, use a bits(n) pattern as the left operand
error E3005: specs/char-literal-to-int/error.c3.maxon:67:11: the constant shift loses bits outside the 64-bit range. To drop bits, use a bits(n) pattern as the left operand
error E3005: specs/char-literal-to-int/error.c3.maxon:68:11: the constant shift loses bits outside the 64-bit range. To drop bits, use a bits(n) pattern as the left operand
error E3005: specs/char-literal-to-int/error.c3.maxon:69:19: operator '-' is not defined for type 'Character'
error E3103: specs/char-literal-to-int/error.c3.maxon:70:10: division by zero: the divisor of '/' is always 0
```

<!-- test: bytemix -->
A program of the review of constant fits, `review-char/k1/bytemix.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	let b = 250 as Byt
	print("{b + 'a'} {'a' - b} {b - 'a'} {b * 'a'} {b mod 'a'} {b and 'a'} {b xor 'é'}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
347 -153 153 24250 56 96 19
```

<!-- test: error.bytemixto -->
A program of the review of constant fits, `review-char/k1/bytemixto.maxon`, is refused: Cannot cast from Character to int.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let b = 250 as Byt
	let c = b + 'a' as Byt
	print("{c}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3009: specs/char-literal-to-int/error.bytemixto.maxon:34:18: Cannot cast from Character to int
```

<!-- test: error.countof -->
A program of the review of constant fits, `review-char/k1/countof.maxon`, is refused: Value 4 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	print("{idx(countof(Four))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.countof.maxon:33:10: Value 4 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.divmin -->
A program of the review of constant fits, `review-char/k1/divmin.maxon`, is refused: Value 9223372036854775808 is outside the range of 'Word' (int(-9223372036854775808 to 9223372036854775807)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function word(v Word)
	print("{v}\n")
end 'word'

function main() returns ExitCode
	word(i64.min / ('a' - 98))
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.divmin.maxon:37:2: Value 9223372036854775808 is outside the range of 'Word' (int(-9223372036854775808 to 9223372036854775807))
```

<!-- test: divmin2 -->
A program of the review of constant fits, `review-char/k1/divmin2.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	print("{i64.min / ('a' - 98)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775808
```

<!-- test: hugeletter -->
A program of the review of constant fits, `review-char/k1/hugeletter.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	print("{'😀' + 1} {'😀' * 2}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
128513 257024
```

<!-- test: interp -->
A program of the review of constant fits, `review-char/k1/interp.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	print("{'a' + 1} {-('a' + 1)} {u64.max - 'a'} {u64.max - 'a' + 'a'} {i64.min + 'a' - 'a'}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
98 -98 18446744073709551518 18446744073709551615 -9223372036854775808
```

<!-- test: modneg -->
A program of the review of constant fits, `review-char/k1/modneg.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	let w = i64.min as Word
	print("{i64.min mod ('a' - 98)} {i64.min mod -1} {w mod 5}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 0 -3
```

<!-- test: error.modzero -->
A program of the review of constant fits, `review-char/k1/modzero.maxon`, is refused: division by zero: the divisor of 'mod' is always 0.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let x = 'a' mod ('a' - 97)
	print("{x}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3103: specs/char-literal-to-int/error.modzero.maxon:33:14: division by zero: the divisor of 'mod' is always 0
```

<!-- test: negmin -->
A program of the review of constant fits, `review-char/k1/negmin.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	let z = -(i64.min + ('a' - 97))
	print("{z}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775808
```

<!-- test: error.negmin2 -->
A program of the review of constant fits, `review-char/k1/negmin2.maxon`, is refused: Value 9223372036854775808 is outside the range of 'Word' (int(-9223372036854775808 to 9223372036854775807)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function word(v Word)
	print("{v}\n")
end 'word'

function main() returns ExitCode
	word(-(i64.min + ('a' - 97)))
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.negmin2.maxon:37:2: Value 9223372036854775808 is outside the range of 'Word' (int(-9223372036854775808 to 9223372036854775807))
```

<!-- test: error.nested -->
A program of the review of constant fits, `review-char/k1/nested.maxon`, is refused: Value 11 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	print("{idx((('a' + 1) * 2 - 190) / 2 + sizeof(Byt))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.nested.maxon:33:10: Value 11 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.nested2 -->
A program of the review of constant fits, `review-char/k1/nested2.maxon`, is refused: Value 10 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	print("{idx((('a' + 1) * 2 - 190) / 2 + sizeof(Byt) - 1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.nested2.maxon:33:10: Value 10 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.overflow -->
A program of the review of constant fits, `review-char/k1/overflow.maxon`, is refused: the constant expression overflows 64 bits.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	print("{u64.max + 'a'}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.overflow.maxon:33:18: the constant expression overflows 64 bits
```

<!-- test: error.overflow2 -->
A program of the review of constant fits, `review-char/k1/overflow2.maxon`, is refused: the constant expression overflows 64 bits.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	print("{i64.min - 'a'}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.overflow2.maxon:33:18: the constant expression overflows 64 bits
```

<!-- test: error.patcast -->
A program of the review of constant fits, `review-char/k1/patcast.maxon`, is refused: Value -1 is outside the range of 'Pat8' (bits(8)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let x = ('a' - 98) as Pat
	let y = ('a' - 98) as Pat8
	print("{x} {y}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.patcast.maxon:34:21: Value -1 is outside the range of 'Pat8' (bits(8))
```

<!-- test: error.patcast8 -->
A program of the review of constant fits, `review-char/k1/patcast8.maxon`, is refused: Value 297 is outside the range of 'Pat8' (bits(8)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let y = ('a' + 200) as Pat8
	print("{y}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.patcast8.maxon:33:22: Value 297 is outside the range of 'Pat8' (bits(8))
```

<!-- test: patmix -->
A program of the review of constant fits, `review-char/k1/patmix.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	let p = 250 as Pat8
	print("{p + 'a'} {p or 'a'} {'a' - p} {p shl 1}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
91 251 103 244
```

<!-- test: patmix2 -->
A program of the review of constant fits, `review-char/k1/patmix2.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	let p = 250 as Pat8
	print("{p + 'é'} {p * 'é'} {p + 'Ā'}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
227 138 250
```

<!-- test: error.patneg -->
A program of the review of constant fits, `review-char/k1/patneg.maxon`, is refused: Value -1 is outside the range of 'Pat' (bits(64)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function pat(v Pat)
	print("{v}\n")
end 'pat'

function main() returns ExitCode
	pat('a' - 98)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.patneg.maxon:37:2: Value -1 is outside the range of 'Pat' (bits(64))
```

<!-- test: error.real1 -->
A program of the review of constant fits, `review-char/k1/real1.maxon`, is refused: Value 98 is outside the range of 'Real' (float(0 to 1)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function real(v Real)
	print("{v}\n")
end 'real'

function main() returns ExitCode
	real('a' + 1)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.real1.maxon:37:2: Value 98 is outside the range of 'Real' (float(0 to 1))
```

<!-- test: error.real2 -->
A program of the review of constant fits, `review-char/k1/real2.maxon`, is refused: Cannot operate on Character and float.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let r = 'a' + 1.5
	print("{r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.real2.maxon:33:14: Cannot operate on Character and float
```

<!-- test: error.real3 -->
A program of the review of constant fits, `review-char/k1/real3.maxon`, is refused: Value 98 is outside the range of 'Real' (float(0 to 1)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let r = ('a' + 1) as Real
	print("{r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.real3.maxon:33:20: Value 98 is outside the range of 'Real' (float(0 to 1))
```

<!-- test: real4 -->
A program of the review of constant fits, `review-char/k1/real4.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	let r = ('a' + 1) as FullRangeFloat
	print("{r} {r * 0.5}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
98.0 49.0
```

<!-- test: real5 -->
A program of the review of constant fits, `review-char/k1/real5.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	let r = ('a' + 0) * 1.5
	print("{r} {1.5 + ('a' + 1)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
145.5 99.5
```

<!-- test: real6 -->
A program of the review of constant fits, `review-char/k1/real6.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	let f = 1.5 as FullRangeFloat
	print("{f + ('a' + 1)} {f < 'a' + 1}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
99.5 true
```

<!-- test: error.real7 -->
A program of the review of constant fits, `review-char/k1/real7.maxon`, is refused: Value 98 is outside the range of 'Ratio' (float(0 to 10)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

typealias Ratio = float(0.0 to 10.0)

function main() returns ExitCode
	var f = 1.5 as Ratio
	f = 'a' + 1
	print("{f}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.real7.maxon:36:2: Value 98 is outside the range of 'Ratio' (float(0 to 10))
```

<!-- test: error.shiftfull-constants -->
Each shift loses bits before the call or interpolation can use the result.
```maxon
typealias Full = int(0 to u64.max)

function full(v Full)
	print("{v}\n")
end 'full'

function main() returns ExitCode
	full('a' shl 63)
	print("{'a' shl 64}\n")
	print("{'a' shl 1000}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.shiftfull-constants.maxon:9:11: the constant shift loses bits outside the 64-bit range. To drop bits, use a bits(n) pattern as the left operand
error E3005: specs/char-literal-to-int/error.shiftfull-constants.maxon:10:14: the constant shift loses bits outside the 64-bit range. To drop bits, use a bits(n) pattern as the left operand
error E3005: specs/char-literal-to-int/error.shiftfull-constants.maxon:11:14: the constant shift loses bits outside the 64-bit range. To drop bits, use a bits(n) pattern as the left operand
```

<!-- test: error.shiftfull -->
Shifting 97 left by 57 fits in `Full`. Shifting it by 63 requires overflow handling.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function full(v Full)
	print("{v}\n")
end 'full'

function main() returns ExitCode
	full('a' shl 57)
	let a = 97 as Full
	print("{a shl 57} {a shl 63}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.shiftfull.maxon:39:23: the result of 'shl' may be above the maximum of Full, 18446744073709551615; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.shifts -->
Shifting 97 left by 57 fits in an unsigned word but exceeds `Word`. The larger left shifts exceed 64 bits.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function word(v Word)
	print("{v}\n")
end 'word'

function main() returns ExitCode
	word('a' shl 63)
	word('a' shl 57)
	word('a' shl 64)
	word('a' shr 64)
	word('a' shl 1000)
	let n = 57 as Word
	let a = 97 as Word
	print("{try a shl n otherwise 0} {'a' shl 57} {1 shl 63} {a shl 57}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.shifts.maxon:37:11: the constant shift loses bits outside the 64-bit range. To drop bits, use a bits(n) pattern as the left operand
error E3005: specs/char-literal-to-int/error.shifts.maxon:38:2: Value 13979173243358019584 is outside the range of 'Word' (int(-9223372036854775808 to 9223372036854775807))
error E3005: specs/char-literal-to-int/error.shifts.maxon:39:11: the constant shift loses bits outside the 64-bit range. To drop bits, use a bits(n) pattern as the left operand
error E3005: specs/char-literal-to-int/error.shifts.maxon:41:11: the constant shift loses bits outside the 64-bit range. To drop bits, use a bits(n) pattern as the left operand
```

<!-- test: sizeofneg -->
A program of the review of constant fits, `review-char/k1/sizeofneg.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function main() returns ExitCode
	let a = sizeof(Word) - 'a'
	print("{a} {idx(countof(Four) - 'a' + 94)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
-89 1
```

<!-- test: error.e-array -->
A program of the review of constant fits, `review-char/k10/e-array.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function pick(v Tok) returns Word
	let xs = Indexes from [(v + 1) as Index]
	return try xs.get(0) as Word otherwise 0
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.e-array.maxon:38:33: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.e-assign -->
A program of the review of constant fits, `review-char/k10/e-assign.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function pick(v Tok, t Four) returns Count
	var w = 1 as Word
	w = v
	return t.get(w as ElementIndex)
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.big, t: Four.create(value: 7))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.e-assign.maxon:40:14: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.e-cast -->
A program of the review of constant fits, `review-char/k10/e-cast.maxon`, is refused: Cannot cast from enum to int.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function pick(v Tok) returns Index
	return v as Index
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3009: specs/char-literal-to-int/error.e-cast.maxon:38:11: Cannot cast from enum to int
```

<!-- test: error.e-cond -->
A program of the review of constant fits, `review-char/k10/e-cond.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function pick(v Tok, b bool) returns Index
	return v if b else 1
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.big, b: true)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.e-cond.maxon:38:9: Value 98 is outside the range of 'Index' (int(0 to 3)) — 'Index' does not hold every value of 'int(0 to 98)': cast it with 'as Index', which fails or converts a value outside 'Index', or give it a type that 'Index' holds
```

<!-- test: e-crash-let -->
A program of the review of constant fits, `review-char/k10/e-crash-let.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Tok
	one = 2
	two = 3
end 'Tok'

function pick(v Tok) returns Word
	if v + 1 < 4 then return 1
	return 2
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.two)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: error.e-library -->
A program of the review of constant fits, `review-char/k10/e-library.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

typealias Two = FixedArray with 2 Count

function pick(v Ordering, t Two) returns Count
	return t.get((v * 1) as ElementIndex)
end 'pick'

function main() returns ExitCode
	print("{pick(5.compare(3), t: Two.create(value: 7))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.e-library.maxon:35:14: throwing function requires try: 'get' — its index is not proven inside the fixed array's 2 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 1)`
```

<!-- test: error.e-matchgives -->
A program of the review of constant fits, `review-char/k10/e-matchgives.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function pick(v Tok, t Four, n Word) returns Count
	let w = match n 'n'
		0 gives v + 1
		default gives 2
	end 'n'
	return t.get(w as ElementIndex)
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.big, t: Four.create(value: 7), n: 0)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.e-matchgives.maxon:42:14: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.e-mod -->
A program of the review of constant fits, `review-char/k10/e-mod.maxon`, is refused: the divisor of 'mod' may be 0.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function pick(v Tok, n Word) returns Word
	return 98 mod (98 - v)
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.big, n: 1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.e-mod.maxon:38:12: the divisor of 'mod' may be 0; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.e-overflow -->
A program of the review of constant fits, `review-char/k10/e-overflow.maxon`, is refused: the result of '+' may be above the maximum of Word, 9223372036854775807.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = i64.max
end 'Tok'

function pick(v Tok) returns Word
	return v + 1
end 'pick'

function pick2(v Tok) returns Word
	return v * 2
end 'pick2'

function main() returns ExitCode
	print("{pick(Tok.big)} {pick2(Tok.big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.e-overflow.maxon:38:11: the result of '+' may be above the maximum of Word, 9223372036854775807; handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/char-literal-to-int/error.e-overflow.maxon:42:11: the result of '*' may be above the maximum of Word, 9223372036854775807; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.e-requires -->
A program of the review of constant fits, `review-char/k10/e-requires.maxon`, is refused: this call of 'at' does not prove 'i < 4' of its precondition 'requires i < 4', where 'i' is 'x': the range analysis does not know it here.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function at(t Four, i Word) returns Count requires i >= 0 requires i < 4
	return t.get(i as ElementIndex)
end 'at'

function main() returns ExitCode
	let v = Tok.big
	var x = v
	if x == Tok.zero then x = Tok.big
	print("{at(Four.create(value: 7), i: x)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3976: specs/char-literal-to-int/error.e-requires.maxon:45:12: this call of 'at' does not prove 'i < 4' of its precondition 'requires i < 4', where 'i' is 'x': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
```

<!-- test: error.e-return -->
A program of the review of constant fits, `review-char/k10/e-return.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function pick(v Tok) returns Index
	return v
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.e-return.maxon:38:2: Value 98 is outside the range of 'Index' (int(0 to 3)) — 'Index' does not hold every value of 'int(0 to 98)': cast it with 'as Index', which fails or converts a value outside 'Index', or give it a type that 'Index' holds
```

<!-- test: e-right-mul -->
A program of the review of constant fits, `review-char/k10/e-right-mul.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Tok
	one = 2
	two = 3
end 'Tok'

function pick(v Tok) returns Word
	return v * v
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.two)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9
```

<!-- test: e-try-needless -->
A program of the review of constant fits, `review-char/k10/e-try-needless.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Tok
	zero = 0
	big = 98
end 'Tok'

function pick(v Tok) returns Index
	return try (v + 1) as Index otherwise 0
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.big)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: error.e-while -->
A program of the review of constant fits, `review-char/k10/e-while.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function walk(v Tok, t Four) returns Count
	var i = 0 as Count
	var n = 0 as Count
	while i < v 'w'
		n = n xor t.get(i as ElementIndex)
		i = i + 1
	end 'w'
	return n
end 'walk'

function main() returns ExitCode
	print("{walk(Tok.big, t: Four.create(value: 7))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.e-while.maxon:41:18: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.e-word -->
A program of the review of constant fits, `review-char/k10/e-word.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function take(w Word, t Four) returns Count
	return t.get(w as ElementIndex)
end 'take'

function pick(v Tok, t Four) returns Count
	let w = v as Word
	return t.get(w as ElementIndex)
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.big, t: Four.create(value: 7))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.e-word.maxon:38:14: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
error E3057: specs/char-literal-to-int/error.e-word.maxon:38:17: the value may not fit ElementIndex (0 to 18446744073709551615); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3009: specs/char-literal-to-int/error.e-word.maxon:42:12: Cannot cast from enum to int
```

<!-- test: error.and-mask -->
A program of the review of constant fits, `review-char/k11/and-mask.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let n = -1 as Word
	let t = Four.create(value: 7)
	print("{t.get((n and ('a' - 94)) as ElementIndex)} {n and 'a'}\n")
	print("{t.get((n and 'a') as ElementIndex)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.and-mask.maxon:36:15: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.assign-char -->
A program of the review of constant fits, `review-char/k11/assign-char.maxon`, is refused: Value 97 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	var i = 1 as Index
	i = 'a'
	print("{i}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.assign-char.maxon:34:2: Value 97 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.default-self -->
A program of the review of constant fits, `review-char/k11/default-self.maxon`, is refused: Cannot operate on Self and Index: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

extension int
	function plus(by Index = 'a' - 96) returns Word
		return try self + by otherwise 0
	end 'plus'
end 'int'

function main() returns ExitCode
	print("{(5 as Word).plus()} {(5 as Word).plus('a' - 95)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.default-self.maxon:26:19: Cannot operate on Self and Index: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
```

<!-- test: format -->
A program of the review of constant fits, `review-char/k11/format.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	print("{'a' + 1:x} {'a' + 1:04} {('a' - 98):x}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
62 0098 ffffffffffffffff
```

<!-- test: error.from-alias -->
A program of the review of constant fits, `review-char/k11/from-alias.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

type Digits implements InitableFromArrayLiteral with Index
	export var value as Word

	static function init(digits Indexes) returns Self
		return Self{value: digits.count() as Word}
	end 'init'
end 'Digits'

function main() returns ExitCode
	let n = Digits from ['a' + 1, 1]
	print("{n.value}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.from-alias.maxon:41:23: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.from-char -->
A program of the review of constant fits, `review-char/k11/from-char.maxon`, is refused: type 'Wrap' implements unknown interface 'InitableFromCharLiteral'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

type Wrap implements InitableFromCharLiteral
	export let value as Character

	static function init(consumes value Character) returns Self
		return Self{value: value}
	end 'init'
end 'Wrap'

function main() returns ExitCode
	let w = Wrap from 'a'
	print("{w.value}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3015: specs/char-literal-to-int/error.from-char.maxon:32:6: type 'Wrap' implements unknown interface 'InitableFromCharLiteral'
error E3005: specs/char-literal-to-int/error.from-char.maxon:41:20: 'Wrap from' takes a string literal: 'Wrap from "text"'
```

<!-- test: iface-value-int -->
A program of the review of constant fits, `review-char/k11/iface-value-int.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

interface Pick
	function up() returns Index
end 'Pick'

extension int implements Pick
	function up() returns Index
		return 'a' - 94
	end 'up'
end 'int'

function main() returns ExitCode
	let p = ('a' + 1) as Pick
	print("{p.up()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: error.iter-current -->
A program of the review of constant fits, `review-char/k11/iter-current.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

type Steps implements Iterator with Word
	var at as Word

	static function create(at Word) returns Self
		return Self{at: at}
	end 'create'

	export function current() returns Word
		return at
	end 'current'

	export function advance(mutates self) throws IterationError
		if at >= 'a' + 1 then throw IterationError.exhausted
		at = at + 1
	end 'advance'
end 'Steps'

function main() returns ExitCode
	let t = Four.create(value: 7)
	for x in Steps.create('a' + 0) 'each'
		print("{x} {t.get((x - 'a') as ElementIndex)}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.iter-current.maxon:52:20: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
error E3057: specs/char-literal-to-int/error.iter-current.maxon:52:24: the result of '-' may be below the minimum of Word, -9223372036854775808; handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/char-literal-to-int/error.iter-current.maxon:52:31: the value may not fit ElementIndex (0 to 18446744073709551615); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.match-char-outside -->
A program of the review of constant fits, `review-char/k11/match-char-outside.maxon`, is refused: Value 97 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let i = 2 as Index
	let r = match i 'i'
		'a' gives 1
		default gives 2
	end 'i'
	print("{r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.match-char-outside.maxon:35:3: Value 97 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: match-range-empty -->
A program of the review of constant fits, `review-char/k11/match-range-empty.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	let w = 98 as Word
	let r = match w 'w'
		'b' upto 'b' gives 98
		default gives 1
	end 'w'
	print("{r}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: error.match-range-mixed -->
A program of the review of constant fits, `review-char/k11/match-range-mixed.maxon`, is refused: Value -9223372036854775808 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let w = 98 as Word
	let r = match w 'w'
		'a' to 99 gives w - 97
		default gives 0
	end 'w'
	print("{idx(r)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.match-range-mixed.maxon:38:10: Value -9223372036854775808 is outside the range of 'Index' (int(0 to 3)) — 'Index' does not hold every value of 'int(-9223372036854775808 to 9223372036854775710)': cast it with 'as Index', which fails or converts a value outside 'Index', or give it a type that 'Index' holds
```

<!-- test: method-on-const -->
A program of the review of constant fits, `review-char/k11/method-on-const.maxon`: it compiles, and runs as the
interpreter runs it. A constant's hash is the hash of the same value through any alias.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	let word = 98 as Word
	let byte = 98 as Byt
	let folded = ('a' + 1).hash()
	print("{folded == word.hash()} {folded == byte.hash()} {('a' + 1).toString()} {('a' + 1).compare(98) == Ordering.equalTo}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true true 98 true
```

<!-- test: error.op-compare -->
A program of the review of constant fits, `review-char/k11/op-compare.maxon`, is refused: the result of '-' may be below the minimum of int(-9223372036854775808 to 9223372036854775710), -9223372036854775808.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

type Num implements Equatable, Comparable
	export var v as Word

	static function create(v Word) returns Self
		return Self{v: v}
	end 'create'

	function equals(other Self) returns bool
		return v - 'a' == other.v
	end 'equals'

	function compare(other Self) returns Ordering
		return v.compare(other.v + 'a')
	end 'compare'
end 'Num'

function main() returns ExitCode
	print("{Num.create(98) == Num.create(1)} {Num.create(98) < Num.create(2)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.op-compare.maxon:40:12: the result of '-' may be below the minimum of Word, -9223372036854775808; handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/char-literal-to-int/error.op-compare.maxon:44:28: the result of '+' may be above the maximum of Word, 9223372036854775807; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: panic-value -->
A program of the review of constant fits, `review-char/k11/panic-value.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function give(w Word) returns Index
	let r = match w 'w'
		0 gives 'a' - 96
		default panic("no")
	end 'w'
	return r
end 'give'

function main() returns ExitCode
	print("{give(0)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: error.parallel-self -->
A program of the review of constant fits, `review-char/k11/parallel-self.maxon`, is refused: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	function fill() returns Index
		var xs = Indexes.filled(4, value: 0)
		if self < 0 or self > 2 then return 0
		parallel (i, x) in xs.enumerated() 'p'
			x = self + 1
		end 'p'
		return try xs.get(0) otherwise 0
	end 'fill'

	function bad() returns Index
		var xs = Indexes.filled(4, value: 0)
		parallel (i, x) in xs.enumerated() 'p'
			x = (self + 1) as Index
		end 'p'
		return try xs.get(0) otherwise 0
	end 'bad'
end 'int'

function main() returns ExitCode
	print("{(98 as Word).fill()} {(98 as Word).bad()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.parallel-self.maxon:37:13: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E2004: specs/char-literal-to-int/error.parallel-self.maxon:45:14: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
```

<!-- test: error.parallel-self2 -->
A program of the review of constant fits, `review-char/k11/parallel-self2.maxon`, is refused: cannot assign a value of type 'Self' to variable 'x', which holds 'Index'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	function bad() returns Index
		var xs = Indexes.filled(4, value: 0)
		parallel (i, x) in xs.enumerated() 'p'
			x = self
		end 'p'
		return try xs.get(0) otherwise 0
	end 'bad'
end 'int'

function main() returns ExitCode
	print("{(98 as Word).bad()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.parallel-self2.maxon:36:4: cannot assign a value of type 'Self' to variable 'x', which holds 'Index' — a member of an extension of `int` is compiled ONCE for every integer type, so its `Self` is none of them in particular: convert the value first, with 'try <value> as Index otherwise ...', which fails where the receiver's value is outside 'Index'
```

<!-- test: error.push-char-narrow -->
A program of the review of constant fits, `review-char/k11/push-char-narrow.maxon`, is refused: Value 120 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	var b = Indexes.create(0)
	b.push('x')
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.push-char-narrow.maxon:34:4: Value 120 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.push-char-wide -->
A program of the review of constant fits, `review-char/k11/push-char-wide.maxon`, is refused: Value 8364 is outside the range of 'Byt' (int(0 to 255)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

typealias Bytes = Array with Byt

function main() returns ExitCode
	var b = Bytes.create(0)
	b.push('é')
	b.push('€')
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.push-char-wide.maxon:37:4: Value 8364 is outside the range of 'Byt' (int(0 to 255))
```

<!-- test: push-char -->
A program of the review of constant fits, `review-char/k11/push-char.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

typealias Bytes = Array with Byt

function main() returns ExitCode
	var b = Bytes.create(0)
	b.push('x')
	b.push('x' + 1)
	var i = 1 as Byt
	i = 'a'
	for c in b 'each'
		print("{c}\n")
	end 'each'
	print("{i}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
120
121
97
```

<!-- test: error.return-char -->
A program of the review of constant fits, `review-char/k11/return-char.maxon`, is refused: Value 97 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function give() returns Index
	return 'a'
end 'give'

function main() returns ExitCode
	print("{give()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.return-char.maxon:33:2: Value 97 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.shift-var -->
A program of the review of constant fits, `review-char/k11/shift-var.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function shiftBy(n Index)
	print("{'a' shl n} {'a' shr n}\n")
	let t = Four.create(value: 7)
	print("{t.get(('a' shr 5) as ElementIndex)}\n")
	print("{t.get(('a' shr n) as ElementIndex)}\n")
end 'shiftBy'

function main() returns ExitCode
	shiftBy(2 as Index)
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.shift-var.maxon:36:15: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.shift-const -->
The constant form of `error.shift-var`: `let n = 2 as Index` is known at compile time, so `'a' shr n` is `24`, outside the four indices of `Four`.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let n = 2 as Index
	print("{'a' shl n} {'a' shr n}\n")
	let t = Four.create(value: 7)
	print("{t.get(('a' shr 5) as ElementIndex)}\n")
	print("{t.get(('a' shr n) as ElementIndex)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.shift-const.maxon:37:28: Value 24 is outside the range of the indices of 'FixedArray with 4' (int(0 to 3))
```

<!-- test: error.svc-field -->
A program of the review of constant fits, `review-char/k11/svc-field.maxon`, is refused: the result of '+' may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

service Keeper has stopPolicy Discard
	var i as Word

	static function create(i Word) returns Self
		return Self{i: i}
	end 'create'

	export function keep(v Word) returns Index
		if i < 0 or i > 2 then return 0
		i = v
		return i + 1
	end 'keep'
end 'Keeper'

function main() returns ExitCode
	let k = spawn Keeper.create(1)
	print("{try await k.keep(98) otherwise 0}\n")
	k.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.svc-field.maxon:42:12: the result of '+' may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.svc-right -->
A program of the review of constant fits, `review-char/k11/svc-right.maxon`, is refused: 'self.i' cannot be changed because 'self' is not mutable here.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

service Keeper has stopPolicy Discard
	var i as Index

	static function create(i Index) returns Self
		return Self{i: i}
	end 'create'

	export function keep(v Index) returns Index
		i = v
		return i
	end 'keep'
end 'Keeper'

function main() returns ExitCode
	let k = spawn Keeper.create('a' - 95)
	print("{try await k.keep('a' - 94) otherwise 0}\n")
	k.stop()
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/char-literal-to-int/error.svc-right.maxon:40:3: 'self.i' cannot be changed because 'self' is not mutable here; declare the method with 'mutates self'
```

<!-- test: error.codepoint-let -->
A program of the review of constant fits, `review-char/k12/codepoint-let.maxon`, is refused: Value 5 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function show(c Codepoint)
	print("{c}\n")
end 'show'

function main() returns ExitCode
	let base = 'a' + 0
	let n = 5 as Index
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.codepoint-let.maxon:38:12: Value 5 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: codepoint-param -->
A program of the review of constant fits, `review-char/k12/codepoint-param.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function show(c Codepoint)
	print("{c}\n")
end 'show'

function main() returns ExitCode
	show('a' + 1)
	for i in 0 upto 3 'each'
		show('a' + i)
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
98
97
98
99
```

<!-- test: error.counter-char -->
A program of the review of constant fits, `review-char/k12/counter-char.maxon`, is refused: Value 97 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	for i in 0 to 5 'each'
		let x = (i + 'a') as Index
		print("{x}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.counter-char.maxon:34:14: Value 97 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: counter-char2 -->
A program of the review of constant fits, `review-char/k12/counter-char2.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	for i in 0 to 3 'each'
		let x = (i + 'a' - 'a') as Index
		let y = ('a' - i - 94) as Index
		print("{x} {y}\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 3
1 2
2 1
3 0
```

<!-- test: counter-char3 -->
A program of the review of constant fits, `review-char/k12/counter-char3.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	for i in 'a' to 'a' + 5 'each'
		if i < 100 'near'
			let x = (i - 'a') as Index
			print("{x}\n")
		end 'near'
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
1
2
```

<!-- test: error.e-async -->
A program of the review of constant fits, `review-char/k12/e-async.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function pick(v Tok) returns Index
	let p = async idx((v + 1) as Index)
	return await p
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.e-async.maxon:38:28: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.e-interp -->
A program of the review of constant fits, `review-char/k12/e-interp.maxon`, is refused: the result of '+' may be above the maximum of int(1 to 9223372036854775807), 9223372036854775807.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = i64.max
end 'Tok'

function pick(v Tok) returns String
	return "{v + 1}"
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.e-interp.maxon:38:13: the result of '+' may be above the maximum of int(1 to 9223372036854775807), 9223372036854775807; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.float-self -->
A program of the review of constant fits, `review-char/k12/float-self.maxon`, is refused: the value may not fit Self, whose range is that of the type the call names.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension float
	static function made(v FullRangeFloat) returns Self
		return v as Self
	end 'made'
end 'float'

function main() returns ExitCode
	print("{Real.made(0.5)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.float-self.maxon:34:12: the value may not fit Self, whose range is that of the type the call names; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.for-mutates-tuple -->
A program of the review of constant fits, `review-char/k12/for-mutates-tuple.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	var xs = Indexes.filled(2, value: 0)
	for mutates (i, x) in xs.enumerated() 'p'
		x = 98
	end 'p'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.for-mutates-tuple.maxon:35:3: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.lent-get -->
A program of the review of constant fits, `review-char/k12/lent-get.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	var xs = Indexes.filled(2, value: 0)
	var y = xs.get(0)
	y = 98
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.lent-get.maxon:35:2: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.param-consumes -->
A program of the review of constant fits, `review-char/k12/param-consumes.maxon`, is refused: 'v' cannot be changed because 'v' is a 'consumes' parameter.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function change(consumes v Index)
	v = 98
	print("{v}\n")
end 'change'

function main() returns ExitCode
	change(1)
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/char-literal-to-int/error.param-consumes.maxon:33:2: 'v' cannot be changed because 'v' is a 'consumes' parameter; move it into a var first
```

<!-- test: error.param-let -->
A program of the review of constant fits, `review-char/k12/param-let.maxon`, is refused: 'v' cannot be changed because 'v' is a let parameter.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function change(v Index)
	v = 98
	print("{v}\n")
end 'change'

function main() returns ExitCode
	change(1)
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/char-literal-to-int/error.param-let.maxon:33:2: 'v' cannot be changed because 'v' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: error.raw-sum-tuple -->
A program of the review of constant fits, `review-char/k12/raw-sum-tuple.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function pick(v Tok, f FullRangeFloat) returns Index
	let (a, b) = (v + 1, v + 2)
	return (a + b) as Index
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.big, f: 1.0)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.raw-sum-tuple.maxon:39:17: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.self-array -->
A program of the review of constant fits, `review-char/k12/self-array.maxon`, is refused: type mismatch: 'otherwise type 'int' does not match expected type 'Self''.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	static function made(v Word) returns Self
		let p = try v as Self otherwise 'a' + 1
		return p
	end 'made'
end 'int'

function main() returns ExitCode
	print("{Index.made(98)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3059: specs/char-literal-to-int/error.self-array.maxon:34:11: type mismatch: 'otherwise type 'int' does not match expected type 'Self''
```

<!-- test: error.self-array2 -->
A program of the review of constant fits, `review-char/k12/self-array2.maxon`, is refused: type mismatch: 'otherwise type 'int' does not match expected type 'Self''.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	static function made(v Word) returns Self
		let p = try v as Self otherwise 2
		return p
	end 'made'
end 'int'

function main() returns ExitCode
	print("{Index.made(98)} {Index.made(1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3059: specs/char-literal-to-int/error.self-array2.maxon:34:11: type mismatch: 'otherwise type 'int' does not match expected type 'Self''
```

<!-- test: error.tuple-self -->
A program of the review of constant fits, `review-char/k12/tuple-self.maxon`, is refused: the value may not fit (Self, Self): an element may lie outside the range of its element there.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	static function made(v Word) returns Self
		let p = (v, v) as (Self, Self)
		return p.0
	end 'made'
end 'int'

function main() returns ExitCode
	print("{Index.made(98)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.tuple-self.maxon:34:11: the value may not fit (Self, Self): an element may lie outside the range of its element there; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: var-char-typed -->
A program of the review of constant fits, `review-char/k12/var-char-typed.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	var c = ('a' + 1) as Codepoint
	c = 'b' + 1
	print("{c}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
99
```

<!-- test: error.var-char -->
A program of the review of constant fits, `review-char/k12/var-char.maxon`, is refused: A var cannot start from a bare number: write 'var name = expr as Type'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	var c = 'a' + 1
	c = c + 1
	print("{c}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.var-char.maxon:33:10: A var cannot start from a bare number: write 'var name = expr as Type'.
```

<!-- test: error.default-label -->
A program of the review of constant fits, `review-char/k13/default-label.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function two(v Index = 1, w Index = 1) returns Index
	return v if w == 1 else 0
end 'two'

function main() returns ExitCode
	_ = two(w: 'a' + 1)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.default-label.maxon:37:6: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.destructure-cast -->
A program of the review of constant fits, `review-char/k13/destructure-cast.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let (u, v) = (1 as Index, ('a' + 1) as Index)
	print("{u} {v}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.destructure-cast.maxon:33:38: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.destructure-num -->
A program of the review of constant fits, `review-char/k13/destructure-num.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let (u, v) = (1 as Index, 98 as Index)
	print("{u} {v}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.destructure-num.maxon:33:31: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.generic-iface -->
A program of the review of constant fits, `review-char/k13/generic-iface.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

interface Show
	function show(v Index) returns Index
end 'Show'

function bound(s T) uses T returns Index where T implements Show
	return s.show('a' + 1)
end 'bound'

function main() returns ExitCode
	print("x\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.generic-iface.maxon:37:11: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.generic-param -->
A program of the review of constant fits, `review-char/k13/generic-param.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function pick(a T, b T) uses T returns T where T implements Copyable
	return b.clone()
end 'pick'

function main() returns ExitCode
	let r = pick(1 as Index, b: 'a' + 1)
	print("{r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.generic-param.maxon:37:10: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: hash-map -->
A program of the review of constant fits, `review-char/k13/hash-map.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

typealias ByWord = Map with Word, Word

function main() returns ExitCode
	var m = ByWord.create()
	for i in 0 to 50 'fill'
		try m.insert(i64.min + i, value: i) otherwise panic("full")
		try m.insert(i64.max - i, value: i) otherwise panic("full")
		try m.insert(i - 51, value: i) otherwise panic("full")
	end 'fill'
	print("{m.count()} {try m.get(i64.min) otherwise 99} {try m.get(i64.max) otherwise 99} {try m.get(-1) otherwise 99}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
153 0 0 50
```

<!-- test: error.map-key -->
A program of the review of constant fits, `review-char/k13/map-key.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

typealias ByIndex = Map with Index, Index

function main() returns ExitCode
	var m = ByIndex.create()
	try m.insert('a' + 1, value: 1) otherwise ignore
	try m.insert(1, value: 'a' + 1) otherwise ignore
	_ = m.contains('a' + 1)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.map-key.maxon:36:8: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.map-key.maxon:37:8: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.map-key.maxon:38:8: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.arrayinfer -->
A program of the review of constant fits, `review-char/k2/arrayinfer.maxon`, is refused: 'xs.get(0)' needs 0 < xs.count(), which is not known here: guard it with 'if 0 < xs.count()', or check it with 'try xs.get(0) otherwise …'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let xs = ['a' + 1, 2]
	print("{idx(xs.get(0) as Index)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.arrayinfer.maxon:34:20: 'xs.get(0)' needs 0 < xs.count(), which is not known here: guard it with 'if 0 < xs.count()', or check it with 'try xs.get(0) otherwise …'
error E3057: specs/char-literal-to-int/error.arrayinfer.maxon:34:24: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.arrayinfer2 -->
A program of the review of constant fits, `review-char/k2/arrayinfer2.maxon`, is refused: 'xs.get(0)' needs 0 < xs.count(), which is not known here: guard it with 'if 0 < xs.count()', or check it with 'try xs.get(0) otherwise …'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let xs = ['a' + 1, 2]
	print("{xs.get(0)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.arrayinfer2.maxon:34:16: 'xs.get(0)' needs 0 < xs.count(), which is not known here: guard it with 'if 0 < xs.count()', or check it with 'try xs.get(0) otherwise …'
```

<!-- test: asyncconst -->
A program of the review of constant fits, `review-char/k2/asyncconst.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function nap(v Index) returns Index
	return v
end 'nap'

function main() returns ExitCode
	let p = async nap('a' - 95)
	print("{await p}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: error.awaitany -->
A program of the review of constant fits, `review-char/k2/awaitany.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

typealias Promises = Array with Promise with Index

function nap(v Index) returns Index
	return v
end 'nap'

function main() returns ExitCode
	var held = Promises.create(0)
	held.push(async nap(1))
	let at = held.awaitAny()
	let t = Four.create(value: 7)
	print("{t.get(at as ElementIndex)}\n")
	_ = await held.remove(at as Count)
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.awaitany.maxon:43:15: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
error E3057: specs/char-literal-to-int/error.awaitany.maxon:44:23: 'held.remove(at as Count)' needs at as Count < held.count(), which is not known here, and a guard that computes it again proves nothing of it: bind what is computed with a 'let' first and guard that, or check it with 'try held.remove(at as Count) otherwise …'
```

<!-- test: error.awaitplus -->
A program of the review of constant fits, `review-char/k2/awaitplus.maxon`, is refused: argument type mismatch for 'v': expected 'Word', got 'Character'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function nap(v Word) returns Word
	return v
end 'nap'

function main() returns ExitCode
	print("{idx((await async nap('a')) + 1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.awaitplus.maxon:37:27: argument type mismatch for 'v': expected 'Word', got 'Character'
```

<!-- test: error.awaitspan -->
A program of the review of constant fits, `review-char/k2/awaitspan.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function nap(v Word) returns Word
	return v
end 'nap'

function main() returns ExitCode
	let p = async nap('a' + 1)
	let v = await p
	let i = v as Index
	print("{i}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.awaitspan.maxon:39:12: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.awaitspan2 -->
A program of the review of constant fits, `review-char/k2/awaitspan2.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function nap(v Word) returns Word
	return v
end 'nap'

function main() returns ExitCode
	let t = Four.create(value: 7)
	print("{t.get((await async nap('a' + 1)) as ElementIndex)} \n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.awaitspan2.maxon:38:15: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
error E3057: specs/char-literal-to-int/error.awaitspan2.maxon:38:43: the value may not fit ElementIndex (0 to 18446744073709551615); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.closurearg -->
A program of the review of constant fits, `review-char/k2/closurearg.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let f = function(v Index) returns Index gives v
	print("{f('a' + 1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.closurearg.maxon:34:11: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.closurecapture -->
A program of the review of constant fits, `review-char/k2/closurecapture.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let i = 'a' + 1
	print("{run(function() gives i)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.closurecapture.maxon:34:31: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: closureret -->
A program of the review of constant fits, `review-char/k2/closureret.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	print("{run(function() gives 'a' - 95)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: error.genericbound -->
A program of the review of constant fits, `review-char/k2/genericbound.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function first(a T) uses T returns T where T implements Copyable
	return a.clone()
end 'first'

function main() returns ExitCode
	print("{first('a' + 1)} {idx(first('a' + 1) as Index)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.genericbound.maxon:37:46: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.genericstatic -->
A program of the review of constant fits, `review-char/k2/genericstatic.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

type Cell uses T
	export var v as T

	static function create(consumes v T) returns Self
		return Self{v: v}
	end 'create'
end 'Cell'

function main() returns ExitCode
	let c = Cell.create('a' + 1)
	print("{idx(c.v as Index)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.genericstatic.maxon:42:18: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: loopbare -->
A program of the review of constant fits, `review-char/k2/loopbare.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	for i in 'a' to 'd' 'each'
		print("{i}\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a
b
c
d
```

<!-- test: error.loopconst -->
A program of the review of constant fits, `review-char/k2/loopconst.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let t = Four.create(value: 7)
	for i in 'a' to 'a' + 3 'each'
		print("{t.get(i)}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.loopconst.maxon:35:16: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: loopconst2 -->
A program of the review of constant fits, `review-char/k2/loopconst2.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	let t = Four.create(value: 7)
	for i in 'a' - 97 to 'a' - 94 'each'
		print("{t.get(i)}\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
7
7
7
```

<!-- test: error.loopconst3 -->
A program of the review of constant fits, `review-char/k2/loopconst3.maxon`, is refused: Value 97 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	for i in 'a' to 'a' + 3 'each'
		print("{idx(i as Index)}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.loopconst3.maxon:34:15: Value 97 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.matchconst -->
A program of the review of constant fits, `review-char/k2/matchconst.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let r = match 'a' + 1 'w'
		98 gives 'b' + 1
		default gives 0
	end 'w'
	print("{idx(r as Index)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.matchconst.maxon:37:16: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.matchguard -->
A program of the review of constant fits, `review-char/k2/matchguard.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let w = 98 as Word
	let r = match w 'w'
		0 upto 'a' gives 1
		default gives w
	end 'w'
	print("{idx(r as Index)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.matchguard.maxon:38:16: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: matchrange -->
A program of the review of constant fits, `review-char/k2/matchrange.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function main() returns ExitCode
	let w = 98 as Word
	let r = match w 'w'
		'a' to 'c' gives w - 'a'
		default gives 0
	end 'w'
	let t = Four.create(value: 7)
	print("{t.get(r as ElementIndex)} {idx(r as Index)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 1
```

<!-- test: matchrange2 -->
A program of the review of constant fits, `review-char/k2/matchrange2.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	let w = 100 as Word
	let r = match w 'w'
		'a' to 'e' gives w - 'a'
		default gives 0
	end 'w'
	let t = Four.create(value: 7)
	print("{t.get(r as ElementIndex)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: error.matchtuple -->
A program of the review of constant fits, `review-char/k2/matchtuple.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let w = 98 as Word
	let (a, b) = ('a' + 1, w)
	print("{idx(a as Index)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.matchtuple.maxon:35:16: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.parallel -->
A program of the review of constant fits, `review-char/k2/parallel.maxon`, is refused: 'xs.get(0)' needs 0 < xs.count(), which is not known here: guard it with 'if 0 < xs.count()', or check it with 'try xs.get(0) otherwise …'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	var xs = Indexes.filled(4, value: 0)
	parallel (i, x) in xs.enumerated() 'p'
		x = 'a' + 1
	end 'p'
	print("{xs.get(0)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.parallel.maxon:37:16: 'xs.get(0)' needs 0 < xs.count(), which is not known here: guard it with 'if 0 < xs.count()', or check it with 'try xs.get(0) otherwise …'
```

<!-- test: error.parallel2 -->
A program of the review of constant fits, `review-char/k2/parallel2.maxon`, is refused: the result of '+' may be above the maximum of Index, 3.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	var xs = Indexes.filled(4, value: 0)
	parallel (i, x) in xs.enumerated() 'p'
		x = i + ('a' - 97)
	end 'p'
	print("{xs.get(0)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.parallel2.maxon:35:9: the result of '+' may be above the maximum of Index, 3; handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/char-literal-to-int/error.parallel2.maxon:37:16: 'xs.get(0)' needs 0 < xs.count(), which is not known here: guard it with 'if 0 < xs.count()', or check it with 'try xs.get(0) otherwise …'
```

<!-- test: error.parallel3 -->
A program of the review of constant fits, `review-char/k2/parallel3.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let t = Four.create(value: 7)
	parallel i in 'a' - 97 upto 'a' 'p'
		print("{t.get(i)}\n")
	end 'p'
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.parallel3.maxon:35:16: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.tupfield -->
A program of the review of constant fits, `review-char/k2/tupfield.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let t = ('a' + 1, 2)
	print("{idx(t.0 as Index)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.tupfield.maxon:34:18: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.tupfield2 -->
A program of the review of constant fits, `review-char/k2/tupfield2.maxon`, is refused: the value may not fit (Index, Index): an element may lie outside the range of its element there.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let t = ('a' + 1, 2)
	let u = t as (Index, Index)
	print("{u.0}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.tupfield2.maxon:34:12: the value may not fit (Index, Index): an element may lie outside the range of its element there; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: wide-branch -->
A program of the review of constant fits, `review-char/k2/wide-branch.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	let w = 5 as Word
	let x = u64.max if w == 4 else 'a' + 1
	print("{x}\n")
	let y = -1 if w == 5 else 'a' + 1
	print("{y}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
98
-1
```

<!-- test: error.wide-branch2 -->
A program of the review of constant fits, `review-char/k2/wide-branch2.maxon`, is refused: no 64-bit word holds both -98 and 18446744073709551615: one may be negative and the other is past i64.max.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let w = 5 as Word
	let x = u64.max if w == 4 else -('a' + 1)
	print("{x}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.wide-branch2.maxon:34:18: no 64-bit word holds both -98 and 18446744073709551615: one may be negative and the other is past i64.max; cast one with 'as <Alias>' to a range that is not negative, or that stays within i64.max
```

<!-- test: wide-cmp -->
A program of the review of constant fits, `review-char/k2/wide-cmp.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	let top = u64.max - 'a' + 'a'
	let a = 5 as Word
	print("{a < top}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
```

<!-- test: error.wide-let -->
A program of the review of constant fits, `review-char/k2/wide-let.maxon`, is refused: Value 18446744073709551615 is outside the range of 'Word' (int(-9223372036854775808 to 9223372036854775807)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let top = u64.max - 'a' + 'a'
	let w = top as Word
	print("{w}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.wide-let.maxon:34:14: Value 18446744073709551615 is outside the range of 'Word' (int(-9223372036854775808 to 9223372036854775807))
```

<!-- test: error.for-mutates-num -->
A program of the review of constant fits, `review-char/k3/for-mutates-num.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	var xs = Indexes.filled(4, value: 0)
	for mutates x in xs 'p'
		x = 98
	end 'p'
	for x in xs 'each'
		print("{x}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.for-mutates-num.maxon:35:3: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.for-mutates-word -->
A program of the review of constant fits, `review-char/k3/for-mutates-word.maxon`, is refused: cannot assign a value of type 'Word' to variable 'x', which holds 'Index'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	var xs = Indexes.filled(4, value: 0)
	let w = 98 as Word
	for mutates x in xs 'p'
		x = w
	end 'p'
	for x in xs 'each'
		print("{x}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.for-mutates-word.maxon:36:3: cannot assign a value of type 'Word' to variable 'x', which holds 'Index' — 'Index' does not hold every value of 'Word': cast it with 'as Index', which fails or converts a value outside 'Index', or give it a type that 'Index' holds
```

<!-- test: error.for-mutates -->
A program of the review of constant fits, `review-char/k3/for-mutates.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	var xs = Indexes.filled(4, value: 0)
	for mutates x in xs 'p'
		x = 'a' + 1
	end 'p'
	for x in xs 'each'
		print("{x}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.for-mutates.maxon:35:3: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: min-char -->
A program of the review of constant fits, `review-char/k3/min-char.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	let z = i64.min / ('a' - 98)
	print("{z} {z > 0} {z < 5}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775808 true false
```

<!-- test: min-neg -->
A program of the review of constant fits, `review-char/k3/min-neg.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	let z = -(i64.min)
	print("{z} {z > 0} {z < 0}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775808 true false
```

<!-- test: min-sub -->
A program of the review of constant fits, `review-char/k3/min-sub.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	print("{0 - i64.min} {i64.min / -1} {i64.min * -1}\n")
	let z = 0 - i64.min
	print("{z} {z > 0} {z < 5}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775808 9223372036854775808 9223372036854775808
9223372036854775808 true false
```

<!-- test: error.par-enum-num -->
A program of the review of constant fits, `review-char/k3/par-enum-num.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	var xs = Indexes.filled(4, value: 0)
	parallel (i, x) in xs.enumerated() 'p'
		x = 98
	end 'p'
	for x in xs 'each'
		print("{x}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.par-enum-num.maxon:35:3: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.par-enum -->
A program of the review of constant fits, `review-char/k3/par-enum.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	var xs = Indexes.filled(4, value: 0)
	parallel (i, x) in xs.enumerated() 'p'
		x = 'a' + 1
	end 'p'
	for x in xs 'each'
		print("{x}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.par-enum.maxon:35:3: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.par-plain -->
A program of the review of constant fits, `review-char/k3/par-plain.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	var xs = Indexes.filled(4, value: 0)
	parallel x in xs 'p'
		x = 'a' + 1
	end 'p'
	for x in xs 'each'
		print("{x}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.par-plain.maxon:35:3: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: past-add -->
A program of the review of constant fits, `review-char/k3/past-add.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	let z = i64.max + 1
	let y = i64.max + 'a'
	print("{z} {y} {z > 0} {z < 5} {z / 2} {z shr 1}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775808 9223372036854775904 true false 4611686018427387904 4611686018427387904
```

<!-- test: error.past-index -->
A program of the review of constant fits, `review-char/k3/past-index.maxon`, is refused: Value 9223372036854775808 is outside the range of the indices of 'FixedArray with 4' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let t = Four.create(value: 7)
	let z = 0 - i64.min
	if z < 4 'small'
		print("{t.get(z as ElementIndex)}\n")
	end 'small'
	print("{z / 3} {(z as Full) / 3}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.past-index.maxon:36:19: Value 9223372036854775808 is outside the range of the indices of 'FixedArray with 4' (int(0 to 3))
```

<!-- test: error.past-var -->
A program of the review of constant fits, `review-char/k3/past-var.maxon`, is refused: A var cannot start from a bare number: write 'var name = expr as Type'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	var z = i64.max + 'a'
	print("{z} {z > 0}\n")
	z = 5
	print("{z}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.past-var.maxon:33:10: A var cannot start from a bare number: write 'var name = expr as Type'.
```

<!-- test: error.s-shl -->
A program of the review of constant fits, `review-char/k3/s-shl.maxon`, is refused: the result of 'shl' may be above the maximum of Word, 9223372036854775807.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let a = 97 as Word
	print("{a shl 57}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.s-shl.maxon:34:12: the result of 'shl' may be above the maximum of Word, 9223372036854775807; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.shifts2 -->
The compiler rejects a redundant `try` on a shift that fits in `Full`.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let n = 57 as Word
	let a = 97 as Word
	let f = 97 as Full
	print("{try a shl n otherwise 0} {'a' shl 57} {1 shl 63} {'a' shr 64}\n")
	print("{try f shl 57 otherwise 0} {try f shl 63 otherwise 0} {try a shl 57 otherwise 0}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3944: specs/char-literal-to-int/error.shifts2.maxon:37:10: 'f shl 57' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
```

<!-- test: error.for-mutates-aliased -->
A program of the review of constant fits, `review-char/k4/for-mutates-aliased.maxon`, is refused: cannot assign a value of type 'Byt' to variable 'x', which holds 'Index'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	var xs = Indexes.filled(2, value: 0)
	let b = 98 as Byt
	for mutates x in xs 'p'
		x = b
	end 'p'
	for x in xs 'each'
		print("{x}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.for-mutates-aliased.maxon:36:3: cannot assign a value of type 'Byt' to variable 'x', which holds 'Index' — 'Index' does not hold every value of 'Byt': cast it with 'as Index', which fails or converts a value outside 'Index', or give it a type that 'Index' holds
```

<!-- test: error.for-mutates-cast -->
A program of the review of constant fits, `review-char/k4/for-mutates-cast.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	var xs = Indexes.filled(2, value: 3)
	let w = 98 as Word
	for mutates x in xs 'p'
		x = w as Index
	end 'p'
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.for-mutates-cast.maxon:36:9: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.for-mutates-field -->
A program of the review of constant fits, `review-char/k4/for-mutates-field.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

type Holder
	export var i as Index

	static function create() returns Self
		return Self{i: 0}
	end 'create'
end 'Holder'

typealias Holders = Array with Holder

function main() returns ExitCode
	var xs = Holders.create(0)
	xs.push(Holder.create())
	for mutates x in xs 'p'
		x.i = 98
	end 'p'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.for-mutates-field.maxon:46:5: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.for-mutates-fixed -->
A program of the review of constant fits, `review-char/k4/for-mutates-fixed.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

typealias FourIndex = FixedArray with 4 Index

function main() returns ExitCode
	var xs = FourIndex.create(value: 0)
	for mutates x in xs 'p'
		x = 98
	end 'p'
	for x in xs 'each'
		print("{x}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.for-mutates-fixed.maxon:37:3: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.for-mutates-float -->
A program of the review of constant fits, `review-char/k4/for-mutates-float.maxon`, is refused: Value 98 is outside the range of 'Real' (float(0 to 1)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

typealias Reals = Array with Real

function main() returns ExitCode
	var xs = Reals.filled(2, value: 0.5)
	for mutates x in xs 'p'
		x = 98.0
	end 'p'
	for x in xs 'each'
		print("{x}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.for-mutates-float.maxon:37:3: Value 98 is outside the range of 'Real' (float(0 to 1))
```

<!-- test: error.for-mutates-map -->
A program of the review of constant fits, `review-char/k4/for-mutates-map.maxon`, is refused: a 'for mutates' lends each element of an Array to its variable to change, which takes an array place the function may write: a 'var', a 'mutates' parameter or a field of a mutable 'self'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

typealias ByIndex = Map with String, Index

function main() returns ExitCode
	var xs = ByIndex.create()
	xs.insert("k", value: 1)
	for mutates (k, x) in xs 'p'
		x = 98
	end 'p'
	for (k, x) in xs 'each'
		print("{x}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3990: specs/char-literal-to-int/error.for-mutates-map.maxon:37:2: a 'for mutates' lends each element of an Array to its variable to change, which takes an array place the function may write: a 'var', a 'mutates' parameter or a field of a mutable 'self'; this one walks a Map with (String, Index); walk such an Array, or drop 'mutates'
```

<!-- test: error.for-mutates-neg -->
A program of the review of constant fits, `review-char/k4/for-mutates-neg.maxon`, is refused: Value -1 is outside the range of 'Count' (int(0 to 18446744073709551615)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

typealias Counts = Array with Count

function main() returns ExitCode
	var xs = Counts.filled(2, value: 0)
	for mutates x in xs 'p'
		x = -1
	end 'p'
	for x in xs 'each'
		print("{x}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.for-mutates-neg.maxon:37:3: Value -1 is outside the range of 'Count' (int(0 to 18446744073709551615))
```

<!-- test: error.for-mutates-param -->
A program of the review of constant fits, `review-char/k4/for-mutates-param.maxon`, is refused: cannot assign a value of type 'Word' to variable 'x', which holds 'Index'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function change(mutates xs Indexes, w Word)
	for mutates x in xs 'p'
		x = w
	end 'p'
end 'change'

function main() returns ExitCode
	var xs = Indexes.filled(2, value: 3)
	change(xs, w: 98)
	for x in xs 'each'
		print("{x}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.for-mutates-param.maxon:34:3: cannot assign a value of type 'Word' to variable 'x', which holds 'Index' — 'Index' does not hold every value of 'Word': cast it with 'as Index', which fails or converts a value outside 'Index', or give it a type that 'Index' holds
```

<!-- test: error.for-mutates-plus -->
A program of the review of constant fits, `review-char/k4/for-mutates-plus.maxon`, is refused: the result of '+' may be above the maximum of Index, 3.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	var xs = Indexes.filled(2, value: 3)
	for mutates x in xs 'p'
		x = x + 1
	end 'p'
	for x in xs 'each'
		print("{x}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.for-mutates-plus.maxon:35:9: the result of '+' may be above the maximum of Index, 3; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.for-mutates-wide -->
A program of the review of constant fits, `review-char/k4/for-mutates-wide.maxon`, is refused: Value 300 is outside the range of 'Byt' (int(0 to 255)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

typealias Bytes = Array with Byt

function main() returns ExitCode
	var xs = Bytes.filled(4, value: 0)
	for mutates x in xs 'p'
		x = 300
	end 'p'
	for x in xs 'each'
		print("{x}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.for-mutates-wide.maxon:37:3: Value 300 is outside the range of 'Byt' (int(0 to 255))
```

<!-- test: error.for-own -->
A program of the review of constant fits, `review-char/k4/for-own.maxon`, is refused: 'x' is a let and cannot be reassigned.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	var xs = Indexes.filled(2, value: 3)
	for x in xs 'p'
		x = 98
		print("{x}\n")
	end 'p'
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/char-literal-to-int/error.for-own.maxon:35:3: 'x' is a let and cannot be reassigned
```

<!-- test: error.mutates-param -->
A program of the review of constant fits, `review-char/k4/mutates-param.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function give(mutates v Index)
	v = 'a' + 1
end 'give'

function main() returns ExitCode
	var i = 1 as Index
	give(i)
	print("{i}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.mutates-param.maxon:33:2: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.mutates-param-given-a-number -->
A number written as it stands, stored in a `mutates` parameter, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function give(mutates v Index)
	v = 98
end 'give'

function main() returns ExitCode
	var i = 0 as Index
	give(i)
	print("{i}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.mutates-param-given-a-number.maxon:33:2: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.tuple-assign -->
A program of the review of constant fits, `review-char/k4/tuple-assign.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	var i = 1 as Index
	var j = 2 as Index
	(i, j) = (98, 'a' + 1)
	print("{i} {j}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.tuple-assign.maxon:35:3: Value 98 is outside the range of 'Index' (int(0 to 3)) — 'Index' does not hold every value of 'int(98 to 98)': cast it with 'as Index', which fails or converts a value outside 'Index', or give it a type that 'Index' holds
error E3005: specs/char-literal-to-int/error.tuple-assign.maxon:35:6: Value 98 is outside the range of 'Index' (int(0 to 3)) — 'Index' does not hold every value of 'int(98 to 98)': cast it with 'as Index', which fails or converts a value outside 'Index', or give it a type that 'Index' holds
```

<!-- test: error.tuple-assign2 -->
A program of the review of constant fits, `review-char/k4/tuple-assign2.maxon`, is refused: cannot assign a value of type 'Word' to variable 'i', which holds 'Index'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	var i = 1 as Index
	var j = 2 as Index
	let w = 98 as Word
	(i, j) = (w, w)
	print("{i} {j}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.tuple-assign2.maxon:36:3: cannot assign a value of type 'Word' to variable 'i', which holds 'Index' — 'Index' does not hold every value of 'Word': cast it with 'as Index', which fails or converts a value outside 'Index', or give it a type that 'Index' holds
error E3005: specs/char-literal-to-int/error.tuple-assign2.maxon:36:6: cannot assign a value of type 'Word' to variable 'j', which holds 'Index' — 'Index' does not hold every value of 'Word': cast it with 'as Index', which fails or converts a value outside 'Index', or give it a type that 'Index' holds
```

<!-- test: error.ext-abs -->
A program of the review of constant fits, `review-char/k5/ext-abs.maxon`, is refused: Cannot negate Self: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	function absolute() returns Full
		if self < 0 then return -self
		return self
	end 'absolute'
end 'int'

function main() returns ExitCode
	print("{(i64.min as Word).absolute()} {(-5 as Word).absolute()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.ext-abs.maxon:34:27: Cannot negate Self: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
```

<!-- test: error.ext-async -->
A program of the review of constant fits, `review-char/k5/ext-async.maxon`, is refused: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

extension int
	function good() returns Index
		if self > 2 or self < 0 then return 0
		let p = async idx(self + 1)
		return await p
	end 'good'
end 'int'

function main() returns ExitCode
	print("{(2 as Word).good()} {(98 as Word).good()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.ext-async.maxon:31:26: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
```

<!-- test: error.ext-async2 -->
A program of the review of constant fits, `review-char/k5/ext-async2.maxon`, is refused: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	function bad() returns Index
		let p = async idx(self + 1)
		return await p
	end 'bad'
end 'int'

function main() returns ExitCode
	print("{(2 as Word).bad()} {(98 as Word).bad()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.ext-async2.maxon:34:26: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
```

<!-- test: error.ext-bare-call -->
A program of the review of constant fits, `review-char/k5/ext-bare-call.maxon`, is refused: the result of '+' may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	function bad() returns Index
		return low() + 1
	end 'bad'

	function low() returns Word
		return self
	end 'low'
end 'int'

function main() returns ExitCode
	print("{(98 as Word).bad()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.ext-bare-call.maxon:34:16: the result of '+' may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3005: specs/char-literal-to-int/error.ext-bare-call.maxon:38:3: Cannot return 'Self' from function declared to return 'Word' — a member of an extension of `int` is compiled ONCE for every integer type, so its `Self` is none of them in particular: convert the value first, with 'try <value> as Word otherwise ...', which fails where the receiver's value is outside 'Word'
```

<!-- test: ext-bool -->
A program of the review of constant fits, `review-char/k5/ext-bool.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

extension bool
	function num() returns Index
		return 1 if self else 0
	end 'num'

	function same(o Self) returns bool
		return self == o and not self
	end 'same'
end 'bool'

function main() returns ExitCode
	print("{true.num()} {false.num()} {false.same(false)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 0 true
```

<!-- test: error.ext-closure2 -->
A program of the review of constant fits, `review-char/k5/ext-closure2.maxon`, is refused: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	function nested() returns Index
		if self > 2 or self < 0 then return 0
		return run(function() gives run(function() gives try self + 1 otherwise 0))
	end 'nested'
end 'int'

function main() returns ExitCode
	let w = 2 as Word
	print("{w.nested()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.ext-closure2.maxon:31:61: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
```

<!-- test: error.ext-closure3 -->
A program of the review of constant fits, `review-char/k5/ext-closure3.maxon`, is refused: the result of '+' may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	function first(a Word) returns Index
		if self > 2 or self < 0 then return 0
		return run(function() gives a + 1)
	end 'first'
end 'int'

function main() returns ExitCode
	print("{(1 as Word).first(98)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.ext-closure3.maxon:35:33: the result of '+' may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.ext-float -->
A program of the review of constant fits, `review-char/k5/ext-float.maxon`, with a value that is no constant, is refused: the value may not fit Real (0 to 1).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension float
	function neg() returns Self
		return -self
	end 'neg'

	function twice() returns Self
		return self * 2
	end 'twice'
end 'float'

function half() returns FullRangeFloat
	return 0.5
end 'half'

function main() returns ExitCode
	let r = half() as Real
	print("{r.neg()} {r.twice()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.ext-float.maxon:47:17: the value may not fit Real (0 to 1); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: ext-float-constant -->
The same extension runs over a constant that Real (0 to 1) holds, which is cast with no `try`.
```maxon
typealias Real = float(0.0 to 1.0)

extension float
	function neg() returns Self
		return -self
	end 'neg'

	function twice() returns Self
		return self * 2
	end 'twice'
end 'float'

function main() returns ExitCode
	let r = 0.5 as Real
	print("{r.neg()} {r.twice()}\n")
	return 0
end 'main'
```
```stdout
-0.5 1.0
```
```exitcode
0
```

<!-- test: error.ext-iface -->
A program of the review of constant fits, `review-char/k5/ext-iface.maxon`, is refused: Cannot return 'Self' from function declared to return 'Index'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

interface Low
	function low() returns Index
end 'Low'

extension int implements Low
	function low() returns Index
		if self > 3 or self < 0 then return 3
		return self
	end 'low'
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
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.ext-iface.maxon:31:3: Cannot return 'Self' from function declared to return 'Index' — a member of an extension of `int` is compiled ONCE for every integer type, so its `Self` is none of them in particular: convert the value first, with 'try <value> as Index otherwise ...', which fails where the receiver's value is outside 'Index'
```

<!-- test: error.ext-interp -->
A program of the review of constant fits, `review-char/k5/ext-interp.maxon`, is refused: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	function text() returns String
		return "{self + 1}"
	end 'text'
end 'int'

function main() returns ExitCode
	print("{(98 as Word).text()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.ext-interp.maxon:34:17: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
```

<!-- test: error.ext-loop -->
A program of the review of constant fits, `review-char/k5/ext-loop.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	function steps() returns Word
		let t = Four.create(value: 7)
		var n = 0 as Word
		for i in 0 upto self 'each'
			n = n xor (t.get(i as ElementIndex) as Word)
		end 'each'
		return n
	end 'steps'
end 'int'

function main() returns ExitCode
	print("{(98 as Word).steps()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.ext-loop.maxon:37:20: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
error E3057: specs/char-literal-to-int/error.ext-loop.maxon:37:23: the value may not fit ElementIndex (0 to 18446744073709551615); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/char-literal-to-int/error.ext-loop.maxon:37:40: the value may not fit Word (-9223372036854775808 to 9223372036854775807); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.ext-loop2 -->
A program of the review of constant fits, `review-char/k5/ext-loop2.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	function steps() returns Word
		let t = Four.create(value: 7)
		if self < 0 or self > 4 then return -1
		var n = 0 as Word
		for i in 0 upto self 'each'
			n = n xor (t.get(i as ElementIndex) as Word)
		end 'each'
		return n
	end 'steps'
end 'int'

function main() returns ExitCode
	print("{(98 as Word).steps()} {(3 as Word).steps()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.ext-loop2.maxon:38:20: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
error E3057: specs/char-literal-to-int/error.ext-loop2.maxon:38:23: the value may not fit ElementIndex (0 to 18446744073709551615); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/char-literal-to-int/error.ext-loop2.maxon:38:40: the value may not fit Word (-9223372036854775808 to 9223372036854775807); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.ext-neg-min -->
A program of the review of constant fits, `review-char/k5/ext-neg-min.maxon`, is refused: Cannot negate Self: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	function negated() returns Word
		return -self
	end 'negated'

	function absolute() returns Full
		if self < 0 then return -self
		return self
	end 'absolute'
end 'int'

function main() returns ExitCode
	print("{(i64.min as Word).negated()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.ext-neg-min.maxon:34:10: Cannot negate Self: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E2004: specs/char-literal-to-int/error.ext-neg-min.maxon:38:27: Cannot negate Self: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
```

<!-- test: error.ext-relation -->
A program of the review of constant fits, `review-char/k5/ext-relation.maxon`, is refused: type mismatch: 'cannot compare Self with Word'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	function gap(o Word) returns Full
		if self < o then return 0
		return self - o
	end 'gap'

	function mid(o Word) returns Word
		if self >= o then return self
		return self + (o - self) / 2
	end 'mid'
end 'int'

function main() returns ExitCode
	print("{(i64.max as Word).gap(i64.min)} {(i64.min as Word).mid(i64.max)} {(5 as Word).gap(3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.ext-relation.maxon:34:11: type mismatch: 'cannot compare Self with Word'
error E2004: specs/char-literal-to-int/error.ext-relation.maxon:35:15: Cannot operate on Self and Word: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E3005: specs/char-literal-to-int/error.ext-relation.maxon:39:11: type mismatch: 'cannot compare Self with Word'
error E2004: specs/char-literal-to-int/error.ext-relation.maxon:40:20: Cannot operate on Word and Self: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
```

<!-- test: error.ext-self-requires -->
A program of the review of constant fits, `review-char/k5/ext-self-requires.maxon`, is refused: Cannot return 'Self' from function declared to return 'Index'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	function near() returns Index requires self >= 0 requires self < 4
		return self
	end 'near'
end 'int'

function main() returns ExitCode
	let w = 98 as Word
	print("{w.near()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.ext-self-requires.maxon:34:3: Cannot return 'Self' from function declared to return 'Index' — a member of an extension of `int` is compiled ONCE for every integer type, so its `Self` is none of them in particular: convert the value first, with 'try <value> as Index otherwise ...', which fails where the receiver's value is outside 'Index'
error E3976: specs/char-literal-to-int/error.ext-self-requires.maxon:40:16: this call of 'near' does not prove 'self < 4' of its precondition 'requires self < 4', where 'self' is 'w': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
```

<!-- test: error.ext-static-const -->
A program of the review of constant fits, `review-char/k5/ext-static-const.maxon`, is refused: Cannot cast from Character to Self.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	static function made() returns Self throws ParseError
		return try 'a' as Self otherwise throw ParseError.invalidFormat
	end 'made'

	static function made2() returns Self throws ParseError
		return try ('a' + 1) as Self otherwise throw ParseError.invalidFormat
	end 'made2'
end 'int'

function main() returns ExitCode
	print("{try Index.made2() otherwise 1} {try Byt.made2() otherwise 1} {try int.made2() otherwise 1}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3009: specs/char-literal-to-int/error.ext-static-const.maxon:34:18: Cannot cast from Character to Self
```

<!-- test: error.ext-static-self -->
A program of the review of constant fits, `review-char/k5/ext-static-self.maxon`, is refused: a cast cannot take another cast as its operand.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	static function up(v Word) returns Word
		return try (v as Self) as Word otherwise -1
	end 'up'
end 'int'

function main() returns ExitCode
	print("{Index.up(98)} {Index.up(2)} {int.up(98)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2079: specs/char-literal-to-int/error.ext-static-self.maxon:34:26: a cast cannot take another cast as its operand — cast directly to 'Word'
```

<!-- test: error.ext-unsigned-neg -->
A program of the review of constant fits, `review-char/k5/ext-unsigned-neg.maxon`, is refused: the value may not fit Word (-9223372036854775808 to 9223372036854775807).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	function isSmall() returns Word
		let t = Four.create(value: 7)
		if self < 4 and self >= 0 then return t.get(self as ElementIndex) as Word
		return -1
	end 'isSmall'

	function full() returns Full
		if self < 0 then return 0
		return self as Full
	end 'full'
end 'int'

function main() returns ExitCode
	let b = u64.max as Full
	print("{b.isSmall()} {b.full()} {(250 as Byt).full()} {(250 as Pat8).full()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.ext-unsigned-neg.maxon:35:69: the value may not fit Word (-9223372036854775808 to 9223372036854775807); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.closurecapture2 -->
A program of the review of constant fits, `review-char/k6/closurecapture2.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	var i = 1 as Index
	let f = function() returns Index gives i
	i = 'a' + 1
	print("{i}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.closurecapture2.maxon:35:2: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: const-array -->
A program of the review of constant fits, `review-char/k6/const-array.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	let xs = [0 - i64.min, 1]
	for x in xs 'q'
		print("{x} {x > 0}\n")
	end 'q'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775808 true
1 true
```

<!-- test: const-iface -->
A program of the review of constant fits, `review-char/k6/const-iface.maxon`: it compiles, and runs as the
interpreter runs it. `2^63` hashes as the pattern it is, under the signed alias and under the unsigned one.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	let z = 0 - i64.min
	let signed = i64.min as Word
	let unsigned = 9223372036854775808 as Full
	print("{z.toString()} {z.hash() == signed.hash()} {z.hash() == unsigned.hash()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775808 true true
```

<!-- test: const-neg-print -->
A program of the review of constant fits, `review-char/k6/const-neg-print.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	let z = 0 - i64.min
	let f = z as Full
	let s = "{z}"
	print("{z} {f} {z == f} {s}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775808 9223372036854775808 true 9223372036854775808
```

<!-- test: error.ext-closure -->
A program of the review of constant fits, `review-char/k6/ext-closure.maxon`, is refused: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	function shadow(limit Word) returns Index
		if limit > 2 or limit < 0 then return 0
		return run(function() gives self + 1)
	end 'shadow'
end 'int'

function main() returns ExitCode
	let w = 98 as Word
	print("{w.shadow(1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.ext-closure.maxon:35:36: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
```

<!-- test: error.ext-loop2-ran -->
A program of the review of constant fits, `review-char/k6/ext-loop2.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

extension int
	function steps() returns Count
		let t = Four.create(value: 7)
		if self < 0 or self > 4 then return 1000
		var n = 0 as Count
		for i in 0 upto self 'each'
			n = n xor t.get(i as ElementIndex)
		end 'each'
		return n
	end 'steps'
end 'int'

function main() returns ExitCode
	print("{(98 as Word).steps()} {(3 as Word).steps()} {(4 as Word).steps()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.ext-loop2-ran.maxon:30:19: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
error E3057: specs/char-literal-to-int/error.ext-loop2-ran.maxon:30:22: the value may not fit ElementIndex (0 to 18446744073709551615); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.ext-match -->
A program of the review of constant fits, `review-char/k6/ext-match.maxon`, is refused: match arms give incompatible types: 'int' vs 'Self'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

extension int
	function cls() returns Index
		return match self 's'
			0 to 3 gives self
			4 to 6 gives self - 3
			default gives 0
		end 's'
	end 'cls'
end 'int'

function main() returns ExitCode
	print("{(98 as Word).cls()} {(3 as Word).cls()} {(-98 as Word).cls()} {(6 as Word).cls()} {(u64.max as Full).cls()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.ext-match.maxon:26:10: match arms give incompatible types: 'int' vs 'Self'
error E2004: specs/char-literal-to-int/error.ext-match.maxon:28:22: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
```

<!-- test: error.ext-mutates-loop -->
A program of the review of constant fits, `review-char/k6/ext-mutates-loop.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension Array
	function fill(mutates self, v Element) where Element implements Copyable
		for mutates x in self 'each'
			x = v.clone()
		end 'each'
	end 'fill'
end 'Array'

function main() returns ExitCode
	var xs = Indexes.filled(2, value: 0)
	xs.fill('a' + 1)
	for x in xs 'p'
		print("{x}\n")
	end 'p'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.ext-mutates-loop.maxon:42:5: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: ext-static-const -->
A program of the review of constant fits, `review-char/k6/ext-static-const.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

extension int
	static function made() returns Self throws ParseError
		return try ('a' + 1) as Self otherwise throw ParseError.invalidFormat
	end 'made'
end 'int'

function main() returns ExitCode
	print("{try Index.made() otherwise 1} {try Byt.made() otherwise 1} {try int.made() otherwise 1}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 98 98
```

<!-- test: error.k6-ext-static-self -->
A program of the review of constant fits, `review-char/k6/ext-static-self.maxon`, is refused: the value may not fit Word (-9223372036854775808 to 9223372036854775807).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	static function up(v Word) returns Word
		let s = try v as Self otherwise panic("none")
		return s as Word
	end 'up'
end 'int'

function main() returns ExitCode
	print("{Byt.up(98)} {Index.up(2)} {int.up(98)}\n")
	print("{Index.up(98)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.k6-ext-static-self.maxon:35:12: the value may not fit Word (-9223372036854775808 to 9223372036854775807); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: ext-unsigned-neg-ran -->
A program of the review of constant fits, `review-char/k6/ext-unsigned-neg.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

extension int
	function isSmall() returns Count
		let t = Four.create(value: 7)
		if self < 4 and self >= 0 then return t.get(self as ElementIndex)
		return 1000
	end 'isSmall'

	function full() returns Full
		if self < 0 then return 0
		return self as Full
	end 'full'
end 'int'

function main() returns ExitCode
	let b = u64.max as Full
	print("{b.isSmall()} {b.full()} {(250 as Byt).full()} {(250 as Pat8).full()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1000 18446744073709551615 250 250
```

<!-- test: error.mut-bool -->
A program of the review of constant fits, `review-char/k6/mut-bool.maxon`, is refused: cannot assign a value of type 'String' to variable 'x', which holds 'Index'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	var xs = Indexes.filled(1, value: 1)
	for mutates x in xs 'p'
		x = "text"
	end 'p'
	print("{xs.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.mut-bool.maxon:35:3: cannot assign a value of type 'String' to variable 'x', which holds 'Index'
```

<!-- test: error.mut-brand -->
A program of the review of constant fits, `review-char/k6/mut-brand.maxon`, is refused: cannot assign a value of type 'Meters' to variable 'x', which holds 'Index'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

typealias Meters = int(0 to 3)

function main() returns ExitCode
	var xs = Indexes.filled(1, value: 1)
	let m = 2 as Meters
	for mutates x in xs 'p'
		x = m
	end 'p'
	print("{xs.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.mut-brand.maxon:38:3: cannot assign a value of type 'Meters' to variable 'x', which holds 'Index' — cast the value with 'as Index'
```

<!-- test: mut-char -->
A program of the review of constant fits, `review-char/k6/mut-char.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	var xs = Words.filled(1, value: 1)
	for mutates x in xs 'p'
		x = 'a'
	end 'p'
	for x in xs 'q'
		print("{x}\n")
	end 'q'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
97
```

<!-- test: error.mut-string -->
A program of the review of constant fits, `review-char/k6/mut-string.maxon`, is refused: cannot assign a value of type 'int' to variable 'x', which holds 'String'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

typealias Strings = Array with String

function main() returns ExitCode
	var xs = Strings.filled(1, value: "a")
	for mutates x in xs 'p'
		x = 98
	end 'p'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.mut-string.maxon:37:3: cannot assign a value of type 'int' to variable 'x', which holds 'String'
```

<!-- test: k7-const-array -->
A program of the review of constant fits, `review-char/k7/const-array.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

let table = ['a' + 1, 'b' + 1]

function main() returns ExitCode
	for x in table 'each'
		print("{x} {idx((x - 97) as Index)}\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
98 1
99 2
```

<!-- test: error.const-char -->
A program of the review of constant fits, `review-char/k7/const-char.maxon`, is refused: Cannot operate on Character and int.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

let letter = 'a'

let sum = letter + 1

function main() returns ExitCode
	print("{sum}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.const-char.maxon:34:18: Cannot operate on Character and int
```

<!-- test: error.const-dep -->
A program of the review of constant fits, `review-char/k7/const-dep.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

let base = 'a' - 97

let low = base + 98

let held = low as Index

function main() returns ExitCode
	print("{held}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.const-dep.maxon:36:16: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.const-dep2 -->
A program of the review of constant fits, `review-char/k7/const-dep2.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

let base = 'a' - 97

let low = base + 98

function give() returns Index
	return low
end 'give'

function main() returns ExitCode
	print("{give()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.const-dep2.maxon:37:2: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.const-index -->
A program of the review of constant fits, `review-char/k7/const-index.maxon`, is refused: Value 98 is outside the range of the indices of 'FixedArray with 4' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

let low = 'a' + 1

function main() returns ExitCode
	let t = Four.create(value: 7)
	print("{t.get(low)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.const-index.maxon:36:16: Value 98 is outside the range of the indices of 'FixedArray with 4' (int(0 to 3))
```

<!-- test: const-index2 -->
A program of the review of constant fits, `review-char/k7/const-index2.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

let low = ('a' - 95) as Index

function main() returns ExitCode
	let t = Four.create(value: 7)
	print("{t.get(low as ElementIndex)} {t.get('a' - 95)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 7
```

<!-- test: error.const-table -->
A program of the review of constant fits, `review-char/k7/const-table.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

let table = Indexes from ['a' + 1]

function main() returns ExitCode
	for x in table 'each'
		print("{x}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.const-table.maxon:32:27: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: exitcode -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
A program of the review of constant fits, `review-char/k7/exitcode.maxon`: it compiles, and runs as the interpreter runs it. The value `'a' + 1000` is 1097, which `ExitCode` holds only where it spans `int(0 to 4294967295)`: on Linux, macOS and WASI it is refused (E3005), which `exitcode-on-posix` pins with a value the range admits.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	if 'a' == 98 then return 'a' + 1000
	print("x\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
x
```

<!-- test: exitcode-on-posix -->
<!-- unsupported-targets: x64-windows -->
A program of the review of constant fits, `review-char/k7/exitcode.maxon`: it compiles, and runs as the interpreter runs it: the POSIX half of `exitcode`, whose `'a' + 1000` is past `ExitCode`'s `int(0 to 255)` there, so it adds 100.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	if 'a' == 98 then return 'a' + 100
	print("x\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
x
```

<!-- test: exitcode2 -->
A program of the review of constant fits, `review-char/k7/exitcode2.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	if 'a' == 97 then return 'a' + 1
	return 0
end 'main'
```
```exitcode
98
```

<!-- test: error.exitcode3 -->
A program of the review of constant fits, `review-char/k7/exitcode3.maxon`, is refused: Value 4294967392 is outside the range of 'ExitCode', which the diagnostic prints as the target's own: `int(0 to 4294967295)` on Windows, `int(0 to 255)` elsewhere.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	if 'a' == 97 then return 'a' + 4294967295
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.exitcode3.maxon:33:20: Value 4294967392 is outside the range of 'ExitCode' (int(0 to 255))
```
```Maxoncstderr:x64-windows
error E3005: specs/char-literal-to-int/error.exitcode3.maxon:33:20: Value 4294967392 is outside the range of 'ExitCode' (int(0 to 4294967295))
```

<!-- test: error.field-default2 -->
A program of the review of constant fits, `review-char/k7/field-default2.maxon`, is refused: Expected default value: a bool or string literal, 'Type.member', 'Type.member(...)', or an expression cast with 'as': 'var name = expr as Type'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

type Holder
	export var i = 'a' + 1

	static function create() returns Self
		return Self{}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	print("{idx(h.i as Index)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.field-default2.maxon:33:17: Expected default value: a bool or string literal, 'Type.member', 'Type.member(...)', or an expression cast with 'as': 'var name = expr as Type'.
```

<!-- test: error.nested-cond -->
A program of the review of constant fits, `review-char/k7/nested-cond.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let w = 5 as Word
	print("{idx(1 if w == 1 else (2 if w == 2 else 'a' + 1))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.nested-cond.maxon:34:10: Value 98 is outside the range of 'Index' (int(0 to 3)) — 'Index' does not hold every value of 'int(1 to 98)': cast it with 'as Index', which fails or converts a value outside 'Index', or give it a type that 'Index' holds
```

<!-- test: error.nested-cond2 -->
A program of the review of constant fits, `review-char/k7/nested-cond2.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let w = 5 as Word
	let r = 1 if w == 1 else (2 if w == 2 else 'a' + 1)
	print("{r}\n")
	let t = Four.create(value: 7)
	if r < 4 then print("{t.get(r as ElementIndex)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.nested-cond2.maxon:37:29: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.otherwise-block -->
A program of the review of constant fits, `review-char/k7/otherwise-block.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Bad implements Error
	bad
end 'Bad'

function fails() returns Word throws Bad
	throw Bad.bad
end 'fails'

function main() returns ExitCode
	let t = Four.create(value: 7)
	var r = 1 as Word
	r = try fails() otherwise 'a' + 1
	print("{r}\n")
	print("{t.get(r as ElementIndex)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.otherwise-block.maxon:45:15: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
error E3057: specs/char-literal-to-int/error.otherwise-block.maxon:45:18: the value may not fit ElementIndex (0 to 18446744073709551615); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.otherwise-span -->
A program of the review of constant fits, `review-char/k7/otherwise-span.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Bad implements Error
	bad
end 'Bad'

function fails() returns Index throws Bad
	throw Bad.bad
end 'fails'

function main() returns ExitCode
	let t = Four.create(value: 7)
	let r = try fails() otherwise 'a' - 94
	print("{r} {t.get(r as ElementIndex)}\n")
	let q = try fails() otherwise ('a' + 1) as Index
	print("{q}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.otherwise-span.maxon:44:42: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.raw-arith -->
A program of the review of constant fits, `review-char/k7/raw-arith.maxon`, is refused: Cannot operate on Tok and Character.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	first = 'a' + 1
	second
end 'Tok'

function main() returns ExitCode
	let t = Tok.second
	print("{t + 'a'} {Tok.first + 'a'} {t < 'a'} {Tok.first == 98}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.raw-arith.maxon:39:12: Cannot operate on Tok and Character
```

<!-- test: error.raw-arith2 -->
A program of the review of constant fits, `review-char/k7/raw-arith2.maxon`, is refused: Cannot operate on Tok and Character.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	first = 'a' + 1
	second
end 'Tok'

function main() returns ExitCode
	print("{idx(Tok.first - 'a')} {idx(Tok.first)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.raw-arith2.maxon:38:24: Cannot operate on Tok and Character
```

<!-- test: error.raw-arith3 -->
A program of the review of constant fits, `review-char/k7/raw-arith3.maxon`, is refused: Cannot operate on Tok and Character.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	first = 'a' + 1
	second
end 'Tok'

function main() returns ExitCode
	let t = Tok.second
	print("{idx((t - 'a') as Index)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.raw-arith3.maxon:39:17: Cannot operate on Tok and Character
```

<!-- test: raw-bare -->
A program of the review of constant fits, `review-char/k7/raw-bare.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Tok
	first = 'a'
	second = 'b'
end 'Tok'

function main() returns ExitCode
	print("{Tok.first.rawValue} {Tok.second.rawValue}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a b
```

<!-- test: error.raw-dup -->
A program of the review of constant fits, `review-char/k7/raw-dup.maxon`, is refused: duplicate raw value: '98'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	first = 'a' + 1
	second = 98
end 'Tok'

function main() returns ExitCode
	print("{Tok.first.rawValue}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3031: specs/char-literal-to-int/error.raw-dup.maxon:34:2: duplicate raw value: '98'
```

<!-- test: error.raw-fromraw -->
A program of the review of constant fits, `review-char/k7/raw-fromraw.maxon`, is refused: no enum case with raw value '123': 'Tok'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	first = 'a' + 1
	second
end 'Tok'

function main() returns ExitCode
	let t = try Tok.fromRawValue('b' + 1) otherwise Tok.first
	let u = try Tok.fromRawValue('z' + 1) otherwise Tok.first
	print("{t.rawValue} {u.rawValue} {t.ordinal}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3034: specs/char-literal-to-int/error.raw-fromraw.maxon:39:18: no enum case with raw value '123': 'Tok'
```

<!-- test: raw-max -->
A program of the review of constant fits, `review-char/k7/raw-max.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Tok
	first = i64.max - 'a' + 'a'
	second
end 'Tok'

function main() returns ExitCode
	print("{Tok.first.rawValue} {Tok.second.rawValue}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775807 9223372036854775808
```

<!-- test: error.raw-max2 -->
A program of the review of constant fits, `review-char/k7/raw-max2.maxon`, is refused: raw value type mismatch: no 64-bit integer type holds both -1 of 'second' and 18446744073709551518 of 'first'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	first = u64.max - 'a'
	second = 'a' - 98
end 'Tok'

function main() returns ExitCode
	let t = Tok.first
	let u = Tok.second
	print("{t.rawValue} {u.rawValue} {t.rawValue > u.rawValue}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3032: specs/char-literal-to-int/error.raw-max2.maxon:34:2: raw value type mismatch: no 64-bit integer type holds both -1 of 'second' and 18446744073709551518 of 'first'; change one, so that every raw value is within i64.min to i64.max or every one is within 0 to u64.max
```

<!-- test: error.raw-mixed -->
A program of the review of constant fits, `review-char/k7/raw-mixed.maxon`, is refused: raw value type mismatch: 'expected Character, got int'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	first = 'a'
	second = 'a' + 1
end 'Tok'

function main() returns ExitCode
	print("{Tok.first.rawValue} {Tok.second.rawValue}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3032: specs/char-literal-to-int/error.raw-mixed.maxon:34:2: raw value type mismatch: 'expected Character, got int'
```

<!-- test: error.static-let -->
A program of the review of constant fits, `review-char/k7/static-let.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

type Holder
	static let base = 'a' + 1
	static let next = base + 1
	static let low = base - 'a'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Holder'

function main() returns ExitCode
	print("{Holder.next} {idx(Holder.low)} {idx(Holder.base)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.static-let.maxon:43:42: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.try-arith -->
A program of the review of constant fits, `review-char/k7/try-arith.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let w = i64.max as Word
	let r = try w + 'a' otherwise 'a' + 1
	print("{r}\n")
	print("{idx(r as Index)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.try-arith.maxon:36:16: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.tuple-place -->
A program of the review of constant fits, `review-char/k7/tuple-place.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function tup(p (Index, Index)) returns Index
	return p.0
end 'tup'

function main() returns ExitCode
	print("{tup(('a' + 1, 1))} {tup((1, 'a' - 'b' + 4))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.tuple-place.maxon:37:15: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: union-raw -->
A program of the review of constant fits, `review-char/k7/union-raw.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

union Tok
	first(v Index) = 'a' + 1
	second = 'b' + 1
end 'Tok'

function main() returns ExitCode
	let t = Tok.first(1)
	print("{t.rawValue}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
98
```

<!-- test: error.while-count -->
A program of the review of constant fits, `review-char/k7/while-count.maxon`, is refused: A var cannot start from a number of 'int(94 to 97)', a range that no alias names: write 'var name = expr as Type'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let t = Four.create(value: 7)
	var i = 'a' - 97 as Index
	while i < 'a' - 94 'w'
		i = i + 1
	end 'w'
	print("{i}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.while-count.maxon:34:10: A var cannot start from a number of 'int(94 to 97)', a range that no alias names: write 'var name = expr as Type'.
error E3005: specs/char-literal-to-int/error.while-count.maxon:34:19: Value 97 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.while-count2 -->
A program of the review of constant fits, `review-char/k7/while-count2.maxon`, is refused: Value 97 is outside the range of the indices of 'FixedArray with 4' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let t = Four.create(value: 7)
	var i = ('a' - 97) as Word
	while i < 'a' 'w'
		i = i + 1
	end 'w'
	print("{i}\n")
	print("{t.get(i as ElementIndex)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.while-count2.maxon:39:18: Value 97 is outside the range of the indices of 'FixedArray with 4' (int(0 to 3))
```

<!-- test: error.alias-arg -->
A program of the review of constant fits, `review-char/k8/alias-arg.maxon`, is refused: Cannot cast from Character to int.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let cp = 'a' as Codepoint
	print("{cp}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3009: specs/char-literal-to-int/error.alias-arg.maxon:33:15: Cannot cast from Character to int
```

<!-- test: alias-kept -->
A program of the review of constant fits, `review-char/k8/alias-kept.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function main() returns ExitCode
	let n = 5
	let b = 5 as Byt
	let s = 'a' + b
	let q = idx((s - 101) as Index)
	print("{s} {q} {'a' + n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
102 1 102
```

<!-- test: codepoint-diff -->
A program of the review of constant fits, `review-char/k8/codepoint-diff.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	let cp = 98 as Codepoint
	print("{cp - 'a'} {'z' - cp} {cp + 'a'} {cp and 'a'}\n")
	let i = (cp - 'a') as Index
	print("{i}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 24 195 96
1
```

<!-- test: error.cond-comp -->
A program of the review of constant fits, `review-char/k8/cond-comp.maxon`, is refused in the branch its target compiles: Value 98 where `os(Windows)` holds (the first branch adds 1), Value 99 elsewhere (the `#else` branch adds 2).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	#if os(Windows)
		print("{idx('a' + 1)}\n")
	#else
		print("{idx('a' + 2)}\n")
	#endif
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.cond-comp.maxon:36:11: Value 99 is outside the range of 'Index' (int(0 to 3))
```
```Maxoncstderr:x64-windows
error E3005: specs/char-literal-to-int/error.cond-comp.maxon:34:11: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.cond-comp2 -->
A program of the review of constant fits, `review-char/k8/cond-comp2.maxon`, is refused in the constant its target compiles: Value 98 where `os(Windows)` holds (the first branch adds 1), Value 99 elsewhere (the `#else` branch adds 2).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

#if os(Windows)
	let big = 'a' + 1
#else
	let big = 'a' + 2
#endif

function main() returns ExitCode
	print("{idx(big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.cond-comp2.maxon:39:10: Value 99 is outside the range of 'Index' (int(0 to 3))
```
```Maxoncstderr:x64-windows
error E3005: specs/char-literal-to-int/error.cond-comp2.maxon:39:10: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.hash-fullmap -->
A program of the review of constant fits, `review-char/k8/hash-fullmap.maxon`, is refused: throwing function requires try: 'insert'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

typealias ByFull = Map with Full, Word

function main() returns ExitCode
	var m = ByFull.create()
	for i in 0 to 50 'fill'
		m.insert(u64.max - 50 + i, value: i)
		m.insert(i as Full, value: i)
	end 'fill'
	print("{m.count()} {try m.get(u64.max) otherwise 99} {try m.get(0) otherwise 99}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.hash-fullmap.maxon:37:5: throwing function requires try: 'insert'
error E3057: specs/char-literal-to-int/error.hash-fullmap.maxon:38:5: throwing function requires try: 'insert'
```

<!-- test: error.hash-map -->
A program of the review of constant fits, `review-char/k8/hash-map.maxon`, is refused: throwing function requires try: 'insert'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

typealias ByWord = Map with Word, Word

function main() returns ExitCode
	var m = ByWord.create()
	for i in -50 to 50 'fill'
		m.insert(i, value: i)
		m.insert(i64.min + 50 + i, value: i)
		m.insert(i64.max - 50 + i, value: i)
	end 'fill'
	print("{m.count()} {try m.get(i64.min) otherwise 99} {try m.get(i64.max) otherwise 99} {try m.get(-1) otherwise 99}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.hash-map.maxon:37:5: throwing function requires try: 'insert'
error E3057: specs/char-literal-to-int/error.hash-map.maxon:38:5: throwing function requires try: 'insert'
error E3057: specs/char-literal-to-int/error.hash-map.maxon:39:5: throwing function requires try: 'insert'
```

<!-- test: hash -->
A program of the review of constant fits, `review-char/k8/hash.maxon`: it compiles, and runs as the interpreter runs it. One value
hashes alike through every alias and as a constant.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function h(constant HashValue, v Word)
	print("{v} {constant == v.hash()}\n")
end 'h'

function main() returns ExitCode
	h((0 as Word).hash(), v: 0)
	h((1 as Word).hash(), v: 1)
	h((-1 as Word).hash(), v: -1)
	h((i64.min as Word).hash(), v: i64.min)
	h((i64.min + 1 as Word).hash(), v: i64.min + 1)
	h((i64.max as Word).hash(), v: i64.max)
	h((4294967295 as Word).hash(), v: 4294967295)
	h((4294967296 as Word).hash(), v: 4294967296)
	h((4294967297 as Word).hash(), v: 4294967297)
	h((-4294967296 as Word).hash(), v: -4294967296)
	h((-4294967297 as Word).hash(), v: -4294967297)
	h((-4294967295 as Word).hash(), v: -4294967295)
	h((2147483647 as Word).hash(), v: 2147483647)
	h((-2147483648 as Word).hash(), v: -2147483648)
	h((-2147483649 as Word).hash(), v: -2147483649)
	h((1234567890123456789 as Word).hash(), v: 1234567890123456789)
	h((-1234567890123456789 as Word).hash(), v: -1234567890123456789)
	h((6148914691236517205 as Word).hash(), v: 6148914691236517205)
	let f = u64.max as Full
	let g = 9223372036854775808 as Full
	let b = 250 as Byt
	let p = u64.max as Pat
	let minusOne = -1 as Word
	let lowest = i64.min as Word
	let byteValue = 250 as Word
	let character = 98 as Word
	let index = 2 as Word
	print("{f.hash() == minusOne.hash()} {g.hash() == lowest.hash()} {b.hash() == byteValue.hash()} ")
	print("{p.hash() == minusOne.hash()} {98.hash() == character.hash()} {(2 as Index).hash() == index.hash()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 true
1 true
-1 true
-9223372036854775808 true
-9223372036854775807 true
9223372036854775807 true
4294967295 true
4294967296 true
4294967297 true
-4294967296 true
-4294967297 true
-4294967295 true
2147483647 true
-2147483648 true
-2147483649 true
1234567890123456789 true
-1234567890123456789 true
6148914691236517205 true
true true true true true true
```

<!-- test: mixed-char -->
A program of the review of constant fits, `review-char/k8/mixed-char.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	print("{1 + 'a' + 'b'} {('a' + 1) + 'b'} {'a' + ('b' + 1)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
196 196 196
```

<!-- test: raw-arith -->
A program of the review of constant fits, `review-char/k8/raw-arith.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

enum Tok
	first = 'a' + 1
	second
end 'Tok'

function main() returns ExitCode
	let t = Tok.second
	print("{t + 97} {Tok.first + 97} {t < 98} {Tok.first == 98}\n")
	print("{idx((t - 97) as Index)} {idx(Tok.first - 97)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
196 195 false true
2 1
```

<!-- test: error.k8-raw-arith2 -->
A program of the review of constant fits, `review-char/k8/raw-arith2.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	first = 'a' + 1
	second
end 'Tok'

function main() returns ExitCode
	print("{idx(Tok.first)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.k8-raw-arith2.maxon:38:10: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: raw-count -->
A program of the review of constant fits, `review-char/k8/raw-count.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Tok
	first = i64.max
	second
end 'Tok'

function main() returns ExitCode
	let t = Tok.second
	print("{t.rawValue} {Tok.second.rawValue} {t.rawValue > 0}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775808 9223372036854775808 true
```

<!-- test: error.raw-num -->
A program of the review of constant fits, `review-char/k8/raw-num.maxon`, is refused: raw value type mismatch: no 64-bit integer type holds both -1 of 'second' and 18446744073709551518 of 'first'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	first = 18446744073709551518
	second = -1
end 'Tok'

function main() returns ExitCode
	let t = Tok.first
	let u = Tok.second
	print("{t.rawValue} {u.rawValue} {t.rawValue > u.rawValue}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3032: specs/char-literal-to-int/error.raw-num.maxon:34:2: raw value type mismatch: no 64-bit integer type holds both -1 of 'second' and 18446744073709551518 of 'first'; change one, so that every raw value is within i64.min to i64.max or every one is within 0 to u64.max
```

<!-- test: error.raw-span-oob -->
A program of the review of constant fits, `review-char/k8/raw-span-oob.maxon`, is refused: raw value type mismatch: no 64-bit integer type holds both -1 of 'second' and 18446744073709551518 of 'first'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	first = u64.max - 97
	second = -1
end 'Tok'

function main() returns ExitCode
	let table = Four.create(value: 7)
	var t = Tok.second
	if table.get(1) == 7 then t = Tok.first
	let r = t.rawValue
	if r >= 0 then print("not negative\n")
	if r < 4 and r >= -1 'small'
		print("{(r + 1) / 2}\n")
		print("{table.get((r + 1) as ElementIndex)}\n")
	end 'small'
	return 0
end 'main'
```
```maxoncstderr
error E3032: specs/char-literal-to-int/error.raw-span-oob.maxon:34:2: raw value type mismatch: no 64-bit integer type holds both -1 of 'second' and 18446744073709551518 of 'first'; change one, so that every raw value is within i64.min to i64.max or every one is within 0 to u64.max
```

<!-- test: error.raw-span -->
A program of the review of constant fits, `review-char/k8/raw-span.maxon`, is refused: raw value type mismatch: no 64-bit integer type holds both -1 of 'second' and 18446744073709551518 of 'first'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	first = u64.max - 97
	second = -1
end 'Tok'

function main() returns ExitCode
	let v = Tok.first.rawValue
	let t = Tok.first
	let r = t.rawValue
	let f = try r as Full otherwise 5
	let w = try r as Word otherwise 5
	print("{v} {r} {f} {w}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3032: specs/char-literal-to-int/error.raw-span.maxon:34:2: raw value type mismatch: no 64-bit integer type holds both -1 of 'second' and 18446744073709551518 of 'first'; change one, so that every raw value is within i64.min to i64.max or every one is within 0 to u64.max
```

<!-- test: self-code -->
A program of the review of constant fits, `review-char/k8/self-code.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	let c = "abc".byteAt(1)
	let d = c - 'a'
	print("{d} {c == 'b'}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 true
```

<!-- test: static-let -->
A program of the review of constant fits, `review-char/k8/static-let.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

type Holder
	static let base = 'a' + 1
	static let next = base + 1
	static let low = base - 'a'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Holder'

function main() returns ExitCode
	print("{Holder.next} {idx(Holder.low)} {Holder.base}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
99 1 98
```

<!-- test: error.tup-literal-order -->
A program of the review of constant fits, `review-char/k8/tup-literal-order.maxon`, is refused: operator '-' is not defined for type 'Character'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let p = ('a' + 1, 'b' - 'a' + 98)
	let (x, y) = p
	print("{x} {y}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.tup-literal-order.maxon:33:24: operator '-' is not defined for type 'Character'
```

<!-- test: error.enum-cmp-oob -->
A program of the review of constant fits, `review-char/k9/enum-cmp-oob.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function cmp(v Tok, w Count, t Four) returns Count
	if w <= v then return t.get(w as ElementIndex)
	return 1000
end 'cmp'

function main() returns ExitCode
	print("{cmp(Tok.big, w: 90, t: Four.create(value: 7))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.enum-cmp-oob.maxon:38:29: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: enum-cmp -->
A program of the review of constant fits, `review-char/k9/enum-cmp.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Tok
	zero = 0
	big = 98
end 'Tok'

function cmp(v Tok, w Word) returns Word
	if w <= v then return 1
	return w
end 'cmp'

function main() returns ExitCode
	print("{cmp(Tok.big, w: 5)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: error.enum-float -->
A program of the review of constant fits, `review-char/k9/enum-float.maxon`, is refused: the value may not fit Real (0 to 1).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function plus(v Tok) returns Real
	return (v + 0.5) as Real
end 'plus'

function main() returns ExitCode
	print("{plus(Tok.big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.enum-float.maxon:38:19: the value may not fit Real (0 to 1); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.enum-loop -->
A program of the review of constant fits, `review-char/k9/enum-loop.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function sum(v Tok, t Four) returns Count
	var n = 0 as Count
	for i in 0 to v + 1 'each'
		n = n xor t.get(i as ElementIndex)
	end 'each'
	return n
end 'sum'

function main() returns ExitCode
	print("{sum(Tok.big, t: Four.create(value: 7))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.enum-loop.maxon:40:18: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: enum-right-refused -->
A program of the review of constant fits, `review-char/k9/enum-right-refused.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Tok
	first = 98
	second = 99
end 'Tok'

function plus(v Tok) returns Word
	return v + 1
end 'plus'

function main() returns ExitCode
	print("{plus(Tok.second)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
100
```

<!-- test: error.enum-span-arg -->
A program of the review of constant fits, `review-char/k9/enum-span-arg.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function pick(v Tok) returns Index
	return idx(v)
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.enum-span-arg.maxon:38:9: Value 98 is outside the range of 'Index' (int(0 to 3)) — 'Index' does not hold every value of 'int(0 to 98)': cast it with 'as Index', which fails or converts a value outside 'Index', or give it a type that 'Index' holds
```

<!-- test: error.enum-span-bound -->
A program of the review of constant fits, `review-char/k9/enum-span-bound.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function pick(v Tok, t Four) returns Count
	if v + 1 < 5 and v + 1 > 0 then return t.get((v + 1) as ElementIndex)
	return 1000
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.big, t: Four.create(value: 7))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.enum-span-bound.maxon:38:46: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.enum-span-call -->
A program of the review of constant fits, `review-char/k9/enum-span-call.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function make() returns Tok
	return Tok.big
end 'make'

function main() returns ExitCode
	print("{(make() + 1) as Index}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.enum-span-call.maxon:42:23: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.enum-span-cast -->
A program of the review of constant fits, `review-char/k9/enum-span-cast.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function pick(v Tok) returns Index
	return (v + 1) as Index
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.enum-span-cast.maxon:38:17: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.enum-span-counted -->
A program of the review of constant fits, `review-char/k9/enum-span-counted.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	a
	b
	c
	d
	e
	f
end 'Tok'

typealias Two = FixedArray with 2 Count

function pick(v Tok, t Two) returns Count
	return t.get((v * 1) as ElementIndex)
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.f, t: Two.create(value: 7))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.enum-span-counted.maxon:44:14: throwing function requires try: 'get' — its index is not proven inside the fixed array's 2 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 1)`
```

<!-- test: error.enum-span-div -->
A program of the review of constant fits, `review-char/k9/enum-span-div.maxon`, is refused: the divisor of '/' may be 0.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function pick(v Tok) returns Word
	return 10 / (1 - v)
end 'pick'

function pick2(v Tok) returns Word
	let one = v + 0
	return 10 / (one - 98 + 0)
end 'pick2'

function main() returns ExitCode
	print("{pick(Tok.big)}\n")
	print("{pick2(Tok.big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.enum-span-div.maxon:38:12: the divisor of '/' may be 0; handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/char-literal-to-int/error.enum-span-div.maxon:43:12: the divisor of '/' may be 0; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.enum-span-divisor -->
A program of the review of constant fits, `review-char/k9/enum-span-divisor.maxon`, is refused: the divisor of '/' may be 0.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	minus = -1
	zero = 0
end 'Tok'

function pick(v Tok) returns Word
	return 10 / (v + 1)
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.minus)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.enum-span-divisor.maxon:38:12: the divisor of '/' may be 0; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.enum-span-field -->
A program of the review of constant fits, `review-char/k9/enum-span-field.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

type Holder
	export var t as Tok

	static function create(t Tok) returns Self
		return Self{t: t}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(Tok.big)
	print("{(h.t + 1) as Index}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.enum-span-field.maxon:47:20: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.enum-span-neg -->
A program of the review of constant fits, `review-char/k9/enum-span-neg.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function pick(v Tok) returns Index
	return (-v) as Index
end 'pick'

function pick2(v Tok) returns Index
	return (not v) as Index
end 'pick2'

function main() returns ExitCode
	print("{pick(Tok.big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.enum-span-neg.maxon:38:14: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/char-literal-to-int/error.enum-span-neg.maxon:42:17: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.enum-span-oob -->
A program of the review of constant fits, `review-char/k9/enum-span-oob.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function pick(v Tok, t Four) returns Count
	return t.get((v + 1) as ElementIndex)
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.big, t: Four.create(value: 7))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.enum-span-oob.maxon:38:14: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.enum-span-raw -->
A program of the review of constant fits, `review-char/k9/enum-span-raw.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function pick(v Tok, t Four) returns Count
	return t.get((v.rawValue + 1) as ElementIndex)
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.big, t: Four.create(value: 7))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.enum-span-raw.maxon:38:14: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
error E3057: specs/char-literal-to-int/error.enum-span-raw.maxon:38:27: the result of '+' may be above the maximum of Count, 18446744073709551615; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.enum-span-return -->
A program of the review of constant fits, `review-char/k9/enum-span-return.maxon`, is refused: the result of '+' may be above the maximum of Index, 3.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function pick(v Tok) returns Index
	return v + 1
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.enum-span-return.maxon:38:11: the result of '+' may be above the maximum of Index, 3; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.enum-span-self -->
A program of the review of constant fits, `review-char/k9/enum-span-self.maxon`, is refused: the result of '+' may be above the maximum of Index, 3.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98

	function next() returns Index
		return self + 1
	end 'next'
end 'Tok'

function main() returns ExitCode
	print("{Tok.big.next()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.enum-span-self.maxon:37:15: the result of '+' may be above the maximum of Index, 3; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.enum-span-two -->
A program of the review of constant fits, `review-char/k9/enum-span-two.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Row
	a
	b
	c
end 'Row'

enum Col
	x
	y
	z
end 'Col'

function cell(r Row, c Col, t Four) returns Count
	return t.get((r * 3 + c) as ElementIndex)
end 'cell'

function main() returns ExitCode
	print("{cell(Row.c, c: Col.z, t: Four.create(value: 7))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.enum-span-two.maxon:45:14: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.conditional-constant -->
A program of the review of constant fits, `review-char/keep/conditional-constant.maxon`, is refused in the constant its target compiles: Value 98 where `os(Windows)` holds (the first branch adds 1), Value 99 elsewhere (the `#else` branch adds 2).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

#if os(Windows)
	let big = 'a' + 1
#else
	let big = 'a' + 2
#endif

function main() returns ExitCode
	print("{idx(big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.conditional-constant.maxon:39:10: Value 99 is outside the range of 'Index' (int(0 to 3))
```
```Maxoncstderr:x64-windows
error E3005: specs/char-literal-to-int/error.conditional-constant.maxon:39:10: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: int-hash-edges -->
A program of the review of constant fits, `review-char/keep/int-hash-edges.maxon`: it compiles, and runs as the interpreter runs it. One value
hashes alike through every alias and as a constant.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function h(constant HashValue, v Word)
	print("{v} {constant == v.hash()}\n")
end 'h'

function main() returns ExitCode
	h((0 as Word).hash(), v: 0)
	h((1 as Word).hash(), v: 1)
	h((-1 as Word).hash(), v: -1)
	h((i64.min as Word).hash(), v: i64.min)
	h((i64.min + 1 as Word).hash(), v: i64.min + 1)
	h((i64.max as Word).hash(), v: i64.max)
	h((4294967295 as Word).hash(), v: 4294967295)
	h((4294967296 as Word).hash(), v: 4294967296)
	h((4294967297 as Word).hash(), v: 4294967297)
	h((-4294967296 as Word).hash(), v: -4294967296)
	h((-4294967297 as Word).hash(), v: -4294967297)
	h((-4294967295 as Word).hash(), v: -4294967295)
	h((2147483647 as Word).hash(), v: 2147483647)
	h((-2147483648 as Word).hash(), v: -2147483648)
	h((-2147483649 as Word).hash(), v: -2147483649)
	h((1234567890123456789 as Word).hash(), v: 1234567890123456789)
	h((-1234567890123456789 as Word).hash(), v: -1234567890123456789)
	h((6148914691236517205 as Word).hash(), v: 6148914691236517205)
	let f = u64.max as Full
	let g = 9223372036854775808 as Full
	let b = 250 as Byt
	let p = u64.max as Pat
	let minusOne = -1 as Word
	let lowest = i64.min as Word
	let byteValue = 250 as Word
	let character = 98 as Word
	let index = 2 as Word
	print("{f.hash() == minusOne.hash()} {g.hash() == lowest.hash()} {b.hash() == byteValue.hash()} ")
	print("{p.hash() == minusOne.hash()} {98.hash() == character.hash()} {(2 as Index).hash() == index.hash()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 true
1 true
-1 true
-9223372036854775808 true
-9223372036854775807 true
9223372036854775807 true
4294967295 true
4294967296 true
4294967297 true
-4294967296 true
-4294967297 true
-4294967295 true
2147483647 true
-2147483648 true
-2147483649 true
1234567890123456789 true
-1234567890123456789 true
6148914691236517205 true
true true true true true true
```

<!-- test: error.loop-counter-and-literal -->
A program of the review of constant fits, `review-char/keep/loop-counter-and-literal.maxon`, is refused: Value 97 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	for i in 0 to 5 'each'
		let x = (i + 'a') as Index
		print("{x}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.loop-counter-and-literal.maxon:34:14: Value 97 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.modules-refused -->
A program of the review of constant fits, `error.modules-refused`, is refused: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic.
```maxon
// --- file: main.maxon
function main() returns ExitCode
	print("{lib.idx(lib.BASE)}\n")
	print("{lib.idx('a' + 1)}\n")
	print("{lib.idx(lib.Holder.top)}\n")
	print("{lib.idx(lib.BASE - 1)}\n")
	return 0
end 'main'

// --- file: lib/lib.maxon
export typealias Index = int(0 to 3)

export typealias Four = FixedArray with 4 Count

export let BASE = 'a' + 1

export let LOW = 'a' - 95

export type Holder
	export static let top = 'a' + 2

	export var i = ('a' - 96) as Index

	export static function create() returns Self
		return Self{}
	end 'create'
end 'Holder'

export interface Near
	function near() returns Index
end 'Near'

extension int implements Near
	export function near() returns Index
		if self < 0 or self > 2 then return 3
		return self + 1
	end 'near'
end 'int'

export function idx(v Index = 'a' - 94, w Index = 1) returns Index
	return v if w == 1 else w
end 'idx'

export function at(i Count) returns Count requires i < 4
	return Four.create(value: 7).get(i as ElementIndex)
end 'at'
```
```maxoncstderr
error E2004: lib/specs/char-literal-to-int/error.modules-refused.maxon:37:15: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E3005: specs/char-literal-to-int/error.modules-refused.maxon:4:14: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.modules-refused.maxon:5:14: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.modules-refused.maxon:6:14: Value 99 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.modules-refused.maxon:7:14: Value 97 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.modules-right -->
A program of the review of constant fits, `error.modules-right`, is refused: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic.
```maxon
// --- file: main.maxon
function main() returns ExitCode
	print("{lib.idx()} {lib.idx(lib.LOW)} {lib.BASE} {lib.Holder.top} {lib.Holder.create().i}\n")
	print("{(98 as Count).near()} {(1 as Count).near()} {lib.at('a' - 95)}\n")
	return 0
end 'main'

// --- file: lib/lib.maxon
export typealias Index = int(0 to 3)

typealias Four = FixedArray with 4 Count

export let BASE = 'a' + 1

export let LOW = 'a' - 95

export type Holder
	export static let top = 'a' + 2

	export var i = ('a' - 96) as Index

	export static function create() returns Self
		return Self{}
	end 'create'
end 'Holder'

interface Near
	function near() returns Index
end 'Near'

extension int implements Near
	export function near() returns Index
		if self < 0 or self > 2 then return 3
		return self + 1
	end 'near'
end 'int'

export function idx(v Index = 'a' - 94, w Index = 1) returns Index
	return v if w == 1 else w
end 'idx'

export function at(i Count) returns Count requires i < 4
	return Four.create(value: 7).get(i as ElementIndex)
end 'at'
```
```maxoncstderr
error E2004: lib/specs/char-literal-to-int/error.modules-right.maxon:35:15: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
```

<!-- test: error.mutates-self-forgets-guard -->
A program of the review of constant fits, `review-char/keep/mutates-self-forgets-guard.maxon`, is refused: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic.
```maxon
typealias Index = int(0 to 3)

extension int
	function grow(mutates self)
		print("grow {self}\n")
	end 'grow'

	function bump(mutates self) returns Index
		if self < 0 or self > 2 then return 0
		self.grow()
		return self + 1
	end 'bump'
end 'int'

function main() returns ExitCode
	var w = 1 as Count
	print("{w.bump()} {w}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.mutates-self-forgets-guard.maxon:12:15: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
```

<!-- test: error.requires-constant -->
A program of the review of constant fits, `review-char/keep/requires-constant.maxon`, is refused: Cannot return 'Self' from function declared to return 'Index'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Counts = Array with Count

typealias Promises = Array with Promise with Index

typealias Four = FixedArray with 4 Count

function at(xs Counts, i Count) returns Count requires i < xs.count()
	return xs.get(i)
end 'at'

function small(i Count) returns Count requires i < 4
	return i
end 'small'

function need(i Word) returns Index requires i >= 97 requires i <= 100
	return i - 'a'
end 'need'

function needSum(i Word) returns Index requires i >= 98 requires i <= 100
	return i - 'a'
end 'needSum'

extension int
	function near() returns Index requires self >= 0 requires self < 4
		return self
	end 'near'
end 'int'

function main() returns ExitCode
	let xs = [1 as Count, 2, 3]
	print("{small('a' + 1)}\n")
	print("{need(5)} {need('e' + 0)} {need('b' + 0)}\n")
	print("{needSum('a' + 0)} {needSum('b' + 0)}\n")
	let w = 98 as Word
	print("{w.near()}\n")
	print("{(2 as Word).near()}\n")
	let t = Four.create(value: 7)
	print("{t.get('a' + 1)}\n")
	print("{t.get('a' - 95)}\n")
	print("{xs.get('a' + 1)}\n")
	var i = 0 as Count
	while i < 'a' + 3 'loop'
		print("{t.get(i)}\n")
		i = i + 1
	end 'loop'
	for j in 'a' to 'a' + 3 'each'
		print("{t.get(j)} {t.get(j - 'a')}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.requires-constant.maxon:30:3: Cannot return 'Self' from function declared to return 'Index' — a member of an extension of `int` is compiled ONCE for every integer type, so its `Self` is none of them in particular: convert the value first, with 'try <value> as Index otherwise ...', which fails where the receiver's value is outside 'Index'
error E3976: specs/char-literal-to-int/error.requires-constant.maxon:36:15: this call of 'small' does not prove 'i < 4' of its precondition 'requires i < 4', where 'i' is ''a' + 1': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
error E3976: specs/char-literal-to-int/error.requires-constant.maxon:37:14: this call of 'need' does not prove 'i >= 97' of its precondition 'requires i >= 97', where 'i' is '5': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
error E3976: specs/char-literal-to-int/error.requires-constant.maxon:37:24: this call of 'need' does not prove 'i <= 100' of its precondition 'requires i <= 100', where 'i' is ''e' + 0': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
error E3976: specs/char-literal-to-int/error.requires-constant.maxon:38:17: this call of 'needSum' does not prove 'i >= 98' of its precondition 'requires i >= 98', where 'i' is ''a' + 0': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
error E3976: specs/char-literal-to-int/error.requires-constant.maxon:40:16: this call of 'near' does not prove 'self < 4' of its precondition 'requires self < 4', where 'self' is 'w': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
error E3005: specs/char-literal-to-int/error.requires-constant.maxon:43:20: Value 98 is outside the range of the indices of 'FixedArray with 4' (int(0 to 3))
```

<!-- test: error.self-async-argument -->
A program of the review of constant fits, `review-char/keep/self-async-argument.maxon`, is refused: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	function bad() returns Index
		let p = async idx(self + 1)
		return await p
	end 'bad'
end 'int'

function main() returns ExitCode
	print("{(2 as Word).bad()} {(98 as Word).bad()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.self-async-argument.maxon:34:26: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
```

<!-- test: error.self-bounds-loop -->
A program of the review of constant fits, `review-char/keep/self-bounds-loop.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

extension int
	function steps() returns Count
		let t = Four.create(value: 7)
		if self < 0 or self > 4 then return 1000
		var n = 0 as Count
		for i in 0 upto self 'each'
			n = n xor t.get(i as ElementIndex)
		end 'each'
		return n
	end 'steps'
end 'int'

function main() returns ExitCode
	print("{(98 as Word).steps()} {(3 as Word).steps()} {(4 as Word).steps()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.self-bounds-loop.maxon:30:19: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
error E3057: specs/char-literal-to-int/error.self-bounds-loop.maxon:30:22: the value may not fit ElementIndex (0 to 18446744073709551615); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.self-every-operator -->
A program of the review of constant fits, `review-char/keep/self-every-operator.maxon`, is refused: Cannot return 'int(1 to 4)' from function declared to return 'Self': one body serves every instantiation, so a concrete type named here is claimed of every 'with' in the program.
```maxon
typealias Index = int(0 to 3)
typealias Word = int(i64.min to i64.max)

extension int
	static function add(v Index) returns Self
		return try v + 1 otherwise panic("x")
	end 'add'

	function sum(other Self) returns Index
		return other + 1
	end 'sum'

	function quot() returns Word
		return 10 / self
	end 'quot'

	function sh() returns Index
		return self shr 1
	end 'sh'

	function nt() returns Index
		return not self
	end 'nt'

	function md() returns Index
		return self mod 4
	end 'md'

	function an() returns Index
		return self and 3
	end 'an'

	function orr() returns Index
		return self or 1
	end 'orr'

	function plain() returns Index
		return self
	end 'plain'

	function cst() returns Index
		return self as Index
	end 'cst'

	function tup() returns (Index, Index)
		return (self, self) as (Index, Index)
	end 'tup'

	function shl1() returns Index
		return 1 shl self
	end 'shl1'

	function loc() returns Index
		let x = self
		return x
	end 'loc'

	function viaCond(b bool) returns Index
		return self if b else 0
	end 'viaCond'
end 'int'

function main() returns ExitCode
	let w = 98 as Count
	print("{w.sum(98)} {w.quot()} {w.an()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.self-every-operator.maxon:7:3: Cannot return 'int(1 to 4)' from function declared to return 'Self': one body serves every instantiation, so a concrete type named here is claimed of every 'with' in the program — true of at most one of them. Pass a value of the parameter's own type, or make the call from a concrete instantiation, where the type argument is known
error E2004: specs/char-literal-to-int/error.self-every-operator.maxon:11:16: Cannot operate on Self and int: 'other' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try other as FullRangeInt otherwise ...', or take its bits with 'other as Word64'
error E2004: specs/char-literal-to-int/error.self-every-operator.maxon:15:13: Cannot operate on int and Self: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E2004: specs/char-literal-to-int/error.self-every-operator.maxon:19:15: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E2004: specs/char-literal-to-int/error.self-every-operator.maxon:23:10: Cannot complement Self: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E2004: specs/char-literal-to-int/error.self-every-operator.maxon:27:15: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E2004: specs/char-literal-to-int/error.self-every-operator.maxon:31:15: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E2004: specs/char-literal-to-int/error.self-every-operator.maxon:35:15: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E3005: specs/char-literal-to-int/error.self-every-operator.maxon:39:3: Cannot return 'Self' from function declared to return 'Index' — a member of an extension of `int` is compiled ONCE for every integer type, so its `Self` is none of them in particular: convert the value first, with 'try <value> as Index otherwise ...', which fails where the receiver's value is outside 'Index'
error E3057: specs/char-literal-to-int/error.self-every-operator.maxon:43:15: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/char-literal-to-int/error.self-every-operator.maxon:47:10: the value may not fit (Index, Index): an element may lie outside the range of its element there; handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E2004: specs/char-literal-to-int/error.self-every-operator.maxon:51:12: Cannot operate on int and Self: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E3005: specs/char-literal-to-int/error.self-every-operator.maxon:56:3: Cannot return 'Self' from function declared to return 'Index' — a member of an extension of `int` is compiled ONCE for every integer type, so its `Self` is none of them in particular: convert the value first, with 'try <value> as Index otherwise ...', which fails where the receiver's value is outside 'Index'
error E2028: specs/char-literal-to-int/error.self-every-operator.maxon:60:15: ternary expression type mismatch: true branch is 'Self' but false branch is 'int'
```

<!-- test: error.self-in-closure -->
A program of the review of constant fits, `review-char/keep/self-in-closure.maxon`, is refused: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	function shadow(limit Word) returns Index
		if limit > 2 or limit < 0 then return 0
		return run(function() gives self + 1)
	end 'shadow'
end 'int'

function main() returns ExitCode
	let w = 98 as Word
	print("{w.shadow(1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.self-in-closure.maxon:35:36: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
```

<!-- test: error.self-match-narrowed -->
A program of the review of constant fits, `review-char/keep/self-match-narrowed.maxon`, is refused: match arms give incompatible types: 'int' vs 'Self'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

extension int
	function cls() returns Index
		return match self 's'
			0 to 3 gives self
			4 to 6 gives self - 3
			default gives 0
		end 's'
	end 'cls'
end 'int'

function main() returns ExitCode
	print("{(98 as Word).cls()} {(3 as Word).cls()} {(-98 as Word).cls()} {(6 as Word).cls()} {(u64.max as Full).cls()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.self-match-narrowed.maxon:26:10: match arms give incompatible types: 'int' vs 'Self'
error E2004: specs/char-literal-to-int/error.self-match-narrowed.maxon:28:22: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
```

<!-- test: error.self-requires -->
A program of the review of constant fits, `review-char/keep/self-requires.maxon`, is refused: Cannot return 'Self' from function declared to return 'Index'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

extension int
	function near() returns Index requires self >= 0 requires self < 4
		return self
	end 'near'
end 'int'

function main() returns ExitCode
	let w = 98 as Word
	print("{w.near()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.self-requires.maxon:34:3: Cannot return 'Self' from function declared to return 'Index' — a member of an extension of `int` is compiled ONCE for every integer type, so its `Self` is none of them in particular: convert the value first, with 'try <value> as Index otherwise ...', which fails where the receiver's value is outside 'Index'
error E3976: specs/char-literal-to-int/error.self-requires.maxon:40:16: this call of 'near' does not prove 'self < 4' of its precondition 'requires self < 4', where 'self' is 'w': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
```

<!-- test: error.self-through-interface -->
A program of the review of constant fits, `review-char/keep/self-through-interface.maxon`, is refused: Cannot return 'Self' from function declared to return 'Index'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

interface Low
	function low() returns Index
end 'Low'

extension int implements Low
	function low() returns Index
		if self > 3 or self < 0 then return 3
		return self
	end 'low'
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
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.self-through-interface.maxon:31:3: Cannot return 'Self' from function declared to return 'Index' — a member of an extension of `int` is compiled ONCE for every integer type, so its `Self` is none of them in particular: convert the value first, with 'try <value> as Index otherwise ...', which fails where the receiver's value is outside 'Index'
```

<!-- test: error.m3 -->
A program of the review of constant fits, `error.m3`, is refused: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic.
```maxon
// --- file: main.maxon
function main() returns ExitCode
	print("{lib.at(lib.BASE)}\n")
	return 0
end 'main'

// --- file: lib/lib.maxon
export typealias Index = int(0 to 3)

export typealias Four = FixedArray with 4 Count

export let BASE = 'a' + 1

export let LOW = 'a' - 95

export type Holder
	export static let top = 'a' + 2

	export var i = ('a' - 96) as Index

	export static function create() returns Self
		return Self{}
	end 'create'
end 'Holder'

export interface Near
	function near() returns Index
end 'Near'

extension int implements Near
	export function near() returns Index
		if self < 0 or self > 2 then return 3
		return self + 1
	end 'near'
end 'int'

export function idx(v Index = 'a' - 94, w Index = 1) returns Index
	return v if w == 1 else w
end 'idx'

export function at(i Count) returns Count requires i < 4
	return Four.create(value: 7).get(i as ElementIndex)
end 'at'
```
```maxoncstderr
error E2004: lib/specs/char-literal-to-int/error.m3.maxon:34:15: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E3976: specs/char-literal-to-int/error.m3.maxon:4:16: this call of 'at' does not prove 'i < 4' of its precondition 'requires i < 4', where 'i' is 'BASE': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
```

<!-- test: error.pre -->
A program of the review of constant fits, `review-char/pre.maxon`, is refused: .
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'
```
```maxoncstderr
error E3001: No 'main' function found
```

<!-- test: q1 -->
A program of the review of constant fits, `review-char/q1.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
function need(i Count) returns Count requires i >= 'a'
	return i - 'a'
end 'need'

function main() returns ExitCode
	print("{need(99)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: error.r1 -->
A program of the review of constant fits, `review-char/r1.maxon`, is refused: Cannot return 'Self' from function declared to return 'Index'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Counts = Array with Count

typealias Promises = Array with Promise with Index

typealias Four = FixedArray with 4 Count

function at(xs Counts, i Count) returns Count requires i < xs.count()
	return xs.get(i)
end 'at'

function small(i Count) returns Count requires i < 4
	return i
end 'small'

function need(i Word) returns Index requires i >= 97 requires i <= 100
	return i - 'a'
end 'need'

function needSum(i Word) returns Index requires i >= 98 requires i <= 100
	return i - 'a'
end 'needSum'

extension int
	function near() returns Index requires self >= 0 requires self < 4
		return self
	end 'near'
end 'int'

function main() returns ExitCode
	let xs = [1 as Count, 2, 3]
	print("{small('a' + 1)}\n")
	print("{need(5)} {need('e' + 0)} {need('b' + 0)}\n")
	print("{needSum('a' + 0)} {needSum('b' + 0)}\n")
	let w = 98 as Word
	print("{w.near()}\n")
	print("{(2 as Word).near()}\n")
	let t = Four.create(value: 7)
	print("{t.get('a' + 1)}\n")
	print("{t.get('a' - 95)}\n")
	print("{xs.get('a' + 1)}\n")
	var i = 0 as Count
	while i < 'a' + 3 'loop'
		print("{t.get(i)}\n")
		i = i + 1
	end 'loop'
	for j in 'a' to 'a' + 3 'each'
		print("{t.get(j)} {t.get(j - 'a')}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.r1.maxon:30:3: Cannot return 'Self' from function declared to return 'Index' — a member of an extension of `int` is compiled ONCE for every integer type, so its `Self` is none of them in particular: convert the value first, with 'try <value> as Index otherwise ...', which fails where the receiver's value is outside 'Index'
error E3976: specs/char-literal-to-int/error.r1.maxon:36:15: this call of 'small' does not prove 'i < 4' of its precondition 'requires i < 4', where 'i' is ''a' + 1': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
error E3976: specs/char-literal-to-int/error.r1.maxon:37:14: this call of 'need' does not prove 'i >= 97' of its precondition 'requires i >= 97', where 'i' is '5': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
error E3976: specs/char-literal-to-int/error.r1.maxon:37:24: this call of 'need' does not prove 'i <= 100' of its precondition 'requires i <= 100', where 'i' is ''e' + 0': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
error E3976: specs/char-literal-to-int/error.r1.maxon:38:17: this call of 'needSum' does not prove 'i >= 98' of its precondition 'requires i >= 98', where 'i' is ''a' + 0': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
error E3976: specs/char-literal-to-int/error.r1.maxon:40:16: this call of 'near' does not prove 'self < 4' of its precondition 'requires self < 4', where 'self' is 'w': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
error E3005: specs/char-literal-to-int/error.r1.maxon:43:20: Value 98 is outside the range of the indices of 'FixedArray with 4' (int(0 to 3))
```

<!-- test: error.r2 -->
A program of the review of constant fits, `review-char/r2.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Make = function() returns Index

typealias Four = FixedArray with 4 Count

enum Wide
	first = 'a' + 1
	second = 'a' + 2

	function raw() returns Index
		return self.rawValue
	end 'raw'

	function sum() returns Index
		return self + 1
	end 'sum'

	function plain() returns Index
		return self
	end 'plain'
end 'Wide'

enum Bad implements Error
	bad
end 'Bad'

function fails() returns Word throws Bad
	throw Bad.bad
end 'fails'

function either(b bool) returns Index
	return 'a' + 1 if b else 'a' - 95
end 'either'

function pick(v Wide) returns Index
	return v.rawValue
end 'pick'

function branch(v Word) returns Index
	let x = match v 'v'
		0 gives 'a' + 1
		1 gives 2
		default gives 3
	end 'v'
	return x
end 'branch'

function fallback() returns Index
	let x = try fails() otherwise 'a' + 1
	return x
end 'fallback'

function tableAt(t Four, b bool) returns Count
	let i = 'a' + 1 if b else 0
	return t.get(i as ElementIndex)
end 'tableAt'

function tableLet(t Four) returns Count
	let i = 'a' + 1
	return t.get(i as ElementIndex)
end 'tableLet'

function joined(t Four, b bool) returns Count
	var i = 0 as Word
	if b then i = 'a' + 1
	return t.get(i as ElementIndex)
end 'joined'

function closed() returns Word
	let i = 'a' + 1
	let f = function() gives i
	return f()
end 'closed'

function closedBad() returns Index
	let i = 'a' + 1
	let f = function() gives i
	return f()
end 'closedBad'

function divide(v Word) returns Word
	let d = 'a' - 97
	return v / d
end 'divide'

function divideBranch(v Word, b bool) returns Word
	let d = 'a' - 97 if b else 'a' + 0
	return v / d
end 'divideBranch'

function bitsSize() returns Index
	let z = sizeof(Word) + ('a' - 97)
	return z
end 'bitsSize'

function main() returns ExitCode
	print("{either(true)} {pick(Wide.first)} {branch(0)} {fallback()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.r2.maxon:15:14: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/char-literal-to-int/error.r2.maxon:19:15: the result of '+' may be above the maximum of Index, 3; handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3005: specs/char-literal-to-int/error.r2.maxon:23:3: Value 98 is outside the range of 'Index' (int(0 to 3)) — 'Index' does not hold every value of 'int(98 to 99)': cast it with 'as Index', which fails or converts a value outside 'Index', or give it a type that 'Index' holds
error E3057: specs/char-literal-to-int/error.r2.maxon:36:17: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/char-literal-to-int/error.r2.maxon:40:10: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/char-literal-to-int/error.r2.maxon:49:9: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/char-literal-to-int/error.r2.maxon:54:9: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/char-literal-to-int/error.r2.maxon:59:14: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
error E3005: specs/char-literal-to-int/error.r2.maxon:64:17: Value 98 is outside the range of the indices of 'FixedArray with 4' (int(0 to 3))
error E3057: specs/char-literal-to-int/error.r2.maxon:70:14: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
error E3057: specs/char-literal-to-int/error.r2.maxon:82:10: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3103: specs/char-literal-to-int/error.r2.maxon:87:11: division by zero: the divisor of '/' is always 0
error E3057: specs/char-literal-to-int/error.r2.maxon:92:11: the divisor of '/' may be 0; handle the failure with 'try', or guard it with 'if d != 0'
error E3005: specs/char-literal-to-int/error.r2.maxon:97:2: Value 8 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.s1 -->
A program of the review of constant fits, `review-char/s1.maxon`, is refused: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic.
```maxon
typealias Index = int(0 to 3)
typealias Big = int(0 to u64.max)
typealias Word = int(i64.min to i64.max)
typealias Make = function() returns Index

function run(f Make) returns Index
	return f()
end 'run'

extension int
	function viaClosure() returns Index
		return run(function() gives self + 1)
	end 'viaClosure'

	function guardedClosure() returns Index
		if self < 0 or self > 2 then return 0
		return run(function() gives self + 1)
	end 'guardedClosure'
end 'int'

function main() returns ExitCode
	let w = 98 as Count
	print("{w.viaClosure()} {w.guardedClosure()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.s1.maxon:13:36: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E2004: specs/char-literal-to-int/error.s1.maxon:18:36: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
```

<!-- test: error.s10 -->
A program of the review of constant fits, `review-char/s10.maxon`, is refused: Cannot return 'Self' from function declared to return 'Index'.
```maxon
typealias Index = int(0 to 3)
typealias Port = int(10 to 20)

extension int
	static function made(v Count) returns Self
		return try v as Self otherwise panic("no")
	end 'made'

	static function half(v Count) returns Index
		let s = try v as Self otherwise panic("no")
		return s
	end 'half'

	static function halfPlus(v Count) returns Index
		let s = try v as Self otherwise panic("no")
		return s + 1
	end 'halfPlus'

	static function take(v Self) returns Index
		return v
	end 'take'
end 'int'

function main() returns ExitCode
	print("{Port.made(15)} {Port.half(15)} {Port.halfPlus(15)} {Port.take(15)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.s10.maxon:12:3: Cannot return 'Self' from function declared to return 'Index' — a member of an extension of `int` is compiled ONCE for every integer type, so its `Self` is none of them in particular: convert the value first, with 'try <value> as Index otherwise ...', which fails where the receiver's value is outside 'Index'
error E2004: specs/char-literal-to-int/error.s10.maxon:17:12: Cannot operate on Self and int: 's' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try s as FullRangeInt otherwise ...', or take its bits with 's as Word64'
error E3005: specs/char-literal-to-int/error.s10.maxon:21:3: Cannot return 'Self' from function declared to return 'Index' — a member of an extension of `int` is compiled ONCE for every integer type, so its `Self` is none of them in particular: convert the value first, with 'try <value> as Index otherwise ...', which fails where the receiver's value is outside 'Index'
```

<!-- test: error.s11 -->
A program of the review of constant fits, `review-char/s11.maxon`, is refused: the value may not fit Self, whose range is that of the type the call names.
```maxon
typealias Port = int(10 to 20)

extension int
	static function guarded(v Count) returns Self
		if v >= 12 and v <= 14 then return v as Self
		return try v as Self otherwise panic("no")
	end 'guarded'

	static function cmp(v Self) returns bool
		return v == 'a' + 1
	end 'cmp'

	static function ret() returns Self
		return 5
	end 'ret'

	static function retc() returns Self
		return 'a' + 1
	end 'retc'

	static function tern(v Self, b bool) returns Self
		return v if b else 'a' + 1
	end 'tern'
end 'int'

function main() returns ExitCode
	print("{Port.guarded(15)} {Port.cmp(15)} {Port.ret()} {Port.retc()} {Port.tern(15, b: false)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.s11.maxon:6:40: the value may not fit Self, whose range is that of the type the call names; handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3005: specs/char-literal-to-int/error.s11.maxon:15:3: Cannot return 'int' from function declared to return 'Self': one body serves every instantiation, so a concrete type named here is claimed of every 'with' in the program — true of at most one of them. Pass a value of the parameter's own type, or make the call from a concrete instantiation, where the type argument is known
error E3005: specs/char-literal-to-int/error.s11.maxon:19:3: Cannot return 'int' from function declared to return 'Self': one body serves every instantiation, so a concrete type named here is claimed of every 'with' in the program — true of at most one of them. Pass a value of the parameter's own type, or make the call from a concrete instantiation, where the type argument is known
error E2028: specs/char-literal-to-int/error.s11.maxon:23:12: ternary expression type mismatch: true branch is 'Self' but false branch is 'int'
```

<!-- test: error.s3 -->
A program of the review of constant fits, `review-char/s3.maxon`, is refused: Cannot return 'Self' from function declared to return 'Index'.
```maxon
typealias Index = int(0 to 3)
typealias Big = int(0 to u64.max)

typealias Four = FixedArray with 4 Count

extension int
	function twin() returns Self
		return self
	end 'twin'

	function neg() returns bool
		return self < 0
	end 'neg'

	function low() returns Index
		if self > 3 then return 3
		if self < 0 then return 0
		return self
	end 'low'

	function half() returns Count
		if self < 0 then return 0
		return self / 2
	end 'half'
end 'int'

function main() returns ExitCode
	let b = u64.max as Big
	print("{b.twin()} {b.neg()} {b.low()} {b.half()} {b.hash()} {b.toString()}\n")
	print("x\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.s3.maxon:19:3: Cannot return 'Self' from function declared to return 'Index' — a member of an extension of `int` is compiled ONCE for every integer type, so its `Self` is none of them in particular: convert the value first, with 'try <value> as Index otherwise ...', which fails where the receiver's value is outside 'Index'
error E2004: specs/char-literal-to-int/error.s3.maxon:24:15: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
```

<!-- test: error.s4 -->
A program of the review of constant fits, `review-char/s4.maxon`, is refused: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic.
```maxon
typealias Index = int(0 to 3)
typealias Four = FixedArray with 4 Count

interface Pick
	function pick(t Four) returns Count
	function up() returns Index
end 'Pick'

extension int implements Pick
	function pick(t Four) returns Count
		if self < 0 or self > 3 then return 1000
		return t.get(self as ElementIndex)
	end 'pick'

	function up() returns Index
		return match self 's'
			0 to 2 gives self + 1
			'a' to 'c' gives self - 'a'
			100 upto 103 gives self - 99
			default gives 0
		end 's'
	end 'up'
end 'int'

function ask(p T, t Four) uses T returns FullRangeInt where T implements Pick
	return try (p.pick(t) as FullRangeInt) * 10 + (p.up() as FullRangeInt) otherwise panic("o")
end 'ask'

function main() returns ExitCode
	let t = Four.create(value: 7)
	let w = 98 as Count
	print("{ask(w, t: t)} {ask(2 as Count, t: t)} {ask(102 as Count, t: t)} {ask(103 as Count, t: t)}\n")
	let boxed = w as Pick
	print("{boxed.up()} {boxed.pick(t)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.s4.maxon:18:22: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E2004: specs/char-literal-to-int/error.s4.maxon:19:26: Cannot operate on Self and Character: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E2004: specs/char-literal-to-int/error.s4.maxon:20:28: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
```

<!-- test: error.s5 -->
A program of the review of constant fits, `review-char/s5.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)
typealias Frac = float(0.0 to 1.0)

extension float
	function cut() returns Index
		let whole = try trunc(self) otherwise panic("out of range")
		return whole as Index
	end 'cut'

	function plus() returns Frac
		return self + 1.0
	end 'plus'
end 'float'

extension bool
	function num() returns Index
		return 3 if self else 'a' + 1
	end 'num'
end 'bool'

function main() returns ExitCode
	let f = 98.0 as FullRangeFloat
	print("{f.cut()} {f.plus()} {false.num()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.s5.maxon:8:16: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/char-literal-to-int/error.s5.maxon:12:15: the value may not fit Frac (0 to 1); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/char-literal-to-int/error.s5.maxon:18:12: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.s6 -->
A program of the review of constant fits, `review-char/s6.maxon`, is refused: Cannot return 'int(1 to 4)' from function declared to return 'Self': one body serves every instantiation, so a concrete type named here is claimed of every 'with' in the program.
```maxon
typealias Index = int(0 to 3)
typealias Word = int(i64.min to i64.max)

extension int
	static function add(v Index) returns Self
		return try v + 1 otherwise panic("x")
	end 'add'

	function sum(other Self) returns Index
		return other + 1
	end 'sum'

	function quot() returns Word
		return 10 / self
	end 'quot'

	function sh() returns Index
		return self shr 1
	end 'sh'

	function nt() returns Index
		return not self
	end 'nt'

	function md() returns Index
		return self mod 4
	end 'md'

	function an() returns Index
		return self and 3
	end 'an'

	function orr() returns Index
		return self or 1
	end 'orr'

	function plain() returns Index
		return self
	end 'plain'

	function cst() returns Index
		return self as Index
	end 'cst'

	function tup() returns (Index, Index)
		return (self, self) as (Index, Index)
	end 'tup'

	function shl1() returns Index
		return 1 shl self
	end 'shl1'

	function loc() returns Index
		let x = self
		return x
	end 'loc'

	function viaCond(b bool) returns Index
		return self if b else 0
	end 'viaCond'
end 'int'

function main() returns ExitCode
	let w = 98 as Count
	print("{w.sum(98)} {w.quot()} {w.an()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.s6.maxon:7:3: Cannot return 'int(1 to 4)' from function declared to return 'Self': one body serves every instantiation, so a concrete type named here is claimed of every 'with' in the program — true of at most one of them. Pass a value of the parameter's own type, or make the call from a concrete instantiation, where the type argument is known
error E2004: specs/char-literal-to-int/error.s6.maxon:11:16: Cannot operate on Self and int: 'other' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try other as FullRangeInt otherwise ...', or take its bits with 'other as Word64'
error E2004: specs/char-literal-to-int/error.s6.maxon:15:13: Cannot operate on int and Self: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E2004: specs/char-literal-to-int/error.s6.maxon:19:15: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E2004: specs/char-literal-to-int/error.s6.maxon:23:10: Cannot complement Self: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E2004: specs/char-literal-to-int/error.s6.maxon:27:15: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E2004: specs/char-literal-to-int/error.s6.maxon:31:15: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E2004: specs/char-literal-to-int/error.s6.maxon:35:15: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E3005: specs/char-literal-to-int/error.s6.maxon:39:3: Cannot return 'Self' from function declared to return 'Index' — a member of an extension of `int` is compiled ONCE for every integer type, so its `Self` is none of them in particular: convert the value first, with 'try <value> as Index otherwise ...', which fails where the receiver's value is outside 'Index'
error E3057: specs/char-literal-to-int/error.s6.maxon:43:15: the value may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/char-literal-to-int/error.s6.maxon:47:10: the value may not fit (Index, Index): an element may lie outside the range of its element there; handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E2004: specs/char-literal-to-int/error.s6.maxon:51:12: Cannot operate on int and Self: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
error E3005: specs/char-literal-to-int/error.s6.maxon:56:3: Cannot return 'Self' from function declared to return 'Index' — a member of an extension of `int` is compiled ONCE for every integer type, so its `Self` is none of them in particular: convert the value first, with 'try <value> as Index otherwise ...', which fails where the receiver's value is outside 'Index'
error E2028: specs/char-literal-to-int/error.s6.maxon:60:15: ternary expression type mismatch: true branch is 'Self' but false branch is 'int'
```

<!-- test: error.s7 -->
A program of the review of constant fits, `review-char/s7.maxon`, is refused: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic.
```maxon
typealias Index = int(0 to 3)

extension int
	function grow(mutates self)
		print("grow {self}\n")
	end 'grow'

	function bump(mutates self) returns Index
		if self < 0 or self > 2 then return 0
		self.grow()
		return self + 1
	end 'bump'
end 'int'

function main() returns ExitCode
	var w = 1 as Count
	print("{w.bump()} {w}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.s7.maxon:12:15: Cannot operate on Self and int: 'self' has the receiver's own integer type, whose range this code does not know, so it takes no arithmetic; convert it first with 'try self as FullRangeInt otherwise ...', or take its bits with 'self as Word64'
```

<!-- test: error.s9 -->
A program of the review of constant fits, `review-char/s9.maxon`, is refused: the result of '+' may be above the maximum of Index, 3.
```maxon
typealias Index = int(0 to 3)

interface Sizer
	function size() returns Index
end 'Sizer'

extension Sizer
	function more() returns Index
		return size() + 1
	end 'more'

	function lit() returns Index
		return 'a' + 1
	end 'lit'
end 'Sizer'

extension int implements Sizer
	function size() returns Index
		return 3 if self > 3 else 0
	end 'size'
end 'int'

extension bool implements Sizer
	function size() returns Index
		return 3 if self else 0
	end 'size'
end 'bool'

function main() returns ExitCode
	let w = 98 as Count
	print("{w.more()} {true.more()} {w.lit()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/char-literal-to-int/error.s9.maxon:10:17: the result of '+' may be above the maximum of Index, 3; handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3005: specs/char-literal-to-int/error.s9.maxon:14:3: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: v1 -->
A program of the review of constant fits, `review-char/v1.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pattern = bits(64)

typealias Byt = int(0 to 255)

let letter = 'a' + 0

let after = letter + 'b' - 'a'

let masked = 'a' and 15

enum Tok
	first = 'a' + 1
	second
	third = 'a' * 2
	neg = 0 - 'a'
end 'Tok'

type Holder
	static let base = 'a' + 1

	export var v = ('a' + 1) as Byt

	static function create() returns Self
		return Self{}
	end 'create'
end 'Holder'

function word(v Word) returns Word
	return v
end 'word'

function full(v Full) returns Full
	return v
end 'full'

function classify(c Word) returns Word
	return match c 'c'
		'a' gives 1
		'b' to 'd' gives 2
		'\n' gives 3
		'é' gives 4
		default gives 'z' - c if c >= 0 and c < 200 else 0
	end 'c'
end 'classify'

function digit(c Byt) returns Word
	if c >= '0' and c <= '9' then return c - '0'
	if c >= 'a' and c <= 'f' then return c - 'a' + 10
	return -('a' + 0)
end 'digit'

function rev(c Byt) returns Word
	return 'z' - c
end 'rev'

function main() returns ExitCode
	print("{letter} {after} {masked} {Tok.first.rawValue} {Tok.second.rawValue} {Tok.third.rawValue} {Tok.neg.rawValue} {Holder.base} {Holder.create().v}\n")
	print("{word(-('a' + 0))} {word(not ('a' + 0))} {word(i64.max - 'a')} {word(i64.min + 'a')} {full(u64.max - 'a')} {full(i64.max + 'a')}\n")
	print("{word('a' shl 56)} {full('a' shl 57)} {word('a' xor -1)} {word(-('a' + 0) / 2)} {word(-('a' + 0) mod 10)} {word(-('a' + 0) shr 1)} {word('a' or 98)}\n")
	print("{'a' + 1} {'a'} {'a' - 98} {'a' + sizeof(Word)} {98 mod 'a'} {98 / 'a'}\n")
	print("{classify(97)} {classify(99)} {classify(10)} {classify(233)} {classify(50)}\n")
	print("{digit(55)} {digit(102)} {digit(1)} {rev(255)} {rev(0)}\n")
	print("{'a' == 97} {'a' < 98} {98 > 'a'} {'a' + 1 == 'b'} {'a' != 97}\n")
	let c = 'x'
	let d = 'x' + 0
	print("{c} {d} {c == 'x'}\n")
	let wide = 0xFFFFFFFFFFFFFF00 as Pattern
	print("{wide or 'a'} {wide + 'a'} {wide - 'a'} {'a' - wide}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
97 98 1 98 99 194 -97 98 98
-97 -98 9223372036854775710 -9223372036854775711 18446744073709551518 9223372036854775904
6989586621679009792 13979173243358019584 -98 -48 -7 -49 99
98 a -1 105 1 1
1 2 3 4 72
7 15 -97 -133 122
true true true true false
x 120 true
18446744073709551457 18446744073709551457 18446744073709551263 353
```

<!-- test: error.doc-cast -->
A program of the review of constant fits, `review-char2/d/doc-cast.maxon`, is refused: Cannot cast from Character to int.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	print("{'a' as Codepoint}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3009: specs/char-literal-to-int/error.doc-cast.maxon:44:14: Cannot cast from Character to int
```

<!-- test: doc-codepoint -->
A program of the review of constant fits, `review-char2/d/doc-codepoint.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	print("{'a'.codepoint()} {'b' > 'a'}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
97 true
```

<!-- test: error.doc-diff -->
A program of the review of constant fits, `review-char2/d/doc-diff.maxon`, is refused: operator '-' is not defined for type 'Character'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	print("{'b' - 'a'}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.doc-diff.maxon:44:14: operator '-' is not defined for type 'Character'
```

<!-- test: error.doc-float-cmp -->
A program of the review of constant fits, `review-char2/d/doc-float-cmp.maxon`, is refused: type mismatch: 'cannot compare float with Character'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	print("{1.5 < 'a'}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.doc-float-cmp.maxon:44:14: type mismatch: 'cannot compare float with Character'
```

<!-- test: error.doc-float -->
A program of the review of constant fits, `review-char2/d/doc-float.maxon`, is refused: Cannot operate on Character and float.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	print("{'a' * 1.5}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.doc-float.maxon:44:14: Cannot operate on Character and float
```

<!-- test: error.doc-neg -->
A program of the review of constant fits, `review-char2/d/doc-neg.maxon`, is refused: Cannot negate Character.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	print("{-'a'}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/char-literal-to-int/error.doc-neg.maxon:44:10: Cannot negate Character
```

<!-- test: doc-elsewhere -->
A program of the review of constant fits, `review-char2/f/doc-elsewhere.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function code() returns Word
	return 'a'
end 'code'

function main() returns ExitCode
	var w = 1 as Word
	w = 'b'
	var xs = [1 as Word]
	xs.push('c')
	for i in 'a' to 'c' 'l'
		print("{i}")
	end 'l'
	print(" {code()} {w} {try xs.get(1) otherwise 0}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
abc 97 98 99
```

<!-- test: error.if-literals-diff -->
A program of the review of constant fits, `review-char2/f/if-literals-diff.maxon`, is refused: operator '-' is not defined for type 'Character'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(i Word) returns Index
	if i >= 'b' - 'a' and i <= 3 then return i
	return 0
end 'f'

function main() returns ExitCode
	print("{f(3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.if-literals-diff.maxon:44:14: operator '-' is not defined for type 'Character'
```

<!-- test: error.ch1 -->
A program of the review of constant fits, `review-num/ch1.maxon`, is refused: argument type mismatch for 'i': expected 'Word', got 'Character'.
```maxon
typealias Word = int(i64.min to i64.max)

function pick(i Word) returns Word
	return i
end 'pick'

function main() returns ExitCode
	print("{pick('a')} {pick('a' + 0)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.ch1.maxon:9:10: argument type mismatch for 'i': expected 'Word', got 'Character'
```

<!-- test: error.n1 -->
A program of the review of constant fits, `review-num/n1.maxon`, is refused: Value 97 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Indexes = Array with Index

enum Wide
	low = 1
	big = 98
end 'Wide'

typealias Wides = Array with Wide

let K = Wide.big

let C = 'a'

function charWrite(mutates xs Indexes)
	for mutates x in xs 'e'
		x = 'a'
	end 'e'
end 'charWrite'

function enumWrite(mutates xs Indexes)
	for mutates x in xs 'e'
		x = Wide.big
	end 'e'
end 'enumWrite'

function constWrite(mutates xs Indexes)
	for mutates x in xs 'e'
		x = K
	end 'e'
end 'constWrite'

function charConstWrite(mutates xs Indexes)
	for mutates x in xs 'e'
		x = C
	end 'e'
end 'charConstWrite'

function enumerated(mutates xs Indexes)
	for mutates (i, x) in xs.enumerated() 'e'
		x = 'a' - 90
	end 'e'
end 'enumerated'

function parallelWrite(mutates xs Indexes)
	parallel x in xs 'e'
		x = 'b' - 'a' + 3
	end 'e'
end 'parallelWrite'

function enumElem(mutates ws Wides)
	for mutates w in ws 'e'
		w = 5
	end 'e'
end 'enumElem'

function main() returns ExitCode
	var xs = Indexes.create(0)
	xs.push(1)
	charWrite(xs)
	enumWrite(xs)
	constWrite(xs)
	charConstWrite(xs)
	enumerated(xs)
	parallelWrite(xs)
	var ws = Wides.create(0)
	ws.push(Wide.low)
	enumElem(ws)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.n1.maxon:19:3: Value 97 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.n1.maxon:25:3: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.n1.maxon:31:3: Value 98 is outside the range of 'Index' (int(0 to 3)) — 'Index' does not hold every value of 'int(1 to 98)': cast it with 'as Index', which fails or converts a value outside 'Index', or give it a type that 'Index' holds
error E3005: specs/char-literal-to-int/error.n1.maxon:37:3: cannot assign a value of type 'Character' to variable 'x', which holds 'Index'
error E3005: specs/char-literal-to-int/error.n1.maxon:43:3: Value 7 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.n1.maxon:49:11: operator '-' is not defined for type 'Character'
error E3005: specs/char-literal-to-int/error.n1.maxon:55:3: cannot assign a value of type 'int' to variable 'w', which holds 'Wide'
```

<!-- test: error.n2 -->
A program of the review of constant fits, `review-num/n2.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Indexes = Array with Index

enum Wide
	low = 1
	big = 98
end 'Wide'

type Holder
	var xs as Indexes

	static function create() returns Self
		var xs = Indexes.create(0)
		xs.push(1)
		return Self{xs: xs}
	end 'create'

	function fill(mutates self)
		for mutates x in xs 'e'
			x = 2
		end 'e'
	end 'fill'
end 'Holder'

function generic(mutates xs Array with T, consumes v T) uses T where T implements Cloneable
	for mutates x in xs 'e'
		x = v.clone()
	end 'e'
end 'generic'

function parallelWrite(mutates xs Indexes)
	parallel x in xs 'e'
		x = 3
	end 'e'
end 'parallelWrite'

function main() returns ExitCode
	var xs = Indexes.create(0)
	xs.push(1)
	var h = Holder.create()
	h.fill()
	generic(xs, v: 98)
	parallelWrite(xs)
	print("{try xs.get(0) otherwise 0}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.n2.maxon:44:2: Value 98 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.n3 -->
A program of the review of constant fits, `review-num/n3.maxon`, is refused: Value -5 is outside the range of 'Full' (int(0 to 18446744073709551615)).
```maxon
typealias Full = int(0 to u64.max)

typealias Word = int(i64.min to i64.max)

typealias Fulls = Array with Full

typealias Chars = Array with Character

typealias Words = Array with Word

let Big = u64.max - 1

let Neg = 0 - 5

function fulls(mutates xs Fulls)
	for mutates x in xs 'e'
		x = Big
	end 'e'
	parallel x in xs 'p'
		x = u64.max
	end 'p'
	for mutates x in xs 'f'
		x = Neg
	end 'f'
end 'fulls'

function chars(mutates cs Chars)
	for mutates c in cs 'e'
		c = 'z'
	end 'e'
	for mutates c in cs 'f'
		c = 'a' + 1
	end 'f'
end 'chars'

function words(mutates ws Words)
	for mutates w in ws 'e'
		w = Big
	end 'e'
end 'words'

function main() returns ExitCode
	var xs = Fulls.create(0)
	xs.push(1)
	fulls(xs)
	var cs = Chars.create(0)
	cs.push('a')
	chars(cs)
	var ws = Words.create(0)
	ws.push(1)
	words(ws)
	print("{try xs.get(0) otherwise 0} {try cs.get(0) otherwise 'q'} {try ws.get(0) otherwise 0}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.n3.maxon:24:3: Value -5 is outside the range of 'Full' (int(0 to 18446744073709551615))
error E3005: specs/char-literal-to-int/error.n3.maxon:33:3: cannot assign a value of type 'int' to variable 'c', which holds 'Character'
error E3005: specs/char-literal-to-int/error.n3.maxon:39:3: Value 18446744073709551614 is outside the range of 'Word' (int(-9223372036854775808 to 9223372036854775807))
```

<!-- test: error.n4 -->
A program of the review of constant fits, `review-num/n4.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

function setIt(sets x Index)
	x = 'a' + 1
end 'setIt'

function mutIt(mutates x Index)
	x = 'a' - 1
end 'mutIt'

function main() returns ExitCode
	var i = 0 as Index
	setIt(i)
	mutIt(i)
	print("{i}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.n4.maxon:5:2: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.n4.maxon:9:2: Value 96 is outside the range of 'Index' (int(0 to 3))
error E3904: specs/char-literal-to-int/error.n4.maxon:14:8: 'i' already has a value, but the 'sets' parameter 'x' initialises its argument; declare a variable without a value: 'var x as T'
```

<!-- test: error.n4-mutates -->
A program of the review of constant fits, `review-num/n4.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

function setIt(mutates x Index)
	x = 'a' + 1
end 'setIt'

function mutIt(mutates x Index)
	x = 'a' - 1
end 'mutIt'

function main() returns ExitCode
	var i = 0 as Index
	setIt(i)
	mutIt(i)
	print("{i}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/char-literal-to-int/error.n4-mutates.maxon:5:2: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3005: specs/char-literal-to-int/error.n4-mutates.maxon:9:2: Value 96 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: n5 -->
A program of the review of constant fits, `review-num/n5.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Indexes = Array with Index

function fill(mutates xs Indexes, w Word, k Index)
	for mutates x in xs 'e'
		x = try k + 1 otherwise 0
	end 'e'
	parallel x in xs 'p'
		x = try w as Index otherwise 0
	end 'p'
	for mutates (i, x) in xs.enumerated() 'f'
		x = try i as Index otherwise 0
	end 'f'
end 'fill'

function main() returns ExitCode
	var xs = Indexes.create(0)
	xs.push(1)
	fill(xs, w: 98, k: 3)
	print("{try xs.get(0) otherwise 0}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```
