---
feature: per-instance-typealias
status: experimental
keywords: [typealias, generics, type-safety, nominal-types, per-instance]
category: type-system
---

# Per-Instance Ranged Typealiases in Generics

## Documentation

### Overview

A `typealias` declared in the body of a type, or in an `extension` of it, is a member of the type, named
`Type.name`. A ranged typealias that a type without type parameters declares is a type of its own, as a top-level
one is. One declared in a generic type, or in an extension of one, is one type that every instance has, whose values
carry the brand of the instance typealias they came through.

### Syntax

```text
type Container uses T
	export typealias Idx = int(0 to u64.max)
	export typealias Items = Array with T

	export function get(index Idx) returns T
		// ...
	end 'get'
end 'Container'

typealias Names = Container with String
// `Names.Idx` and `Names.Items` are the members of this instance.
```

A type that declares one member of a name, in its body or in any of its extensions, cannot declare a second of that
name (`E3061` for two aliases, as the cases below show), and an extension may spell a member that the type or another
extension declares.

### Where a member is named

A typealias of an instance or of a function type that a type without type parameters declares is also the bare name of
that type in every file of its module. A ranged or tuple one, and one of a generic type, an interface or an extension,
has no bare name outside the type and is named `Type.name`.


## Tests

### Basic per-instance typealias: return type is tracked

<!-- test: basic-return-type -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Idx = int(0 to u64.max)
	export var value as T
	export var tag as Idx

	static function create(value T) returns Self where T implements Copyable
		return Self{value: value.clone(), tag: 0}
	end 'create'

	function getTag() returns Idx
		return self.tag
	end 'getTag'

	function withTag(t Idx) returns Self where T implements Copyable
		return Self{value: self.value.clone(), tag: t}
	end 'withTag'
end 'Wrapper'

typealias IntWrapper = Wrapper with Integer

function main() returns ExitCode
	var w = IntWrapper.create(42)
	w = w.withTag(7)
	let t = w.getTag()
	if t == 7 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

### Wrong instance tag is rejected

<!-- test: wrong-instance-error -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Idx = int(0 to u64.max)
	export var value as T
	export var tag as Idx

	static function create(value T, tag Idx) returns Self where T implements Copyable
		return Self{value: value.clone(), tag: tag}
	end 'create'

	function getTag() returns Idx
		return self.tag
	end 'getTag'

	function setTag(mutates self, t Idx)
		self.tag = t
	end 'setTag'
end 'Wrapper'

typealias WrapperA = Wrapper with Integer

typealias WrapperB = Wrapper with Integer

function main() returns ExitCode
	let a = WrapperA.create(1, tag: 5)
	var b = WrapperB.create(2, tag: 0)
	let aTag = a.getTag()
	b.setTag(aTag)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/per-instance-typealias/wrong-instance-error.maxon:30:4: argument type mismatch for 't': expected 'WrapperB.Idx', got 'WrapperA.Idx'
```

### Literal in range is accepted

<!-- test: literal-accepted -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Idx = int(0 to u64.max)
	export var value as T
	export var tag as Idx

	static function create(value T, tag Idx) returns Self where T implements Copyable
		return Self{value: value.clone(), tag: tag}
	end 'create'

	function getTag() returns Idx
		return self.tag
	end 'getTag'
end 'Wrapper'

typealias IntWrapper = Wrapper with Integer

function main() returns ExitCode
	let w = IntWrapper.create(42, tag: 5)
	let t = w.getTag()
	if t == 5 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

### Explicit conversion with 'as'

<!-- test: as-conversion -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Idx = int(0 to u64.max)
	export var value as T
	export var tag as Idx

	static function create(value T, tag Idx) returns Self where T implements Copyable
		return Self{value: value.clone(), tag: tag}
	end 'create'
end 'Wrapper'

typealias IntWrapper = Wrapper with Integer

typealias StrWrapper = Wrapper with String

function takeStrTag(t StrWrapper.Idx) returns StrWrapper.Idx
	return t
end 'takeStrTag'

function main() returns ExitCode
	let iw = IntWrapper.create(1, tag: 7)
	let intTag = iw.tag
	let strTag = intTag as StrWrapper.Idx
	let result = takeStrTag(strTag)
	if result == 7 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

### Dot-syntax construction

<!-- test: dot-construction -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Idx = int(0 to u64.max)
	export var value as T
	export var tag as Idx

	static function create(value T, tag Idx) returns Self where T implements Copyable
		return Self{value: value.clone(), tag: tag}
	end 'create'

	function getTag() returns Idx
		return self.tag
	end 'getTag'
end 'Wrapper'

typealias IntWrapper = Wrapper with Integer

function main() returns ExitCode
	let w = IntWrapper.create(99, tag: 42)
	let t = w.getTag()
	if t == 42 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

### Cast preserves the source's identity

An `as` between per-instance aliases is a CONVERSION: it yields a distinct value of the target
type and leaves the SOURCE unchanged. So after `let bTag = aTag as WB.Idx`, `aTag` is still
`WA.Idx` and remains usable everywhere `WA.Idx` is expected — the cast did not mutate it.

<!-- test: cast-preserves-source -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Idx = int(0 to u64.max)
	export var value as T
	export var tag as Idx

	static function create(value T, tag Idx) returns Self where T implements Copyable
		return Self{value: value.clone(), tag: tag}
	end 'create'

	function getTag() returns Idx
		return self.tag
	end 'getTag'

	function setTag(mutates self, t Idx)
		self.tag = t
	end 'setTag'
end 'Wrapper'

typealias WA = Wrapper with Integer

typealias WB = Wrapper with Integer

function main() returns ExitCode
	let a = WA.create(1, tag: 5)
	let aTag = a.getTag()
	let bTag = aTag as WB.Idx
	var a2 = WA.create(9, tag: 0)
	a2.setTag(aTag)
	let check = a2.getTag()
	if bTag == 5 'converted'
		if check == 5 'preserved'
			return 0
		end 'preserved'
	end 'converted'
	return 1
end 'main'
```
```exitcode
0
```

### Cast does not launder the source's instance

The `as` produces `bTag` (a `WB.Idx`), but `aTag` is STILL a `WA.Idx` — the cast is not an in-place
retag. So `bTag` is accepted where `WB.Idx` is expected, while the SOURCE `aTag` passed to the same
slot is the genuine cross-instance mismatch.

<!-- test: error.cast-does-not-launder-source -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Idx = int(0 to u64.max)
	export var value as T
	export var tag as Idx

	static function create(value T, tag Idx) returns Self where T implements Copyable
		return Self{value: value.clone(), tag: tag}
	end 'create'

	function getTag() returns Idx
		return self.tag
	end 'getTag'

	function setTag(mutates self, t Idx)
		self.tag = t
	end 'setTag'
end 'Wrapper'

typealias WA = Wrapper with Integer

typealias WB = Wrapper with Integer

function main() returns ExitCode
	let a = WA.create(1, tag: 5)
	let aTag = a.getTag()
	let bTag = aTag as WB.Idx
	var b = WB.create(2, tag: 0)
	b.setTag(bTag)
	b.setTag(aTag)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/per-instance-typealias/error.cast-does-not-launder-source.maxon:32:4: argument type mismatch for 't': expected 'WB.Idx', got 'WA.Idx'
```

### Per-instance Idx decays to plain int on return

A per-instance `Idx` is a nominal wrapper over a SCALAR int. `getTag()` returns `IW.Idx`, and `ExitCode` is
its own type, so returning it from an `ExitCode` function takes the one door between two names: `as`.
The cast is guard-free — the range fits — and yields the value.

<!-- test: return-decays-to-plain -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Idx = int(0 to 200)
	export var value as T
	export var tag as Idx

	static function create(value T, tag Idx) returns Self where T implements Copyable
		return Self{value: value.clone(), tag: tag}
	end 'create'

	function getTag() returns Idx
		return self.tag
	end 'getTag'
end 'Wrapper'

typealias IW = Wrapper with Integer

function main() returns ExitCode
	let w = IW.create(1, tag: 42)
	return w.getTag()
end 'main'
```
```exitcode
42
```

### A per-instance Idx does not take another alias's var

A per-instance `Idx` keeps its own identity at a store, as it does at a return and at a call: it does not
decay into a variable of another alias.

<!-- test: error.reassign-is-refused-by-the-vars-own-alias -->
Every `var` names its alias, so an instance's member alias does not decay into a plain binding: an
`IW.Idx` stored into an `Integer` var is refused at the store.
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Idx = int(0 to u64.max)
	export var value as T
	export var tag as Idx

	static function create(value T, tag Idx) returns Self where T implements Copyable
		return Self{value: value.clone(), tag: tag}
	end 'create'

	function getTag() returns Idx
		return self.tag
	end 'getTag'
end 'Wrapper'

typealias IW = Wrapper with Integer

function main() returns ExitCode
	let w = IW.create(1, tag: 7)
	var n = 0 as Integer
	n = w.getTag()
	if n == 7 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```maxoncstderr
error E3005: specs/per-instance-typealias/error.reassign-is-refused-by-the-vars-own-alias.maxon:23:2: cannot assign a value of type 'IW.Idx' to variable 'n', which holds 'Integer' — 'Integer' does not hold every value of 'IW.Idx': cast it with 'as Integer', which fails or converts a value outside 'Integer', or give it a type that 'Integer' holds
```

### A value that no instance gave fits every instance

The brand of a value is the instance alias it came through. A value that came through none (a literal cast to
the bare `Wrapper.Idx`, or the result of a function that returns it) has no brand, so it fits the `Idx` of
every instance, as a literal does.

<!-- test: a-value-no-instance-gave-fits-every-instance -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Idx = int(0 to 100)
	export var value as T
	export var tag as Idx

	static function create(consumes value T, tag Idx) returns Self
		return Self{value: value, tag: tag}
	end 'create'

	function getTag() returns Idx
		return self.tag
	end 'getTag'

	function setTag(mutates self, t Idx)
		self.tag = t
	end 'setTag'
end 'Wrapper'

typealias WA = Wrapper with Integer

typealias WB = Wrapper with Integer

function bare(i Wrapper.Idx) returns Wrapper.Idx
	return i
end 'bare'

function main() returns ExitCode
	var a = WA.create(1, tag: 5)
	var b = WB.create(2, tag: 0)
	let free = 4 as Wrapper.Idx
	a.setTag(free)
	b.setTag(free)
	let through = bare(a.getTag())
	b.setTag(through)
	if b.getTag() == 4 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

### A bit pattern and a float range are per-instance too

<!-- test: error.a-bits-member-is-per-instance -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Mask = bits(8)
	export var value as T
	export var mask as Mask

	static function create(consumes value T, mask Mask) returns Self
		return Self{value: value, mask: mask}
	end 'create'

	function getMask() returns Mask
		return self.mask
	end 'getMask'

	function setMask(mutates self, m Mask)
		self.mask = m
	end 'setMask'
end 'Wrapper'

typealias WA = Wrapper with Integer

typealias WB = Wrapper with Integer

function main() returns ExitCode
	let a = WA.create(1, mask: 5)
	var b = WB.create(2, mask: 0)
	b.setMask(a.getMask())
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:29:4: argument type mismatch for 'm': expected 'WB.Mask', got 'WA.Mask'
```

<!-- test: error.a-float-member-is-per-instance -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Gain = float(0.0 to 10.0)
	export var value as T
	export var gain as Gain

	static function create(consumes value T, gain Gain) returns Self
		return Self{value: value, gain: gain}
	end 'create'

	function getGain() returns Gain
		return self.gain
	end 'getGain'

	function setGain(mutates self, g Gain)
		self.gain = g
	end 'setGain'
end 'Wrapper'

typealias WA = Wrapper with Integer

typealias WB = Wrapper with Integer

function main() returns ExitCode
	let a = WA.create(1, gain: 5.0)
	var b = WB.create(2, gain: 0.0)
	b.setGain(a.getGain())
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:29:4: argument type mismatch for 'g': expected 'WB.Gain', got 'WA.Gain'
```

### A variable holds the instance it took

<!-- test: error.a-store-of-another-instances-member-is-refused -->
A `var` that took a `WB.Idx` is not assigned a `WA.Idx`, whatever the two ranges: the refusal is the brand's.
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Idx = int(0 to 100)
	export var value as T
	export var tag as Idx

	static function create(value T, tag Idx) returns Self where T implements Copyable
		return Self{value: value.clone(), tag: tag}
	end 'create'

	function getTag() returns Idx
		return self.tag
	end 'getTag'
end 'Wrapper'

typealias WA = Wrapper with Integer

typealias WB = Wrapper with Integer

function main() returns ExitCode
	let a = WA.create(1, tag: 5)
	let b = WB.create(2, tag: 0)
	var n = b.getTag()
	n = a.getTag()
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/per-instance-typealias/error.a-store-of-another-instances-member-is-refused.maxon:26:2: cannot assign a value of type 'WA.Idx' to variable 'n', which holds 'WB.Idx'; line 25 gave 'n' that brand: re-brand this value with 'as', or declare 'n' of the typealias that it is to hold
```

### An operator takes the members of one instance

Two instances' members are one type, so the brand tells them apart at an operator as it does at a call: `WA.Idx` and `WB.Idx`
are refused beside each other, as two typealiases of no instance are, and the members of one instance, or one of them and a
value no instance gave, are not.

<!-- test: error.an-arithmetic-of-two-instances-members-is-refused -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Idx = int(0 to 100)
	export var value as T
	export var tag as Idx

	static function create(consumes value T, tag Idx) returns Self
		return Self{value: value, tag: tag}
	end 'create'

	function getTag() returns Idx
		return self.tag
	end 'getTag'
end 'Wrapper'

typealias WA = Wrapper with Integer

typealias WB = Wrapper with Integer

function main() returns ExitCode
	let a = WA.create(1, tag: 5)
	let b = WB.create(2, tag: 0)
	let sum = a.getTag() + b.getTag()
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:25:23: operator '+' requires both operands to be the same type: 'WA.Idx' and 'WB.Idx' are different typealiases — cast one side with 'as'
```

<!-- test: error.an-equality-of-two-instances-members-is-refused -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Idx = int(0 to 100)
	export var value as T
	export var tag as Idx

	static function create(consumes value T, tag Idx) returns Self
		return Self{value: value, tag: tag}
	end 'create'

	function getTag() returns Idx
		return self.tag
	end 'getTag'
end 'Wrapper'

typealias WA = Wrapper with Integer

typealias WB = Wrapper with Integer

function main() returns ExitCode
	let a = WA.create(1, tag: 5)
	let b = WB.create(2, tag: 0)
	let same = a.getTag() == b.getTag()
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:25:24: operator '==' requires both operands to be the same type: 'WA.Idx' and 'WB.Idx' are different typealiases — cast one side with 'as'
```

<!-- test: error.an-ordering-of-two-instances-members-is-refused -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Idx = int(0 to 100)
	export var value as T
	export var tag as Idx

	static function create(consumes value T, tag Idx) returns Self
		return Self{value: value, tag: tag}
	end 'create'

	function getTag() returns Idx
		return self.tag
	end 'getTag'
end 'Wrapper'

typealias WA = Wrapper with Integer

typealias WB = Wrapper with Integer

function main() returns ExitCode
	let a = WA.create(1, tag: 5)
	let b = WB.create(2, tag: 0)
	let less = a.getTag() < b.getTag()
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:25:24: operator '<' requires both operands to be the same type: 'WA.Idx' and 'WB.Idx' are different typealiases — cast one side with 'as'
```

<!-- test: an-operator-over-one-instances-members-is-accepted -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Idx = int(0 to 100)
	export var value as T
	export var tag as Idx

	static function create(consumes value T, tag Idx) returns Self
		return Self{value: value, tag: tag}
	end 'create'

	function getTag() returns Idx
		return self.tag
	end 'getTag'
end 'Wrapper'

typealias WA = Wrapper with Integer

typealias WB = Wrapper with Integer

function main() returns ExitCode
	let a = WA.create(1, tag: 5)
	let b = WB.create(2, tag: 7)
	let free = 4 as Wrapper.Idx
	let sum = a.getTag() + a.getTag()
	let mixed = b.getTag() + free
	if sum == 10 and a.getTag() < 6 and mixed == 11 and b.getTag() == b.getTag() 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

### A refusal names the member the place declares

A place of a member's supertype names that member, and the cast it offers is to it, whichever member of the other instance
the value is.

<!-- test: error.a-supertype-parameter-names-its-own-member -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Idx = int(0 to 100)
	export typealias Small = int(0 to 10) implements Idx
	export var value as T
	export var tag as Idx
	export var low as Small

	static function create(consumes value T, tag Idx) returns Self
		return Self{value: value, tag: tag, low: 0}
	end 'create'

	function getLow() returns Small
		return self.low
	end 'getLow'

	function setTag(mutates self, t Idx)
		self.tag = t
	end 'setTag'
end 'Wrapper'

typealias WA = Wrapper with Integer

typealias WB = Wrapper with Integer

function main() returns ExitCode
	let a = WA.create(1, tag: 5)
	var b = WB.create(2, tag: 0)
	b.setTag(a.getLow())
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:31:4: argument type mismatch for 't': expected 'WB.Idx', got 'WA.Small'
```

## A member named through an instance alias is that instance's

`IntWrapper.Items`, where `typealias IntWrapper = Wrapper with Integer` and `Wrapper` declares `Items`, is the type that
`Items` is inside `Wrapper with Integer`, in a type and at the head of an expression alike. A scalar member also carries the
brand of the instance alias; any other is a brand only as a field, as inside the type, so the members of two instance
aliases of one argument list are one type, whose parts have the brands of those arguments.

### A member that is a generic instance is named through an instance alias

<!-- test: a-generic-instance-member-through-an-instance-alias-is-the-instances -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Holder uses T
	export typealias Items = Array with T
	export var first as T

	static function create(consumes first T) returns Self
		return Self{first: first}
	end 'create'
end 'Holder'

typealias IntHolder = Holder with Integer

function count(items IntHolder.Items) returns Count
	return items.count()
end 'count'

function main() returns ExitCode
	var items = IntHolder.Items.create(0)
	items.push(IntHolder.create(4).first)
	print("{count(items)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

### Every position a type is written in

<!-- test: a-member-named-through-an-instance-alias-is-written-in-every-position -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Items = Array with T
	export typealias Link = LinkState with T
	export var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'
end 'Wrapper'

typealias IntWrapper = Wrapper with Integer
typealias StrWrapper = Wrapper with String
typealias ItemsList = Array with IntWrapper.Items

type Holder
	export var held as IntWrapper.Items
	export var names as StrWrapper.Items

	static let seeded = IntWrapper.Items from [6]

	static function create() returns Self
		return Self{held: IntWrapper.Items.create(0), names: StrWrapper.Items.create(0)}
	end 'create'
end 'Holder'

let top = StrWrapper.Items from ["t", "u"]

function count(items IntWrapper.Items) returns Count
	return items.count()
end 'count'

function make() returns StrWrapper.Items
	var out = StrWrapper.Items.create(0)
	out.push("made")
	return out
end 'make'

function unwrap(m IntWrapper.Link) returns Integer
	return match m 'kind'
		next(x) gives x
		endOfList gives 0
	end 'kind'
end 'unwrap'

function main() returns ExitCode
	var a = IntWrapper.Items.create(0)
	a.push(1)
	a.push(2)

	var b as IntWrapper.Items
	b = IntWrapper.Items from [3, 4, 5]

	var w = IntWrapper.create()
	w.items.push(7)
	print("{count(a)} {count(b)} {count(w.items)} {count(Array from [1 as Integer])}\n")

	var h = Holder.create()
	h.held.push(9)
	h.names.push("n")
	print("{count(h.held)} {h.names.count()} {make().count()} {Holder.seeded.count()} {top.count()}\n")

	var list = ItemsList.create(0)
	list.push(a.clone())
	let casted = b as IntWrapper.Items
	print("{list.count()} {casted.count()} {sizeof(IntWrapper.Items)} {unwrap(IntWrapper.Link.next(4))}\n")
	return 0
end 'main'

union LinkState uses T
	next(value T)
	endOfList
end 'LinkState'
```
```exitcode
0
```
```stdout
2 3 1 1
1 1 1 1 2
1 3 8 4
```

### What the member names follows the instance

A member that names another member, a tuple, a function type or a map of the parameter, one an extension declares, a member of a
member at the head of an expression, and an instance written over the enclosing type's own parameter.

<!-- test: a-member-named-through-an-instance-alias-follows-what-it-names -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Seq uses Element
	function size() returns Count
end 'Seq'

extension Seq
	export typealias Elements = Array with Element
end 'Seq'

type Pool uses P
	export typealias Slots = Array with P
	export var one as P

	static function create(consumes one P) returns Self
		return Self{one: one}
	end 'create'
end 'Pool'

type Wrapper uses T implements Seq with T where T implements Hashable and Equatable and Droppable
	export typealias Items = Array with T
	export typealias Nested = Array with Items
	export typealias Table = Map with (T, Array with T)
	export typealias Pair = (T, Items)
	export typealias Step = function(T) returns T
	export typealias Sub = Pool with T
	export typealias Plain = Array with Integer
	export var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	function size() returns Count
		return self.seen
	end 'size'
end 'Wrapper'

extension Wrapper
	export typealias Extended = Array with (Array with T)
end 'Wrapper'

extension Wrapper where T implements Comparable
	export typealias Sorted = Array with T
end 'Wrapper'

type Outer uses U where U implements Hashable and Equatable and Droppable
	typealias Mine = Wrapper with U
	export var held as Mine.Items

	static function create() returns Self
		return Self{held: Mine.Items.create(0)}
	end 'create'

	function add(mutates self, consumes item U)
		var more = Mine.Items.create(0)
		more.push(item)
		self.held.append(more)
	end 'add'
end 'Outer'

typealias IntWrapper = Wrapper with Integer
typealias StrWrapper = Wrapper with String
typealias StrOuter = Outer with String

function double(x Integer) returns Integer
	return try x * 2 otherwise 0
end 'double'

function apply(f IntWrapper.Step, x Integer) returns Integer
	return f(x)
end 'apply'

function first(p IntWrapper.Pair) returns Integer
	return p.0
end 'first'

function main() returns ExitCode
	var nested = IntWrapper.Nested.create(0)
	nested.push(IntWrapper.Items from [1, 2])

	var table = StrWrapper.Table.create()
	try table.insert("k", value: StrWrapper.Items from ["x", "y", "z"]) otherwise panic("a new key")
	let found = try table.get("k") otherwise panic("the key just inserted")
	print("{nested.count()} {found.count()} {apply(double, x: 21)} {first((8, IntWrapper.Items.create(0)))}\n")

	var slots = IntWrapper.Sub.Slots.create(0)
	slots.push(5)
	var strSlots = StrWrapper.Sub.Slots.create(0)
	strSlots.push("z")
	let sub = StrWrapper.Sub.create("s")
	var plain = StrWrapper.Plain.create(0)
	plain.push(4)
	print("{slots.get(0)} {strSlots.count()} {sub.one} {plain.count()}\n")

	var extended = StrWrapper.Extended.create(0)
	extended.push(StrWrapper.Items from ["e"])
	var sorted as StrWrapper.Sorted
	sorted = StrWrapper.Sorted from ["b", "a"]
	sorted.sort()
	var elements = IntWrapper.Elements.create(0)
	elements.push(3)
	print("{extended.count()} {try sorted.get(0) otherwise "?"} {elements.count()}\n")

	var outer = StrOuter.create()
	outer.add("q")
	outer.add("r")
	print("{outer.held.count()} {try outer.held.get(1) otherwise "?"}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 3 42 8
5 1 s 1
1 a 1
2 r
```

### Two aliases of one instance give one member type

<!-- test: the-members-of-two-aliases-of-one-instance-are-one-type -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shown uses Item
	function show(item Item) returns Item
end 'Shown'

type Wrapper uses T
	export typealias Items = Array with T
	export typealias Showing = Shown with T
	export var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'
end 'Wrapper'

typealias A = Wrapper with Integer
typealias B = Wrapper with Integer
typealias IntArr = Array with Integer

type Doubler implements A.Showing
	export var k as Integer

	static function create() returns Self
		return Self{k: 2}
	end 'create'

	function show(item Integer) returns Integer
		return try item * self.k otherwise 0
	end 'show'
end 'Doubler'

type Holder
	export var a as A.Items
	export var plain as IntArr

	static function create() returns Self
		return Self{a: A.Items.create(0), plain: IntArr.create(0)}
	end 'create'
end 'Holder'

function takesA(x A.Items) returns Count
	return x.count()
end 'takesA'

function takesB(x B.Items) returns Count
	return x.count()
end 'takesB'

function takesArr(x IntArr) returns Count
	return x.count()
end 'takesArr'

function shown(s S, v Integer) uses S returns Integer where S implements B.Showing
	return s.show(v)
end 'shown'

function main() returns ExitCode
	var w = A.create()
	var u = B.create()
	let ws = A.Items from [4]
	let us = B.Items from [5, 6]
	let arr = IntArr from [7, 8, 9]
	var h = Holder.create()
	h.a = us.clone()
	h.a = arr.clone()
	h.plain = ws.clone()
	w.items = us.clone()
	u.items = h.a.clone()
	print("{takesA(w.items)} {takesB(u.items)} {takesA(us)} {takesB(ws)} {takesArr(ws)} {takesA(arr)} {takesArr(h.plain)}\n")
	print("{shown(Doubler.create(), v: 21)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 3 2 1 1 3 1
42
```

### What the member holds has the instance's brands

A member that is not scalar is no brand of the instance: its parts have the brands that the instance writes, wherever the
member is named through it, and those of a member that an interface's extension gives each conformer are what the
conformer implements the interface as.

<!-- test: what-a-member-of-an-instance-holds-goes-where-the-instances-brand-is-wanted -->
```maxon
typealias Ys = Array with Count

interface Source uses Item
	function give() returns Item
end 'Source'

extension Source
	export typealias Items = Array with Item
end 'Source'

type Home uses T where T implements Cloneable
	export typealias Both = (T, Count)
	export typealias Rows = Array with T
	export typealias Of = Source with T
end 'Home'

typealias HomeYs = Home with Ys

type Src implements HomeYs.Of
	export var n as Count

	function give() returns Ys
		return [self.n, self.n]
	end 'give'

	static function of(n Count) returns Self
		return Self{n: n}
	end 'of'
end 'Src'

function takesYs(ys Ys) returns Count
	return ys.count()
end 'takesYs'

function bound(s S) uses S returns Count where S implements HomeYs.Of
	return takesYs(s.give())
end 'bound'

function first(r HomeYs.Rows) returns Count
	return takesYs(try r.get(0) otherwise panic("a row"))
end 'first'

function main() returns ExitCode
	let ys = Ys from [1, 2]
	var made = HomeYs.Rows.create(0)
	made.push(ys.clone())
	let written = HomeYs.Rows from [ys.clone(), ys.clone()]
	let cast = [ys.clone()] as HomeYs.Rows
	let pair = (ys.clone(), 3) as HomeYs.Both
	var given = Src.Items.create(0)
	given.push(Src.of(7).give())
	print("{first(made)} {first(written)} {first(cast)} {takesYs(pair.0)} {pair.1} {bound(Src.of(5))} {first(given)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 2 2 2 3 2 2
```

<!-- test: error.a-member-named-through-an-instance-alias-holds-the-instances-brands -->
```maxon
typealias Xs = Array with Count

typealias Ys = Array with Count

interface Source uses Item
	function give() returns Item
end 'Source'

type Home uses T where T implements Cloneable
	export typealias Of = Source with T
	export typealias Both = (T, Count)
	export typealias Rows = Array with T
	export typealias Deep = Array with Rows
end 'Home'

typealias HomeYs = Home with Ys

typealias RowsList = Array with HomeYs.Rows

typealias RowsFn = function(HomeYs.Rows) returns Count

type Held
	export var rows as HomeYs.Rows
end 'Held'

function takesXs(xs Xs) returns Count
	return xs.count()
end 'takesXs'

function bound(s S) uses S returns Count where S implements HomeYs.Of
	return takesXs(s.give())
end 'bound'

function parameter(p HomeYs.Both) returns Count
	return takesXs(p.0)
end 'parameter'

function nested(r HomeYs.Deep) returns Count
	let row = try r.get(0) otherwise panic("a row")
	return takesXs(try row.get(0) otherwise panic("a row"))
end 'nested'

function field(h Held) returns Count
	return takesXs(try h.rows.get(0) otherwise panic("a row"))
end 'field'

function argument(l RowsList) returns Count
	let r = try l.get(0) otherwise panic("a row")
	return takesXs(try r.get(0) otherwise panic("a row"))
end 'argument'

function functionType(f RowsFn, rows Array with Xs) returns Count
	return f(rows)
end 'functionType'

function cast(ys Ys) returns Count
	let r = [ys.clone()] as HomeYs.Rows
	return takesXs(try r.get(0) otherwise panic("a row"))
end 'cast'

function fromHead(xs Xs) returns Count
	let r = HomeYs.Rows from [xs.clone()]
	return r.count()
end 'fromHead'

function staticHead(xs Xs) returns Count
	var r = HomeYs.Rows.create(0)
	r.push(xs.clone())
	return r.count()
end 'staticHead'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:32:9: argument type mismatch for 'xs': expected 'Xs', got 'Ys'
error E3005: <fragment>:36:9: argument type mismatch for 'xs': expected 'Xs', got 'Ys'
error E3005: <fragment>:41:9: argument type mismatch for 'xs': expected 'Xs', got 'Ys'
error E3005: <fragment>:45:9: argument type mismatch for 'xs': expected 'Xs', got 'Ys'
error E3005: <fragment>:50:9: argument type mismatch for 'xs': expected 'Xs', got 'Ys'
error E3005: <fragment>:54:9: argument type mismatch for 1: expected 'Array with Ys', got 'Array with Xs'
error E3005: <fragment>:59:9: argument type mismatch for 'xs': expected 'Xs', got 'Ys'
error E3005: <fragment>:63:31: argument type mismatch for 'value': expected 'Ys', got 'Xs'
error E3005: <fragment>:69:4: argument type mismatch for 'value': expected 'Ys', got 'Xs'
```

<!-- test: error.a-head-and-a-conformers-member-hold-the-instances-brands -->
```maxon
typealias Xs = Array with Count

typealias Ys = Array with Count

interface Source uses Item
	function give() returns Item
end 'Source'

extension Source
	export typealias Items = Array with Item
end 'Source'

type Home uses T where T implements Cloneable
	export typealias Of = Source with T
end 'Home'

typealias HomeYs = Home with Ys

type Src uses T implements Source with T where T implements Cloneable
	export var n as T

	static function of(consumes n T) returns Self
		return Self{n: n}
	end 'of'

	function give() returns T
		return self.n.clone()
	end 'give'
end 'Src'

typealias SrcYs = Src with Ys

type Fed
	export var n as Count
end 'Fed'

extension Fed implements HomeYs.Of
	function give() returns Ys
		return [self.n]
	end 'give'
end 'Fed'

interface Feeds extends HomeYs.Of
end 'Feeds'

type Child implements Feeds
	export var n as Count

	function give() returns Ys
		return [self.n]
	end 'give'
end 'Child'

typealias ItemsList = Array with Fed.Items

function takesXs(xs Xs) returns Count
	return xs.count()
end 'takesXs'

function given(s S) uses S, I returns I where S implements Source with I, I implements Droppable
	return s.give()
end 'given'

function headOfAnExtension(f Fed) returns Count
	return takesXs(given(f))
end 'headOfAnExtension'

function parent(c Child) returns Count
	return takesXs(given(c))
end 'parent'

function conformer(r SrcYs.Items) returns Count
	return takesXs(try r.get(0) otherwise panic("a row"))
end 'conformer'

function conformerHead(xs Xs) returns Count
	var r = SrcYs.Items.create(0)
	r.push(xs.clone())
	return r.count()
end 'conformerHead'

function aliasOfAPlainOne(l ItemsList) returns Count
	let r = try l.get(0) otherwise panic("a row")
	return takesXs(try r.get(0) otherwise panic("a row"))
end 'aliasOfAPlainOne'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:66:9: argument type mismatch for 'xs': expected 'Xs', got 'Ys'
error E3005: <fragment>:70:9: argument type mismatch for 'xs': expected 'Xs', got 'Ys'
error E3005: <fragment>:74:9: argument type mismatch for 'xs': expected 'Xs', got 'Ys'
error E3005: <fragment>:79:4: argument type mismatch for 'value': expected 'Ys', got 'Xs'
error E3005: <fragment>:85:9: argument type mismatch for 'xs': expected 'Xs', got 'Ys'
```

<!-- test: error.a-member-of-an-instance-of-another-module-holds-the-instances-brands -->
```maxon
// --- file: shapes/shapes.maxon
export typealias Ys = Array with Count

export type Home uses T where T implements Cloneable
	export typealias Rows = Array with T
	export var n as T
end 'Home'

export typealias HomeYs = Home with Ys

export function rows(ys Ys) returns HomeYs.Rows
	var out = HomeYs.Rows.create(0)
	out.push(ys.clone())
	return out
end 'rows'

// --- file: main.maxon
typealias Xs = Array with Count

function takesXs(xs Xs) returns Count
	return xs.count()
end 'takesXs'

function result(ys shapes.Ys) returns Count
	return takesXs(try shapes.rows(ys).get(0) otherwise panic("a row"))
end 'result'

function parameter(r shapes.HomeYs.Rows) returns Count
	return takesXs(try r.get(0) otherwise panic("a row"))
end 'parameter'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:26:9: argument type mismatch for 'xs': expected 'Xs', got 'Ys'
error E3005: <fragment>:30:9: argument type mismatch for 'xs': expected 'Xs', got 'Ys'
```

### The member holds the instance's types

Inside `Wrapper`, `IntWrapper.Items` is still the array of `Integer`, not of the parameter.

<!-- test: error.a-member-named-through-an-instance-alias-is-of-that-instances-types -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T where T implements Droppable
	export typealias Items = Array with T
	export var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function reset(mutates self)
		self.items = IntWrapper.Items.create(0)
	end 'reset'
end 'Wrapper'

typealias IntWrapper = Wrapper with Integer
typealias StrWrapper = Wrapper with String

function count(items IntWrapper.Items) returns Count
	return items.count()
end 'count'

function main() returns ExitCode
	var a = IntWrapper.Items.create(0)
	a.push("no")
	var b = StrWrapper.Items.create(0)
	print("{count(b)}\n")
	var c as StrWrapper.Items
	c = IntWrapper.Items.create(0)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:13:8: cannot assign a value of type 'Array with Integer' to field 'items' of 'Wrapper', which holds 'Wrapper.Items'
error E3005: <fragment>:26:4: argument type mismatch for 'value': expected 'Integer', got 'String'
error E3005: <fragment>:28:10: argument type mismatch for 'items': expected 'Array with Integer', got 'Array with String'
error E3005: <fragment>:30:2: cannot assign a value of type 'Array with Integer' to variable 'c', which holds 'Array with String'
```

### The generic and the alias may be of other modules

<!-- test: a-member-named-through-an-instance-alias-of-another-module -->
```maxon
// --- file: shapes/shapes.maxon
export typealias Octet = int(0 to 255)

export type Wrapper uses T
	export typealias Items = Array with T
	export typealias Nested = Array with Items
	export var held as Items

	export static function create() returns Self
		return Self{held: Items.create(0)}
	end 'create'
end 'Wrapper'

// --- file: shelf/shelf.maxon
export typealias Words = shapes.Wrapper with String

export function filled() returns Words.Items
	var out = Words.Items.create(0)
	out.push("a")
	out.push("b")
	return out
end 'filled'

export function count(items Words.Nested) returns Count
	return items.count()
end 'count'

// --- file: main.maxon
typealias Octets = shapes.Wrapper with shapes.Octet

function main() returns ExitCode
	var a as shelf.Words.Items
	a = shelf.filled()

	var b = shelf.Words.Items.create(0)
	b.push("c")

	var n = shelf.Words.Nested.create(0)
	n.push(a.clone())

	var c = Octets.Items.create(0)
	c.push(200)
	c.push(1)

	var w = Octets.create()
	w.held = c.clone()
	print("{a.count()} {b.count()} {shelf.count(n)} {c.get(0)} {w.held.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 1 1 200 2
```

### A member keeps its visibility

<!-- test: error.a-hidden-member-is-hidden-through-an-instance-alias -->
```maxon
// --- file: shapes/shapes.maxon
export type Wrapper uses T
	typealias Own = Array with T
	export var v as T
end 'Wrapper'

// --- file: main.maxon
typealias Words = shapes.Wrapper with String

function count(items Words.Own) returns Count
	return items.count()
end 'count'

function main() returns ExitCode
	let made = Words.Own.create(0)
	print("{count(made)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3008: <fragment>:11:22: 'Wrapper.Own' is not exported from module shapes: mark it 'export' to use it from the project root
error E3008: <fragment>:16:13: 'Wrapper.Own' is not exported from module shapes: mark it 'export' to use it from the project root
```

### A member that names itself is circular

<!-- test: error.a-member-that-names-itself-through-an-instance-alias-is-circular -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Kids = Array with IntWrapper.Kids
	export typealias Items = Array with T
	export var v as T
end 'Wrapper'

typealias IntWrapper = Wrapper with Integer

typealias Loop = Wrapper with Inner
typealias Inner = Array with Loop.Items

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2012: <fragment>:5:37: Circular typealias dependency: Wrapper.Kids
error E2012: <fragment>:13:30: Circular typealias dependency: Loop -> Inner -> Loop
```

### A refused member or instance is reported once

<!-- test: error.a-refused-member-or-instance-is-reported-once-through-an-instance-alias -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Broken = Array with Nope
	export typealias Items = Array with T
	export var v as T
end 'Wrapper'

typealias IntWrapper = Wrapper with Integer
typealias Unmade = Wrapper with Missing

function broken(x IntWrapper.Broken) returns ExitCode
	var y as IntWrapper.Broken
	let z = IntWrapper.Broken.create(0)
	return 0
end 'broken'

function unmade(x Unmade.Items) returns ExitCode
	let z = Unmade.Items.create(0)
	return 0
end 'unmade'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: <fragment>:5:39: Unknown type 'Nope'
error E3011: <fragment>:11:33: Unknown type 'Missing'
```

### A type may hold itself through a member

<!-- test: a-type-holds-itself-through-a-member-named-through-an-instance-alias -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Items = Array with T
	export typealias Link = LinkState with T
	export var n as Integer
end 'Wrapper'

typealias NodeWrapper = Wrapper with Node
typealias TreeWrapper = Wrapper with Tree

type Node
	export var kids as NodeWrapper.Items
	export var next as NodeWrapper.Link
	export var n as Integer

	static function leaf(n Integer) returns Self
		return Self{kids: NodeWrapper.Items.create(0), next: NodeWrapper.Link.endOfList, n: n}
	end 'leaf'
end 'Node'

union Tree
	tip(n Integer)
	branch(kids TreeWrapper.Items)
end 'Tree'

function count(t Tree) returns Count
	return match t 'kind'
		tip(_) gives 1
		branch(kids) gives kids.count()
	end 'kind'
end 'count'

function main() returns ExitCode
	var a = Node.leaf(1)
	a.kids.push(Node.leaf(2))
	var kids = TreeWrapper.Items.create(0)
	kids.push(Tree.tip(3))
	kids.push(Tree.tip(4))
	print("{a.kids.count()} {count(Tree.branch(kids))}\n")
	return 0
end 'main'

union LinkState uses T
	next(value T)
	endOfList
end 'LinkState'
```
```exitcode
0
```
```stdout
1 2
```

### A member that needs its holder has no value

<!-- test: error.a-type-that-needs-itself-through-a-member-named-through-an-instance-alias -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Pair = (T, T)
	export var n as Integer
end 'Wrapper'

typealias LoopWrapper = Wrapper with Loop

type Loop
	export var both as LoopWrapper.Pair
end 'Loop'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E4014: <fragment>:11:6: no value of 'Loop' can exist: making one needs another first (via Loop → both: (Loop, Loop) → 0: Loop); hold it in a union that has a case without it, or in an Array
```

### A service's message may take a member of an instance over its parameter

The message takes values of `T`, so a send that fails hands them back with an error that is over `T`: a member the
type's body declares, one an extension adds and one an interface's extension gives each conformer.

<!-- test: a-message-takes-a-member-of-an-instance-of-its-parameter -->
<!-- unsupported-targets: wasm32-wasi -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Seq uses Element
	function size() returns Count
end 'Seq'

extension Seq
	export typealias Elements = Array with Element
end 'Seq'

type Wrapper uses U implements Seq with U where U implements sendable
	export typealias Items = Array with U
	export var u as U

	function size() returns Count
		return 1
	end 'size'
end 'Wrapper'

extension Wrapper
	export typealias Added = Array with U
end 'Wrapper'

type Token
	var id as Integer

	static function make(id Integer) returns Token
		return Token{id: id}
	end 'make'

	function end(destructs self)
		print("ended {self.id}\n")
	end 'end'
end 'Token'

service Box uses T where T implements sendable has stopPolicy Drain
	typealias Mine = Wrapper with T
	typealias Kept = Array with Mine.Items
	typealias KeptAdded = Array with Mine.Added
	typealias KeptElements = Array with Mine.Elements

	var items as Kept
	var added as KeptAdded
	var elements as KeptElements

	static function create(like T) returns Self
		return Self{items: Kept.create(0), added: KeptAdded.create(0), elements: KeptElements.create(0)}
	end 'create'

	export function take(mutates self, consumes token Token, consumes values Mine.Items)
		token.end()
		self.items.push(values)
	end 'take'

	export function add(mutates self, consumes token Token, consumes values Mine.Added)
		token.end()
		self.added.push(values)
	end 'add'

	export function give(mutates self, consumes token Token, consumes values Mine.Elements)
		token.end()
		self.elements.push(values)
	end 'give'
end 'Box'

typealias Names = Array with String

function back(consumes token Token, consumes items Names) returns Count
	token.end()
	return items.count()
end 'back'

function main() returns ExitCode
	let h = spawn Box.create("a")
	let stopped = h.stopped()
	h.handle.requestStop()
	await stopped

	var taken = 0 as Count
	try h.take(Token.make(1), values: Names from ["b"]) otherwise (e) 'refused'
		match consumes e 'why'
			serviceStopped(token, values) then taken = back(token, items: values)
			cancelled(token, values) then taken = back(token, items: values)
		end 'why'
	end 'refused'

	var added = 0 as Count
	try h.add(Token.make(2), values: Names from ["c"]) otherwise (e) 'refusedAdd'
		match consumes e 'why'
			serviceStopped(token, values) then added = back(token, items: values)
			cancelled(token, values) then added = back(token, items: values)
		end 'why'
	end 'refusedAdd'

	var given = 0 as Count
	try h.give(Token.make(3), values: Names from ["d"]) otherwise (e) 'refusedGive'
		match consumes e 'why'
			serviceStopped(token, values) then given = back(token, items: values)
			cancelled(token, values) then given = back(token, items: values)
		end 'why'
	end 'refusedGive'
	print("back {taken} {added} {given}\n")
	h.stop()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ended 1
ended 2
ended 3
back 1 1 1
```

### A message takes its service's own typealias under a name the module declares too

The names of a message's signature are the service's in its message union as in the message: `Items` and `T` are those of
`Box`, not the typealiases of the module that share their names.

<!-- test: a-message-takes-its-service-s-typealias-over-the-module-s-of-the-name -->
<!-- unsupported-targets: wasm32-wasi -->
```maxon
typealias Items = int(0 to 9)

typealias T = int(0 to 99)

typealias Names = Array with String

service Box uses T where T implements sendable has stopPolicy Drain
	export typealias Items = Array with T
	typealias Kept = Array with Items

	var kept as Kept
	var held as Items

	static function create(like T) returns Self
		return Self{kept: Kept.create(0), held: Items.create(0)}
	end 'create'

	export function take(mutates self, consumes values Items)
		self.kept.push(values)
	end 'take'

	export function add(mutates self, consumes value T)
		self.held.push(value)
	end 'add'

	export function count() returns Count
		return self.kept.count() + self.held.count()
	end 'count'
end 'Box'

function main() returns ExitCode
	let h = spawn Box.create("a")
	try h.take(Names from ["b", "c"]) otherwise panic("take is refused")
	try h.add("d") otherwise panic("add is refused")
	print("count {try await h.count() otherwise 0}\n")
	h.stop()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
count 2
```

<!-- test: error.a-generic-instance-member-through-the-bare-generic-name-is-unsupported -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Holder uses T
	export typealias Items = Array with T
	export var first as T

	static function create(consumes first T) returns Self
		return Self{first: first}
	end 'create'
end 'Holder'

function count(items Holder.Items) returns Integer
	return 0
end 'count'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:13:22: Unsupported: 'Holder.Items' names a typealias through the generic type 'Holder', whose typealiases are at its own type parameters: write it inside the type or an extension of it
```

## A nested typealias is a MEMBER of its type, and every `extension` over that type may spell it

A nested `typealias` is keyed `<Type>.<member>` (`Parser.qualifiedInnerGenericAlias`), which is a
statement about WHOSE member it is and not about which file it was written in. So an `extension Foo`
in one file may spell a member `type Foo` — or another `extension Foo` — declared somewhere else,
exactly as it may call a method declared somewhere else.

The sorting extensions of `Array` share the aliases `SortComparator` and `MergeScratchArray` across files.
Each extension can use the bare names in its own methods.

⛔ **A FLAT, PROGRAM-WIDE NAME CANNOT DIAGNOSE TWO TYPES DECLARING ONE MEMBER NAME, AND the compiler
DELIBERATELY DOES NOT USE ONE.** Here the widening is the ENCLOSING TYPE's
own members and nothing else: a member of `Holder` reaches an `extension Holder` in any file, and it
own members and nothing else: a member of `Holder` reaches an `extension Holder` in any file, and it
reaches nothing else anywhere. The third case below is the half that says so.

⚠ **THE TYPE'S OWN BODY IS NOT GIVEN THIS.** A `type` body's signatures are read during the per-file
declaration sweep, which runs before any `extension` has been folded, so granting it would make the
sweep and the real parse record one written name under two spellings. An `extension` body is read only
by passes that both run after every extension's members are known
(`Queries.foldExtensionDeclarations` makes two, and the first one exists for this).

### A ranged member declared in another file's extension body

<!-- test: cross-file-extension-declares-the-ranged-member -->
`a.maxon`'s `extension Holder` declares `Idx`; `b.maxon`'s `extension Holder` names it bare in a
parameter. Before this rule the second file answered `E3011 Unknown type 'Idx'`.
```maxon
// --- file: a.maxon
typealias Num = int(0 to 200)

type Holder
	var v as Num

	static function create(v Num) returns Holder
		return Holder{v: v}
	end 'create'
end 'Holder'

extension Holder
	typealias Idx = int(0 to 100)

	function fromA(i Idx) returns Num
		return try self.v + (i as Num) otherwise panic("out of range")
	end 'fromA'
end 'Holder'

// --- file: b.maxon
extension Holder
	function fromB(i Idx) returns Num
		return try self.v + (i as Num) otherwise panic("out of range")
	end 'fromB'
end 'Holder'

// --- file: main.maxon
function main() returns ExitCode
	let h = Holder.create(1)
	let total = h.fromA(3) + h.fromB(30)
	if total == 35 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```exitcode
0
```

### A generic-instance member declared in another file's extension body

<!-- test: cross-file-extension-declares-the-generic-instance-member -->
The sorting extensions share `MergeScratchArray = Array with Element`. Here `a.maxon` declares
`Bag = Array with Num` in an extension, and `b.maxon` uses the alias in another extension of the same type.
```maxon
// --- file: a.maxon
typealias Num = int(0 to 200)

type Holder
	var v as Num

	static function create(v Num) returns Holder
		return Holder{v: v}
	end 'create'
end 'Holder'

extension Holder
	typealias Bag = Array with Num

	function fill() returns Bag
		var b = Bag.create(0)
		b.push(self.v)
		b.push(self.v)
		return b
	end 'fill'
end 'Holder'

// --- file: b.maxon
extension Holder
	function firstOf(b Bag) returns Num
		return try b.get(0) otherwise 0
	end 'firstOf'
end 'Holder'

// --- file: main.maxon
function main() returns ExitCode
	let h = Holder.create(20)
	let b = h.fill()
	if h.firstOf(b) == 20 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```exitcode
0
```

### The member is the ENCLOSING TYPE's, and an extension over ANOTHER type does not see it

<!-- test: error.a-nested-member-does-not-leak-to-another-types-extension -->
The whole point of the `<Type>.<member>` key, and the control the widening above owes: `Idx` is a
member of `Holder`, so an `extension Other` naming it bare is still refused. Under either reference
compiler's flat bare-name table this program compiles.
```maxon
// --- file: a.maxon
export typealias Num = int(0 to 200)

export type Holder
	export var v as Num
end 'Holder'

export type Other
	export var w as Num
end 'Other'

extension Holder
	export typealias Idx = int(0 to 100)

	export function fromA(i Idx) returns Num
		return try self.v + (i as Num) otherwise panic("out of range")
	end 'fromA'
end 'Holder'

// --- file: b.maxon
extension Other
	export function fromB(i Idx) returns Num
		return self.w + (i as Num)
	end 'fromB'
end 'Other'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: <fragment>:23:26: Unknown type 'Idx'
```

### A member declared in the TYPE's own body is spelled from an extension in another file

<!-- test: extension-spells-a-member-the-type-body-declares -->
`Map` declares the nested alias `Entry`. An extension in another file may name that alias regardless of file
order.
```maxon
// --- file: a.maxon
typealias Num = int(0 to 200)

type Holder
	typealias Idx = int(0 to 100)
	var v as Num

	static function create(v Num) returns Holder
		return Holder{v: v}
	end 'create'
end 'Holder'

// --- file: b.maxon
extension Holder
	function fromB(i Idx) returns Num
		return try self.v + (i as Num) otherwise panic("out of range")
	end 'fromB'
end 'Holder'

// --- file: main.maxon
function main() returns ExitCode
	let h = Holder.create(4)
	if h.fromB(3) == 7 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```exitcode
0
```

## An extension body's inner alias is PER-INSTANCE too

Everything above is about which bodies may SPELL a member. This is the other half: what the name then
MEANS. A nested `typealias` of a generic type is per-instance — `WrapperA.Idx` and `WrapperB.Idx` are
distinct types, which is what `wrong-instance-error` pins for a member declared in the `type` body.

⚠ **AN `extension` BODY'S MEMBER IS CHECKED THE SAME WAY, IN THE SAME FILE AND ACROSS FILES.** The
per-instance argument check reads `ProgramSignatures.methodInnerAliasParams`, recorded by
`recordScannedSignature`. Asking the BODY WALK's live alias set whether to look at all and whether a given
parameter names a member would record nothing for a method in an `extension` body other than the one
that declared the alias, and nothing at all across files. Both doors ask `namesInnerAliasHere`, the one
home of "does this written name denote an inner alias here", so the check and the DENOTATION cannot
disagree.

<!-- test: error.an-extension-bodys-inner-alias-is-per-instance -->
The alias and its user are in ONE file, in two `extension` bodies.
```maxon
// --- file: a.maxon
export typealias Integer = int(i64.min to i64.max)

export type Wrapper uses T
	export var value as T
	export var tag as Integer

	export static function create(value T, tag Integer) returns Self where T implements Copyable
		return Self{value: value.clone(), tag: tag}
	end 'create'
end 'Wrapper'

extension Wrapper
	export typealias Idx = int(0 to 100)

	export function getTag() returns Idx
		return 1
	end 'getTag'
end 'Wrapper'

extension Wrapper
	export function useTag(t Idx) returns Integer
		return t
	end 'useTag'
end 'Wrapper'

// --- file: main.maxon
typealias Num = int(0 to 200)

typealias WA = Wrapper with Integer

typealias WB = Wrapper with Num

function main() returns ExitCode
	let a = WA.create(1, tag: 1)
	let b = WB.create(2, tag: 2)
	let fromA = a.getTag()
	return b.useTag(fromA) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/per-instance-typealias/error.an-extension-bodys-inner-alias-is-per-instance.maxon:39:11: argument type mismatch for 't': expected 'WB.Idx', got 'WA.Idx'
```

<!-- test: error.a-cross-file-extension-inner-alias-is-per-instance -->
Moving the second `extension Wrapper` to another file preserves the spelling of the member alias. A value
for a different instance must still be refused.
```maxon
// --- file: a.maxon
export typealias Integer = int(i64.min to i64.max)

export type Wrapper uses T
	export var value as T
	export var tag as Integer

	export static function create(value T, tag Integer) returns Self where T implements Copyable
		return Self{value: value.clone(), tag: tag}
	end 'create'
end 'Wrapper'

extension Wrapper
	export typealias Idx = int(0 to 100)

	export function getTag() returns Idx
		return 1
	end 'getTag'
end 'Wrapper'

// --- file: b.maxon
extension Wrapper
	export function useTag(t Idx) returns Integer
		return t
	end 'useTag'
end 'Wrapper'

// --- file: main.maxon
typealias Num = int(0 to 200)

typealias WA = Wrapper with Integer

typealias WB = Wrapper with Num

function main() returns ExitCode
	let a = WA.create(1, tag: 1)
	let b = WB.create(2, tag: 2)
	let fromA = a.getTag()
	return b.useTag(fromA) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/per-instance-typealias/error.a-cross-file-extension-inner-alias-is-per-instance.maxon:40:11: argument type mismatch for 't': expected 'WB.Idx', got 'WA.Idx'
```

## A type has ONE member of each name, however many `extension` bodies write it

An `extension` body's nested `typealias` is a member of every type the extension reaches, keyed
`<Type>.<member>` for the whole program. A second `extension` declaring the same member for the same type
therefore declares a second meaning for ONE key, and nothing could tell the two apart at a reader: the
fold keeps whichever site it reached last, and every signature built from the other site's spelling
silently means the survivor's instance. Two declarations of one name are ambiguous, whether the instances
differ or not, so the later one is refused at its name. The earlier one is the one whose file sorts first,
byte by byte, and then the one written first in the file.

### Two extensions in two files declare different instances of one member

<!-- test: error.two-extensions-declare-different-instances-of-one-member -->
`Box implements Seq`, and `a.maxon`'s and `b.maxon`'s `extension Seq` each declare `Items` — an `Array`
and a `List`. `Box.Items` has no single meaning, and a reader of it was handed whichever site folded last.
```maxon
// --- file: seq.maxon
export typealias Digit = int(0 to 9)

export interface Seq uses Item
	function first() returns Item
end 'Seq'

// --- file: box.maxon
export type Box implements Seq with Digit
	export var n as Digit

	export static function create(n Digit) returns Self
		return Self{n: n}
	end 'create'

	export function first() returns Digit
		return self.n
	end 'first'
end 'Box'

// --- file: a.maxon
export extension Seq
	export typealias Items = Array with Item

	export function all() returns Items
		return Items.create(0)
	end 'all'
end 'Seq'

// --- file: b.maxon
export extension Seq
	export typealias Items = List with Item

	export function listed() returns Items
		return Items.create()
	end 'listed'
end 'Seq'

// --- file: main.maxon
function main() returns ExitCode
	let box = Box.create(3)
	let all = box.all()
	let listed = box.listed()
	return (all.count() + listed.count()) as ExitCode
end 'main'
```
```maxoncstderr
error E3061: specs/per-instance-typealias/error.two-extensions-declare-different-instances-of-one-member.maxon:33:19: Duplicate typealias 'Items': `Seq.Items` is already declared by an `extension` in a.maxon:2:19
```

<!-- test: error.two-conditional-extensions-declare-one-member -->
Two CONDITIONAL extensions of one interface each declare `Items`, and each is withheld from the conformer the other
reaches. A typealias of an extension belongs to every type that implements the interface, so the second declaration
is a duplicate whatever the `where` clauses say.
```maxon
// --- file: seq.maxon
interface Seq uses Item
	function first() returns Item
end 'Seq'

// --- file: items.maxon
enum Flag
	up
	down
end 'Flag'

type Rank implements Comparable
	var level as Level

	static function create(level Level) returns Self
		return Self{level: level}
	end 'create'

	function compare(other Rank) returns Ordering
		return self.level.compare(other.level)
	end 'compare'
end 'Rank'

typealias Level = int(0 to 9)

type Flagged implements Seq with Flag
	var flag as Flag

	static function create(flag Flag) returns Self
		return Self{flag: flag}
	end 'create'

	function first() returns Flag
		return self.flag
	end 'first'
end 'Flagged'

type Ranked implements Seq with Rank
	var rank as Rank

	static function create(rank Rank) returns Self
		return Self{rank: rank}
	end 'create'

	function first() returns Rank
		return self.rank
	end 'first'
end 'Ranked'

// --- file: a.maxon
extension Seq where Item implements Hashable
	typealias Items = Array with Item

	function hashedItems() returns Items
		return Items.create(0)
	end 'hashedItems'
end 'Seq'

// --- file: b.maxon
extension Seq where Item implements Comparable
	typealias Items = List with Item

	function rankedItems() returns Items
		return Items.create()
	end 'rankedItems'
end 'Seq'

// --- file: main.maxon
function main() returns ExitCode
	let flagged = Flagged.create(Flag.up)
	let ranked = Ranked.create(Rank.create(2))
	let hashed = flagged.hashedItems()
	hashed.push(flagged.first())
	let listed = ranked.rankedItems()
	listed.append(ranked.first())
	return (hashed.count() + listed.count()) as ExitCode
end 'main'
```
```maxoncstderr
error E3061: <fragment>:62:12: Duplicate typealias 'Items': `Seq.Items` is already declared by an `extension` in a.maxon:2:12
```

### Two extensions in two files declare the SAME instance of one member

<!-- test: error.two-extensions-declare-the-same-instance-of-one-member -->
The same program with both sites declaring `Array with Item`. The two spellings denote one instance, but
each declaration is its own, and a type has one member of each name: the duplicate is refused exactly as
a different instance is.
```maxon
// --- file: seq.maxon
export typealias Digit = int(0 to 9)

export interface Seq uses Item
	function first() returns Item
end 'Seq'

// --- file: box.maxon
export type Box implements Seq with Digit
	export var n as Digit

	export static function create(n Digit) returns Self
		return Self{n: n}
	end 'create'

	export function first() returns Digit
		return self.n
	end 'first'
end 'Box'

// --- file: a.maxon
export extension Seq
	export typealias Items = Array with Item

	export function all() returns Items
		return Items.create(0)
	end 'all'
end 'Seq'

// --- file: b.maxon
export extension Seq
	export typealias Items = Array with Item

	export function again() returns Items
		return Items.create(0)
	end 'again'
end 'Seq'

// --- file: main.maxon
function main() returns ExitCode
	let box = Box.create(3)
	let all = box.all()
	let again = box.again()
	return (all.count() + again.count()) as ExitCode
end 'main'
```
```maxoncstderr
error E3061: specs/per-instance-typealias/error.two-extensions-declare-the-same-instance-of-one-member.maxon:33:19: Duplicate typealias 'Items': `Seq.Items` is already declared by an `extension` in a.maxon:2:19
```

### Two extensions in ONE file declare one member

<!-- test: error.two-extensions-in-one-file-declare-one-member -->
The refusal does not depend on the sites being in different files: the later `extension Seq` is the
duplicate, and the message names the file the earlier one is in, which is this one.
```maxon
// --- file: seq.maxon
export typealias Digit = int(0 to 9)

export interface Seq uses Item
	function first() returns Item
end 'Seq'

// --- file: box.maxon
export type Box implements Seq with Digit
	export var n as Digit

	export static function create(n Digit) returns Self
		return Self{n: n}
	end 'create'

	export function first() returns Digit
		return self.n
	end 'first'
end 'Box'

// --- file: ext.maxon
export extension Seq
	export typealias Items = Array with Item

	export function all() returns Items
		return Items.create(0)
	end 'all'
end 'Seq'

export extension Seq
	export typealias Items = List with Item

	export function listed() returns Items
		return Items.create()
	end 'listed'
end 'Seq'

// --- file: main.maxon
function main() returns ExitCode
	let box = Box.create(3)
	let all = box.all()
	let listed = box.listed()
	return (all.count() + listed.count()) as ExitCode
end 'main'
```
```maxoncstderr
error E3061: specs/per-instance-typealias/error.two-extensions-in-one-file-declare-one-member.maxon:32:19: Duplicate typealias 'Items': `Seq.Items` is already declared by an `extension` in ext.maxon:2:19
```

### One extension body declares a member twice

<!-- test: error.one-extension-body-declares-a-member-twice -->
```maxon
// --- file: seq.maxon
export typealias Digit = int(0 to 9)

export interface Seq uses Item
	function first() returns Item
end 'Seq'

// --- file: box.maxon
export type Box implements Seq with Digit
	export var n as Digit

	export static function create(n Digit) returns Self
		return Self{n: n}
	end 'create'

	export function first() returns Digit
		return self.n
	end 'first'
end 'Box'

// --- file: ext.maxon
export extension Seq
	export typealias Items = Array with Item
	export typealias Items = List with Item

	export function all() returns Items
		return Items.create()
	end 'all'
end 'Seq'

// --- file: main.maxon
function main() returns ExitCode
	let box = Box.create(3)
	let all = box.all()
	return all.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3061: specs/per-instance-typealias/error.one-extension-body-declares-a-member-twice.maxon:25:19: Duplicate typealias 'Items': `Seq.Items` is already declared by an `extension` in ext.maxon:2:19
```

### The refusal covers the ranged, function and tuple forms too

<!-- test: error.two-extensions-declare-a-ranged-member -->
A ranged `typealias Idx` is a different registry from the generic-instance forms above, and a
type extension (`extension Holder`) reaches one type rather than every conformer of an interface.
```maxon
// --- file: holder.maxon
export typealias Num = int(0 to 200)

export type Holder
	export var v as Num

	export static function create(v Num) returns Holder
		return Holder{v: v}
	end 'create'
end 'Holder'

// --- file: a.maxon
extension Holder
	export typealias Idx = int(0 to 100)

	export function fromA(i Idx) returns Num
		return self.v + (i as Num)
	end 'fromA'
end 'Holder'

// --- file: b.maxon
extension Holder
	export typealias Idx = int(0 to 50)

	export function fromB(i Idx) returns Num
		return self.v + (i as Num)
	end 'fromB'
end 'Holder'

// --- file: main.maxon
function main() returns ExitCode
	let h = Holder.create(1)
	return (h.fromA(3) + h.fromB(30)) as ExitCode
end 'main'
```
```maxoncstderr
error E3061: <fragment>:24:19: Duplicate typealias 'Idx': `Holder.Idx` is already declared by an `extension` in a.maxon:2:19
```

<!-- test: error.two-extensions-declare-a-function-member -->
```maxon
// --- file: holder.maxon
export typealias Num = int(0 to 200)

export type Holder
	export var v as Num

	export static function create(v Num) returns Holder
		return Holder{v: v}
	end 'create'
end 'Holder'

// --- file: a.maxon
extension Holder
	export typealias Step = function(Num) returns Num

	export function fromA(step Step) returns Num
		return step(self.v)
	end 'fromA'
end 'Holder'

// --- file: b.maxon
extension Holder
	export typealias Step = function(Num, Num) returns Num

	export function fromB(step Step) returns Num
		return step(self.v, 1)
	end 'fromB'
end 'Holder'

// --- file: main.maxon
function main() returns ExitCode
	let h = Holder.create(1)
	return h.fromA(function(n) gives n) as ExitCode
end 'main'
```
```maxoncstderr
error E3061: <fragment>:24:19: Duplicate typealias 'Step': `Holder.Step` is already declared by an `extension` in a.maxon:2:19
```

<!-- test: error.two-extensions-declare-a-tuple-member -->
```maxon
// --- file: holder.maxon
export typealias Num = int(0 to 200)

export type Holder
	export var v as Num

	export static function create(v Num) returns Holder
		return Holder{v: v}
	end 'create'
end 'Holder'

// --- file: a.maxon
extension Holder
	export typealias Pair = (Num, Num)

	export function fromA() returns Pair
		return (self.v, self.v)
	end 'fromA'
end 'Holder'

// --- file: b.maxon
extension Holder
	export typealias Pair = (Num, String)

	export function fromB() returns Pair
		return (self.v, "b")
	end 'fromB'
end 'Holder'

// --- file: main.maxon
function main() returns ExitCode
	let h = Holder.create(1)
	let pair = h.fromA()
	return pair.0 as ExitCode
end 'main'
```
```maxoncstderr
error E3061: <fragment>:24:19: Duplicate typealias 'Pair': `Holder.Pair` is already declared by an `extension` in a.maxon:2:19
```

### What the refusal leaves alone

<!-- test: extensions-declare-members-of-different-names-and-conformers-keep-their-own -->
Two `extension Seq` bodies declaring DIFFERENT members, and two conformers each receiving the same member
through ONE extension: the key is `<Type>.<member>`, so neither is a duplicate.
```maxon
// --- file: seq.maxon
typealias Digit = int(0 to 9)

interface Seq uses Item
	function first() returns Item
end 'Seq'

// --- file: box.maxon
type Box implements Seq with Digit
	var n as Digit

	static function create(n Digit) returns Self
		return Self{n: n}
	end 'create'

	function first() returns Digit
		return self.n
	end 'first'
end 'Box'

type Crate implements Seq with Digit
	var n as Digit

	static function create(n Digit) returns Self
		return Self{n: n}
	end 'create'

	function first() returns Digit
		return self.n
	end 'first'
end 'Crate'

// --- file: a.maxon
extension Seq
	typealias Items = Array with Item

	function all() returns Items
		return Items.create(0)
	end 'all'
end 'Seq'

// --- file: b.maxon
extension Seq
	typealias Chain = List with Item

	function chained() returns Chain
		return Chain.create()
	end 'chained'
end 'Seq'

// --- file: main.maxon
function main() returns ExitCode
	let box = Box.create(3)
	let crate = Crate.create(4)
	var all = box.all()
	all.push(box.first())
	var more = crate.all()
	more.push(crate.first())
	var chain = crate.chained()
	chain.append(crate.first())
	return try (all.count() + more.count() + chain.count()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

## A body declares each nested typealias ONCE

A `type` or `interface` body is one member list, so a nested `typealias` name written twice in it is a
duplicate whatever the two declarations denote: the compiler would otherwise keep whichever it read last and
give the first declaration's own signatures that instance without a word. The later declaration is
`E3061` at its name, and the rule covers the generic-instance,
ranged, function and tuple forms alike.

### One type body declares a member twice

<!-- test: error.a-type-body-declares-a-generic-member-twice -->
```maxon
typealias Digit = int(0 to 9)

type Box
	typealias Items = List with Digit
	typealias Items = Array with Digit
	export var n as Digit

	static function create(n Digit) returns Self
		return Self{n: n}
	end 'create'

	function items() returns Items
		return Items.create()
	end 'items'
end 'Box'

function main() returns ExitCode
	let box = Box.create(3)
	var xs = box.items()
	xs.push(box.n)
	return xs.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3061: <fragment>:6:12: Duplicate typealias 'Items': `Box.Items` is already declared earlier in the body of `Box` at <fragment>:5:12
```

<!-- test: error.a-type-body-declares-a-ranged-member-twice -->
```maxon
type Box
	typealias Idx = int(0 to 9)
	typealias Idx = int(0 to 99)
	export var n as Idx

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

function main() returns ExitCode
	let box = Box.create()
	return box.n as ExitCode
end 'main'
```
```maxoncstderr
error E3061: <fragment>:4:12: Duplicate typealias 'Idx': `Box.Idx` is already declared earlier in the body of `Box` at <fragment>:3:12
```

<!-- test: error.a-type-body-declares-a-function-member-twice -->
```maxon
typealias Number = int(0 to 9)

type Box
	typealias Op = function(Number) returns Number
	typealias Op = function(Number, Number) returns Number
	export var n as Number

	static function create() returns Self
		return Self{n: 1}
	end 'create'

	function apply(op Op) returns Number
		return op(self.n, 2)
	end 'apply'
end 'Box'

function main() returns ExitCode
	let box = Box.create()
	return box.apply(function(a, b) gives a + b) as ExitCode
end 'main'
```
```maxoncstderr
error E3061: <fragment>:6:12: Duplicate typealias 'Op': `Box.Op` is already declared earlier in the body of `Box` at <fragment>:5:12
```

<!-- test: error.a-type-body-declares-a-tuple-member-twice -->
```maxon
typealias Number = int(0 to 9)

type Box
	typealias Pair = (Number, Number)
	typealias Pair = (Number, Number, Number)
	export var n as Number

	static function create() returns Self
		return Self{n: 1}
	end 'create'

	function pair() returns Pair
		return (self.n, self.n, self.n)
	end 'pair'
end 'Box'

function main() returns ExitCode
	let box = Box.create()
	let pair = box.pair()
	return pair.0 as ExitCode
end 'main'
```
```maxoncstderr
error E3061: <fragment>:6:12: Duplicate typealias 'Pair': `Box.Pair` is already declared earlier in the body of `Box` at <fragment>:5:12
```

<!-- test: error.an-interface-body-declares-a-member-twice -->
```maxon
typealias Digit = int(0 to 9)

interface Seq uses Item
	typealias Items = Array with Item
	typealias Items = List with Item
	function first() returns Item
end 'Seq'

type Box implements Seq with Digit
	export var n as Digit

	static function create(n Digit) returns Self
		return Self{n: n}
	end 'create'

	function first() returns Digit
		return self.n
	end 'first'
end 'Box'

function main() returns ExitCode
	let box = Box.create(3)
	return box.first() as ExitCode
end 'main'
```
```maxoncstderr
error E3061: <fragment>:6:12: Duplicate typealias 'Items': `Seq.Items` is already declared earlier in the body of `Seq` at <fragment>:5:12
```

### What the refusal leaves alone

<!-- test: two-types-each-declare-a-member-of-one-name -->
The key is `<Type>.<member>`, so two types declaring `Items` once each are not duplicates of each other,
and neither is a type body beside an `extension` of another type declaring the same name.
```maxon
typealias Digit = int(0 to 9)

type Box
	typealias Items = List with Digit
	export var n as Digit

	static function create(n Digit) returns Self
		return Self{n: n}
	end 'create'

	function items() returns Items
		return Items.create()
	end 'items'
end 'Box'

type Crate
	typealias Items = Array with Digit
	export var n as Digit

	static function create(n Digit) returns Self
		return Self{n: n}
	end 'create'

	function items() returns Items
		return Items.create(0)
	end 'items'
end 'Crate'

function main() returns ExitCode
	let box = Box.create(3)
	let crate = Crate.create(4)
	var listed = box.items()
	listed.prepend(box.n)
	var arrayed = crate.items()
	arrayed.push(crate.n)
	return try (listed.count() + arrayed.count()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: two-types-each-get-an-extension-member-of-one-name -->
The key is `<Type>.<member>` for an `extension` body too, so an `extension Box` declaring `Items` as a `List` and
an `extension Crate` declaring `Items` as an `Array` are not duplicates, and each body reads its own
declaration whichever file is folded first.
```maxon
// --- file: types.maxon
typealias Digit = int(0 to 9)

type Box
	var n as Digit

	static function create(n Digit) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Crate
	var n as Digit

	static function create(n Digit) returns Self
		return Self{n: n}
	end 'create'
end 'Crate'

// --- file: box.maxon
extension Box
	typealias Items = List with Digit

	function items() returns Items
		var made = Items.create()
		made.append(self.n)
		return made
	end 'items'
end 'Box'

// --- file: crate.maxon
extension Crate
	typealias Items = Array with Digit

	function items() returns Items
		var made = Items.create(0)
		made.push(self.n)
		return made
	end 'items'
end 'Crate'

// --- file: main.maxon
function main() returns ExitCode
	let box = Box.create(3)
	let crate = Crate.create(4)
	let listed = box.items()
	let arrayed = crate.items()
	return try (listed.count() + arrayed.count()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

## A type's own nested typealias and an extension's of the same name follow the method rule

A nested typealias is a member of its type exactly as a method is, and a name written by the type's body and
by an extension is resolved the way two methods of that name are (`interface-extensions.md`'s
`a-conformers-own-declaration-still-shadows-an-extensions`):

- **A type extension** (`extension Box`) that declares a member the type's own body declares would hide it,
  so it is `E3061` at the extension's declaration, the
  collision being found across files and for a standard-library type's members too.
- **An interface extension** supplies a DEFAULT: a conformer whose own body declares the member keeps its own,
  and the extension's methods, compiled for that conformer, read the conformer's declaration.

### A type extension may not declare a member the type's body declares

<!-- test: error.a-type-extension-declares-a-generic-member-the-types-body-declares -->
```maxon
typealias Digit = int(0 to 9)

type Box
	typealias Items = List with Digit
	export var n as Digit

	static function create(n Digit) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

extension Box
	typealias Items = Array with Digit

	function all() returns Items
		return Items.create()
	end 'all'
end 'Box'

function main() returns ExitCode
	let box = Box.create(3)
	var xs = box.all()
	xs.push(box.n)
	return xs.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3061: <fragment>:14:12: Duplicate typealias 'Items': `Box.Items` is already declared in the body of `Box` at <fragment>:5:12
```

<!-- test: error.a-type-extension-declares-a-ranged-member-the-types-body-declares -->
```maxon
type Box
	typealias Idx = int(0 to 9)
	export var n as Idx

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

extension Box
	typealias Idx = int(0 to 99)

	function wide(i Idx) returns Idx
		return i
	end 'wide'
end 'Box'

function main() returns ExitCode
	let box = Box.create()
	return box.wide(5) as ExitCode
end 'main'
```
```maxoncstderr
error E3061: <fragment>:12:12: Duplicate typealias 'Idx': `Box.Idx` is already declared in the body of `Box` at <fragment>:3:12
```

<!-- test: error.a-type-extension-declares-a-function-member-the-types-body-declares -->
```maxon
typealias Number = int(0 to 9)

type Box
	typealias Op = function(Number) returns Number
	export var n as Number

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

extension Box
	typealias Op = function(Number, Number) returns Number

	function apply(op Op) returns Number
		return op(self.n, 2)
	end 'apply'
end 'Box'

function main() returns ExitCode
	let box = Box.create()
	return box.apply(function(a, b) gives a + b) as ExitCode
end 'main'
```
```maxoncstderr
error E3061: <fragment>:14:12: Duplicate typealias 'Op': `Box.Op` is already declared in the body of `Box` at <fragment>:5:12
```

<!-- test: error.a-type-extension-declares-a-tuple-member-the-types-body-declares -->
```maxon
typealias Number = int(0 to 9)

type Box
	typealias Pair = (Number, Number)
	export var n as Number

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

extension Box
	typealias Pair = (Number, Number, Number)

	function triple() returns Pair
		return (self.n, self.n, self.n)
	end 'triple'
end 'Box'

function main() returns ExitCode
	let box = Box.create()
	let triple = box.triple()
	return triple.0 as ExitCode
end 'main'
```
```maxoncstderr
error E3061: <fragment>:14:12: Duplicate typealias 'Pair': `Box.Pair` is already declared in the body of `Box` at <fragment>:5:12
```

<!-- test: error.a-type-extension-in-another-file-declares-a-member-the-types-body-declares -->
```maxon
// --- file: box.maxon
export typealias Digit = int(0 to 9)

export type Box
	export typealias Items = List with Digit
	export var n as Digit

	export static function create(n Digit) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

// --- file: ext.maxon
export extension Box
	export typealias Items = Array with Digit

	export function all() returns Items
		return Items.create()
	end 'all'
end 'Box'

// --- file: main.maxon
function main() returns ExitCode
	let box = Box.create(3)
	var xs = box.all()
	xs.push(box.n)
	return xs.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3061: <fragment>:16:19: Duplicate typealias 'Items': `Box.Items` is already declared in the body of `Box` at box.maxon:4:19
```

<!-- test: error.a-program-extension-of-a-library-type-declares-a-member-the-library-types-body-declares -->
`List` declares `ElementArray` in its body. A program's extension of `List` cannot redeclare that member.
```maxon
extension List
	typealias ElementArray = List with Element

	function chain() returns ElementArray
		return ElementArray.create()
	end 'chain'
end 'List'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3061: specs/per-instance-typealias/error.a-program-extension-of-a-library-type-declares-a-member-the-library-types-body-declares.maxon:3:12: Duplicate typealias 'ElementArray': `List.ElementArray` is already declared in the body of `List` at stdlib/collections/list/List.maxon
```

### An interface extension's member is a default the conformer's own declaration overrides

<!-- test: an-interface-extension-generic-member-is-the-extensions-own-for-every-conformer -->
`Box` declares `Items` over a `List`, and `extension Seq` declares it over an `Array`. The extension's
`items`, compiled for `Box`, returns the extension's `Array`: `push` is its method.
```maxon
typealias Digit = int(0 to 9)

interface Seq uses Item
	function first() returns Item
end 'Seq'

type Box implements Seq with Digit
	typealias Items = List with Digit
	export var n as Digit

	static function create(n Digit) returns Self
		return Self{n: n}
	end 'create'

	function first() returns Digit
		return self.n
	end 'first'
end 'Box'

extension Seq
	typealias Items = Array with Item

	function items() returns Items
		return Items.create(0)
	end 'items'
end 'Seq'

function main() returns ExitCode
	let box = Box.create(3)
	var xs = box.items()
	xs.push(box.first())
	return try xs.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: an-interface-extension-generic-member-is-the-extensions-own-in-any-file-order -->
The extension sits in a file that sorts before the type's. A second extension declares a different member,
which the conformer still receives.
```maxon
// --- file: a.maxon
typealias Digit = int(0 to 9)

interface Seq uses Item
	function first() returns Item
end 'Seq'

extension Seq
	typealias Items = Array with Item

	function items() returns Items
		return Items.create(0)
	end 'items'
end 'Seq'

// --- file: b.maxon
type Box implements Seq with Digit
	typealias Items = List with Digit
	var n as Digit

	static function create(n Digit) returns Self
		return Self{n: n}
	end 'create'

	function first() returns Digit
		return self.n
	end 'first'
end 'Box'

// --- file: c.maxon
extension Seq
	typealias Wrapped = Array with Item

	function wrapped() returns Wrapped
		return Wrapped.create(0)
	end 'wrapped'
end 'Seq'

// --- file: main.maxon
function main() returns ExitCode
	let box = Box.create(3)
	var xs = box.items()
	xs.push(box.first())
	var ys = box.wrapped()
	ys.push(box.n)
	return try (xs.count() + ys.count()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: an-interface-extension-function-member-is-the-extensions-own-for-every-conformer -->
A function-typed `Op` that `Box` declares beside the `Op` of `extension Seq`: `apply`, compiled for `Box`, takes the extension's, a function of two arguments.
```maxon
typealias Number = int(0 to 9)

interface Seq uses Item
	function first() returns Item
end 'Seq'

type Box implements Seq with Number
	typealias Op = function(Number) returns Number
	export var n as Number

	static function create(n Number) returns Self
		return Self{n: n}
	end 'create'

	function first() returns Number
		return self.n
	end 'first'
end 'Box'

extension Seq where Item implements Droppable
	typealias Op = function(Item, Item) returns Item

	function apply(op Op) returns Item
		return op(first(), first())
	end 'apply'
end 'Seq'

function main() returns ExitCode
	let box = Box.create(4)
	return box.apply(function(a, b) gives b) as ExitCode
end 'main'
```
```exitcode
4
```

<!-- test: an-interface-extension-tuple-member-is-the-extensions-own-for-every-conformer -->
A tuple `Pair` that `Box` declares beside the `Pair` of `extension Seq`: `pair`, compiled for `Box`, returns the extension's, a tuple of three.
```maxon
typealias Number = int(0 to 9)

interface Seq uses Item
	function first() returns Item
end 'Seq'

type Box implements Seq with Number
	typealias Pair = (Number, Number)
	export var n as Number

	static function create(n Number) returns Self
		return Self{n: n}
	end 'create'

	function first() returns Number
		return self.n
	end 'first'
end 'Box'

extension Seq
	typealias Pair = (Item, Item, Item)

	function pair() returns Pair
		return (first(), first(), first())
	end 'pair'
end 'Seq'

function main() returns ExitCode
	let box = Box.create(4)
	let pair = box.pair()
	return (pair.0 + pair.1 + pair.2) as ExitCode
end 'main'
```
```exitcode
12
```

<!-- test: an-interface-extension-ranged-member-is-the-extensions-own-for-every-conformer -->
`Box` declares an `Idx` of its own, `int(0 to 9)`, and the extension's `widen` still takes the extension's `int(0 to 99)`:
a typealias of an extension of an interface is the extension's for every conformer, so `50` is taken and handed back.
```maxon
typealias Number = int(0 to 9)

interface Seq uses Item
	function first() returns Item
end 'Seq'

type Box implements Seq with Number
	typealias Idx = int(0 to 9)
	export var n as Number

	static function create(n Number) returns Self
		return Self{n: n}
	end 'create'

	function first() returns Number
		return self.n
	end 'first'
end 'Box'

extension Seq
	typealias Idx = int(0 to 99)

	function widen(i Idx) returns Idx
		return i
	end 'widen'
end 'Seq'

function main() returns ExitCode
	let box = Box.create(4)
	return box.widen(50) as ExitCode
end 'main'
```
```exitcode
50
```

<!-- test: a-conformer-without-its-own-member-receives-the-interface-extensions -->
The control: `Plain` declares no `Items`, so it receives the extension's `Array`.
```maxon
typealias Digit = int(0 to 9)

typealias Wide = int(0 to 99)

interface Seq uses Item
	function first() returns Item
end 'Seq'

type Box implements Seq with Digit
	typealias Items = Array with Wide
	export var n as Digit

	static function create(n Digit) returns Self
		return Self{n: n}
	end 'create'

	function first() returns Digit
		return self.n
	end 'first'
end 'Box'

type Plain implements Seq with Digit
	export var n as Digit

	static function create(n Digit) returns Self
		return Self{n: n}
	end 'create'

	function first() returns Digit
		return self.n
	end 'first'
end 'Plain'

extension Seq
	typealias Items = Array with Item

	function items() returns Items
		return Items.create(0)
	end 'items'
end 'Seq'

function main() returns ExitCode
	let box = Box.create(3)
	let plain = Plain.create(4)
	var listed = box.items()
	listed.push(box.first() as Digit)
	var arrayed = plain.items()
	arrayed.push(plain.first())
	return try (listed.count() + arrayed.count()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

## A program's extension member and a library extension's of the same name are two members

The library declares nested typealiases in its `extension` bodies (`Array.ElementArray`, `Array.SortComparator`,
`Array.NodePower`, `Iterable.ElementTransform`). A program's own `extension` may declare a member of one of
those names, and the library never sees the program's declaration: the program's member is a separate member
of the type, spelled with the same name inside the program's extension bodies.

- **Inside a program's `extension` bodies of the type, in any file**, the bare name means the program's
  member, for the declaring body and for a sibling body in another file alike.
- **A caller of the program's method** sees the program's member in its signature.
- **A library body, and a caller of a library method, keeps the library's member**: `xs.map(…)` still returns
  an `Array`, and `xs.sortBy(…)` still takes a two-parameter comparator.
- **An unmarked member** is spelled from its own module only; an extension body in another
  directory naming it is `E3008`, as for any member
  declared elsewhere.

The rule holds for the generic-instance, function, ranged and tuple forms and for the members an interface
extension (`extension Iterable`) publishes to each conformer.

<!-- test: an-extension-member-of-the-programs-wins-over-the-librarys-generic-member -->
`Array.ElementArray` is `Array with Element` in the library. The program's `extension Array` declares it over
a `List`: `firstTwo` returns a `List`, the sibling extension in `second.maxon` spells the same member, and the
library's `map` result is still an `Array`.
```maxon
// --- file: ext.maxon
export extension Array
	export typealias ElementArray = List with Element

	function firstTwo() returns ElementArray
		return ElementArray.create()
	end 'firstTwo'
end 'Array'

// --- file: second.maxon
export extension Array
	function spare() returns ElementArray
		return ElementArray.create()
	end 'spare'
end 'Array'

// --- file: main.maxon
typealias Number = int(0 to 99)

typealias Numbers = Array with Number

function main() returns ExitCode
	var xs = Numbers.create(0)
	xs.push(3)
	xs.push(1)
	var mapped = xs.map(function(n) gives n)
	mapped.push(5)
	var ys = xs.firstTwo()
	ys.prepend(2)
	var zs = xs.spare()
	zs.prepend(4)
	xs.sortBy(function(a, b) gives a.compare(b))
	print("{mapped.count()} {ys.count()} {zs.count()} {xs.count()}\n")
	return 0
end 'main'
```
```stdout
3 1 1 2
```
```exitcode
0
```

<!-- test: an-extension-member-of-the-programs-wins-over-the-librarys-function-member -->
`Array.SortComparator` is `function(Element, Element) returns Ordering` in the library. The program's member
takes one parameter, and `sort` still takes the library's two.
```maxon
// --- file: ext.maxon
export extension Array
	export typealias SortComparator = function(Element) returns Ordering

	function rank(key SortComparator) returns Ordering throws ArrayError
		return key(try self.get(0))
	end 'rank'
end 'Array'

// --- file: main.maxon
typealias Number = int(0 to 9)

typealias Numbers = Array with Number

function main() returns ExitCode
	var xs = Numbers from [3, 1, 2]
	xs.sortBy(function(a, b) gives a.compare(b))
	let first = try xs.rank(function(_) gives Ordering.equalTo) otherwise Ordering.lessThan
	print("{xs.count()} {first.rawValue}\n")
	return 0
end 'main'
```
```stdout
3 1
```
```exitcode
0
```

<!-- test: an-extension-member-of-the-programs-wins-over-the-librarys-ranged-member -->
`Array.NodePower` is `int(0 to 64)` in the library's sort helpers. The program's member is `int(0 to 9)`, and
sorting a hundred elements still runs the library's code over the library's range. The program's own `Byte`
declares a name the library declares, so the library is folded after the program.
```maxon
// --- file: ext.maxon
export extension Array
	export typealias NodePower = int(0 to 9)

	function power(n NodePower) returns NodePower
		return n
	end 'power'
end 'Array'

// --- file: main.maxon
typealias Byte = int(0 to 255)

typealias Number = int(0 to 99)

typealias Numbers = Array with Number

function main() returns ExitCode
	var xs = Numbers.create(0)
	let marker = 7 as Byte
	for i in 0 upto 100 'fill'
		xs.push(((i * 7) mod 100) as Number)
	end 'fill'
	xs.sortBy(function(a, b) gives a.compare(b))
	print("{xs.count()} {xs.power(5)} {marker}\n")
	return 0
end 'main'
```
```stdout
100 5 7
```
```exitcode
0
```

<!-- test: error.a-ranged-member-of-the-programs-is-held-to-its-own-range -->
The program's `NodePower` is `int(0 to 9)`, so the `50` that a sibling extension's `narrow` is handed is held to
the program's range and not to the library's `int(0 to 64)`.
```maxon
// --- file: ext.maxon
export extension Array
	export typealias NodePower = int(0 to 9)

	export function power(n NodePower) returns NodePower
		return n
	end 'power'
end 'Array'

// --- file: second.maxon
export extension Array
	export function narrow(n NodePower) returns NodePower
		return n
	end 'narrow'
end 'Array'

// --- file: main.maxon
typealias Number = int(0 to 99)

typealias Numbers = Array with Number

function main() returns ExitCode
	var xs = Numbers.create(0)
	xs.push(1)
	return xs.narrow(50) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:26:12: Value 50 is outside the range of 'Array.NodePower' (int(0 to 9))
```

<!-- test: an-interface-extension-member-of-the-programs-wins-over-the-librarys -->
`extension Iterable` declares `ElementTransform` in the library. The program's `extension Iterable` declares it
with two parameters: `combine` takes the program's, and the library's `map` keeps its own.
```maxon
// --- file: ext.maxon
export extension Iterable
	export typealias ElementTransform = function(Element, Element) returns Element

	function combine(transform ElementTransform, consumes seed Element) returns Element where Element implements Droppable
		var total = seed
		for item in self 'each'
			total = transform(total, item)
		end 'each'
		return total
	end 'combine'
end 'Iterable'

// --- file: main.maxon
typealias Number = int(0 to 99)

typealias Numbers = Array with Number

function main() returns ExitCode
	var xs = Numbers.create(0)
	xs.push(3)
	xs.push(1)
	var mapped = xs.map(function(n) gives n)
	mapped.push(5)
	let total = xs.combine(function(a, b) gives try (a + b) as Number otherwise panic("out of range"), seed: 0)
	print("{mapped.count()} {total}\n")
	return 0
end 'main'
```
```stdout
3 4
```
```exitcode
0
```

<!-- test: an-interface-extension-member-of-the-programs-wins-over-the-librarys-on-the-programs-own-conformer -->
`Zebra` is a generic conformer of the program's own whose name sorts after every library conformer's, so the
bare `ElementTransform` key holds its element in both declarations. `map` still takes the library's one parameter
and `combine` the program's two.
```maxon
// --- file: ext.maxon
export extension Iterable
	export typealias ElementTransform = function(Element, Element) returns Element

	function combine(transform ElementTransform, consumes seed Element) returns Element where Element implements Droppable
		var total = seed
		for item in self 'each'
			total = transform(total, item)
		end 'each'
		return total
	end 'combine'
end 'Iterable'

// --- file: main.maxon
typealias Quantum = int(0 to 99)

type Zebra uses Item implements Iterable with (Item, ZebraCursor)
	typealias ZebraCursor = ArrayIterator with Item
	typealias ZebraItems = Array with Item
	var items as ZebraItems

	static function make() returns Self
		return Self{items: ZebraItems.create(0)}
	end 'make'

	function add(mutates self, item Item) where Item implements Copyable
		self.items.push(item.clone())
	end 'add'

	function createIterator() returns ZebraCursor throws IterationError
		return try self.items.createIterator()
	end 'createIterator'
end 'Zebra'

typealias QuantumZebra = Zebra with Quantum

function main() returns ExitCode
	var sack = QuantumZebra.make()
	sack.add(3)
	sack.add(1)
	var mapped = sack.map(function(n) gives n)
	mapped.push(5)
	let total = sack.combine(function(a, b) gives try (a + b) as Quantum otherwise panic("out of range"), seed: 0)
	print("{mapped.count()} {total}\n")
	return 0
end 'main'
```
```stdout
3 4
```
```exitcode
0
```

<!-- test: an-interface-extension-member-of-the-programs-wins-for-a-plain-array-beside-a-conformer-that-sorts-last -->
The same declarations with the receivers swapped for the original shape: the program's `Zebra` still sorts after
every library conformer, and a plain `Array` is the receiver of `map` and of `combine`.
```maxon
// --- file: ext.maxon
export extension Iterable
	export typealias ElementTransform = function(Element, Element) returns Element

	function combine(transform ElementTransform, consumes seed Element) returns Element where Element implements Droppable
		var total = seed
		for item in self 'each'
			total = transform(total, item)
		end 'each'
		return total
	end 'combine'
end 'Iterable'

// --- file: main.maxon
typealias Quantum = int(0 to 99)

typealias Quantums = Array with Quantum

type Zebra uses Item implements Iterable with (Item, ZebraCursor)
	typealias ZebraCursor = ArrayIterator with Item
	typealias ZebraItems = Array with Item
	var items as ZebraItems

	static function make() returns Self
		return Self{items: ZebraItems.create(0)}
	end 'make'

	function add(mutates self, item Item) where Item implements Copyable
		self.items.push(item.clone())
	end 'add'

	function createIterator() returns ZebraCursor throws IterationError
		return try self.items.createIterator()
	end 'createIterator'
end 'Zebra'

typealias QuantumZebra = Zebra with Quantum

function main() returns ExitCode
	var zebra = QuantumZebra.make()
	zebra.add(2)
	var xs = Quantums.create(0)
	xs.push(3)
	xs.push(1)
	var mapped = xs.map(function(n) gives n)
	mapped.push(5)
	let total = xs.combine(function(a, b) gives try (a + b) as Quantum otherwise panic("out of range"), seed: 0)
	let zebraTotal = zebra.combine(function(a, b) gives try (a + b) as Quantum otherwise panic("out of range"), seed: 0)
	print("{mapped.count()} {total} {zebraTotal}\n")
	return 0
end 'main'
```
```stdout
3 4 2
```
```exitcode
0
```

<!-- test: an-extension-that-declares-no-member-reads-the-librarys -->
The control: no program declaration of `ElementArray`, so the program's `extension Array` spells the
library's, an `Array`.
```maxon
extension Array
	function spare() returns ElementArray
		return ElementArray.create(0)
	end 'spare'
end 'Array'

typealias Number = int(0 to 99)

typealias Numbers = Array with Number

function main() returns ExitCode
	let xs = Numbers.create(0)
	var zs = xs.spare()
	zs.push(4)
	return try zs.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: error.another-files-extension-naming-a-private-member-of-the-programs -->
`ext/ext.maxon` declares `ElementArray` without a visibility modifier, so it is spelled from `ext/` and its
subdirectories only; the extension in `second.maxon`, outside `ext/`, naming it is refused rather than reading the library's.
```maxon
// --- file: ext/ext.maxon
extension Array
	typealias ElementArray = List with Element

	function firstTwo() returns ElementArray
		return ElementArray.create()
	end 'firstTwo'
end 'Array'

// --- file: second.maxon
extension Array
	function spare() returns ElementArray
		return ElementArray.create()
	end 'spare'
end 'Array'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3008: specs/per-instance-typealias/error.another-files-extension-naming-a-private-member-of-the-programs.maxon:13:27: 'ElementArray' is not exported from module ext: mark it 'export' to use it from the project root
```

## A NON-GENERIC type's member has a FILE-SCOPE name; a generic type's member does not

Everything above is about which BODY may spell a member — the declaring type's own, or an `extension`
over it. This is the third reader, and it is the one with no enclosing type open at all: **file scope**.

A `type` that takes no parameters has exactly one instance, so a `typealias` written in its body
denotes one type for the whole program. Without a name that can be written from outside, the member
would be unspellable and so would every signature built on it: no other file could declare a variable, a
parameter or a return of a type a method of that type hands back. A GENERIC type's member is the opposite case: `Bag = Array with T` means a different type
per instantiation, so it has no single meaning a file-scope name could carry,
and it keeps only its `<Type>.<member>` key.

⚠ **The FUNCTION form and the generic-instance form both have a file-scope name.** A nested
`typealias Fn = function(…)` and a nested `typealias Bag = Array with Num` are each filed under BOTH its
bare name and `<Type>.<member>`. Filed under the qualified name ALONE, `Bag.create()` at file scope would
type its result `unknown` and the program would be refused one door later for a member access on it,
and `returns Bag` would be `E3011`.

⚠ **The RANGED and TUPLE forms have no file-scope name, and that is a boundary rather than an
oversight.** A ranged `typealias` is FILE-SCOPED by its declaration form (`type-name-collision.md`'s
table of the three registries), so "a bare whole-program key" is not the shape its answer takes at all
and handing it one would settle a different question than this rule does. Nothing needs it:
what `Directory.list` returns is a generic instance, and so is every member the compiler's own harness
names.

### A plain type's member generic alias is a STATIC-CALL base at file scope

<!-- test: plain-type-member-generic-alias-at-file-scope -->
`Bag.create()` written by a free function in another file. Before this rule the result typed `unknown`
and the `push` one line down was `E2015`.
```maxon
// --- file: a.maxon
typealias Num = int(0 to 200)

type Holder
	typealias Bag = Array with Num
	var v as Num

	static function create(v Num) returns Holder
		return Holder{v: v}
	end 'create'

	function fill() returns Bag
		var b = Bag.create(0)
		b.push(self.v)
		return b
	end 'fill'
end 'Holder'

// --- file: main.maxon
function main() returns ExitCode
	var b = Bag.create(0)
	b.push(20)
	b.push(22)
	let h = Holder.create(1)
	let ownBag = h.fill()
	if b.count() == 2 and ownBag.count() == 1 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```exitcode
0
```

### The same member is a DECLARED TYPE at file scope

<!-- test: plain-type-member-generic-alias-as-a-declared-type -->
The other door, and it is a different one: a written type annotation is resolved by
`parseTypeReference`, a static call base by `parseQualifiedCall`. A free function's PARAMETER, its
RETURN and a plain struct's FIELD all name the member. Before this rule each was
`E3011 Unknown type 'Bag'`.
```maxon
// --- file: a.maxon
typealias Num = int(0 to 200)

type Holder
	typealias Bag = Array with Num
	var v as Num

	static function create(v Num) returns Holder
		return Holder{v: v}
	end 'create'

	function fill() returns Bag
		var b = Bag.create(0)
		b.push(self.v)
		return b
	end 'fill'
end 'Holder'

// --- file: main.maxon
type Keeper
	var held as Bag

	static function create(held Bag) returns Keeper
		return Keeper{held: held.clone()}
	end 'create'

	function total() returns Num
		return sumOf(self.held)
	end 'total'
end 'Keeper'

function makeBag() returns Bag
	var b = Bag.create(0)
	b.push(20)
	b.push(22)
	return b
end 'makeBag'

function sumOf(b Bag) returns Num
	var total = 0 as Num
	for n in b 'each'
		total = try total + n otherwise panic("out of range")
	end 'each'
	return total
end 'sumOf'

function main() returns ExitCode
	let k = Keeper.create(makeBag())
	let h = Holder.create(3)
	if k.total() == 42 and sumOf(h.fill()) == 3 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```exitcode
0
```

### `stdlib`'s own case — `Directory.list`'s return, named bare

<!-- test: stdlib-directory-member-alias-at-file-scope -->
`Directory.list` returns the public alias `FilePathArray`, which a program may name directly.
```maxon
function main() returns ExitCode
	var paths = FilePathArray.create(0)
	paths.push(try FilePath.from("a") otherwise panic("unreachable: 'a' is a valid path"))
	paths.push(try FilePath.from("b") otherwise panic("unreachable: 'b' is a valid path"))
	return try paths.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

### A GENERIC type's member generic alias is per-instance and has NO file-scope name

<!-- test: error.generic-type-member-generic-alias-has-no-file-scope-name -->
The control the widening owes, and the reason the rule is the enclosing type's PARAMETER LIST rather
than "a nested alias is a top-level declaration written indented" — which is what both reference
compilers do. `Bag = Array with T` is a different array for every `Holder with …`, so there is no one
type for the bare name to denote and it stays refused.
```maxon
// --- file: a.maxon
export typealias Num = int(0 to 200)

export type Holder uses T
	export typealias Bag = Array with T
	export var v as T

	export static function create(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'create'

	export function fill() returns Bag where T implements Copyable
		var b = Bag.create(0)
		b.push(self.v.clone())
		return b
	end 'fill'
end 'Holder'

export typealias NumHolder = Holder with Num

// --- file: main.maxon
function firstOf(b Bag) returns Num
	return try b.get(0) otherwise 0
end 'firstOf'

function main() returns ExitCode
	let h = NumHolder.create(3)
	return firstOf(h.fill()) as ExitCode
end 'main'
```
```maxoncstderr
error E3011: specs/per-instance-typealias/error.generic-type-member-generic-alias-has-no-file-scope-name.maxon:23:20: Unknown type 'Bag'
```

### Two plain types in two directories may declare one member name, exactly as two file-scope aliases may

<!-- test: crossfile-plain-type-member-aliases-of-one-name-stay-module-scoped -->
`crossfile-generic-alias-same-name-still-legal`'s rule, reached through the nested form: the bare key a
member files is the same registry a file-scope `typealias` files, so a name two modules disagree
about is settled the same way: each file reads its own module's declaration.
```maxon
// --- file: a.maxon
public typealias Num = int(0 to 200)

type HolderA
	typealias Bag = Array with Num
	var v as Num

	static function create(v Num) returns HolderA
		return HolderA{v: v}
	end 'create'
end 'HolderA'

function fromA() returns Num
	var b = Bag.create(0)
	b.push(20)
	return b.get(0)
end 'fromA'

// --- file: b/b.maxon
public typealias Num = int(0 to 200)

export type HolderB
	typealias Bag = Array with String
	export var w as String

	export static function create(consumes w String) returns HolderB
		return HolderB{w: w}
	end 'create'
end 'HolderB'

export function fromB() returns Num
	var b = Bag.create(0)
	b.push("xx")
	let first = b.get(0)
	return try first.count() as Num otherwise panic("out of range")
end 'fromB'

// --- file: main.maxon
function main() returns ExitCode
	let ha = HolderA.create(1)
	let hb = b.HolderB.create("y")
	if ha.v == 1 and hb.w.count() == 1 'constructed'
		return try (fromA() as ExitCode) + (b.fromB() as ExitCode) otherwise panic("out of range")
	end 'constructed'
	return 1
end 'main'
```
```exitcode
22
```

<!-- test: a-nested-pattern-alias-compares-and-prints-unsigned -->
```maxon
type Holder
	typealias Word = bits(64)
	var unused as bool

	static function create() returns Holder
		return Holder{unused: false}
	end 'create'

	function top() returns bool
		let twoTo62 = 4611686018427387904 as Word
		let top = twoTo62 * 2
		print("{top} {top > 0}\n")
		return top > 0
	end 'top'
end 'Holder'

function main() returns ExitCode
	let holder = Holder.create()
	if holder.top() 'positive'
		return 0
	end 'positive'
	return 1
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775808 true
```

<!-- test: a-cast-to-a-nested-ranged-alias-is-range-checked -->
```maxon
typealias Integer = int(0 to 1000)

type Holder
	typealias Small = int(0 to 10)
	var unused as bool

	static function create() returns Holder
		return Holder{unused: false}
	end 'create'

	function narrow(n Integer) returns Integer
		let small = try n as Small otherwise panic("does not fit")
		return small
	end 'narrow'
end 'Holder'

function main() returns ExitCode
	let holder = Holder.create()
	print("{holder.narrow(50)}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at a-cast-to-a-nested-ranged-alias-is-range-checked.test:13: does not fit
Stack trace:
  in export::Holder.narrow
  in export::main
```
