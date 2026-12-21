---
feature: method-calls
status: stable
keywords: [method, call, type, struct, instance]
category: type-system
---

# Method Calls

## Documentation

### Calling Methods

Methods are called using dot notation on an instance:

```text
type Counter
  var count as int

  function increment()
    count = count + 1
  end 'increment'

  function get() returns int
    return count
  end 'get'
end 'Counter'

function main() returns int
  var c = Counter{count: 0}
  c.increment()
  return c.get()
end 'main'
```

### Methods with Parameters

Methods can take parameters in addition to the implicit self:

```text
type Adder
  var value as int

  function add(n int)
    value = value + n
  end 'add'
end 'Adder'
```

### Methods Returning Values

Methods can return values that can be used in expressions:

```text
type Box
  var value as int

  function getValue() returns int
    return value
  end 'getValue'
end 'Box'

function main() returns int
  var b = Box{value: 42}
  return b.getValue() + 1  // 43
end 'main'
```

### Note on the four expected-error blocks

The four `error-*` cases below carry the compiler's own diagnostics. Each is ratified by
`maxon-bin/Compiler/ErrorCodeRegistry.maxon` — the single error-code registry — and by other specs,
not decided here:

- **The two unnamed-argument cases are `E2053`, not `E3005`.** The registry defines **E2053**
  (`callArgMissingLabel`) for exactly this rule. The compiler anchors on the
  OFFENDING ARGUMENT rather than on the call, which `consumeArgLabel`'s per-argument anchor buys.
  Already pinned by
  `parameter-labels.md`, `functions.md`, `where-clauses.md`, `union-managed-payload.md` and
  `enum-full.md`.
- **The too-many-arguments case keeps `E3036`** and differs only in wording, and in counting the
  arguments the author writes between the brackets, with no count for the receiver (`'Counter.increment' expects 0
  argument(s) but 1 were provided`, for an `increment()` that declares none) unless it is written there, as
  `Counter.increment(c, 5)` writes it (`expects 1 argument(s) but 2 were provided`).
- **The unknown-method case is `E4006`, not `E3004`.** A method call on a receiver whose type does not declare
  the method is refused under E4006, the code the registry defines for a method miss; `E3004`
  `callUnknownFunction` is the code for a free or qualified function name that does not exist.

## Tests

<!-- test: method-call-void -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Counter
	var count as Integer

	function increment(mutates self)
		count = try count + 1 otherwise panic("out of range")
	end 'increment'

	function get() returns Integer
		return count
	end 'get'

	static function create(count Integer) returns Self
		return Self{count: count}
	end 'create'
end 'Counter'

function main() returns ExitCode
	var c = Counter.create(0)
	c.increment()
	c.increment()
	c.increment()
	return try c.get() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: method-call-with-args -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Adder
	var total as Integer

	function add(mutates self, n Integer)
		total = try total + n otherwise panic("out of range")
	end 'add'

	function get() returns Integer
		return total
	end 'get'

	static function create(total Integer) returns Self
		return Self{total: total}
	end 'create'
end 'Adder'

function main() returns ExitCode
	var a = Adder.create(0)
	a.add(10)
	a.add(20)
	a.add(12)
	return try a.get() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: method-return-in-expr -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Box
	var value as Integer

	function getValue() returns Integer
		return value
	end 'getValue'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Box'

function main() returns ExitCode
	let b = Box.create(40)
	return try b.getValue() + 2 otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: method-multiple-args -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Calculator
	var result as Integer

	function addTwo(mutates self, a Integer, b Integer)
		result = try result + a + b otherwise panic("out of range")
	end 'addTwo'

	function get() returns Integer
		return result
	end 'get'

	static function create(result Integer) returns Self
		return Self{result: result}
	end 'create'
end 'Calculator'

function main() returns ExitCode
	var calc = Calculator.create(0)
	calc.addTwo(20, b: 22)
	return try calc.get() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: method-call-on-field-access -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Inner
	var value as Integer

	function get() returns Integer
		return value
	end 'get'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Inner'

type Outer
	var inner as Inner

	function getInnerValue() returns Integer
		return inner.get()
	end 'getInnerValue'

	static function create(inner Inner) returns Self
		return Self{inner: inner.clone()}
	end 'create'
end 'Outer'

function main() returns ExitCode
	let o = Outer.create(Inner.create(42))
	return try o.getInnerValue() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: method-modify-multiple-fields -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Point
	var x as Integer
	var y as Integer

	function moveBy(mutates self, dx Integer, dy Integer)
		x = try x + dx otherwise panic("out of range")
		y = try y + dy otherwise panic("out of range")
	end 'moveBy'

	function sum() returns Integer
		return try x + y otherwise panic("out of range")
	end 'sum'

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function main() returns ExitCode
	var p = Point.create(10, y: 10)
	p.moveBy(10, dy: 12)
	return try p.sum() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: method-return-comparison -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Value
	var n as Integer

	function isPositive() returns Integer
		if n > 0 'positive'
			return 1
		end 'positive'
		return 0
	end 'isPositive'

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Value'

function main() returns ExitCode
	let v = Value.create(42)
	return try v.isPositive() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: error-method-unnamed-args -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Adder
	var total as Integer

	function addTwo(mutates self, a Integer, b Integer)
		total = try total + a + b otherwise panic("out of range")
	end 'addTwo'

	static function create(total Integer) returns Self
		return Self{total: total}
	end 'create'
end 'Adder'

function main() returns ExitCode
	var x = Adder.create(0)
	x.addTwo(10, 20)
	return 0
end 'main'
```
```maxoncstderr
error E2053: specs/method-calls/error-method-unnamed-args.maxon:19:15: the second and later arguments must be named ('name: value')
```

<!-- test: method-named-args-reorder -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Calculator
	var result as Integer

	function compute(mutates self, a Integer, b Integer, c Integer)
		result = try a + b * c otherwise panic("out of range")
	end 'compute'

	function get() returns Integer
		return result
	end 'get'

	static function create(result Integer) returns Self
		return Self{result: result}
	end 'create'
end 'Calculator'

function main() returns ExitCode
	var calc = Calculator.create(0)
	calc.compute(10, c: 4, b: 8)
	return try calc.get() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: static-method-named-args -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Factory
	static function create(x Integer, y Integer) returns Integer
		return try x * 10 + y otherwise panic("out of range")
	end 'create'
end 'Factory'

function main() returns ExitCode
	return try Factory.create(4, y: 2) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error-static-method-unnamed-args -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Factory
	static function create(x Integer, y Integer) returns Integer
		return try x * 10 + y otherwise panic("out of range")
	end 'create'
end 'Factory'

function main() returns ExitCode
	return Factory.create(4, 2)
end 'main'
```
```maxoncstderr
error E2053: specs/method-calls/error-static-method-unnamed-args.maxon:12:27: the second and later arguments must be named ('name: value')
```

<!-- test: error-instance-method-too-many-args -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Counter
	var count as Integer

	function increment(mutates self)
		count = try count + 1 otherwise panic("out of range")
	end 'increment'

	static function create(count Integer) returns Self
		return Self{count: count}
	end 'create'
end 'Counter'

function main() returns ExitCode
	var c = Counter.create(0)
	c.increment(5)
	return 0
end 'main'
```
```maxoncstderr
error E3036: specs/method-calls/error-instance-method-too-many-args.maxon:19:4: 'Counter.increment' expects 0 argument(s) but 1 were provided
```

### An instance method named on its type

`Box.add(b, a: 1)` is `b.add(a: 1)`: the first argument is the receiver. The receiver is judged first: a call
with none is `E3193` and a first argument of another type `E3005` for `'self'`. A call that gives one is counted as the
author writes it, the receiver among the arguments between the brackets.

<!-- test: error.an-instance-method-named-on-its-type-counts-the-receiver-written-between-the-brackets -->
```maxon
typealias Num = int(0 to 100)

type Box
	var n as Num

	static function make(n Num) returns Box
		return Box{n: n}
	end 'make'

	function add(a Num, b Num = 2) returns Num
		return n
	end 'add'
end 'Box'

function main() returns ExitCode
	let b = Box.make(1)
	let y = Box.add(b, a: 1, b: 2, c: 3)
	print("{y}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3036: specs/method-calls/error.an-instance-method-named-on-its-type-counts-the-receiver-written-between-the-brackets.maxon:18:14: 'Box.add' expects 2 to 3 argument(s) but 4 were provided
```

<!-- test: error.an-instance-method-named-on-its-type-counts-a-missing-argument-with-the-receiver -->
```maxon
typealias Num = int(0 to 100)

type Box
	var n as Num

	static function make(n Num) returns Box
		return Box{n: n}
	end 'make'

	function add(a Num, b Num = 2) returns Num
		return n
	end 'add'
end 'Box'

function main() returns ExitCode
	let b = Box.make(1)
	let y = Box.add(b)
	print("{y}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3036: specs/method-calls/error.an-instance-method-named-on-its-type-counts-a-missing-argument-with-the-receiver.maxon:18:14: 'Box.add' expects 2 to 3 argument(s) but 1 were provided
```

<!-- test: error.an-instance-method-named-on-its-type-with-a-first-argument-of-another-type-is-a-receiver-mismatch -->
```maxon
typealias Num = int(0 to 100)

type Box
	var n as Num

	function add(a Num, b Num = 2) returns Num
		return n
	end 'add'
end 'Box'

function main() returns ExitCode
	let y = Box.add(1)
	print("{y}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/method-calls/error.an-instance-method-named-on-its-type-with-a-first-argument-of-another-type-is-a-receiver-mismatch.maxon:13:14: argument type mismatch for 'self': expected 'Box', got 'int'
```

<!-- test: error.an-instance-method-named-on-its-type-with-no-argument-has-no-receiver -->
```maxon
typealias Num = int(0 to 100)

type Box
	var n as Num

	function add(a Num, b Num = 2) returns Num
		return n
	end 'add'
end 'Box'

function main() returns ExitCode
	let y = Box.add()
	print("{y}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3193: specs/method-calls/error.an-instance-method-named-on-its-type-with-no-argument-has-no-receiver.maxon:13:14: 'add' is an instance method of 'Box' and needs a receiver: call it on a value, such as 'value.add(...)', or make it `static`
```

### Calling a method that does not exist

A call to a method the receiver's type does not declare is a compile error. This holds for
stdlib generic types (`Map`, `Array`, …) exactly as it does for user types — before, an
unknown method on a stdlib generic resolved to a bare `Map.set` callee that nothing had a
signature for, and the backend panicked in `lookupFuncParamTypes` instead of reporting the
typo.

<!-- test: error-no-such-method-on-user-type -->
```maxon

typealias ExitCode = int(0 to 255)

type Counter
	var count as ExitCode

	static function create() returns Counter
		return Counter{count: 0}
	end 'create'
end 'Counter'

function main() returns ExitCode
	var c = Counter.create()
	c.incrementt()
	return 0
end 'main'
```
```maxoncstderr
error E4006: <fragment>:15:4: Type 'Counter' has no method named 'incrementt'
```

<!-- test: error-no-such-method-on-stdlib-generic -->
⚠ **THE ANCHOR IS THE MEMBER, NOT THE RECEIVER.** The member is the token the
author has to change, and it is the one a method-miss diagnostic in this compiler always points at.
```maxon

typealias ExitCode = int(0 to 255)

typealias Count = int(0 to 1000)

typealias CountMap = Map with String, Count

function main() returns ExitCode
	var m = CountMap.create()
	m.set("a", value: 1 as Count)
	return 0
end 'main'
```
```maxoncstderr
error E4006: specs/method-calls/error-no-such-method-on-stdlib-generic.maxon:11:4: Type 'Map' has no method named 'set'
```

<!-- test: error.an-unknown-method-assigned-in-one-arm-of-a-join-reports-only-the-unknown-method -->
An unknown method whose result is assigned to a managed record local in one arm of an `if`, with the other arm assigning a real value, then read after the join. Only the method miss is reported; the merged binding is not examined.
```maxon
type Box
	export var name as String

	static function create() returns Self
		return Self{name: "a"}
	end 'create'
end 'Box'

function pick(cond bool) returns String
	var b = Box.create()
	if cond 'branch'
		b = b.nosuchMethod()
	end 'branch' else 'other'
		b = Box.create()
	end 'other'
	return b.name
end 'pick'

function main() returns ExitCode
	print(pick(true))
	return 0
end 'main'
```
```maxoncstderr
error E4006: specs/method-calls/error.an-unknown-method-assigned-in-one-arm-of-a-join-reports-only-the-unknown-method.maxon:13:9: Type 'Box' has no method named 'nosuchMethod'
```
