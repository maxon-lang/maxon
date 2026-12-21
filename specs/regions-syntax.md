---
feature: regions-syntax
status: experimental
keywords: [isolated, immutable, mutable, self, capability word, name, syntax error]
category: semantics
---

# Capability words are names, and a method's receiver is not a parameter

## Documentation

`isolated`, `immutable` and `mutable` are ordinary names: a function, a parameter or a local may be called so, and none
of them qualifies a type. Written where a type is expected (before the type of a parameter, a field or a result, of a
function type's parameter, of a type argument or a tuple item, or after `as`), the word is the parser's generic syntax
error, `E2010`, at the word or at the token after it. A method's receiver is `self`: it is never written as a parameter, so a
word before `self` in a parameter list is `E2010` too. A method reads its receiver whether the receiver is a frozen value
or not. A function type ends in `mutates captures` where its closures change what they captured.

## Tests

<!-- test: capability-word-on-a-value-type-refused -->
A capability word before a parameter's type is a syntax error, here at `immutable` before a number's type.

```maxon
typealias Tally = int(0 to u64.max)

function echo(n immutable Tally) returns Tally
	return n
end 'echo'

function main() returns ExitCode
	print("{echo(5)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2010: specs/regions-syntax/capability-word-on-a-value-type-refused.maxon:4:17: Expected 'Self', 'export', 'int', '(' or a name but got 'immutable'
```

<!-- test: a-capability-word-before-a-parameter-of-a-union-type-is-refused -->
A capability word before a parameter's type is a syntax error whatever the type is, here a union none of whose cases carries a payload.

```maxon
union Mode
	idle
	busy
end 'Mode'

function echo(m isolated Mode) returns Mode
	return m
end 'echo'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: <fragment>:7:17: Expected 'Self', 'export', 'int', '(' or a name but got 'isolated'
```

<!-- test: capability-word-on-a-payload-union-parameter-and-result-runs -->
A union with a payload is taken `consumes` as a parameter and returned as a result, and its payload is matched out.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Slot
	filled(box Box)
	vacant
end 'Slot'

function fill(n Count) returns Slot
	return Slot.filled(Box.create(n))
end 'fill'

function read(consumes slot Slot) returns Count
	return match slot 'which'
		filled(box) gives box.n
		vacant gives 0
	end 'which'
end 'read'

function main() returns ExitCode
	let slot = fill(7)
	return try read(slot) as ExitCode otherwise panic("read(slot) is not an exit code")
end 'main'
```
```exitcode
7
```

<!-- test: self-parameter-not-first-refused -->
A receiver is never written as a parameter: `self` after a capability word and another parameter is a parse error.

```maxon
typealias Tally = int(0 to u64.max)

type Scale
	var reading as Tally

	static function create(reading Tally) returns Self
		return Self{reading: reading}
	end 'create'

	function plus(by Tally, immutable self) returns Tally
		return self.reading + by
	end 'plus'
end 'Scale'

function main() returns ExitCode
	let scale = freeze(Scale.create(4))
	print("{scale.plus(3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2010: specs/regions-syntax/self-parameter-not-first-refused.maxon:11:36: Expected ')' but got 'self'
```

<!-- test: a-method-that-only-reads-its-receiver-runs-on-a-frozen-value -->
A method that only reads its receiver runs on a frozen value, and reads the receiver's field.

```maxon
typealias Tally = int(0 to u64.max)

type Scale
	var reading as Tally

	static function create(reading Tally) returns Self
		return Self{reading: reading}
	end 'create'

	function reported() returns Tally
		return self.reading
	end 'reported'
end 'Scale'

function main() returns ExitCode
	let frozen = freeze(Scale.create(42))
	print("{frozen.reported()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42
```

<!-- test: region-operator-word-before-a-spaced-parenthesis-is-the-operator -->
`freeze(…)` freezes its argument, and `swap(…)` is a call to the program's own `swap`.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function swap(left Tally, right Tally) returns Tally
	return try left * 10 + right otherwise panic("out of range")
end 'swap'

function main() returns ExitCode
	let pinned = freeze(Box.create(7))
	let swapped = swap(1, right: 2)
	print("{pinned.n} {swapped}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 12
```

<!-- test: a-mutates-captures-clause-converts-a-capture-writing-closure -->
`Tallier` ends in `mutates captures`, so a closure that writes the record it captured converts to it, and the running total survives between the two calls. A local named `captures` is an ordinary name.

```maxon
typealias Tally = int(0 to u64.max)

typealias Tallier = function(Tally) returns Tally mutates captures

type Total
	var sum as Tally

	static function create() returns Self
		return Self{sum: 0}
	end 'create'

	function bump(mutates self, n Tally) returns Tally
		self.sum = try self.sum + n otherwise panic("out of range")
		return self.sum
	end 'bump'
end 'Total'

function feed(mutates tallier Tallier) returns Tally
	let first = tallier(3)
	let second = tallier(4)
	return try first + second otherwise panic("out of range")
end 'feed'

function main() returns ExitCode
	var total = Total.create()
	let summed = feed(function(n) gives total.bump(n))
	let captures = try summed + 1 otherwise panic("out of range")
	print("{summed} {captures}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10 11
```

<!-- test: a-capability-word-before-a-fields-type-is-refused -->
A capability word before a field's type is a syntax error.

```maxon
typealias Tally = int(0 to 9)

type Gauge
	var reading as immutable Tally

	static function create() returns Self
		return Self{reading: 1}
	end 'create'
end 'Gauge'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: <fragment>:5:17: Expected 'Self', 'export', 'int', '(' or a name but got 'immutable'
```

<!-- test: capability-word-on-a-function-type-parameter-refused -->
A capability word before the type of a function type's parameter is a syntax error: the name before it is read as the type, and the parser stops at the word.

```maxon
typealias Tally = int(0 to 9)

typealias Visit = function(n immutable Tally)

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: <fragment>:4:30: Expected ')' but got 'immutable'
```

<!-- test: a-capability-word-before-a-results-type-is-refused -->
A capability word before a function's result type is a syntax error.

```maxon
typealias Tally = int(0 to 9)

function one() returns immutable Tally
	return 1
end 'one'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: <fragment>:4:24: Expected 'Self', 'export', 'int', '(' or a name but got 'immutable'
```

<!-- test: capability-word-on-a-map-key-argument-refused -->
A capability word before a `Map`'s key type argument is a syntax error.

```maxon
typealias Tally = int(0 to 9)

type Box
	export var n as Tally

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

typealias Table = Map with immutable Tally, Box

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: <fragment>:12:28: Expected 'Self', 'export', 'int', '(' or a name but got 'immutable'
```

<!-- test: a-capability-word-before-a-type-argument-is-refused -->
A capability word before the type argument of a generic type is a syntax error.

```maxon
typealias Tally = int(0 to 9)

type Box
	export var n as Tally

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

type Wrapper uses Element
	var item as Element
end 'Wrapper'

typealias Wrapped = Wrapper with isolated Box

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: <fragment>:16:34: Expected 'Self', 'export', 'int', '(' or a name but got 'isolated'
```

<!-- test: receiver-capability-on-a-static-function-refused -->
A static function's parameter list takes no `self`: the parser stops at it after a capability word.

```maxon
typealias Tally = int(0 to 9)

type Scale
	var reading as Tally

	static function create(immutable self) returns Self
		return Self{reading: 1}
	end 'create'
end 'Scale'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: specs/regions-syntax/receiver-capability-on-a-static-function-refused.maxon:7:35: Expected ')' but got 'self'
```

<!-- test: receiver-capability-on-a-free-function-refused -->
A free function's parameter list takes no `self` either: the parser stops at it after a capability word.

```maxon
typealias Tally = int(0 to 9)

function echo(mutable self) returns Tally
	return 1
end 'echo'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: <fragment>:4:23: Expected ')' but got 'self'
```

<!-- test: a-capability-word-after-as-other-than-isolated-refused -->
A capability word after `as` is a syntax error, here `mutable` before a record type.

```maxon
typealias Tally = int(0 to 9)

type Box
	export var n as Tally

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

function main() returns ExitCode
	let a = Box.create()
	let b = a as mutable Box
	print("{b.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2010: specs/regions-syntax/a-capability-word-after-as-other-than-isolated-refused.maxon:14:15: Expected 'Self', 'export', 'int', '(' or a name but got 'mutable'
```

<!-- test: a-capability-word-after-as-in-a-let-initializer-is-refused -->
`isolated` after `as` is a syntax error whatever type follows, here the initializer of a `let` that casts a number.

```maxon
typealias Tally = int(0 to 9)

function main() returns ExitCode
	let n = 5 as isolated Tally
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2010: <fragment>:5:15: Expected 'Self', 'export', 'int', '(' or a name but got 'isolated'
```

<!-- test: a-capability-word-after-as-in-the-argument-of-a-call-statement-is-refused -->
`isolated` after `as` is a syntax error in the argument of a call that is a statement.

```maxon
typealias Tally = int(0 to 9)

type Box
	export var n as Tally

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

function eat(b Box)
	print("{b.n}\n")
end 'eat'

function main() returns ExitCode
	let a = Box.create()
	eat(a as isolated Box)
	return 0
end 'main'
```
```maxoncstderr
error E2010: <fragment>:18:11: Expected 'Self', 'export', 'int', '(' or a name but got 'isolated'
```

<!-- test: a-capability-word-after-as-in-the-argument-of-a-call-in-a-let-initializer-is-refused -->
`isolated` after `as` is a syntax error in the argument of a call that initializes a `let`, as it is in a call statement.

```maxon
typealias Tally = int(0 to 9)

type Payload
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Payload'

function take(consumes p Payload) returns Tally
	return p.n
end 'take'

function main() returns ExitCode
	let k = take(Payload.create(1) as isolated Payload)
	print("{k}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2010: <fragment>:17:36: Expected 'Self', 'export', 'int', '(' or a name but got 'isolated'
```

<!-- test: mutable-tuple-item-refused -->
A capability word before a tuple item's type is a syntax error.

```maxon
typealias Tally = int(0 to 9)

type Box
	export var n as Tally

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

typealias Pair = (mutable Box, Tally)

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: specs/regions-syntax/mutable-tuple-item-refused.maxon:12:19: Expected 'Self', 'export', 'int', '(' or a name but got 'mutable'
```

<!-- test: capability-words-as-names-and-operands-compile-and-run -->
`isolated`, `immutable` and `mutable` are ordinary names, so a function named `isolated` is called, a parameter named `mutable` is read, and a local named `immutable` is the operand of `not`.

```maxon
typealias Tally = int(0 to u64.max)

function isolated(x Tally) returns Tally
	return try x + 1 otherwise panic("out of range")
end 'isolated'

function viaCall(x Tally) returns Tally
	return isolated(x)
end 'viaCall'

function viaOperand(x Tally) returns Tally
	return isolated(x)
end 'viaOperand'

function bump(mutable Tally) returns Tally
	return try mutable + 1 otherwise panic("out of range")
end 'bump'

function negated(flag bool) returns bool
	let immutable = flag
	return not immutable
end 'negated'

function mutable(x Tally) returns Tally
	return try x + 2 otherwise panic("out of range")
end 'mutable'

function immutable(x Tally) returns bool
	return x == 4
end 'immutable'

function viaMutable(x Tally) returns Tally
	return mutable(x)
end 'viaMutable'

function viaMutableOperand(x Tally) returns Tally
	return mutable(x)
end 'viaMutableOperand'

function viaNot(x Tally) returns bool
	return not immutable(x)
end 'viaNot'

function main() returns ExitCode
	let immutable = 1
	let readonly = 2
	print("{viaCall(5)} {viaOperand(5)} {bump(7)} {negated(true)} {immutable} {readonly} {viaMutable(5)} {viaMutableOperand(5)} {viaNot(4)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6 6 8 false 1 2 7 7 false
```
