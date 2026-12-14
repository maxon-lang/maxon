---
feature: implicit-self-methods
status: experimental
keywords: [type, method, self, implicit, bare call, static, instance, sibling]
category: type-system
---

# Implicit-self method resolution

## Documentation

Inside a type's method body a bare call `foo(...)` — no `self.` and no `Type.`
qualifier — resolves to the sibling method `foo` of the enclosing type, exactly
as a bare field name resolves to `self.<field>`.

- An **instance** sibling receives the enclosing `self` at parameter 0, so a bare
  `bump()` inside `Counter.twice` means `self.bump()`.
- A **static** sibling receives no `self`: a bare `mk()` resolves to `Type.mk()`.
- The enclosing type's method takes **precedence** over a free function of the
  same name.
- Resolution is by name across the whole type body, so a bare call may name a
  method declared **later** in the type, or the method **itself** (recursion).

A bare name that is not a method of the enclosing type stays a free/direct call
(`E3004` when it names nothing declared). A `static` method has no `self`, so a
bare call there to an **instance** sibling has no receiver to prepend and is
refused as an instance method without a receiver (`E3193`).

## Tests

<!-- test: sibling-instance-method -->
An instance method calls a sibling instance method with a bare call; `self` is
prepended. `bump()` reads `n + 1 = 1`, so `twice()` is `1 + 1 = 2`.
```maxon

typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function bump() returns Integer
		return try n + 1 otherwise panic("out of range")
	end 'bump'

	function twice() returns Integer
		return try bump() + bump() otherwise panic("out of range")
	end 'twice'
end 'Counter'

function main() returns ExitCode
	let c = Counter.create()
	return try c.twice() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: recursion -->
A method calls ITSELF with a bare call. `sumTo(3)` is `3 + 2 + 1 + 0 = 6`.
```maxon

typealias Integer = int(i64.min to i64.max)

type Rec
	export var seed as Integer

	static function create() returns Self
		return Self{seed: 0}
	end 'create'

	function sumTo(k Integer) returns Integer
		if k <= 0 'base'
			return 0
		end 'base'
		return try k + sumTo(k - 1) otherwise panic("out of range")
	end 'sumTo'
end 'Rec'

function main() returns ExitCode
	let r = Rec.create()
	return try r.sumTo(3) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: forward-reference -->
A bare call names a sibling declared LATER in the same type body — the whole
type's method set is known before any body resolves. `first()` is `second() + 1 = 11`.
```maxon

typealias Integer = int(i64.min to i64.max)

type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function first() returns Integer
		return try second() + 1 otherwise panic("out of range")
	end 'first'

	function second() returns Integer
		return 10
	end 'second'
end 'Box'

function main() returns ExitCode
	let b = Box.create()
	return try b.first() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
11
```

<!-- test: bare-call-with-args -->
A bare sibling call carries arguments. `add(x)` is `base + x`; `addTwice(3)` is
`(1 + 3) + (1 + 3) = 8`.
```maxon

typealias Integer = int(i64.min to i64.max)

type Adder
	export var base as Integer

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'

	function add(x Integer) returns Integer
		return try base + x otherwise panic("out of range")
	end 'add'

	function addTwice(x Integer) returns Integer
		return try add(x) + add(x) otherwise panic("out of range")
	end 'addTwice'
end 'Adder'

function main() returns ExitCode
	let a = Adder.create(1)
	return try a.addTwice(3) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

<!-- test: bare-static-call-gets-no-self -->
A bare call to a STATIC sibling from an instance method gets NO `self` — it
resolves to `Type.mk()`. `mk()` returns 7.
```maxon

typealias Integer = int(i64.min to i64.max)

type Maker
	export var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	static function mk() returns Integer
		return 7
	end 'mk'

	function useIt() returns Integer
		return mk()
	end 'useIt'
end 'Maker'

function main() returns ExitCode
	let m = Maker.create()
	return try m.useIt() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: bare-call-inside-static-method -->
A bare call inside a STATIC method resolves to a sibling static method (no `self`
exists to prepend). `build()` is `mk() + 1 = 8`.
```maxon

typealias Integer = int(i64.min to i64.max)

type Maker
	export var n as Integer

	static function mk() returns Integer
		return 7
	end 'mk'

	static function build() returns Integer
		return try mk() + 1 otherwise panic("out of range")
	end 'build'
end 'Maker'

function main() returns ExitCode
	return try Maker.build() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

<!-- test: method-wins-over-free-function -->
When a free function and an instance method share a name, the bare call inside
the type resolves to the METHOD. The free `val()` returns 10, the method `val()`
returns 3; `get()` calls the method and returns 3.
```maxon

typealias Integer = int(i64.min to i64.max)

function val() returns Integer
	return 10
end 'val'

type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function val() returns Integer
		return 3
	end 'val'

	function get() returns Integer
		return val()
	end 'get'
end 'Box'

function main() returns ExitCode
	let b = Box.create()
	return try b.get() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: free-function-still-resolves -->
A bare call to a name that is NOT a method of the enclosing type stays a free
call. `Box` has no `helper`, so `helper()` resolves to the free function (5), and
`get()` returns `5 + 1 = 6`.
```maxon

typealias Integer = int(i64.min to i64.max)

function helper() returns Integer
	return 5
end 'helper'

type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function get() returns Integer
		return try helper() + 1 otherwise panic("out of range")
	end 'get'
end 'Box'

function main() returns ExitCode
	let b = Box.create()
	return try b.get() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: inline-ternary-before-later-sibling -->
Regression: an inline ternary `1 if c else 2` inside a method body must not be
counted as a block opener by the sibling-method walk, or a sibling declared after
it fails to register. `n` is 0, so `r` is 2; `pick()` is `2 + later() = 11`.
```maxon

typealias Integer = int(i64.min to i64.max)

type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function pick() returns Integer
		let r = 1 if n > 0 else 2
		return try r + later() otherwise panic("out of range")
	end 'pick'

	function later() returns Integer
		return 9
	end 'later'
end 'Box'

function main() returns ExitCode
	let b = Box.create()
	return try b.pick() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
11
```

<!-- test: if-else-block-before-later-sibling -->
Regression: a statement `if ... end ... else ... end` block inside a method body
balances in the sibling-method walk, so a sibling declared after it still
registers. `branchy(1)` takes the positive arm: `helper() + 1 = 6`.
```maxon

typealias Integer = int(i64.min to i64.max)

type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function branchy(x Integer) returns Integer
		if x > 0 'pos'
			return try helper() + 1 otherwise panic("out of range")
		end 'pos' else 'neg'
			return helper()
		end 'neg'
	end 'branchy'

	function helper() returns Integer
		return 5
	end 'helper'
end 'Box'

function main() returns ExitCode
	let b = Box.create()
	return try b.branchy(1) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: generic-descriptor-forwarding-through-bare-call -->
A generic type: an instance method reaches a `sizeof(T)`-reading sibling through
a BARE call. The layout descriptor must forward through the implicit-self call
exactly as it does through an explicit `self.typeSize()`. `sizeof(bool)` is 1.
```maxon

typealias Integer = int(i64.min to i64.max)

type Sizer uses T
	export var dummy as T

	static function create(dummy T) returns Self where T implements Copyable
		return Self{dummy: dummy.clone()}
	end 'create'

	function typeSize() returns Integer
		return sizeof(T)
	end 'typeSize'

	function indirectSize() returns Integer
		return typeSize()
	end 'indirectSize'
end 'Sizer'

typealias BoolSizer = Sizer with bool

function main() returns ExitCode
	let s = BoolSizer.create(false)
	return try s.indirectSize() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: error.instance-sibling-bare-called-in-static -->
<!-- positions: moved -->
A bare call to an INSTANCE sibling from a STATIC method has no `self` to prepend,
so it is refused as an instance method without a receiver (`E3193`).
```maxon

typealias Integer = int(i64.min to i64.max)

type Maker
	export var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function bump() returns Integer
		return try n + 1 otherwise panic("out of range")
	end 'bump'

	static function build() returns Integer
		return bump()
	end 'build'
end 'Maker'

function main() returns ExitCode
	return try Maker.build() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3193: <fragment>:17:10: 'bump' is an instance method of 'Maker' and needs a receiver: call it on a value, such as 'value.bump(...)', or make it `static`
```

<!-- test: error.instance-sibling-bare-called-with-arguments-in-static -->
The same call with an argument is refused the same way: a static method has no receiver for the argument to
stand in for, so the argument is not read as one.
```maxon

typealias Level = int(0 to 9)

type Maker
	export var n as Level

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function bump(by Level) returns Level
		return by
	end 'bump'

	static function build() returns Level
		return bump(1)
	end 'build'
end 'Maker'

function main() returns ExitCode
	return Maker.build()
end 'main'
```
```maxoncstderr
error E3193: <fragment>:17:10: 'bump' is an instance method of 'Maker' and needs a receiver: call it on a value, such as 'value.bump(...)', or make it `static`
```

<!-- test: error.an-ambiguous-sibling-method-is-refused-and-no-free-function-stands-in -->
A bare call in a method names the method of its type before a function of the same name. Where two extensions add that
method, the call is refused as ambiguous, and the function of that name is not called in its place.
```maxon
typealias Score = int(0 to 100)

interface Named
	function name() returns Score
end 'Named'

interface Sized
	function size() returns Score
end 'Sized'

extension Named
	function label() returns Score
		return self.name()
	end 'label'
end 'Named'

extension Sized
	function label() returns Score
		return self.size()
	end 'label'
end 'Sized'

type Both implements Named, Sized
	static function create() returns Self
		return Self{}
	end 'create'

	function name() returns Score
		return 1
	end 'name'

	function size() returns Score
		return 2
	end 'size'

	function twice() returns Score
		return label()
	end 'twice'
end 'Both'

function label(x Score) returns Score
	return x
end 'label'

function main() returns ExitCode
	return Both.create().twice()
end 'main'
```
```maxoncstderr
error E3942: <fragment>:38:10: 'Both.label' is ambiguous here: an extension of Named in the project root and an extension of Sized in the project root both add 'label' to 'Both', and the project root sees both; a call cannot name the method through its module, so rename or remove one of the two
```

<!-- test: a-bare-call-inside-a-method-reaches-an-interface-extension-method-of-a-named-module -->
`Five` implements `tag.Tagged`, to which `tag`'s extension adds `doubled`: a bare `doubled()` inside a method of `Five`
finds no method of its own and reaches the extension's, as `self.doubled()` would (2 × 5 + 1).
```maxon
// --- file: tag/tag.maxon
export interface Tagged
	function tag() returns ExitCode
end 'Tagged'

export extension Tagged
	export function doubled() returns ExitCode
		return try self.tag() * 2 otherwise panic("out of range")
	end 'doubled'
end 'Tagged'

// --- file: main.maxon
type Five implements tag.Tagged
	static function make() returns Self
		return Self{}
	end 'make'

	function tag() returns ExitCode
		return 5
	end 'tag'

	function report() returns ExitCode
		return try doubled() + 1 otherwise panic("out of range")
	end 'report'
end 'Five'

function main() returns ExitCode
	return Five.make().report()
end 'main'
```
```exitcode
11
```
