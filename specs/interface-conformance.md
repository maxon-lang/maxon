---
feature: interface-conformance
status: stable
keywords: [interface, conformance, implements, type-checking]
category: type-system
---

# Interface Conformance Checking

## Documentation

### Declaring Interface Conformance

Types declare interface conformance using the `implements` keyword. The type must implement all methods declared by the interface:

```text
interface Printable
  function toString() returns int
end 'Printable'

type MyType implements Printable
  function toString() returns int
    return 42
  end 'toString'
end 'MyType'
```

### Multiple Interface Conformance

Types can conform to multiple interfaces:

```text
type MyType implements Interface1, Interface2
  // must implement all methods from both interfaces
end 'MyType'
```

### Conformance Errors

If a type declares conformance but doesn't implement all required methods, a compile error is reported:

```text
interface Counter
  function get() returns int
  function increment()
end 'Counter'

type BadCounter implements Counter
  function get() returns int
    return 0
  end 'get'
  // ERROR: missing 'increment' method
end 'BadCounter'
```

A method that satisfies a requirement may leave a parameter the contract names unread, and a parameter or a loop variable that nothing reads is accepted anywhere. A local that nothing reads is refused (`E3219`). A type that lists a name that is no interface in `implements` is refused (`E3015`); the literal markers of the library's headers (`BuiltinArrayLiteral` and the like) are no interfaces.

### Throws Conformance

An interface method's `throws` clause fixes the error type of every dispatch of that method, so an implementation's own clause must name the same type. A `throws` names a declared enum or union: a clause naming an interface such as `Error`, on a requirement or on any method, is refused (`E3113`), and so is one naming something nothing declares.

- **An implementation that names another type than a concrete requirement does is refused** (`E3016`), including an implementation that declares `throws Error` under `throws DigestError`.
- **A requirement whose `throws` names something undeclared is a mistake**, and the implementation is refused with the deficit named (`E3016`): name the error enum or union in the interface.
- **A user's own `enum Error` is a concrete type**, so a requirement that throws it demands that enum from every implementation.

## Tests

## Tests

<!-- test: conformance-basic -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Counter
	function get() returns Integer
	function increment(mutates self)
end 'Counter'

type SimpleCounter implements Counter
	var value as Integer

	function get() returns Integer
		return value
	end 'get'

	function increment(mutates self)
		value = try value + 1 otherwise panic("out of range")
	end 'increment'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'SimpleCounter'

function main() returns ExitCode
	var c = SimpleCounter.create(40)
	c.increment()
	c.increment()
	return try c.get() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: conformance-multiple-interfaces -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Readable
	function read() returns Integer
end 'Readable'

interface Writable
	function write(mutates self, value Integer)
end 'Writable'

type Buffer implements Readable, Writable
	var data as Integer

	function read() returns Integer
		return data
	end 'read'

	function write(mutates self, value Integer)
		data = value
	end 'write'

	static function create(data Integer) returns Self
		return Self{data: data}
	end 'create'
end 'Buffer'

function main() returns ExitCode
	var buf = Buffer.create(0)
	buf.write(42)
	return try buf.read() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: conformance-missing-method -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Counter
	function get() returns Integer
	function increment()
end 'Counter'

type BadCounter implements Counter
	let value as Integer

	function get() returns Integer
		return value
	end 'get'
end 'BadCounter'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/interface-conformance/conformance-missing-method.maxon:10:6: Partial interface implementation: type 'BadCounter' is missing 1 method(s):
  - increment() returns void
```

<!-- test: conformance-wrong-param-type -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Float = float(f64.min to f64.max)

interface Processor
	function process(value Integer) returns Integer
end 'Processor'

type BadProcessor implements Processor
	function process(value Float) returns Integer
		return 0
	end 'process'
end 'BadProcessor'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/interface-conformance/conformance-wrong-param-type.maxon:11:6: Partial interface implementation: type 'BadProcessor' has 1 method(s) with wrong signature:
  - process(value Float) returns Integer (expected process(value Integer) returns Integer)
```

<!-- test: conformance-wrong-return-type -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Float = float(f64.min to f64.max)

interface Provider
	function provide() returns Integer
end 'Provider'

type BadProvider implements Provider
	function provide() returns Float
		return 0.0
	end 'provide'
end 'BadProvider'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/interface-conformance/conformance-wrong-return-type.maxon:11:6: Partial interface implementation: type 'BadProvider' has 1 method(s) with wrong signature:
  - provide() returns Float (expected provide() returns Integer)
```

<!-- test: conformance-extra-methods-ok -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Simple
	function getValue() returns Integer
end 'Simple'

type Extended implements Simple
	let value as Integer

	function getValue() returns Integer
		return value
	end 'getValue'

	function extraMethod() returns Integer
		return 100
	end 'extraMethod'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Extended'

function main() returns ExitCode
	let e = Extended.create(42)
	return try e.getValue() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: conformance-no-interface -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Standalone
	var value as Integer

	function get() returns Integer
		return value
	end 'get'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Standalone'

function main() returns ExitCode
	let s = Standalone.create(42)
	return try s.get() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error.conformance-alias-crossing -->
A `typealias` names its own type, so a requirement spelled `A` is met only by an implementation spelling
`A`. `B` is a different type even over the identical range, and the refusal quotes both spellings, each
naming its own declaration.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias A = int(0 to 100)

typealias B = int(0 to 100)

interface Processor
	function process(value A) returns Integer
end 'Processor'

type Widget implements Processor
	var v as Integer

	function process(value B) returns Integer
		return value
	end 'process'

	static function create() returns Self
		return Self{v: 0}
	end 'create'
end 'Widget'

function main() returns ExitCode
	var w = Widget.create()
	return try w.process(7) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3016: specs/interface-conformance/error.conformance-alias-crossing.maxon:13:6: Partial interface implementation: type 'Widget' has 1 method(s) with wrong signature:
  - process(value B) returns Integer (expected process(value A) returns Integer)
```

<!-- test: error.an-interface-requirement-over-another-files-same-instance-alias-is-not-met -->
The same rule across two files, over a GENERIC alias. `alpha/ifc.maxon` and `beta/impl.maxon` each declare
`Bag = Array with Integer` — one instance, two declarations — so the requirement's `alpha.Bag` is not met by
a method taking `beta.Bag`. Both are exported from two directories, which is legal, and every file that sees
both names its own through its directory.
```maxon
// --- file: alpha/ifc.maxon
export typealias Integer = int(i64.min to i64.max)

export typealias Bag = Array with Integer

export interface Sink
	function put(b alpha.Bag) returns Integer
end 'Sink'

// --- file: beta/impl.maxon
export typealias Bag = Array with alpha.Integer

export type Store implements alpha.Sink
	var total as alpha.Integer

	export static function create() returns Store
		return Store{total: 0}
	end 'create'

	export function put(b beta.Bag) returns alpha.Integer
		return self.total + (b.count() as alpha.Integer)
	end 'put'
end 'Store'

// --- file: main.maxon
function main() returns ExitCode
	let store = beta.Store.create()
	var bag = beta.Bag.create(0)
	bag.push(3)
	let spare = alpha.Bag.create(0)
	return try (store.put(bag) + (spare.count() as alpha.Integer)) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3016: beta/specs/interface-conformance/error.an-interface-requirement-over-another-files-same-instance-alias-is-not-met.maxon:14:13: Partial interface implementation: type 'Store' has 1 method(s) with wrong signature:
  - put(b Bag) returns Integer (expected put(b Bag) returns Integer)
```

<!-- test: error.an-impl-over-another-files-same-named-alias-of-another-range-does-not-conform -->
The ranged form, over two RANGES. `a/` and `b/` each export `Score`, `a/`'s over `int(0 to 10)` and `b/`'s
over `int(0 to 100)`; a type is its declaration, not its name, so the requirement's `a.Score` is not met by
a method taking `b.Score`. Each file sees both exports, so each spells the one it means through its
directory, and both signature lines quote that spelling.
```maxon
// --- file: a/rater.maxon
export typealias Integer = int(i64.min to i64.max)

export typealias Score = int(0 to 10)

export interface Rater
	function rate(s a.Score) returns Integer
end 'Rater'

// --- file: b/judge.maxon
export typealias Score = int(0 to 100)

export type Judge implements a.Rater
	var bias as a.Integer

	export static function create() returns Judge
		return Judge{bias: 1}
	end 'create'

	export function rate(s b.Score) returns a.Integer
		return self.bias + (s as a.Integer)
	end 'rate'
end 'Judge'

// --- file: main.maxon
function main() returns ExitCode
	let judge = b.Judge.create()
	return 0
end 'main'
```
```maxoncstderr
error E3016: b/specs/interface-conformance/error.an-impl-over-another-files-same-named-alias-of-another-range-does-not-conform.maxon:14:13: Partial interface implementation: type 'Judge' has 1 method(s) with wrong signature:
  - rate(s Score) returns Integer (expected rate(s Score) returns Integer)
```

<!-- test: error.a-conformance-mismatch-over-a-contested-byte-array-names-it-in-source-form -->
The file declares its own `Byte` beside the library's, so `Bytes` is an `Array with Byte` over the
author's two-byte `Byte` and the library's `ByteArray` is a different type. Both signature lines name
each parameter as source spells it, and neither alias name is contested, so both stay bare.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Byte = int(0 to 1000)

typealias Bytes = Array with Byte

interface Sink
	function put(b Bytes) returns Integer
end 'Sink'

type Store implements Sink
	var total as Integer

	function put(b ByteArray) returns Integer
		return self.total + (b.count() as Integer)
	end 'put'

	static function create() returns Self
		return Self{total: 0}
	end 'create'
end 'Store'

function main() returns ExitCode
	let store = Store.create()
	let spare = Bytes.create(0)
	return try (store.put("A".toByteArray()) + (spare.count() as Integer)) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3016: specs/interface-conformance/error.a-conformance-mismatch-over-a-contested-byte-array-names-it-in-source-form.maxon:12:6: Partial interface implementation: type 'Store' has 1 method(s) with wrong signature:
  - put(b ByteArray) returns Integer (expected put(b Bytes) returns Integer)
```

<!-- test: an-impl-spelling-the-requirements-alias-qualified-meets-it -->
Only `alpha/` declares `Bag`. The requirement spells it bare and the implementation in `beta/` spells it
`alpha.Bag`: two spellings of one declaration, so the requirement is met.
```maxon
// --- file: alpha/ifc.maxon
export typealias Integer = int(i64.min to i64.max)

export typealias Bag = Array with Integer

export interface Sink
	function put(b Bag) returns Integer
end 'Sink'

// --- file: beta/impl.maxon
export type Store implements alpha.Sink
	var total as alpha.Integer

	export static function create() returns Store
		return Store{total: 0}
	end 'create'

	export function put(b alpha.Bag) returns alpha.Integer
		return try self.total + (b.count() as alpha.Integer) otherwise panic("out of range")
	end 'put'
end 'Store'

// --- file: main.maxon
function main() returns ExitCode
	let store = beta.Store.create()
	var bag = alpha.Bag.create(0)
	bag.push(3)
	bag.push(4)
	return try store.put(bag) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: conformance-alias-crossing -->
The crossing that IS legal: the implementation declares the requirement's own alias, and a `B` value
reaches it through the one door between two aliases, an explicit `as`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias A = int(0 to 100)

typealias B = int(0 to 100)

interface Processor
	function process(value A) returns Integer
end 'Processor'

type Widget implements Processor
	var v as Integer

	function process(value A) returns Integer
		return value
	end 'process'

	static function create() returns Self
		return Self{v: 0}
	end 'create'
end 'Widget'

function seed() returns B
	return 7
end 'seed'

function main() returns ExitCode
	let w = Widget.create()
	let b = seed()
	return try w.process(b as A) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

### A type implementing a compiler builtin interface

<!-- test: error.a-literal-marker-is-no-interface-a-type-can-implement -->
<!-- tier: stdlib -->
No literal marker is declared: `BuiltinArrayLiteral` names no interface, so a type that lists it in `implements` is refused (E3015), in the library tier as anywhere.
```maxon
public type MyCollection uses Element implements BuiltinArrayLiteral
	typealias Buf = __ManagedMemory with Element
	var managed as Buf

	static function init(mutates managed Buf) returns Self
		return Self{managed: managed}
	end 'init'
end 'MyCollection'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3015: <fragment>:2:13: type 'MyCollection' implements unknown interface 'BuiltinArrayLiteral'
```

<!-- test: interface-method-unused-param-allowed -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Greeter
	function greet(volume Integer) returns Integer
end 'Greeter'

type Silent implements Greeter
	let value as Integer

	function greet(volume Integer) returns Integer
		return value
	end 'greet'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Silent'

function callGreet(g Greeter) returns Integer
	return g.greet(99)
end 'callGreet'

function main() returns ExitCode
	let s = Silent.create(42)
	return try callGreet(s) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: interface-method-via-extended-interface -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Base
	function ping(payload Integer) returns Integer
end 'Base'

interface Extended extends Base
	function other() returns Integer
end 'Extended'

type Impl implements Extended
	let n as Integer

	function ping(payload Integer) returns Integer
		return n
	end 'ping'

	function other() returns Integer
		return try n + 1 otherwise panic("out of range")
	end 'other'

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Impl'

function callPing(b Base) returns Integer
	return b.ping(7)
end 'callPing'

function main() returns ExitCode
	let i = Impl.create(5)
	return try callPing(i) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```


<!-- test: interface-method-may-leave-a-required-parameter-unread -->
A method satisfying a requirement may leave a parameter the contract names unread: `Quiet.greet` ignores `volume` entirely and compiles, as does a parameter that nothing reads anywhere. The name is the interface's to choose, not the implementer's, and `_` is not needed. The receiver is concrete (`q.greet(7)`), the shape `conformance-basic` uses.
```maxon

typealias Integer = int(i64.min to i64.max)

interface Greeter
	function greet(volume Integer) returns Integer
end 'Greeter'

type Quiet implements Greeter
	let value as Integer

	function greet(volume Integer) returns Integer
		return value
	end 'greet'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Quiet'

function main() returns ExitCode
	let q = Quiet.create(42)
	return try q.greet(7) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-parameter-nothing-reads-in-a-method-that-is-no-requirement-is-accepted -->
A method of a conforming type that is not a requirement of the interface may leave a parameter unread: the program is accepted and `helper` returns `value`, so the exit code is 1.
```maxon

typealias Integer = int(i64.min to i64.max)

interface Greeter
	function greet() returns Integer
end 'Greeter'

type Hello implements Greeter
	let value as Integer

	function greet() returns Integer
		return value
	end 'greet'

	function helper(unused Integer) returns Integer
		return value
	end 'helper'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Hello'

function main() returns ExitCode
	let h = Hello.create(1)
	return try h.helper(5) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```


<!-- test: interface-method-local-var-still-errors -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Greeter
	function greet(volume Integer) returns Integer
end 'Greeter'

type Silent implements Greeter
	let value as Integer

	function greet(volume Integer) returns Integer
		let unusedLocal = 99
		return value
	end 'greet'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Silent'

function main() returns ExitCode
	let s = Silent.create(1)
	return try s.greet(0) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3219: <fragment>:13:7: unused local: 'unusedLocal' is bound and nothing reads it; delete it, or discard its value with '_ = '
```

<!-- test: interface-method-reports-every-unused-local-and-no-waived-parameter -->
The contract names `volume` and `pitch`, which go unread and are accepted; the two unread locals are each reported (`E3219`), and discarding a value with `_ =` is the fix.
```maxon

typealias Integer = int(i64.min to i64.max)

interface Greeter
	function greet(volume Integer, pitch Integer) returns Integer
end 'Greeter'

type Silent implements Greeter
	let value as Integer

	function greet(volume Integer, pitch Integer) returns Integer
		let first = 1
		let second = 2
		return value
	end 'greet'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Silent'

function main() returns ExitCode
	let s = Silent.create(1)
	return try s.greet(0, pitch: 0) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3219: <fragment>:13:7: unused local: 'first' is bound and nothing reads it; delete it, or discard its value with '_ = '
error E3219: <fragment>:14:7: unused local: 'second' is bound and nothing reads it; delete it, or discard its value with '_ = '
```

<!-- test: a-loop-variable-nothing-reads-in-an-interface-method-is-accepted -->
A loop variable nothing reads is accepted, as is the unread parameter `limit`: the loop counts three times and `value` is one more, so the exit code is 4.
```maxon

typealias Integer = int(i64.min to i64.max)

interface Counter
	function tally(limit Integer) returns Integer
end 'Counter'

type Impl implements Counter
	let value as Integer

	function tally(limit Integer) returns Integer
		var total = 0 as Integer
		for i in 0 upto 3 'l'
			total = try total + 1 otherwise panic("out of range")
		end 'l'
		return try total + value otherwise panic("out of range")
	end 'tally'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Impl'

function main() returns ExitCode
	let c = Impl.create(1)
	return try c.tally(3) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: interface-impl-ignore-param-name -->
An interface-implementing method may name a parameter `_` (the ignore name) even
when the interface declares it with a real name. The impl doesn't use the
argument; callers through the interface still pass it by the interface's name,
which they can see, so an `_` impl param satisfies any expected name — it can
never be the bound name. Without this carve-out the conformance check reports a
spurious E3016 "wrong signature" (`greet(_ bool)` vs `greet(loud bool)`).
Returns `7`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Greeter
	function greet(loud bool) returns Integer
end 'Greeter'

type Quiet implements Greeter
	let value as Integer

	function greet(_ bool) returns Integer
		return value
	end 'greet'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Quiet'

function useGreeter(g Greeter) returns Integer
	return g.greet(loud: true)
end 'useGreeter'

function main() returns ExitCode
	let q = Quiet.create(7)
	return try useGreeter(q) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: error.implements-unknown-interface -->
An `implements` clause naming an interface that does not exist is E3015, positioned at the type name:
a typo'd interface name must not silently pass.
```maxon

typealias Integer = int(i64.min to i64.max)

type Widget implements Drawable
	let size as Integer

	static function create(size Integer) returns Self
		return Self{size: size}
	end 'create'
end 'Widget'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3015: <fragment>:5:6: type 'Widget' implements unknown interface 'Drawable'
```

<!-- test: error.partial-builtin-interface -->
A struct declaring conformance to a stdlib protocol interface (synthesized by the compiler) without
supplying its method is the same E3016 as a user interface — here `Stringable` without `toString`.
```maxon

typealias Integer = int(i64.min to i64.max)

type Thing implements Stringable
	var id as Integer

	static function create(id Integer) returns Self
		return Self{id: id}
	end 'create'
end 'Thing'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: <fragment>:5:6: Partial interface implementation: type 'Thing' is missing 1 method(s):
  - toString() returns String
```

### `static` interface requirements

An `interface` may declare a `static function` requirement, and the conformance check holds a conformer to
it like any other requirement. Skipping it would not be a lenience but a disagreement: The compiler
dispatches an interface through a WITNESS TABLE with one slot per interface
method — statics included — and the slot is stamped with a relocation naming `<Type>.<method>`. A conformer
that supplied nothing would leave the linker resolving an address for a function nobody emitted, and the
build would die in `bakeFuncAbs64Relocs`, not in a diagnostic.

⚠ **THE RULE IS THE ONE E3016 ALREADY STATES, AND IT DOES NOT CONSULT THE WITNESS TABLE.** A type that does
not define all of an interface's members does not conform to it — whether or not any generic in the program
happens to instantiate against that interface. Making the table's existence decide conformance would leave
the same program accepted or rejected depending on a `typealias` written elsewhere, which is exactly the
two-components-disagreeing shape this rule closes.

⚠ **A PRESENT static's SIGNATURE IS CHECKED TOO**, because its slot carries an address whose ABI the
interface picked.

<!-- test: error.static-requirement-not-supplied -->
A `static` requirement the conformer does not supply is E3016, not a failure in
`bakeFuncAbs64Relocs`.
```maxon
typealias Code = int(0 to u32.max)

interface Wide
	static function tag() returns Code
	function digest() returns Code
end 'Wide'

type Point implements Wide
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns Code
		return self.x
	end 'digest'
end 'Point'

type Box uses T where T implements Wide
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run() returns Code
		return self.item.digest()
	end 'run'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let p = Point.create(42)
	let b = PointBox.create(p)
	return try b.run() as ExitCode otherwise panic("b.run() is not an exit code")
end 'main'
```
```maxoncstderr
error E3016: <fragment>:9:6: Partial interface implementation: type 'Point' is missing 1 method(s):
  - static tag() returns Code
```

<!-- test: error.static-requirement-not-supplied-without-witness -->
⭐ **WHETHER A WITNESS TABLE IS BUILT MUST NOT DECIDE WHETHER A TYPE CONFORMS.** The identical conformance
with no generic instantiation anywhere in the program — so no witness table, no relocation, nothing that
could fail at link time — is the SAME E3016.
```maxon
typealias Code = int(0 to u32.max)

interface Wide
	static function tag() returns Code
	function digest() returns Code
end 'Wide'

type Point implements Wide
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns Code
		return self.x
	end 'digest'
end 'Point'

function main() returns ExitCode
	let p = Point.create(42)
	return try p.digest() as ExitCode otherwise panic("p.digest() is not an exit code")
end 'main'
```
```maxoncstderr
error E3016: <fragment>:9:6: Partial interface implementation: type 'Point' is missing 1 method(s):
  - static tag() returns Code
```

<!-- test: static-requirement-supplied -->
⭐⭐ **THE OVER-REJECTION GUARD.** A conformer that DOES supply the static compiles and runs — and it is the
case a careless fix breaks, because checking a static requirement against the type's INSTANCE members
rejects this program while still rejecting the two above. The witness table is built here, so its `tag`
slot relocates against a `Point.tag` that exists.
```maxon
typealias Code = int(0 to u32.max)

interface Wide
	static function tag() returns Code
	function digest() returns Code
end 'Wide'

type Point implements Wide
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	static function tag() returns Code
		return 7
	end 'tag'

	function digest() returns Code
		return self.x
	end 'digest'
end 'Point'

type Box uses T where T implements Wide
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run() returns Code
		return self.item.digest()
	end 'run'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let p = Point.create(42)
	let b = PointBox.create(p)
	return try b.run() as ExitCode otherwise panic("b.run() is not an exit code")
end 'main'
```
```exitcode
42
```

<!-- test: error.static-requirement-wrong-signature -->
A supplied static whose signature disagrees with the requirement reaches E3016's WRONG-SIGNATURE arm, the
same arm an instance method reaches. Under dictionary-passing a static is dispatched through its witness
slot, so the shapes must agree.
```maxon
typealias Code = int(0 to u32.max)

interface Wide
	static function tag() returns Code
	function digest() returns Code
end 'Wide'

type Point implements Wide
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	static function tag(extra Code) returns Code
		return extra
	end 'tag'

	function digest() returns Code
		return self.x
	end 'digest'
end 'Point'

function main() returns ExitCode
	let p = Point.create(42)
	return try p.digest() as ExitCode otherwise panic("p.digest() is not an exit code")
end 'main'
```
```maxoncstderr
error E3016: <fragment>:9:6: Partial interface implementation: type 'Point' has 1 method(s) with wrong signature:
  - static tag(extra Code) returns Code (expected static tag() returns Code)
```

<!-- test: error.static-requirement-supplied-as-instance-method -->
⭐ **A RECEIVER-KIND DISAGREEMENT IS A SIGNATURE DISAGREEMENT (this compiler's own rule — neither reference has it).**
An instance method carries `__self` at position 0 and a static does not, so an instance impl installed in a
slot the interface declared static would be dispatched with no receiver in the register it reads `self`
from. The `static ` prefix is in the rendered signature precisely so this rejection's two halves do not
print as the same string.
```maxon
typealias Code = int(0 to u32.max)

interface Wide
	static function tag() returns Code
	function digest() returns Code
end 'Wide'

type Point implements Wide
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function tag() returns Code
		return self.x
	end 'tag'

	function digest() returns Code
		return self.x
	end 'digest'
end 'Point'

function main() returns ExitCode
	let p = Point.create(42)
	return try p.digest() as ExitCode otherwise panic("p.digest() is not an exit code")
end 'main'
```
```maxoncstderr
error E3016: <fragment>:9:6: Partial interface implementation: type 'Point' has 1 method(s) with wrong signature:
  - tag() returns Code (expected static tag() returns Code)
```

<!-- test: error.instance-requirement-supplied-as-static-method -->
The other direction, which accepted would be a SILENT WRONG ANSWER: an INSTANCE requirement met by a static
would be dispatched with a receiver passed into a callee with no `self` parameter.
```maxon
typealias Code = int(0 to u32.max)

interface Wide
	function digest() returns Code
end 'Wide'

type Point implements Wide
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	static function digest() returns Code
		return 7
	end 'digest'
end 'Point'

function main() returns ExitCode
	let p = Point.create(42)
	return try p.x as ExitCode otherwise panic("p.x is not an exit code")
end 'main'
```
```maxoncstderr
error E3016: <fragment>:8:6: Partial interface implementation: type 'Point' has 1 method(s) with wrong signature:
  - static digest() returns Code (expected digest() returns Code)
```

<!-- test: error.throws-wider-than-concrete-requirement -->
**The narrowing is one-directional.** The requirement names a concrete error type, so its ordinals are exactly what the `try` at the dispatch decodes; an implementation declaring `throws Error` is refused with the same sentence any other disagreeing pair of named types gets (`E3016`), and its own clause is refused too (`E3113`).
```maxon
typealias Code = int(0 to u32.max)

enum DigestError implements Error
	tooSmall
end 'DigestError'

interface Digest
	function digest() returns Code throws DigestError
end 'Digest'

type Point implements Digest
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns Code throws Error
		if self.x < 10 'small'
			throw DigestError.tooSmall
		end 'small'
		return self.x
	end 'digest'
end 'Point'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/interface-conformance/error.throws-wider-than-concrete-requirement.maxon:12:6: Partial interface implementation: type 'Point' has 1 method(s) with wrong signature:
  - digest() returns <invalid> (expected digest() returns Code throws DigestError)
error E3113: specs/interface-conformance/error.throws-wider-than-concrete-requirement.maxon:19:11: 'throws Error' names an INTERFACE. A caught error is decoded off the DECLARED clause, and an interface declares no case to decode — a payload-carrying conformer arrives as a heap box pointer that would be read back as an ordinal and never released. Name the error enum or union this function actually throws
```

<!-- test: error.a-requirement-that-throws-error-is-refused -->
A requirement that throws `Error` cannot be written: the interface `Digest` declares `throws Error`, which names an interface and no case to decode, so it is refused at the requirement (E3113). A conformer that throws a payload-carrying union has nothing to be narrowed against.
```maxon
typealias Code = int(0 to u32.max)

union BoxedError implements Error
	withMessage(msg String)
end 'BoxedError'

interface Digest
	function digest() returns Code throws Error
end 'Digest'

type Point implements Digest
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns Code throws BoxedError
		if self.x < 10 'small'
			throw BoxedError.withMessage("nope")
		end 'small'
		return self.x
	end 'digest'
end 'Point'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3113: <fragment>:9:11: 'throws Error' names an INTERFACE. A caught error is decoded off the DECLARED clause, and an interface declares no case to decode — a payload-carrying conformer arrives as a heap box pointer that would be read back as an ordinal and never released. Name the error enum or union this function actually throws
```

<!-- test: error.throws-unknown-requirement-type-is-not-abstract -->
**A requirement type nothing declares is a mistake.** `throws Bogus` names no declared enum or union, so nothing licenses an implementation to name something else: the implementation is refused (`E3016`) with the deficit named, and the fix is to name the error enum or union in the interface.
```maxon
typealias Code = int(0 to u32.max)

enum DigestError implements Error
	tooSmall
end 'DigestError'

interface Digest
	function digest() returns Code throws Bogus
end 'Digest'

type Point implements Digest
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns Code throws DigestError
		if self.x < 10 'small'
			throw DigestError.tooSmall
		end 'small'
		return self.x
	end 'digest'
end 'Point'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/interface-conformance/error.throws-unknown-requirement-type-is-not-abstract.maxon:12:6: Partial interface implementation: type 'Point' has 1 method(s) with wrong signature:
  - digest() cannot meet Digest's requirement, whose 'throws' names no declared enum or union: name the error enum or union in Digest
```

<!-- test: error.throws-requirement-shadowed-by-a-user-enum-is-concrete -->
**`Error` is a name, not a keyword, and a user may declare an `enum Error`**, which makes the requirement a concrete one: its cases are what the `try` at the dispatch decodes, so an implementation throwing another enum is refused (`E3016`).
```maxon
typealias Code = int(0 to u32.max)

enum Error
	shadowAlpha
	shadowBeta
end 'Error'

enum OtherError
	oops
end 'OtherError'

interface Digest
	function digest() returns Code throws Error
end 'Digest'

type Point implements Digest
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns Code throws OtherError
		if self.x < 10 'small'
			throw OtherError.oops
		end 'small'
		return self.x
	end 'digest'
end 'Point'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/interface-conformance/error.throws-requirement-shadowed-by-a-user-enum-is-concrete.maxon:17:6: Partial interface implementation: type 'Point' has 1 method(s) with wrong signature:
  - digest() returns Code throws OtherError (expected digest() returns Code throws Error)
```

<!-- test: error.a-method-throwing-an-undeclared-type-is-refused-beside-a-requirement-that-throws-error -->
The same requirement is refused (E3113), and so is the method that throws a name nothing declares: `throws Bogus` names no declared enum or union (E3113), each at its own clause.
```maxon
typealias Code = int(0 to u32.max)

interface Digest
	function digest() returns Code throws Error
end 'Digest'

type Point implements Digest
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns Code throws Bogus
		return self.x
	end 'digest'
end 'Point'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3113: <fragment>:5:11: 'throws Error' names an INTERFACE. A caught error is decoded off the DECLARED clause, and an interface declares no case to decode — a payload-carrying conformer arrives as a heap box pointer that would be read back as an ordinal and never released. Name the error enum or union this function actually throws
error E3113: <fragment>:15:11: 'throws Bogus' names no declared enum or union. A caught error is decoded off the DECLARED clause, so the clause has to name the type whose cases it decodes into
```

## A builtin literal marker is not a marker a user type may wear

### An interface named through its directory

<!-- test: a-type-implements-an-interface-named-through-its-directory -->
`K` implements `sub.Greeter`, the interface `sub/` declares, and is passed where that interface is the
parameter's type, so its `greet` answers through the conformance.
```maxon
// --- file: sub/greeter.maxon
export interface Greeter
	function greet() returns ExitCode
end 'Greeter'

// --- file: main.maxon
type K implements sub.Greeter
	let v as ExitCode

	static function make() returns K
		return K{v: 11}
	end 'make'

	function greet() returns ExitCode
		return self.v
	end 'greet'
end 'K'

function call(g sub.Greeter) returns ExitCode
	return g.greet()
end 'call'

function main() returns ExitCode
	return call(K.make())
end 'main'
```
```exitcode
11
```

<!-- test: an-interface-extends-an-interface-named-through-its-directory -->
`Both` extends `sub.Base`, so a conformer of `Both` answers `Base`'s requirement through it (5 + 6).
```maxon
// --- file: sub/base.maxon
export interface Base
	function base() returns ExitCode
end 'Base'

// --- file: main.maxon
interface Both extends sub.Base
	function more() returns ExitCode
end 'Both'

type K implements Both
	let v as ExitCode

	static function make() returns K
		return K{v: 5}
	end 'make'

	function base() returns ExitCode
		return self.v
	end 'base'

	function more() returns ExitCode
		return try self.v + 1 otherwise panic("out of range")
	end 'more'
end 'K'

function call(b Both) returns ExitCode
	return try b.base() + b.more() otherwise panic("out of range")
end 'call'

function main() returns ExitCode
	return call(K.make())
end 'main'
```
```exitcode
11
```

<!-- test: error.a-requirement-return-alias-is-not-met-by-another-alias -->
A requirement's return type is the alias it names, as a parameter's is: `Other` is a second alias of the
same instance as `IntArray`, so a `make()` returning `Other` does not meet a requirement returning
`IntArray`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias Other = Array with Integer

interface Maker
	function make() returns IntArray
end 'Maker'

type Builder implements Maker
	function make() returns Other
		return Other.create(0)
	end 'make'
end 'Builder'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/interface-conformance/error.a-requirement-return-alias-is-not-met-by-another-alias.maxon:12:6: Partial interface implementation: type 'Builder' has 1 method(s) with wrong signature:
  - make() returns Other (expected make() returns IntArray)
```
