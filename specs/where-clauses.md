---
feature: where-clauses
status: stable
keywords: [where, constraints, type-parameters, generics, interfaces, witness]
category: type-system
---

# Where Clauses

## Documentation

A `where` clause constrains a generic type parameter to require interface conformance:
`type Box uses T where T implements Digest`. Inside the generic body the concrete type is unknown, so a
method call on the constrained parameter (`self.item.digest()`) goes to whichever conformer the type
argument is. At each instantiation (`typealias PointBox = Box with Point`)
the compiler checks that the concrete argument conforms to the constrained interface, reporting E3017 if not.

Multiple interfaces on one parameter chain with `and` (`where T implements Digest and Tagged`); multiple constrained
parameters separate with `,` (`where T implements Digest, U implements Tagged`).

A call through a constrained parameter obeys the same `name:` label grammar and the same label-to-position matching as
any other call (see `parameter-labels.md`), with one documented exemption: because the receiver is an
interface or type-parameter value rather than a concrete struct, the first argument's label is optional
whether or not its parameter has a default (`self.item.add(1, b: 2)` and `self.item.add(a: 1, b: 2)` are both legal), while arguments 2 and later must
still carry one. The labels bind against the interface's declared parameter names, not the conformer's:
the body has no concrete callee to ask, and conformance compares arity and
types only, so several conformers may spell their parameters differently and the interface's names are the
only authoritative vocabulary.

## Tests

<!-- test: where-clauses.witness-user-dispatch -->
Dispatch a user interface method through a constrained type parameter: the concrete type is
unknown in `Box.itemDigest`'s body, so `self.item.digest()` reaches the `digest` of whichever conformer the type argument is, here `Point`.
```maxon
typealias Code = int(0 to u32.max)

typealias Coord = int(0 to 1000)

interface Digest
	function digest() returns Code
end 'Digest'

type Point implements Digest
	export var x as Coord
	export var y as Coord

	static function create(x Coord, y Coord) returns Self
		return Self{x: x, y: y}
	end 'create'

	function digest() returns Code
		return self.x * 31 + self.y
	end 'digest'
end 'Point'

type Box uses T where T implements Digest
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function itemDigest() returns Code
		return self.item.digest()
	end 'itemDigest'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let p = Point.create(3, y: 4)
	let b = PointBox.create(p)
	if b.itemDigest() == 97 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: where-clauses.witness-dispatch-in-loop -->
The same dispatch driven in a loop: the element borrowed in each iteration is released in each, and nothing leaks across iterations.
```maxon
typealias Code = int(0 to u32.max)

typealias Coord = int(0 to 1000)

interface Digest
	function digest() returns Code
end 'Digest'

type Point implements Digest
	export var x as Coord
	export var y as Coord

	static function create(x Coord, y Coord) returns Self
		return Self{x: x, y: y}
	end 'create'

	function digest() returns Code
		return self.x + self.y
	end 'digest'
end 'Point'

type Box uses T where T implements Digest
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function itemDigest() returns Code
		return self.item.digest()
	end 'itemDigest'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let p = Point.create(2, y: 3)
	let b = PointBox.create(p)
	var total = b.itemDigest()
	var i = 0 as FullRangeInt
	while i < 10 'loop'
		total = b.itemDigest()
		i = i + 1
	end 'loop'
	if total == 5 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: where-clauses.two-constraints -->
Two constraints on one parameter (`where T implements Digest and Tagged`); a dispatch of
each interface's method reaches that interface's own method.
```maxon
typealias Code = int(0 to u32.max)

typealias Coord = int(0 to 1000)

interface Digest
	function digest() returns Code
end 'Digest'

interface Tagged
	function tag() returns Code
end 'Tagged'

type Point implements Digest, Tagged
	export var x as Coord
	export var y as Coord

	static function create(x Coord, y Coord) returns Self
		return Self{x: x, y: y}
	end 'create'

	function digest() returns Code
		return self.x + self.y
	end 'digest'

	function tag() returns Code
		return self.x * self.y
	end 'tag'
end 'Point'

type Box uses T where T implements Digest and Tagged
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function combined() returns Code
		return try self.item.digest() + self.item.tag() otherwise panic("out of range")
	end 'combined'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let p = Point.create(3, y: 4)
	let b = PointBox.create(p)
	if b.combined() == 19 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: where-clauses.forward-through-sibling -->
A generic method that dispatches on `T` is reached through a sibling self-call, so both methods drive the same conformer.
```maxon
typealias Code = int(0 to u32.max)

typealias Coord = int(0 to 1000)

interface Digest
	function digest() returns Code
end 'Digest'

type Point implements Digest
	export var x as Coord
	export var y as Coord

	static function create(x Coord, y Coord) returns Self
		return Self{x: x, y: y}
	end 'create'

	function digest() returns Code
		return self.x + self.y
	end 'digest'
end 'Point'

type Box uses T where T implements Digest
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function inner() returns Code
		return self.item.digest()
	end 'inner'

	function outer() returns Code
		return self.inner()
	end 'outer'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let p = Point.create(3, y: 4)
	let b = PointBox.create(p)
	if b.outer() == 7 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: where-clauses.witness-temporary-arg -->
The element passed to the container is a temporary (a constructor result, not a named binding).
The box keeps it past the temporary's statement, the later dispatch reads a live element, and the element is freed exactly once, when the box is.
```maxon
typealias Code = int(0 to u32.max)

typealias Coord = int(0 to 1000)

interface Digest
	function digest() returns Code
end 'Digest'

type Point implements Digest
	export var x as Coord
	export var y as Coord

	static function create(x Coord, y Coord) returns Self
		return Self{x: x, y: y}
	end 'create'

	function digest() returns Code
		return self.x * 31 + self.y
	end 'digest'
end 'Point'

type Box uses T where T implements Digest
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function itemDigest() returns Code
		return self.item.digest()
	end 'itemDigest'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let b = PointBox.create(Point.create(3, y: 4))
	if b.itemDigest() == 97 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: where-clauses.int-actual-for-float-formal -->
An integral actual supplied for a `float` interface formal is widened at the dispatch through the bound, as it is at a direct call: `scale(2)` reads `4.0`, and the second dispatch shows that an actual that is already a `float` is passed through as it is.
```maxon
typealias Coord = int(0 to 1000)

interface Scaled
	function scale(k Real) returns Real
end 'Scaled'

type Point implements Scaled
	export var x as Coord

	static function create(x Coord) returns Self
		return Self{x: x}
	end 'create'

	function scale(k Real) returns Real
		return k * 2.0
	end 'scale'
end 'Point'

type Box uses T where T implements Scaled
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function fromInt() returns Real
		return self.item.scale(2)
	end 'fromInt'

	function fromFloat() returns Real
		return self.item.scale(1.5)
	end 'fromFloat'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let b = PointBox.create(Point.create(7))
	if b.fromInt() == 4.0 and b.fromFloat() == 3.0 'ok'
		return 0
	end 'ok'
	return 1
end 'main'

typealias Real = float(f64.min to f64.max)
```
```exitcode
0
```

<!-- test: where-clauses.float-formal-among-int-formals -->
The mapping from actual to formal under the widening above: in `combine(a int, k float, b int)` exactly the middle
actual is widened and its two integral neighbours are passed through as they are, which a single-float-formal test cannot
see. `1 + 3 + 5` reads `9.0`.
```maxon
typealias Coord = int(0 to 1000)

interface Mixed
	function combine(a Integer, k Real, b Integer) returns Real
end 'Mixed'

type Point implements Mixed
	export var x as Coord

	static function create(x Coord) returns Self
		return Self{x: x}
	end 'create'

	function combine(a Integer, k Real, b Integer) returns Real
		return try k + (a + b) as Real otherwise panic("out of range")
	end 'combine'
end 'Point'

type Box uses T where T implements Mixed
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function go() returns Real
		return self.item.combine(1, k: 3, b: 5)
	end 'go'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let b = PointBox.create(Point.create(7))
	if b.go() == 9.0 'ok'
		return 0
	end 'ok'
	return 1
end 'main'

typealias Integer = int(i64.min to i64.max)

typealias Real = float(f64.min to f64.max)
```
```exitcode
0
```

<!-- test: where-clauses.witness-multi-arg-labelled -->
A call of a two-parameter interface method through a bound, spelled the way every other
Maxon call is spelled: first argument positional, second labelled. The argument list
follows the label grammar, so `b: 2` is a label and not an expression (which would report `E2004: Undefined
variable 'b'`). `7 + 1 + 2` reads 10.
```maxon
typealias Code = int(0 to u32.max)

interface Adder
	function add(a Code, b Code) returns Code
end 'Adder'

type Point implements Adder
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function add(a Code, b Code) returns Code
		return try self.x + a + b otherwise panic("out of range")
	end 'add'
end 'Point'

type Box uses T where T implements Adder
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function go() returns Code
		return self.item.add(1, b: 2)
	end 'go'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let b = PointBox.create(Point.create(7))
	if b.go() == 10 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: where-clauses.witness-multi-arg-out-of-order -->
Labels reorder the arguments against the interface's declaration, exactly as they do at a direct call:
`combine(1, b: 5, k: 3)` binds `k = 3` and `b = 5` even though `b` appears first in source.
`1*100 + 3*10 + 5` reads 135, and every wrong matching reads something else (source order would give 153).
```maxon
typealias Code = int(0 to u32.max)

interface Mixer
	function combine(a Code, k Code, b Code) returns Code
end 'Mixer'

type Point implements Mixer
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function combine(a Code, k Code, b Code) returns Code
		return try self.x + a * 100 + k * 10 + b otherwise panic("out of range")
	end 'combine'
end 'Point'

type Box uses T where T implements Mixer
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function go() returns Code
		return self.item.combine(1, b: 5, k: 3)
	end 'go'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let bx = PointBox.create(Point.create(0))
	if bx.go() == 135 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: where-clauses.witness-multi-arg-first-arg-labelled -->
A labelled first argument is accepted at an interface or type-parameter receiver, the one documented
exemption from the rule `parameter-labels.md` states, because the receiver's concrete type is unknown in the
body and the label binds against the interface. A concrete-struct receiver rejects it with E2052
when the parameter has no default (`parameter-labels.md`'s `error-method-first-arg-named`). Same call, same
answer as `witness-multi-arg-labelled`: 10.
```maxon
typealias Code = int(0 to u32.max)

interface Adder
	function add(a Code, b Code) returns Code
end 'Adder'

type Point implements Adder
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function add(a Code, b Code) returns Code
		return try self.x + a + b otherwise panic("out of range")
	end 'add'
end 'Point'

type Box uses T where T implements Adder
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function go() returns Code
		return self.item.add(a: 1, b: 2)
	end 'go'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let b = PointBox.create(Point.create(7))
	if b.go() == 10 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: where-clauses.witness-multi-arg-ranged-return -->
With a narrow ranged return (`int(0 to 1000)`), the labelled call supplies both actuals, so `7 + 1 + 2` reads 10, in range.
```maxon
typealias Small = int(0 to 1000)

interface Adder
	function add(a Small, b Small) returns Small
end 'Adder'

type Point implements Adder
	export var x as Small

	static function create(x Small) returns Self
		return Self{x: x}
	end 'create'

	function add(a Small, b Small) returns Small
		return try self.x + a + b otherwise panic("out of range")
	end 'add'
end 'Point'

type Box uses T where T implements Adder
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function go() returns Small
		return self.item.add(1, b: 2)
	end 'go'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let b = PointBox.create(Point.create(7))
	if b.go() == 10 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: where-clauses.witness-exitcode-return-high -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
This case runs on Windows alone: `return 4000000000` is E3005 on every other target, where `ExitCode` is `int(0 to 255)`, so those targets cannot express this program, which is what the `unsupported-targets:` restriction says. The reason no other type can stand in for it is stated once, in `exit-code-range.md`'s "What the narrowing costs the other lanes".

An `ExitCode` returned through the bound, above 2^31: a result that wide must come back as the number it is, so every case in this file that returns a small number cannot show it.

A narrower integer type that is widened with its sign would print a negative number on a target that holds it in 32 bits, where the host prints `4000000000`. The case reads the number back and prints it, since a process status is truncated by the OS and `exitcode` alone could never catch this.
```maxon
typealias Num = int(0 to 10)

interface Coded
	function code() returns ExitCode
end 'Coded'

type Widget implements Coded
	export var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function code() returns ExitCode
		return 4000000000
	end 'code'
end 'Widget'

type Box uses T where T implements Coded
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function show() returns ExitCode
		let v = self.item.code()
		print("witness={v}\n")
		return 0
	end 'show'
end 'Box'

typealias WidgetBox = Box with Widget

function main() returns ExitCode
	let b = WidgetBox.create(Widget.create(1))
	return b.show()
end 'main'
```
```exitcode
0
```
```stdout
witness=4000000000
```

<!-- test: where-clauses.error.instantiate-nonconforming -->
A concrete argument that does not implement the constrained interface is rejected at the instantiation (E3017).
```maxon
typealias Code = int(0 to u32.max)

interface Digest
	function digest() returns Code
end 'Digest'

type Plain
	export var v as Code

	static function create(v Code) returns Self
		return Self{v: v}
	end 'create'
end 'Plain'

type Box uses T where T implements Digest
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Box'

typealias PlainBox = Box with Plain

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/where-clauses.error.instantiate-nonconforming.maxon:24:11: 'Plain' must be Digest for 'T': declare 'type Plain implements Digest' and add the method(s) digest
```

<!-- test: error.a-where-constraint-is-checked-at-an-INFERRED-instantiation -->
An instantiation need not be spelled, and one that is not is checked too: a bare generic factory that binds `T` from its own argument is an instance as much as a `typealias` is, and a type argument that does not meet the constraint is refused where the instance is made. The same program spelled `typealias IntBox = Box with Whole` is refused the same way, so this case is about how the instance arises and not about the rule.
```maxon
typealias Whole = int(i64.min to i64.max)

interface Sized
	function size() returns Whole
end 'Sized'

type Box uses T where T implements Sized
	export var item as T

	static function create(v T) returns Self where T implements Copyable
		return Self{item: v.clone()}
	end 'create'

	function measure() returns Whole
		return self.item.size()
	end 'measure'
end 'Box'

function main() returns ExitCode
	let b = Box.create(5 as Whole)
	return b.measure() as ExitCode
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.a-where-constraint-is-checked-at-an-INFERRED-instantiation.maxon:21:14: 'Whole' is built in and implements no interface, so it cannot be Sized for 'T'; declare 'extension int implements Sized', or wrap it in a type of your own that declares 'implements Sized'
```

<!-- test: where-clauses.error.witness-arg-missing-label -->
The label grammar is the same at a dispatch through a bound as anywhere else: arguments 2 and later must carry a `name:` label. E2053 is anchored on the offending argument, exactly as a direct call's is.
```maxon
typealias Code = int(0 to u32.max)

interface Adder
	function add(a Code, b Code) returns Code
end 'Adder'

type Point implements Adder
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function add(a Code, b Code) returns Code
		return try self.x + a + b otherwise panic("out of range")
	end 'add'
end 'Point'

type Box uses T where T implements Adder
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function go() returns Code
		return self.item.add(1, 2)
	end 'go'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let b = PointBox.create(Point.create(7))
	if b.go() == 10 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```maxoncstderr
error E2053: specs/where-clauses/where-clauses.error.witness-arg-missing-label.maxon:28:27: the second and later arguments must be named ('name: value')
```

<!-- test: where-clauses.error.witness-too-few-args -->
An under-supplied dispatch through a bound is E3036, as a direct call is. The program is refused where it is written, and the arity error anchors on the call itself (the method name).
```maxon
typealias Code = int(0 to u32.max)

interface Adder
	function add(a Code, b Code) returns Code
end 'Adder'

type Point implements Adder
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function add(a Code, b Code) returns Code
		return try self.x + a + b otherwise panic("out of range")
	end 'add'
end 'Point'

type Box uses T where T implements Adder
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function go() returns Code
		return self.item.add(1)
	end 'go'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let b = PointBox.create(Point.create(7))
	if b.go() == 10 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```maxoncstderr
error E3036: specs/where-clauses/where-clauses.error.witness-too-few-args.maxon:28:20: 'T.add' expects 2 argument(s) but 1 were provided
```

<!-- test: where-clauses.error.witness-too-many-args -->
The other direction of the same check: one declared formal, two actuals. Arity is tested before any label is resolved, so the surplus argument is reported as an arity error and not as an unknown label, in the same order a direct call is checked.
```maxon
typealias Code = int(0 to u32.max)

interface Adder
	function add(a Code) returns Code
end 'Adder'

type Point implements Adder
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function add(a Code) returns Code
		return try self.x + a otherwise panic("out of range")
	end 'add'
end 'Point'

type Box uses T where T implements Adder
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function go() returns Code
		return self.item.add(1, b: 2)
	end 'go'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let b = PointBox.create(Point.create(7))
	if b.go() == 10 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```maxoncstderr
error E3036: specs/where-clauses/where-clauses.error.witness-too-many-args.maxon:28:20: 'T.add' expects 1 argument(s) but 2 were provided
```

<!-- test: where-clauses.error.witness-unknown-label -->
A label naming no parameter of the interface method is E3037. The vocabulary is the interface's, not the
conformer's: the body has no concrete callee to ask, and conformance
compares arity and types only, so several conformers may spell their parameters differently.
```maxon
typealias Code = int(0 to u32.max)

interface Adder
	function add(a Code, b Code) returns Code
end 'Adder'

type Point implements Adder
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function add(a Code, b Code) returns Code
		return try self.x + a + b otherwise panic("out of range")
	end 'add'
end 'Point'

type Box uses T where T implements Adder
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function go() returns Code
		return self.item.add(1, zzz: 2)
	end 'go'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let b = PointBox.create(Point.create(7))
	if b.go() == 10 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```maxoncstderr
error E3037: specs/where-clauses/where-clauses.error.witness-unknown-label.maxon:28:27: 'T.add' has no parameter named 'zzz'
```

<!-- test: where-clauses.error.witness-duplicate-label -->
Two actuals targeting ONE formal is E3038: the positional first argument fills parameter `a`, and the label
`a:` names the position it already holds. Arity matches, so only the slotting can see it.
```maxon
typealias Code = int(0 to u32.max)

interface Adder
	function add(a Code, b Code) returns Code
end 'Adder'

type Point implements Adder
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function add(a Code, b Code) returns Code
		return try self.x + a + b otherwise panic("out of range")
	end 'add'
end 'Point'

type Box uses T where T implements Adder
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function go() returns Code
		return self.item.add(1, a: 2)
	end 'go'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let b = PointBox.create(Point.create(7))
	if b.go() == 10 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```maxoncstderr
error E3038: specs/where-clauses/where-clauses.error.witness-duplicate-label.maxon:28:27: duplicate argument for parameter 'a' of 'T.add'
```

<!-- test: where-clauses.error.operator-witness-wrong-arity -->
A constraint whose method has the protocol's name and the protocol's result but the wrong arity is not the protocol, and `==` may not dispatch it. An operator has exactly one operand to give, so the formal count is as much a part of "is this `Equatable`?" as the result type and the absent `throws` clause are. It reports the same E3005 as no constraint at all, because the author's cure is the same sentence.
```maxon
typealias Integer = int(0 to u32.max)

interface Weird
	function equals(a Self, b Self) returns bool
end 'Weird'

type Thing implements Weird
	export var v as Integer

	static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'

	function equals(a Thing, b Thing) returns bool
		return a.v == b.v
	end 'equals'
end 'Thing'

type Pair uses T where T implements Weird
	export var a as T
	export var b as T

	static function create(a T, b T) returns Self where T implements Copyable
		return Self{a: a.clone(), b: b.clone()}
	end 'create'

	function eq() returns bool
		return self.a == self.b
	end 'eq'
end 'Pair'

typealias ThingPair = Pair with Thing

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/where-clauses/where-clauses.error.operator-witness-wrong-arity.maxon:29:17: Operator '==' requires type parameter 'T' to be constrained with 'where T is Equatable'
```

<!-- test: where-clauses.error.operator-witness-wrong-formal-type -->
A constraint whose method has the protocol's name, result and arity but declares its formal as something other than `Self` is not the protocol either, and the twin of `operator-witness-wrong-arity` above. An operator's one operand is a value of `T`, so what the formal is typed is as much a part of "is this `Equatable`?" as how many there are. It reports the same E3005, because the author's cure is the same sentence.
```maxon
typealias Integer = int(0 to u32.max)

interface WeirdEq
	function equals(other Integer) returns bool
end 'WeirdEq'

type Thing implements WeirdEq
	export var v as Integer

	static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'

	function equals(other Integer) returns bool
		return other == 7
	end 'equals'
end 'Thing'

type Pair uses T where T implements WeirdEq
	export var a as T
	export var b as T

	static function create(a T, b T) returns Self where T implements Copyable
		return Self{a: a.clone(), b: b.clone()}
	end 'create'

	function eq() returns bool
		return self.a == self.b
	end 'eq'
end 'Pair'

typealias ThingPair = Pair with Thing

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/where-clauses/where-clauses.error.operator-witness-wrong-formal-type.maxon:29:17: argument type mismatch for 'other': expected 'Integer', got 'type parameter': a generic body is compiled ONCE, against the declaration view, so a type parameter is an opaque machine word here and nothing has fixed what it points at — this is refused even where every 'with' in the program binds it to that very type. Declare the place at the type parameter too, or make the call from a concrete instantiation, where the type argument is known
```

<!-- test: where-clauses.error.operator-witness-wrong-formal-type-comparable -->
The `Comparable` half of `operator-witness-wrong-formal-type`, so the check is pinned for both protocols
rather than only one: `<`/`>`/`<=`/`>=` read the same formals, and a `compare` taking anything but `Self` is no more `Comparable` than a
non-`Self` `equals` is `Equatable`.
```maxon
typealias Integer = int(0 to u32.max)

interface WeirdOrd
	function compare(other Integer) returns Ordering
end 'WeirdOrd'

type Thing implements WeirdOrd
	export var v as Integer

	static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'

	function compare(other Integer) returns Ordering
		return Ordering.lessThan
	end 'compare'
end 'Thing'

type Pair uses T where T implements WeirdOrd
	export var a as T
	export var b as T

	static function create(a T, b T) returns Self where T implements Copyable
		return Self{a: a.clone(), b: b.clone()}
	end 'create'

	function lt() returns bool
		return self.a < self.b
	end 'lt'
end 'Pair'

typealias ThingPair = Pair with Thing

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/where-clauses/where-clauses.error.operator-witness-wrong-formal-type-comparable.maxon:29:17: argument type mismatch for 'other': expected 'Integer', got 'type parameter': a generic body is compiled ONCE, against the declaration view, so a type parameter is an opaque machine word here and nothing has fixed what it points at — this is refused even where every 'with' in the program binds it to that very type. Declare the place at the type parameter too, or make the call from a concrete instantiation, where the type argument is known
```

<!-- test: witness-mutation-of-let-argument-is-written -->
The write reaches the array through the requirement's declaration. `Box.run(dest)` forwards `dest` into `self.item.grow(dest)`, which names no callee: the body is written once against the opaque `T`. What it does name is a requirement, and
`Grower.grow` declares its `dest` `mutates` (every conformer spells it the same), so `Box.run` writes its
`dest`. A `let` forbids only reassigning `a`, and an array is written in place and never rebound, so
`b.run(a)` over a `let`-bound array pushes into the array `a` names and the read finds `9`.

⚠ **THE TWO NON-GENERIC SPELLINGS OF THE SAME PUSH ARE ACCEPTED TOO** —
a free `grow(a)` and an interface-method `p.grow(a)` write the same array. This case is the third route to it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

interface Grower
	function grow(mutates dest IntArray)
end 'Grower'

type Pusher implements Grower
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	function grow(mutates dest IntArray)
		dest.push(9)
	end 'grow'
end 'Pusher'

type Box uses T where T implements Grower
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run(mutates dest IntArray)
		self.item.grow(dest)
	end 'run'
end 'Box'

typealias PusherBox = Box with Pusher

function main() returns ExitCode
	var a = IntArray.create(0)
	let b = PusherBox.create(Pusher.create(1))
	b.run(a)
	return try (try a.get(0) otherwise 55) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

<!-- test: witness-mutation-of-var-argument-allowed -->
The twin of the case above: the same program with `var a`. The write reaches the array the binding names, whatever the route, so a refusal that fired on the call rather than on the
write would take this program with it. Answers 9: the push
happened, through the interface, into an array the program declared with `var`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

interface Grower
	function grow(mutates dest IntArray)
end 'Grower'

type Pusher implements Grower
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	function grow(mutates dest IntArray)
		dest.push(9)
	end 'grow'
end 'Pusher'

type Box uses T where T implements Grower
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run(mutates dest IntArray)
		self.item.grow(dest)
	end 'run'
end 'Box'

typealias PusherBox = Box with Pusher

function main() returns ExitCode
	var a = IntArray.create(0)
	let b = PusherBox.create(Pusher.create(1))
	b.run(a)
	return try (try a.get(0) otherwise 55) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

<!-- test: witness-forwarding-a-let-argument-to-a-reader-allowed -->
The second control: a `let` array forwarded through the identical shape to a conformer that only
reads. Whether the `let` is refused follows what every conformer's body does, not the fact that a call through the bound happened at all. `Summer.total` writes nothing, so
`Box.run` writes nothing, so the `let` is fine. Answers 0, an empty array's count.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

interface Reader
	function total(src IntArray) returns Integer
end 'Reader'

type Summer implements Reader
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	function total(src IntArray) returns Integer
		return src.count() as Integer
	end 'total'
end 'Summer'

type Box uses T where T implements Reader
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run(src IntArray) returns Integer
		return self.item.total(src)
	end 'run'
end 'Box'

typealias SummerBox = Box with Summer

function main() returns ExitCode
	let a = IntArray.create(0)
	let b = SummerBox.create(Summer.create(1))
	return try b.run(a) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: where-clauses.constraint-interface-declared-below -->
A `where` constraint's interface is resolved across the whole program, so writing the `interface` below the
generic type it constrains is legal: the identical program with the interface written above compiles
and returns the identical answer.
```maxon
typealias Code = int(0 to u32.max)

typealias Coord = int(0 to 1000)

type Point implements Digest
	export var x as Coord
	export var y as Coord

	static function create(x Coord, y Coord) returns Self
		return Self{x: x, y: y}
	end 'create'

	function digest() returns Code
		return self.x * 31 + self.y
	end 'digest'
end 'Point'

type Box uses T where T implements Digest
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function itemDigest() returns Code
		return self.item.digest()
	end 'itemDigest'
end 'Box'

typealias PointBox = Box with Point

interface Digest
	function digest() returns Code
end 'Digest'

function main() returns ExitCode
	let p = Point.create(3, y: 4)
	let b = PointBox.create(p)
	if b.itemDigest() == 97 'ok'
		return 42
	end 'ok'
	return 1
end 'main'
```
```exitcode
42
```

<!-- test: where-clauses.constraint-interface-in-a-later-file -->
The same fact across files, which is the commoner shape: the constrained type is in the
earlier-sorting file and the `interface` it names is in the later one, so no declaration order within
a file can rescue it. It resolves because the interface is found in every file of the program.
```maxon
// --- file: a.maxon
typealias Code = int(0 to u32.max)

typealias Coord = int(0 to 1000)

type Point implements Digest
	var x as Coord
	var y as Coord

	static function create(x Coord, y Coord) returns Self
		return Self{x: x, y: y}
	end 'create'

	function digest() returns Code
		return self.x * 31 + self.y
	end 'digest'
end 'Point'

type Box uses T where T implements Digest
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function itemDigest() returns Code
		return self.item.digest()
	end 'itemDigest'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let p = Point.create(3, y: 4)
	let b = PointBox.create(p)
	if b.itemDigest() == 97 'ok'
		return 42
	end 'ok'
	return 1
end 'main'

// --- file: z.maxon
interface Digest
	function digest() returns Code
end 'Digest'
```
```exitcode
42
```

A requirement whose return type is a generic-alias instance (`IntArray = Array with Integer`), called
through a `where T implements Maker` type parameter. The requirement's return is the instance itself, so
`self.item.make()` is the array and `get(0)` reads the 42 the conformer pushed.

<!-- test: where-clauses.witness-return-generic-instance -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

interface Maker
	function make() returns IntArray
end 'Maker'

type Builder implements Maker
	export var seed as Integer

	static function create(seed Integer) returns Self
		return Self{seed: seed}
	end 'create'

	function make() returns IntArray
		var xs = IntArray.create(0)
		xs.push(self.seed)
		return xs
	end 'make'
end 'Builder'

type Box uses T where T implements Maker
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function first() returns Integer
		let xs = self.item.make()
		return try xs.get(0) otherwise 0
	end 'first'
end 'Box'

typealias BuilderBox = Box with Builder

function main() returns ExitCode
	return try BuilderBox.create(Builder.create(42)).first() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: where-clauses.error.witness-return-keeps-the-requirements-alias -->
A requirement's declared return alias is the type of the call's result, through a `where T implements Maker`
type parameter exactly as through a direct call: `Other` is a second alias of the same instance, so the
result of `self.item.make()` does not fit an `Other` parameter.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias Other = Array with Integer

interface Maker
	function make() returns IntArray
end 'Maker'

type Builder implements Maker
	let seed as Integer

	static function create(seed Integer) returns Self
		return Self{seed: seed}
	end 'create'

	function make() returns IntArray
		var xs = IntArray.create(0)
		xs.push(self.seed)
		return xs
	end 'make'
end 'Builder'

function head(xs Other) returns Integer
	return try xs.get(0) otherwise 0
end 'head'

type Box uses T where T implements Maker
	let item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function first() returns Integer
		return head(self.item.make())
	end 'first'
end 'Box'

typealias BuilderBox = Box with Builder

function main() returns ExitCode
	return try BuilderBox.create(Builder.create(42)).first() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3005: specs/where-clauses/where-clauses.error.witness-return-keeps-the-requirements-alias.maxon:38:10: argument type mismatch for 'xs': expected 'Other', got 'IntArray'
```

<!-- test: where-clauses.witness-requirement-returning-byte-array-throws-through-two-conformers -->
A throwing requirement returning `ByteArray`, called through a `where T implements Transform` type parameter of a
generic function, propagated with `try` and caught with `otherwise`: each conformer's result reaches the
caller as the array, and a refusal reaches it as the error.
```maxon
enum ProbeError implements Error
	refused
end 'ProbeError'

interface Transform
	function run(data ByteArray) returns ByteArray throws ProbeError
end 'Transform'

type Doubler implements Transform
	let limit as Count

	static function create(limit Count) returns Self
		return Self{limit: limit}
	end 'create'

	function run(data ByteArray) returns ByteArray throws ProbeError
		if data.count() > self.limit 'big'
			throw ProbeError.refused
		end 'big'
		var out = ByteArray.create(0)
		for b in data 'each'
			out.push(b)
			out.push(b)
		end 'each'
		return out
	end 'run'
end 'Doubler'

type Reverser implements Transform
	let limit as Count

	static function create(limit Count) returns Self
		return Self{limit: limit}
	end 'create'

	function run(data ByteArray) returns ByteArray throws ProbeError
		if data.count() > self.limit 'big'
			throw ProbeError.refused
		end 'big'
		var out = ByteArray.create(0)
		for b in data 'each'
			out.insert(0, value: b)
		end 'each'
		return out
	end 'run'
end 'Reverser'

function apply(item T, data ByteArray) uses T returns ByteArray throws ProbeError where T implements Transform
	let r = try item.run(data)
	return r
end 'apply'

function orEmpty(item T, data ByteArray) uses T returns ByteArray where T implements Transform
	let r = try item.run(data) otherwise ByteArray.create(0)
	return r
end 'orEmpty'

function show(bytes ByteArray)
	print("{bytes.count()}:")
	for b in bytes 'each'
		print(" {b}")
	end 'each'
	print("\n")
end 'show'

function main() returns ExitCode
	let data = ByteArray from [1, 2, 3]
	show(try apply(Doubler.create(8), data: data) otherwise ByteArray.create(0))
	show(try apply(Reverser.create(8), data: data) otherwise ByteArray.create(0))
	show(try apply(Doubler.create(2), data: data) otherwise ByteArray.create(0))
	show(orEmpty(Reverser.create(8), data: data))
	show(orEmpty(Doubler.create(2), data: data))
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6: 1 1 2 2 3 3
3: 3 2 1
0:
3: 3 2 1
0:
```

<!-- test: where-clauses.constraint-interface-generic-alias-formal -->
An interface requirement whose parameter type is a generic-alias instance (`IntArray = Array with
Integer`), met by a conformer spelling the same alias and called through a `where T implements Summer`
parameter with an `IntArray` argument.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

interface Summer
	function total(xs IntArray) returns Integer
end 'Summer'

type Adder implements Summer
	export var base as Integer

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'

	function total(xs IntArray) returns Integer
		var sum = self.base
		for x in xs 'each'
			sum = try sum + x otherwise panic("out of range")
		end 'each'
		return sum
	end 'total'
end 'Adder'

type Box uses T where T implements Summer
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function run(xs IntArray) returns Integer
		return self.item.total(xs)
	end 'run'
end 'Box'

typealias AdderBox = Box with Adder

function main() returns ExitCode
	var xs = IntArray.create(0)
	xs.push(10)
	xs.push(30)
	let b = AdderBox.create(Adder.create(2))
	return try b.run(xs) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: where-clauses.error.constraint-interface-unreadable -->
An interface whose declaration has a syntax error is reported once, at the error; the `where` constraint that names it is a consequence and is not reported again.
```maxon
typealias Code = int(0 to u32.max)

type Point implements Digest
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns Code
		return self.x
	end 'digest'
end 'Point'

type Box uses T where T implements Digest
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'

	function go() returns Code
		return self.item.digest()
	end 'go'
end 'Box'

typealias PointBox = Box with Point

interface Digest
	function digest() returns Code
	function bogus(,) returns Code
end 'Digest'

function main() returns ExitCode
	return try PointBox.create(Point.create(42)).go() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2010: <fragment>:32:17: Expected ')' but got ','
```

### An `extends`-inherited requirement is dispatchable through the constraint that inherits it

A `where` constraint names one interface, but the requirements it supplies are that interface's transitive set, its own and its `extends` parents'. A requirement a parent declares is dispatched through the constraint that inherits it, and a conformer is asked for it, so calling it is no refusal of a legal program.

The two results are combined positionally (`* 10 +`) and not summed, which is the whole assertion: `7 + 1` is `8` whichever requirement each call reaches, so a sum would pass on a compiler that swapped them. `71` is reached only by the correct pairing; swapped, the program reads `17`.

<!-- test: where-clauses.inherited-requirement-dispatch -->
```maxon
typealias Code = int(0 to u32.max)

interface Base
	function label() returns Code
end 'Base'

interface Derived extends Base
	function extra() returns Code
end 'Derived'

type Widget implements Derived
	export var seed as Code

	static function create(seed Code) returns Self
		return Self{seed: seed}
	end 'create'

	function label() returns Code
		return self.seed
	end 'label'

	function extra() returns Code
		return 1
	end 'extra'
end 'Widget'

type Box uses T where T implements Derived
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function callInherited() returns Code
		return self.item.label()
	end 'callInherited'

	function callOwn() returns Code
		return self.item.extra()
	end 'callOwn'
end 'Box'

typealias WidgetBox = Box with Widget

function main() returns ExitCode
	let w = Widget.create(7)
	let b = WidgetBox.create(w)
	return try (b.callInherited() * 10 + b.callOwn()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
71
```

### A child interface requirement beside an inherited one: two requirements, two impls

`Base.label()` and `Derived.scaled(width)` are two requirements. The two calls below
must reach different impls, which is what `7` and `21` prove: one impl serving both would return one of
them twice.

<!-- test: where-clauses.a-child-requirement-and-an-inherited-one-reach-different-impls -->
```maxon
typealias Code = int(0 to u32.max)

interface Base
	function label() returns Code
end 'Base'

interface Derived extends Base
	function scaled(width Code) returns Code
end 'Derived'

type Widget implements Derived
	export var seed as Code

	static function create(seed Code) returns Self
		return Self{seed: seed}
	end 'create'

	function label() returns Code
		return self.seed
	end 'label'

	function scaled(width Code) returns Code
		return try self.seed * width otherwise panic("out of range")
	end 'scaled'
end 'Widget'

type Box uses T where T implements Derived
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function zeroArg() returns Code
		return self.item.label()
	end 'zeroArg'

	function oneArg() returns Code
		return self.item.scaled(3)
	end 'oneArg'
end 'Box'

typealias WidgetBox = Box with Widget

function main() returns ExitCode
	let b = WidgetBox.create(Widget.create(7))
	return try (b.zeroArg() + b.oneArg()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
28
```

### A diamond gives the shared ancestor one requirement, not two

`Both extends Left, Right` where `Left` and `Right` each extend `Root` reaches `Root` twice, and `Root.base()` is one requirement: a call to it reaches one function, and the other three requirements are reached each by its own call.

The four results are a base-5 numeral, not a sum, and that is the assertion. Any sum of the four is
the same whichever requirement each call reaches, so it would pin only that every requirement resolves. As digits `1 2 3 4` of a
positional numeral the answer is `194` when each call reaches its own requirement and a different value for every other pairing.

<!-- test: where-clauses.diamond-inherited-requirement -->
```maxon
typealias Code = int(0 to u32.max)

let SlotRadix = 5

interface Root
	function base() returns Code
end 'Root'

interface Left extends Root
	function left() returns Code
end 'Left'

interface Right extends Root
	function right() returns Code
end 'Right'

interface Both extends Left, Right
	function both() returns Code
end 'Both'

type Widget implements Both
	export var seed as Code

	static function create(seed Code) returns Self
		return Self{seed: seed}
	end 'create'

	function base() returns Code
		return 1
	end 'base'

	function left() returns Code
		return 2
	end 'left'

	function right() returns Code
		return 3
	end 'right'

	function both() returns Code
		return 4
	end 'both'
end 'Widget'

type Box uses T where T implements Both
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function digits() returns Code
		return try ((self.item.base() * SlotRadix + self.item.left()) * SlotRadix + self.item.right()) * SlotRadix + self.item.both() otherwise panic("out of range")
	end 'digits'
end 'Box'

typealias WidgetBox = Box with Widget

function main() returns ExitCode
	let b = WidgetBox.create(Widget.create(0))
	return try b.digits() as ExitCode otherwise panic("b.digits() is not an exit code")
end 'main'
```
```exitcode
194
```

### The diamond split across TWO CONSTRAINTS: one requirement reached twice is still one requirement

The case above closes the diamond inside one interface. `where T implements Left and Right` splits the same diamond across two constraints, and `Root.base()` is still one requirement that both reach: it is not ambiguous, and the call binds the one function the conformer declares.

The three results are positional, not summed. `1 + 2 + 3` is `6` whichever requirement each call reaches, so a sum
would pass on a compiler that merely stopped refusing. `123` is reached only when the inherited requirement and both
constraints' own requirements each reach their own.

<!-- test: where-clauses.shared-ancestor-through-two-constraints -->
```maxon
typealias Code = int(0 to u32.max)

interface Root
	function base() returns Code
end 'Root'

interface Left extends Root
	function left() returns Code
end 'Left'

interface Right extends Root
	function right() returns Code
end 'Right'

type Widget implements Left, Right
	export var seed as Code

	static function create(seed Code) returns Self
		return Self{seed: seed}
	end 'create'

	function base() returns Code
		return 1
	end 'base'

	function left() returns Code
		return 2
	end 'left'

	function right() returns Code
		return 3
	end 'right'
end 'Widget'

type Box uses T where T implements Left and Right
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function go() returns Code
		return try self.item.base() * 100 + self.item.left() * 10 + self.item.right() otherwise panic("out of range")
	end 'go'
end 'Box'

typealias WidgetBox = Box with Widget

function main() returns ExitCode
	return try WidgetBox.create(Widget.create(0)).go() as ExitCode otherwise panic("WidgetBox.create(Widget.create(0)).go() is not an exit code")
end 'main'
```
```exitcode
123
```

### The OPERATOR path: two constraints that each `extends Equatable` supply ONE `equals`

The same shape through an operator: two constraints that each extend `Equatable` supply one `equals`, so `==` binds it and is not ambiguous. It must not be confused with `where-clauses.error.ambiguous-operator-witness` below, which is two distinct declaring interfaces (`Equatable` and `AlsoEquatable`) and stays refused: that pair can hold two different members.

<!-- test: where-clauses.shared-equatable-through-two-constraints -->
```maxon
typealias Code = int(0 to u32.max)

interface EqL extends Equatable
	function l() returns Code
end 'EqL'

interface EqR extends Equatable
	function r() returns Code
end 'EqR'

type Widget implements EqL, EqR
	export var seed as Code

	static function create(seed Code) returns Self
		return Self{seed: seed}
	end 'create'

	function l() returns Code
		return 1
	end 'l'

	function r() returns Code
		return 2
	end 'r'

	function equals(other Self) returns bool
		return self.seed == other.seed
	end 'equals'
end 'Widget'

type Pair uses T where T implements EqL and EqR
	export var a as T
	export var b as T

	static function create(a T, b T) returns Self where T implements Copyable
		return Self{a: a.clone(), b: b.clone()}
	end 'create'

	function go() returns Code
		return try (1 if self.a == self.b else 0) * 100 + self.a.l() * 10 + self.b.r() otherwise panic("out of range")
	end 'go'
end 'Pair'

typealias WidgetPair = Pair with Widget

function main() returns ExitCode
	return try WidgetPair.create(Widget.create(3), b: Widget.create(3)).go() as ExitCode otherwise panic("the value is not an exit code")
end 'main'
```
```exitcode
112
```

### The negative control: a name no interface in the chain declares is still refused

The walk through the parents widens what a constraint provides; it must not make the refusal vacuous. `Derived`
inherits `label` from `Base` and declares `extra` itself, and neither is `missing`, so the call is refused,
and the sentence is true of every interface in the chain.

<!-- test: where-clauses.error.no-constraint-declares-method -->
```maxon
typealias Code = int(0 to u32.max)

interface Base
	function label() returns Code
end 'Base'

interface Derived extends Base
	function extra() returns Code
end 'Derived'

type Widget implements Derived
	export var seed as Code

	static function create(seed Code) returns Self
		return Self{seed: seed}
	end 'create'

	function label() returns Code
		return self.seed
	end 'label'

	function extra() returns Code
		return 1
	end 'extra'
end 'Widget'

type Box uses T where T implements Derived
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function go() returns Code
		return self.item.missing()
	end 'go'
end 'Box'

typealias WidgetBox = Box with Widget

function main() returns ExitCode
	return try WidgetBox.create(Widget.create(7)).go() as ExitCode otherwise panic("WidgetBox.create(Widget.create(7)).go() is not an exit code")
end 'main'
```
```maxoncstderr
error E2015: <fragment>:36:20: Unsupported: no requirement named 'missing' is provided by the constraints on type parameter 'T' — a method call on a value whose type is an interface, or on a constrained type parameter, dispatches through a witness table, so the method has to be one that interface declares
```

### Two requirements of one name and one arity are AMBIGUOUS, not a first-wins pick

`Derived extends Base` where both declare `label()` leaves two requirements the call could equally mean.
They resolve to the same member here, but there is nothing to choose by, and choosing the first would be a wrong
call the moment the two differ. E3114 names both claimants by their declaring interface,
which is the interface the author has to edit, and spells each as `name(p t) returns r`, the way the conformance diagnostics print a requirement.

<!-- test: where-clauses.error.ambiguous-inherited-requirement -->
```maxon
typealias Code = int(0 to u32.max)

interface Base
	function label() returns Code
end 'Base'

interface Derived extends Base
	function label() returns Code
end 'Derived'

type Widget implements Derived
	export var seed as Code

	static function create(seed Code) returns Self
		return Self{seed: seed}
	end 'create'

	function label() returns Code
		return self.seed
	end 'label'
end 'Widget'

type Box uses T where T implements Derived
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function go() returns Code
		return self.item.label()
	end 'go'
end 'Box'

typealias WidgetBox = Box with Widget

function main() returns ExitCode
	return try WidgetBox.create(Widget.create(7)).go() as ExitCode otherwise panic("WidgetBox.create(Widget.create(7)).go() is not an exit code")
end 'main'
```
```maxoncstderr
error E3114: <fragment>:32:20: 'label' taking 0 argument(s) is provided by both Derived.label() returns Code and Base.label() returns Code through the constraints on type parameter 'T' — a witness dispatch binds ONE table slot, and these are two, so there is nothing to choose by. Rename one requirement, or drop one of the constraints
```

### Several requirements of one name and NONE of the call's arity

E3036 names one callee and one expected count, which cannot be written when several requirements of the name
exist and the call matches none: blaming an arbitrary one prints a true sentence about the wrong
requirement. E3115 lists them all instead. With a single requirement of the name there is nothing to
select between and the arity is E3036's to report, which is what `where-clauses.error.witness-too-few-args`
above pins.

### The OPERATOR path refuses an ambiguity too, and for the same reason

`==` searches the constraints for `equals` and then requires the hit to be `Equatable`: result, `throws`
and formals. That test filters every candidate rather than judging the first name match,
which keeps a look-alike constraint from masking a real one. Two constraints that are both genuinely
`Equatable`-shaped are the other half of the same rule: they are two distinct requirements met by two
distinct conformers' impls, so "both are `Equatable`" does not make them interchangeable, and the operator
would silently take whichever was written first. Same E3114 as the `.method()` form.

<!-- test: where-clauses.error.ambiguous-operator-witness -->
```maxon
typealias Code = int(0 to u32.max)

interface AlsoEquatable
	function equals(other Self) returns bool
end 'AlsoEquatable'

type Widget implements Equatable, AlsoEquatable
	export var seed as Code

	static function create(seed Code) returns Self
		return Self{seed: seed}
	end 'create'

	function equals(other Self) returns bool
		return self.seed == other.seed
	end 'equals'
end 'Widget'

type Pair uses T where T implements Equatable and AlsoEquatable
	export var a as T
	export var b as T

	static function create(a T, b T) returns Self where T implements Copyable
		return Self{a: a.clone(), b: b.clone()}
	end 'create'

	function same() returns bool
		return self.a == self.b
	end 'same'
end 'Pair'

typealias WidgetPair = Pair with Widget

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3114: specs/where-clauses/where-clauses.error.ambiguous-operator-witness.maxon:29:17: the bounds 'Equatable' and 'AlsoEquatable' of 'T' both declare 'equals'; keep only one bound that declares it
```

### A `static` requirement is NOT reachable through a type parameter

A `static` member has no receiver, so a value of `T` cannot dispatch one: the call is refused, since binding it by name alone would hand the callee a receiver it has no parameter for.

Neither existing message could be reused. E3036's is about an argument COUNT (it is what the same call shape
gets on a CONCRETE receiver, `'Widget.origin' expects 0 argument(s) but 1 were provided`), and E2015's `no `where` constraint … declares a method 'origin'` would be FALSE:
the constraint declares it, as a static. Target-independent.

<!-- test: where-clauses.error.static-requirement-through-type-param -->
```maxon
typealias Code = int(0 to u32.max)

interface Origin
	static function origin() returns Code
	function digest() returns Code
end 'Origin'

type Widget implements Origin
	export var seed as Code

	static function create(seed Code) returns Self
		return Self{seed: seed}
	end 'create'

	static function origin() returns Code
		return 7
	end 'origin'

	function digest() returns Code
		return self.seed
	end 'digest'
end 'Widget'

type Box uses T where T implements Origin
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function go() returns Code
		return self.item.origin()
	end 'go'
end 'Box'

typealias WidgetBox = Box with Widget

function main() returns ExitCode
	return try WidgetBox.create(Widget.create(7)).go() as ExitCode otherwise panic("WidgetBox.create(Widget.create(7)).go() is not an exit code")
end 'main'
```
```maxoncstderr
error E3116: <fragment>:33:20: 'Origin.origin' is a `static` requirement, and a `static` member has no receiver to dispatch on — so a value of type parameter 'T' cannot reach it. Call a `static` member on a concrete type
```

### The ESCAPE HATCH: a `static` member is reached on the CONCRETE type, and still is

The refusal above is only safe because the capability has a route, so the route is pinned beside it. `Widget`
is named outright, which is the one thing a `where` constraint does not tell you, and the same body still
dispatches an instance requirement through the bound, so the two forms are shown to coexist. Returns
`2 + 7`.

<!-- test: where-clauses.concrete-static-beside-witness-dispatch -->
```maxon
typealias Code = int(0 to u32.max)

interface Origin
	static function origin() returns Code
	function digest() returns Code
end 'Origin'

type Widget implements Origin
	export var seed as Code

	static function create(seed Code) returns Self
		return Self{seed: seed}
	end 'create'

	static function origin() returns Code
		return 7
	end 'origin'

	function digest() returns Code
		return self.seed
	end 'digest'
end 'Widget'

type Box uses T where T implements Origin
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function go() returns Code
		return try self.item.digest() + Widget.origin() otherwise panic("out of range")
	end 'go'
end 'Box'

typealias WidgetBox = Box with Widget

function main() returns ExitCode
	return try WidgetBox.create(Widget.create(2)).go() as ExitCode otherwise panic("WidgetBox.create(Widget.create(2)).go() is not an exit code")
end 'main'
```
```exitcode
9
```

### The OPERATOR path has the SAME hole, one door over

A constraint's `equals` is `Equatable` only when its result, its `throws` clause, its formals and its receiver kind match the protocol's: a `static equals` would read the receiver as its `other`, and the comparison would answer wrongly. A static look-alike is no more `Equatable` than a throwing one or a wrong-arity one, so it takes the same E3005 those take: the author's cure is the same sentence.

<!-- test: where-clauses.error.static-operator-witness -->
```maxon
typealias Code = int(0 to u32.max)

interface StaticEq
	static function equals(other Self) returns bool
end 'StaticEq'

type Widget implements StaticEq
	export var seed as Code

	static function create(seed Code) returns Self
		return Self{seed: seed}
	end 'create'

	static function equals(other Self) returns bool
		return other.seed == 7
	end 'equals'
end 'Widget'

type Pair uses T where T implements StaticEq
	export var a as T
	export var b as T

	static function create(a T, b T) returns Self where T implements Copyable
		return Self{a: a.clone(), b: b.clone()}
	end 'create'

	function same() returns bool
		return self.a == self.b
	end 'same'
end 'Pair'

typealias WidgetPair = Pair with Widget

function main() returns ExitCode
	return 1 if WidgetPair.create(Widget.create(7), b: Widget.create(1)).same() else 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:29:17: Operator '==' requires type parameter 'T' to be constrained with 'where T is Equatable'
```

### The refusal must be the message the author GETS — three shapes that would otherwise answer something else

A RECORDED diagnostic that left the parse running and handed the rejected `static` candidates back to the
arity/ambiguity selection would look right on the one program that has a single static requirement, a
matching argument count and nothing else wrong in the file — and on nothing else. **All three of these would
go wrong:** a wrong-arity call would print E3036's argument COUNT alone; two same-named statics would print
E3114's *"Rename one requirement, or drop one of the constraints"* alone; and an unrelated later error
anywhere in the file would print alone, because an aborted parse salvages the type names and drops the
recorded diagnostics. Each of those is the sentence E3116's own registry entry says must **not** be the
answer, and following any of them does not fix the program. The reject therefore THROWS, and these pin it.

The count is what tells the two apart from a real arity error: the requirement is unreachable whatever the
call supplies, so the receiver kind is reported and the argument count never comes up. Target-independent.

<!-- test: where-clauses.error.static-requirement-wrong-arity-at-call -->
```maxon
typealias Code = int(0 to u32.max)

interface Origin
	static function origin(seed Code) returns Code
end 'Origin'

type Box uses T where T implements Origin
	export var item as T

	function go() returns Code
		return self.item.origin()
	end 'go'
end 'Box'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3116: <fragment>:12:20: 'Origin.origin' is a `static` requirement, and a `static` member has no receiver to dispatch on — so a value of type parameter 'T' cannot reach it. Call a `static` member on a concrete type
```

### TWO `static` requirements of one name are the same fact twice, not a choice

Two constraints supplying one `static` name are not an AMBIGUITY — there is nothing to disambiguate,
because neither of them was ever reachable. Naming the first is the whole answer. Target-independent.

<!-- test: where-clauses.error.two-static-requirements-through-type-param -->
```maxon
typealias Code = int(0 to u32.max)

interface OriginA
	static function origin() returns Code
end 'OriginA'

interface OriginB
	static function origin() returns Code
end 'OriginB'

type Box uses T where T implements OriginA, T implements OriginB
	export var item as T

	function go() returns Code
		return self.item.origin()
	end 'go'
end 'Box'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3116: <fragment>:16:20: 'OriginA.origin' is a `static` requirement, and a `static` member has no receiver to dispatch on — so a value of type parameter 'T' cannot reach it. Call a `static` member on a concrete type
```

### A same-named INSTANCE requirement still binds — the filter removes statics, it does not refuse the name

The escape hatch above pins a static and an instance requirement of DIFFERENT names coexisting. This pins
the harder half: one NAME, supplied `static` by one constraint and as an INSTANCE requirement by another, so
the filter has to keep the one the call could have meant instead of refusing the name outright. It is a
generic BODY rather than an instantiation because no conforming type is representable — a type may not
declare both `static origin` and `origin` (E3006) — which is exactly why the shape needs pinning here: the
only thing that decides it is the parse.

<!-- test: where-clauses.static-and-instance-requirement-of-one-name -->
```maxon
public typealias Code = int(0 to u32.max)

public interface StaticOrigin
	static function origin() returns Code
end 'StaticOrigin'

public interface InstanceOrigin
	function origin() returns Code
end 'InstanceOrigin'

public type Box uses T where T implements StaticOrigin, T implements InstanceOrigin
	export var item as T

	function go() returns Code
		return self.item.origin()
	end 'go'
end 'Box'

function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

### Basic where clause with Map

Map requires `Key implements Hashable`. String implements Hashable, so this should work:

<!-- test: where-clauses.map-basic -->

```maxon
function main() returns ExitCode
	let m = ["hello": 42]
	return try m.get("hello") otherwise 0
end 'main'
```
```exitcode
42
```

### Custom Hashable type as Map key

A user-defined type that implements Hashable can be used as a Map key:

<!-- test: where-clauses.custom-hashable-key -->

```maxon

typealias Integer = int(i64.min to i64.max)

type MyKey implements Hashable, Equatable
	var value as Integer

	function hash() returns HashValue
		return try self.value * 31 otherwise panic("out of range")
	end 'hash'

	function equals(other MyKey) returns bool
		return self.value == other.value
	end 'equals'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'MyKey'

typealias MyKeyMap = Map with (MyKey, Integer)

function main() returns ExitCode
	var m = MyKeyMap.create()
	try m.insert(thaw(freeze(MyKey.create(1))), value: 42) otherwise ignore
	return try m.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

### Where clause constraint violation

Using a type that doesn't implement Hashable as a Map key should produce a compile error:

<!-- test: where-clauses.constraint-violation -->
Two lines, because `Map` declares two constraints: its key must be `Hashable` and `Equatable`, and `NotHashable` meets neither, so both are reported. Every unmet constraint is a separate thing the author has to supply.

```maxon

typealias Integer = int(i64.min to i64.max)

type NotHashable
	var x as Integer
end 'NotHashable'

typealias BadMap = Map with (NotHashable, Integer)

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/where-clauses.constraint-violation.maxon:9:11: 'NotHashable' must be Equatable for 'Key': declare 'type NotHashable implements stdlib.core.Equatable' and add the method(s) equals
error E3017: specs/where-clauses/where-clauses.constraint-violation.maxon:9:11: 'NotHashable' must be Hashable for 'Key': declare 'type NotHashable implements stdlib.core.Hashable' and add the method(s) hash
```

### Where clause constraint violation in an instance written inline

An instance written inside another alias's arguments is its own instantiation site, so its constraint violation is
reported where its own base name is written:

<!-- test: where-clauses.constraint-violation-in-an-inline-instance -->

```maxon
typealias Tally = int(0 to 1024)

type Unhashable
	var x as Tally
end 'Unhashable'

typealias Tallies = Array with (Map with (Unhashable, Tally))

function main() returns ExitCode
	let tallies = Tallies.create(0)
	print("{tallies.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/where-clauses.constraint-violation-in-an-inline-instance.maxon:8:33: 'Unhashable' must be Equatable for 'Key': declare 'type Unhashable implements stdlib.core.Equatable' and add the method(s) equals
error E3017: specs/where-clauses/where-clauses.constraint-violation-in-an-inline-instance.maxon:8:33: 'Unhashable' must be Hashable for 'Key': declare 'type Unhashable implements stdlib.core.Hashable' and add the method(s) hash
```

### User-defined type with where clause

A user-defined generic type can use where clauses:

<!-- test: where-clauses.user-defined -->

```maxon

typealias Integer = int(i64.min to i64.max)

interface Valuable
	function value() returns Integer
end 'Valuable'

type Wrapper implements Valuable
	let n as Integer

	function value() returns Integer
		return self.n
	end 'value'

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Wrapper'

type Holder uses T where T implements Valuable
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Holder'

typealias WrapperHolder = Holder with Wrapper

function main() returns ExitCode
	let w = Wrapper.create(10)
	let h = WrapperHolder.create(w)
	return try h.item.value() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

### Where clause with multiple interfaces using and

A type parameter can require multiple interface conformance:

<!-- test: where-clauses.multiple-interfaces -->

```maxon

typealias Integer = int(i64.min to i64.max)

interface HasName
	function name() returns Integer
end 'HasName'

interface HasAge
	function age() returns Integer
end 'HasAge'

type Person implements HasName, HasAge
	let years as Integer

	function name() returns Integer
		return 1
	end 'name'

	function age() returns Integer
		return self.years
	end 'age'

	static function create(age Integer) returns Self
		return Self{years: age}
	end 'create'
end 'Person'

type Registry uses T where T implements HasName and HasAge
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Registry'

typealias PersonRegistry = Registry with Person

function main() returns ExitCode
	let p = Person.create(30)
	let r = PersonRegistry.create(p)
	return try r.item.age() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
30
```

### Where clause violation with and - missing one interface

<!-- test: where-clauses.and-violation -->

```maxon

typealias Integer = int(i64.min to i64.max)

interface Foo
	function foo() returns Integer
end 'Foo'

interface Bar
	function bar() returns Integer
end 'Bar'

type OnlyFoo implements Foo
	function foo() returns Integer
		return 1
	end 'foo'
end 'OnlyFoo'

type NeedsBoth uses T where T implements Foo and Bar
	var item as T
end 'NeedsBoth'

typealias Bad = NeedsBoth with OnlyFoo

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/where-clauses.and-violation.maxon:23:11: 'OnlyFoo' must be Bar for 'T': declare 'type OnlyFoo implements Bar' and add the method(s) bar
```

### Equality on unconstrained type parameter requires Equatable

Using `==` or `!=` on a type parameter that isn't constrained with `where T implements Equatable` should produce a compile error:

<!-- test: where-clauses.eq-requires-equatable -->
```maxon
type Box uses T
	var item as T

	function eq(other T) returns bool
		return item == other
	end 'eq'
end 'Box'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/where-clauses/where-clauses.eq-requires-equatable.maxon:6:15: Operator '==' requires type parameter 'T' to be constrained with 'where T is Equatable'
```

### Equality on Equatable-constrained type parameter compiles

When the type parameter is properly constrained, `==` should work:

<!-- test: where-clauses.eq-with-equatable -->
```maxon
type Box uses T where T implements Equatable
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function eq(other T) returns bool
		return item == other
	end 'eq'
end 'Box'

typealias Int = int(i64.min to i64.max)

typealias IntBox = Box with Int

function main() returns ExitCode
	let b = IntBox.create(42)
	if b.eq(42) 'yes'
		return 1
	end 'yes'
	return 0
end 'main'
```
```exitcode
1
```

### A `Self`-returning static dispatches through the constraints on the value it builds

A `static function` has no `self`. A static that returns its own type takes the constraints' tables from the instance it builds, so it can call a constraint-dispatching method on the `Self{…}` it builds. The library's `Map` is built this way.

<!-- test: where-clauses.self-returning-static-dispatches-on-its-own-value -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Holder uses T where T implements Hashable and Equatable
	var v as T

	static function of(v T) returns Self where T implements Copyable
		let built = Self{v: v.clone()}
		if built.matches(v) 'sameValue'
			return built
		end 'sameValue'
		panic("Holder.of: the value it was built from must equal itself")
	end 'of'

	function matches(other T) returns bool
		return v.equals(other)
	end 'matches'

	function digest() returns HashValue
		return v.hash()
	end 'digest'
end 'Holder'

typealias H = Holder with Integer

function main() returns ExitCode
	let h = H.of(41)
	return try h.digest() as ExitCode otherwise panic("h.digest() is not an exit code")
end 'main'
```
```exitcode
41
```

### A static that does not return `Self` takes its tables from its call site

The other half of the rule above. `H.digestOf(41)` knows `H = Holder with Integer`, so the call hands the
static what the instance method it reaches dispatches through, as it does the type's size.

<!-- test: where-clauses.static-without-self-return-dispatches-through-the-call-sites-tables -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Holder uses T where T implements Hashable and Equatable
	var v as T

	function digest() returns HashValue
		return v.hash()
	end 'digest'

	static function digestOf(v T) returns HashValue where T implements Copyable
		let h = Self{v: v.clone()}
		return h.digest()
	end 'digestOf'
end 'Holder'

typealias H = Holder with Integer

function main() returns ExitCode
	let value = 41 as Integer
	print("{H.digestOf(value) == value.hash()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
```

### A static that does not return `Self` dispatches on a type-parameter value through its call site

<!-- test: where-clauses.static-hashing-a-type-parameter-value-dispatches-through-the-call-sites-tables -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Holder uses T where T implements Hashable and Equatable
	var v as T

	static function hashOf(v T) returns HashValue
		return v.hash()
	end 'hashOf'
end 'Holder'

typealias H = Holder with Integer

function main() returns ExitCode
	let value = 41 as Integer
	print("{H.hashOf(value) == value.hash()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
```

### A static that does not return `Self` dispatches on an array of the type parameter through its call site

<!-- test: where-clauses.static-hashing-an-array-of-the-type-parameter-dispatches-through-the-call-sites-tables -->
```maxon
typealias Val = int(i64.min to i64.max)

type Holder uses T where T implements Hashable and Equatable
	export typealias Items = Array with T
	var v as T

	static function digestAll(items Items) returns HashValue
		return items.hash()
	end 'digestAll'
end 'Holder'

typealias H = Holder with Val

typealias ValArray = Array with Val

function main() returns ExitCode
	var items = ValArray.create(0)
	items.push(41)
	print("{H.digestAll(items) == items.hash()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
```

### A closure calling a static that dispatches through the type's bound

<!-- test: where-clauses.a-closure-calling-a-witness-only-static-hashes-through-the-types-bound -->
`hashOf` dispatches through `Holder`'s constraints, and `viaClosure` calls it from a closure over `x`: the call reaches the value's own hash and prints it.
```maxon
typealias Integer = int(i64.min to i64.max)

type Holder uses T where T implements Hashable and Equatable
	var v as T

	static function hashOf(v T) returns HashValue
		return v.hash()
	end 'hashOf'

	function viaClosure(x T) returns HashValue
		let f = function(y T) gives Self.hashOf(y)
		return f(x)
	end 'viaClosure'

	static function make(consumes v T) returns Self
		return Self{v: v}
	end 'make'
end 'Holder'

typealias H = Holder with Integer

function main() returns ExitCode
	let value = 41 as Integer
	let h = H.make(value)
	print("{h.viaClosure(value)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
41
```

### Error: an array of an unconstrained type parameter is not `Hashable`

<!-- test: where-clauses.error.an-unconstrained-type-parameter-array-is-not-hashable -->
```maxon
typealias Val = int(i64.min to i64.max)

type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function digest() returns HashValue
		return items.hash()
	end 'digest'
end 'Box'

typealias B = Box with Val

function main() returns ExitCode
	let box = B.create()
	print("{box.digest()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E4006: specs/where-clauses/where-clauses.error.an-unconstrained-type-parameter-array-is-not-hashable.maxon:13:16: Type 'Array' has no field named 'hash' ('hash' is available as a conditional extension where Element implements Hashable and Equatable, but 'T' does not implement 'Hashable')
```

### A closure in an instance method hashing a type-parameter array

<!-- test: where-clauses.a-closure-in-an-instance-method-hashes-a-type-parameter-array -->
<!-- env: MAXON_HASH_SEED=0123456789abcdef -->
<!-- env: MAXON_HASH_TIER=software -->
A closure in an instance method hashes the type's array of the type parameter, which is `Hashable` through the constraint, and the method prints the hash. The seed and tier are pinned, so the hash is the same on every lane.
```maxon
typealias Val = int(i64.min to i64.max)

type Holder uses T where T implements Hashable and Equatable
	export typealias Items = Array with T
	var items as Items

	static function create(consumes items Items) returns Self
		return Self{items: items}
	end 'create'

	function digest() returns HashValue
		let compute = function() gives items.hash()
		return compute()
	end 'digest'
end 'Holder'

typealias H = Holder with Val

typealias ValArray = Array with Val

function main() returns ExitCode
	var items = ValArray.create(0)
	items.push(41)
	let holder = H.create(items)
	print("{holder.digest()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2514356540
```

### A static calling a conditional extension method on a type-parameter instance

<!-- test: where-clauses.a-static-calling-a-conditional-extension-method-on-a-type-parameter-instance -->
```maxon
typealias Val = int(i64.min to i64.max)

type Box uses Item
	export var item as Item

	static function create(item Item) returns Self where Item implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Box'

extension Box
	function plain() returns HashValue
		return 0
	end 'plain'
end 'Box'

extension Box where Item implements Hashable
	function describe(salt HashValue) returns HashValue
		return try item.hash() + salt otherwise panic("out of range")
	end 'describe'
end 'Box'

type Owner uses T where T implements Hashable and Equatable
	export typealias Boxed = Box with T
	var v as T

	static function measure(b Boxed) returns HashValue
		return b.describe(1)
	end 'measure'
end 'Owner'

typealias O = Owner with Val

typealias ValBox = Box with Val

function main() returns ExitCode
	let five = 5 as Val
	print("{O.measure(ValBox.create(five)) == five.hash() + 1}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
```

### A static may call an instance method that hashes a concrete field

<!-- test: where-clauses.static-calls-an-instance-method-that-hashes-a-concrete-field -->
```maxon
typealias Val = int(i64.min to i64.max)

type Labelled uses T
	var item as T
	var label as String

	static function create(item T, label String) returns Self where T implements Copyable
		return Self{item: item.clone(), label: label.clone()}
	end 'create'

	function hasLabel(text String) returns bool
		let wanted = label.clone()
		return wanted.equals(text)
	end 'hasLabel'

	function labelHash() returns HashValue
		return label.hash()
	end 'labelHash'

	static function labelled(held Self, text String) returns bool
		return held.hasLabel(text)
	end 'labelled'

	static function hashOfLabel(held Self) returns HashValue
		return held.labelHash()
	end 'hashOfLabel'
end 'Labelled'

typealias IntLabelled = Labelled with Val

function main() returns ExitCode
	let l = IntLabelled.create(7, label: "seven")
	print("{IntLabelled.labelled(l, text: "seven")}\n")
	print("{IntLabelled.hashOfLabel(l) == "seven".hash()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
true
```

### A static may call an instance method that forwards to a hashing sibling

<!-- test: where-clauses.static-calls-an-instance-method-that-forwards-to-a-hashing-sibling -->
```maxon
typealias Val = int(i64.min to i64.max)

type Labelled uses T
	var item as T
	var label as String

	static function create(item T, label String) returns Self where T implements Copyable
		return Self{item: item.clone(), label: label.clone()}
	end 'create'

	function labelHash() returns HashValue
		return label.hash()
	end 'labelHash'

	function doubledLabelHash() returns HashValue
		return self.labelHash()
	end 'doubledLabelHash'

	static function hashOfLabel(held Self) returns HashValue
		return held.doubledLabelHash()
	end 'hashOfLabel'
end 'Labelled'

typealias IntLabelled = Labelled with Val

function main() returns ExitCode
	let l = IntLabelled.create(7, label: "seven")
	print("{IntLabelled.hashOfLabel(l) == "seven".hash()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
```

### A static that does not return `Self` calls a method that reads the type's size on a run instance

<!-- test: where-clauses.a-static-calls-a-descriptor-method-on-a-run-instance -->
```maxon
typealias Val = int(i64.min to i64.max)

type Outer uses E where E implements Hashable and Equatable
	export typealias Items = Array with E
	var e as E

	static function create(e E) returns Self where E implements Copyable
		return Self{e: e.clone()}
	end 'create'

	function tally() returns HashValue where E implements Copyable
		var items = Items.create(0)
		items.push(e.clone())
		if items.count() == 1 'one'
			return try e.hash() + 1 otherwise panic("out of range")
		end 'one'
		return 0
	end 'tally'
end 'Outer'

type Runner uses D where D implements Hashable and Equatable
	export typealias OuterD = Outer with D
	var d as D

	static function run(o OuterD) returns HashValue where D implements Copyable
		return o.tally()
	end 'run'
end 'Runner'

typealias R = Runner with Val

typealias ValOuter = Outer with Val

function main() returns ExitCode
	let o = ValOuter.create(41)
	print("{R.run(o) == o.tally()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
```

### The same hand-off at a managed type argument

<!-- test: where-clauses.a-static-calls-a-descriptor-method-on-a-run-instance-of-strings -->
```maxon
type Outer uses E where E implements Hashable and Equatable
	export typealias Items = Array with E
	var e as E

	static function create(e E) returns Self where E implements Copyable
		return Self{e: e.clone()}
	end 'create'

	function tally() returns HashValue where E implements Copyable
		var items = Items.create(0)
		items.push(e.clone())
		if items.count() == 1 'one'
			return try e.hash() + 1 otherwise panic("out of range")
		end 'one'
		return 0
	end 'tally'
end 'Outer'

type Runner uses D where D implements Hashable and Equatable
	export typealias OuterD = Outer with D
	var d as D

	static function run(o OuterD) returns HashValue where D implements Copyable
		return o.tally()
	end 'run'
end 'Runner'

typealias R = Runner with String

typealias StrOuter = Outer with String

function main() returns ExitCode
	let o = StrOuter.create("outer {40 + 2} value long enough for a heap record")
	print("{R.run(o) == o.tally()} {R.run(o) == "outer 42 value long enough for a heap record".hash() + 1}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true true
```

### The same hand-off at a record type argument

<!-- test: where-clauses.a-static-calls-a-descriptor-method-on-a-run-instance-of-records -->
```maxon
type Key implements Hashable, Equatable
	var name as String

	function hash() returns HashValue
		return self.name.hash()
	end 'hash'

	function equals(other Key) returns bool
		return self.name == other.name
	end 'equals'

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Key'

type Outer uses E where E implements Hashable and Equatable
	export typealias Items = Array with E
	var e as E

	static function create(e E) returns Self where E implements Copyable
		return Self{e: e.clone()}
	end 'create'

	function tally() returns HashValue where E implements Copyable
		var items = Items.create(0)
		items.push(e.clone())
		if items.count() == 1 'one'
			return try e.hash() + 1 otherwise panic("out of range")
		end 'one'
		return 0
	end 'tally'
end 'Outer'

type Runner uses D where D implements Hashable and Equatable
	export typealias OuterD = Outer with D
	var d as D

	static function run(o OuterD) returns HashValue where D implements Copyable
		return o.tally()
	end 'run'
end 'Runner'

typealias KeyRunner = Runner with Key

typealias KeyOuter = Outer with Key

function main() returns ExitCode
	let o = KeyOuter.create(Key.create("record {40 + 2} value long enough for a heap record"))
	print("{KeyRunner.run(o) == o.tally()} {KeyRunner.run(o) == "record 42 value long enough for a heap record".hash() + 1}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true true
```

### A closure calling a static that reaches a type whose method dispatches through its bounds

<!-- test: where-clauses.a-closure-calling-a-witness-carrying-static-reaches-the-types-tables -->
<!-- env: MAXON_HASH_SEED=0123456789abcdef -->
<!-- env: MAXON_HASH_TIER=software -->
`run` reaches a method that dispatches through `Outer`'s constraints, so it needs `Runner`'s constraints from its call site, and a closure that calls `Self.run` reaches them too. The seed and tier are pinned, so the hash it prints is the same on every lane.
```maxon
type Outer uses E where E implements Hashable and Equatable and Copyable and Droppable
	export typealias Items = Array with E
	var e as E

	static function create(consumes e E) returns Self
		return Self{e: e}
	end 'create'

	function tally() returns HashValue
		var items = Items.create(0)
		items.push(e.clone())
		if items.count() == 1 'one'
			return try e.hash() + 1 otherwise panic("out of range")
		end 'one'
		return 0
	end 'tally'
end 'Outer'

type Runner uses D where D implements Hashable and Equatable and Copyable and Droppable
	export typealias OuterD = Outer with D
	var d as D

	static function run(o OuterD) returns HashValue
		return o.tally()
	end 'run'

	function viaClosure(o OuterD) returns HashValue
		let f = function(x OuterD) gives Self.run(x)
		return f(o)
	end 'viaClosure'

	static function make(consumes d D) returns Self
		return Self{d: d}
	end 'make'
end 'Runner'

typealias R = Runner with String

typealias StrOuter = Outer with String

function main() returns ExitCode
	let o = StrOuter.create("outer")
	let r = R.make("d")
	print("{r.viaClosure(o)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1479222137
```

### A static compares two type-parameter values through its call site's tables

<!-- test: where-clauses.a-static-comparing-type-parameter-values-for-equality-takes-the-call-sites-tables -->
`a == b` on two `T` values dispatches through `Equatable`, so `same` takes the table from the alias its call names, for a managed argument and a trivial one alike.
```maxon
typealias Integer = int(i64.min to i64.max)

type Holder uses T where T implements Equatable
	var v as T

	static function same(a T, b T) returns bool
		return a == b
	end 'same'

	static function differs(a T, b T) returns bool
		return a != b
	end 'differs'
end 'Holder'

typealias StrHolder = Holder with String

typealias IntHolder = Holder with Integer

function main() returns ExitCode
	let left = "left {40 + 2} value long enough for a heap record"
	let same = "left {40 + 2} value long enough for a heap record"
	print("{StrHolder.same(left, b: same)} {StrHolder.differs(left, b: "right")} {IntHolder.same(3, b: 3)} {IntHolder.differs(3, b: 3)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true true true false
```

<!-- test: where-clauses.a-static-ordering-type-parameter-values-takes-the-call-sites-tables -->
`<` on two `T` values dispatches through `Comparable`. `Rev` orders descending, so a static that read the table of the wrong type, or compared the integers it holds instead of calling `compare`, answers differently. Every call form is exercised: through the alias, through `Self.`, by the bare sibling name, from another static of the generic, from a generic that holds the instance over its own parameter, from an instance method of that generic, and through a bare generic base whose arguments fix the instance.
```maxon
typealias Integer = int(i64.min to i64.max)

type Rev implements Comparable, Equatable
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	function compare(other Self) returns Ordering
		if self.n > other.n 'gt'
			return Ordering.lessThan
		end 'gt'
		if self.n < other.n 'lt'
			return Ordering.greaterThan
		end 'lt'
		return Ordering.equalTo
	end 'compare'

	function equals(other Self) returns bool
		return self.n == other.n
	end 'equals'
end 'Rev'

type Pair uses T where T implements Comparable
	var v as T

	static function smaller(a T, b T) returns bool
		return a < b
	end 'smaller'

	static function viaSelf(a T, b T) returns bool
		return Self.smaller(a, b: b)
	end 'viaSelf'

	static function viaBare(a T, b T) returns bool
		return smaller(a, b: b)
	end 'viaBare'

	static function crossInt(a T, b T) returns String
		return "{IntPair.smaller(1, b: 2)} {smaller(a, b: b)}"
	end 'crossInt'
end 'Pair'

type Runner uses D where D implements Comparable
	export typealias PD = Pair with D
	var d as D

	static function make(d D) returns Self where D implements Copyable
		return Self{d: d.clone()}
	end 'make'

	static function run(a D, b D) returns bool
		return PD.smaller(a, b: b)
	end 'run'

	function runInstance(a D, b D) returns bool
		return PD.viaSelf(a, b: b)
	end 'runInstance'
end 'Runner'

typealias IntPair = Pair with Integer

typealias RevPair = Pair with Rev

typealias RevRunner = Runner with Rev

typealias IntRunner = Runner with Integer

function main() returns ExitCode
	let one = Rev.create(1)
	let two = Rev.create(2)
	print("{IntPair.smaller(1, b: 2)} {RevPair.smaller(one, b: two)}\n")
	print("{IntPair.viaSelf(1, b: 2)} {RevPair.viaSelf(one, b: two)}\n")
	print("{IntPair.viaBare(1, b: 2)} {RevPair.viaBare(one, b: two)}\n")
	print("{RevPair.crossInt(one, b: two)}\n")
	print("{IntRunner.run(1, b: 2)} {RevRunner.run(one, b: two)}\n")
	let r = RevRunner.make(one)
	print("{r.runInstance(one, b: two)}\n")
	print("{Pair.smaller(one, b: two)} {Pair.smaller(1 as Integer, b: 2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true false
true false
true false
true false
true false
false
false true
```

<!-- test: where-clauses.a-closure-calling-a-comparing-static-compares-through-the-types-bound -->
`same` compares `T` values and so takes its tables from its call site. A closure that calls `Self.same` reaches them, and two equal strings compare equal.
```maxon
type Holder uses T where T implements Equatable
	var v as T

	static function create(consumes v T) returns Self
		return Self{v: v}
	end 'create'

	static function same(a T, b T) returns bool
		return a == b
	end 'same'

	function viaClosure(x T, y T) returns bool
		let f = function(p T, q T) gives Self.same(p, b: q)
		return f(x, y)
	end 'viaClosure'
end 'Holder'

typealias StrHolder = Holder with String

function main() returns ExitCode
	let h = StrHolder.create("a")
	print("{h.viaClosure("a", y: "a")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
```

<!-- test: where-clauses.a-static-comparing-integers-in-a-constrained-type-carries-no-tables -->
Control: the comparison is between two `Count` values, not type-parameter values, so `below` needs no constraints of the type and a closure may call it without a qualifier.
```maxon
type Holder uses T where T implements Equatable
	var v as T

	static function create(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'create'

	static function below(i Count, n Count) returns bool
		return i < n
	end 'below'

	function viaClosure() returns bool
		let f = function(i Count) gives Self.below(i, n: 3)
		return f(2)
	end 'viaClosure'
end 'Holder'

typealias StrHolder = Holder with String

function main() returns ExitCode
	let h = StrHolder.create("a")
	print("{h.viaClosure()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
```

### A comparison dispatches whatever expression produces the type-parameter value

<!-- test: where-clauses.a-static-comparing-field-reads-takes-the-call-sites-tables -->
`a.v == b.v` compares two reads of a field typed at `T`, through the `Self` parameters that hold them.
```maxon
type Holder uses T where T implements Equatable
	export var v as T

	static function create(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'create'

	static function sameField(a Self, b Self) returns bool
		return a.v == b.v
	end 'sameField'
end 'Holder'

typealias StrHolder = Holder with String

function main() returns ExitCode
	let left = StrHolder.create("field {40 + 2} value long enough for a heap record")
	let same = StrHolder.create("field {40 + 2} value long enough for a heap record")
	let other = StrHolder.create("other")
	print("{StrHolder.sameField(left, b: same)} {StrHolder.sameField(left, b: other)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true false
```

<!-- test: where-clauses.a-static-comparing-call-results-takes-the-call-sites-tables -->
`keep(a) == keep(b)` compares two call results typed at `T`.
```maxon
type Holder uses T where T implements Equatable
	var v as T

	static function create(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'create'

	static function keep(x T) returns T where T implements Copyable
		return x.clone()
	end 'keep'

	static function sameKept(a T, b T) returns bool where T implements Copyable
		return keep(a) == keep(b)
	end 'sameKept'
end 'Holder'

typealias StrHolder = Holder with String

function main() returns ExitCode
	print("{StrHolder.sameKept("kept {40 + 2} value long enough for a heap record", b: "kept {40 + 2} value long enough for a heap record")} {StrHolder.sameKept("a", b: "b")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true false
```

<!-- test: where-clauses.a-static-ordering-element-reads-takes-the-call-sites-tables -->
`a < b` orders two elements read out of an array of `T`, under a `Comparable` whose order is the reverse of the integers' own.
```maxon
typealias Integer = int(i64.min to i64.max)

type Rev implements Comparable, Equatable
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	function compare(other Self) returns Ordering
		if self.n > other.n 'gt'
			return Ordering.lessThan
		end 'gt'
		if self.n < other.n 'lt'
			return Ordering.greaterThan
		end 'lt'
		return Ordering.equalTo
	end 'compare'

	function equals(other Self) returns bool
		return self.n == other.n
	end 'equals'
end 'Rev'

type Holder uses T where T implements Comparable
	export typealias Items = Array with T
	var v as T

	static function firstBelowSecond(items Items) returns bool
		let a = try items.get(0) otherwise return false
		let b = try items.get(1) otherwise return false
		return a < b
	end 'firstBelowSecond'
end 'Holder'

typealias IntHolder = Holder with Integer

typealias RevHolder = Holder with Rev

typealias IntArray = Array with Integer

typealias RevArray = Array with Rev

function main() returns ExitCode
	var rising = IntArray.create(0)
	rising.push(1)
	rising.push(2)
	var reversed = RevArray.create(0)
	reversed.push(Rev.create(1))
	reversed.push(Rev.create(2))
	print("{IntHolder.firstBelowSecond(rising)} {RevHolder.firstBelowSecond(reversed)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true false
```

### A static takes its tables when it dispatches

<!-- test: where-clauses.a-static-takes-the-call-sites-tables-when-it-dispatches -->
`pick(a, b)` dispatches through `Comparable` and `bump(n)` dispatches through nothing. Each call is checked against what its own function needs.
```maxon
typealias Integer = int(i64.min to i64.max)

type Pair uses T where T implements Comparable
	var v as T

	static function pick(a T, b T) returns bool
		return a < b
	end 'pick'

	static function bump(n Integer) returns Integer
		return try n + 1 otherwise panic("out of range")
	end 'bump'
end 'Pair'

typealias IntPair = Pair with Integer

typealias StrPair = Pair with String

function main() returns ExitCode
	print("{IntPair.pick(1, b: 2)} {StrPair.pick("b", b: "a")} {IntPair.bump(4)} {StrPair.bump(5)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true false 5 6
```

### A generic nothing instantiates may still dispatch in its statics

<!-- test: where-clauses.a-static-dispatching-in-a-generic-nothing-instantiates-compiles -->
No instantiation of `Holder` exists, so nothing calls `below` or `hashBoth`; both reserve the tables a call would hand them and the program compiles.
```maxon
public type Holder uses T where T implements Comparable
	var v as T

	static function below(a T, b T) returns bool
		return a < b
	end 'below'

	static function hashBoth(a T) returns bool
		return a.compare(a) == 0
	end 'hashBoth'
end 'Holder'

function main() returns ExitCode
	print("declared\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
declared
```

### A static that does not return `Self` calls a method that reads the type's size through an unconstrained edge

<!-- test: where-clauses.a-static-calls-a-method-that-reads-its-layout-through-a-blind-edge -->
```maxon
typealias Val = int(i64.min to i64.max)

type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create(items Items) returns Self where T implements Copyable
		return Self{items: items.clone()}
	end 'create'

	function copyCount() returns Val where T implements Copyable
		let local = items.clone()
		let c = local.slice(0, endIndex: local.count())
		return c.count()
	end 'copyCount'

	static function countOf(held Self) returns Val where T implements Copyable
		return held.copyCount()
	end 'countOf'
end 'Box'

typealias ValBox = Box with Val

typealias ValArray = Array with Val

function main() returns ExitCode
	var items = ValArray.create(0)
	items.push(4)
	print("{ValBox.countOf(ValBox.create(items))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

### A static that does not return `Self` calls a method that forwards to one that reads the type's size

<!-- test: where-clauses.a-static-calls-a-method-that-forwards-to-a-layout-reader -->
```maxon
typealias Val = int(i64.min to i64.max)

type Box uses T
	export typealias Items = Array with T
	var items as Items

	static function create(items Items) returns Self where T implements Copyable
		return Self{items: items.clone()}
	end 'create'

	function copyCount() returns Val where T implements Copyable
		let local = items.clone()
		let c = local.slice(0, endIndex: local.count())
		return c.count()
	end 'copyCount'

	function viaSibling() returns Val where T implements Copyable
		return self.copyCount()
	end 'viaSibling'

	static function countOf(held Self) returns Val where T implements Copyable
		return held.viaSibling()
	end 'countOf'
end 'Box'

typealias ValBox = Box with Val

typealias ValArray = Array with Val

function main() returns ExitCode
	var items = ValArray.create(0)
	items.push(4)
	print("{ValBox.countOf(ValBox.create(items))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

### A static's local named like a field compares as its own type

<!-- test: where-clauses.a-static-local-named-like-a-field-compares-as-its-own-type -->
```maxon
typealias Val = int(i64.min to i64.max)

type Holder uses T where T implements Hashable and Equatable
	export typealias Items = Array with T
	var items as Items

	static function create(items Items) returns Self where T implements Copyable
		return Self{items: items.clone()}
	end 'create'

	static function same(a Val, b Val) returns bool
		let items = a
		let other = b
		return items == other
	end 'same'
end 'Holder'

typealias H = Holder with Val

function main() returns ExitCode
	print("{H.same(3, b: 3)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
```

### An interface extension's method over a constrained conformer

An extension method is checked for the one conformer it is called on, so it dispatches through that conformer's constraints
exactly as the conformer's own methods do. The library's `extension Iterator` and its `advanceBy` is the reaching method.

<!-- test: where-clauses.interface-extension-over-a-constrained-conformer -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Step = int(0 to u64.max)

type Ticks uses T where T implements Hashable and Equatable
	export typealias Items = Array with T
	var items as Items
	var at = 0 as Count

	static function create(items Items) returns Self throws IterationError where T implements Copyable
		if items.count() == 0 'empty'
			throw IterationError.exhausted
		end 'empty'
		return Self{items: items.clone()}
	end 'create'

	function current() returns T where T implements Copyable
		return try items.get(at).clone() otherwise panic("Ticks.current: the positioning invariant holds")
	end 'current'

	function advance(mutates self) throws IterationError
		at = try at + 1 otherwise panic("out of range")
		if at >= items.count() 'done'
			throw IterationError.exhausted
		end 'done'
	end 'advance'
end 'Ticks'

extension Ticks
	function skip(mutates self, n Step) throws IterationError
		var i = 0 as Step
		while i < n 'loop'
			try self.advance()
			i = i + 1
		end 'loop'
	end 'skip'
end 'Ticks'

typealias IntArray = Array with Integer

typealias IntTicks = Ticks with Integer

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(5)
	a.push(6)
	a.push(7)
	var t = try IntTicks.create(a) otherwise panic("non-empty")
	try t.skip(2) otherwise panic("three elements")
	return try t.current() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

### A constraint interface named through its directory

<!-- test: a-where-constraint-names-an-interface-through-its-directory -->
`Box`'s parameter is constrained by `sub.Digest`, the interface `sub/` declares, and the body dispatches
the requirement through that constraint (21 × 2).
```maxon
// --- file: sub/digest.maxon
export interface Digest
	function digest() returns ExitCode
end 'Digest'

// --- file: main.maxon
type Point implements sub.Digest
	let x as ExitCode

	static function create(x ExitCode) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns ExitCode
		return try self.x * 2 otherwise panic("out of range")
	end 'digest'
end 'Point'

type Box uses T where T implements sub.Digest
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function itemDigest() returns ExitCode
		return self.item.digest()
	end 'itemDigest'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let b = PointBox.create(Point.create(21))
	return b.itemDigest()
end 'main'
```
```exitcode
42
```

### A static that hands on nothing of its type's parameters needs no instance

<!-- test: where-clauses.a-static-calling-a-concrete-witness-method-is-not-a-carrier -->
`Box.probe` calls `contains` on an `Array with Integer`, whose equality is the one for `Integer`. None of `Box`'s own type parameters is handed on, so a call through the bare name from `main` has nothing to supply and nothing is asked of it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Integers = Array with Integer

type Box uses T where T implements Hashable and Equatable
	var v as T

	static function create(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'create'

	static function probe() returns bool
		var xs = Integers.create(0)
		xs.push(1)
		xs.push(2)
		return xs.contains(2)
	end 'probe'
end 'Box'

function main() returns ExitCode
	print("{Box.probe()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
```

<!-- test: where-clauses.a-static-creating-a-closure-that-reads-nothing-is-not-a-carrier -->
```maxon
type Box uses T where T implements Hashable and Equatable
	var v as T

	static function create(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'create'

	static function bump(n Count) returns Count
		let f = function(x Count) gives try x + 1 otherwise panic("out of range")
		return f(n)
	end 'bump'
end 'Box'

function main() returns ExitCode
	print("{Box.bump(1)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: where-clauses.a-static-with-conditional-witnesses-that-carries-nothing-is-spawned -->
```maxon
type Holder uses T where T implements Hashable and Equatable
	var v as T

	static function create(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'create'

	static function plain(n Count) returns Count
		sleep(1)
		return try n + 1 otherwise panic("out of range")
	end 'plain'
end 'Holder'

function main() returns ExitCode
	let p = async Holder.plain(1)
	let v = await p
	print("{v}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: where-clauses.a-static-reading-its-types-parameter-is-spawned-through-the-instance-alias -->
A static that reads `sizeof(T)` is spawned through the alias that names its instance, so the call knows `T` and the spawned function reads it: the result is the argument plus the size of a `String`.
```maxon
type Holder uses T where T implements Hashable and Equatable
	var v as T

	static function create(consumes v T) returns Self
		return Self{v: v}
	end 'create'

	static function width(n Count) returns Count
		sleep(1)
		return try n + sizeof(T) otherwise panic("out of range")
	end 'width'
end 'Holder'

typealias StrHolder = Holder with String

function main() returns ExitCode
	let p = async StrHolder.width(1)
	let v = await p
	print("{v}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9
```

<!-- test: where-clauses.a-spawned-function-looks-up-a-signed-enum-key-in-a-shared-map-body -->
A function spawned onto a green thread runs the shared `Map` body over an opaque key. A key from a signed narrow enum is
stored at its one-byte stride and read back sign-extended inside that body, so the lookup `map.get(Signal.minus)` finds
the key the spawned function inserted, exactly as the same lookup over a word key does.
```maxon
typealias Integer = int(i64.min to i64.max)

enum Signal
	minus = -1
	zero = 0
	plus = 1
end 'Signal'

typealias WordMap = Map with (Integer, Count)

typealias SignalMap = Map with (Signal, Count)

function wordLookup(n Count) returns Count
	sleep(1)
	var map = WordMap.create()
	map.upsert(7, value: 3)
	map.upsert(9, value: 4)
	let found = try map.get(9) otherwise return 0
	return try n + found otherwise panic("out of range")
end 'wordLookup'

function signalLookup(n Count) returns Count
	sleep(1)
	var map = SignalMap.create()
	map.upsert(Signal.minus, value: 3)
	map.upsert(Signal.plus, value: 4)
	let found = try map.get(Signal.minus) otherwise return 0
	return try n + found otherwise panic("out of range")
end 'signalLookup'

function main() returns ExitCode
	let wordPromise = async wordLookup(10)
	let signalPromise = async signalLookup(20)
	print("{await wordPromise} {await signalPromise}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
14 23
```

<!-- test: where-clauses.error.a-spawned-method-reading-an-opaque-arrays-elements-has-no-receiver -->
A method of a generic type that reads an element of an `Array with T` takes the instance as its receiver, and a spawn
carries no receiver: the refusal is the one every method spawn gets, and reading an opaque element makes no method
spawnable that was not.
```maxon
enum Signal
	minus = -1
	zero = 0
	plus = 1
end 'Signal'

type Holder uses T where T implements Copyable
	typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function add(mutates self, consumes value T)
		items.push(value)
	end 'add'

	function head() returns Count
		sleep(1)
		let first = try items.get(0) otherwise panic("Holder.head: empty")
		var copy = Items.create(0)
		copy.push(first.clone())
		return copy.count()
	end 'head'
end 'Holder'

typealias SignalHolder = Holder with Signal

function main() returns ExitCode
	var holder = SignalHolder.create()
	holder.add(Signal.minus)
	let promise = async holder.head()
	print("{await promise}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:34:22: `async holder.…` spawns a method on a VALUE, and a spawn has no receiver: it starts a linked function by address on the argument words it is handed, and nothing carries a receiver or its ownership across the green-thread boundary. Spawn a free function or a `Type.staticMethod(…)` that takes the value as an argument
```

<!-- test: where-clauses.a-static-with-conditional-witnesses-called-in-a-closure-passed-to-map -->
```maxon
type Holder uses T where T implements Hashable and Equatable
	var v as T

	static function create(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'create'

	static function width(n Count) returns Count
		return try n + sizeof(T) otherwise panic("out of range")
	end 'width'
end 'Holder'

typealias Small = int(0 to 100)

typealias SmallHolder = Holder with Small

function main() returns ExitCode
	let xs = [1, 2]
	let ys = xs.map(function(n) gives try SmallHolder.width(try n as Count otherwise panic("out of range")) as FullRangeInt otherwise panic("out of range"))
	print("{try ys.get(0) otherwise 0} {try ys.get(1) otherwise 0}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9 10
```

<!-- test: where-clauses.a-static-reading-a-witness-called-in-a-closure-passed-to-map -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Holder uses T where T implements Equatable
	var v as T

	static function create(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'create'

	static function agree(a T, b T) returns Integer
		return 1 if a == b else 0
	end 'agree'
end 'Holder'

typealias IntHolder = Holder with Integer

function main() returns ExitCode
	let xs = [1, 2]
	let ys = xs.map(function(n) gives IntHolder.agree(n, b: 1))
	print("{try ys.get(0) otherwise 0} {try ys.get(1) otherwise 0}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 0
```

### A static of sixty-two parameters takes every argument, whether or not it reads its type's parameter

<!-- test: where-clauses.a-static-at-the-argument-ceiling-with-conditional-witnesses-is-not-a-carrier -->
A static of sixty-two parameters that reads nothing of `T` takes every argument, and the sum adds them.
```maxon
type Holder uses T where T implements Hashable and Equatable
	var v as T

	static function sum(p0 Count, p1 Count, p2 Count, p3 Count, p4 Count, p5 Count, p6 Count, p7 Count, p8 Count, p9 Count, p10 Count, p11 Count, p12 Count, p13 Count, p14 Count, p15 Count, p16 Count, p17 Count, p18 Count, p19 Count, p20 Count, p21 Count, p22 Count, p23 Count, p24 Count, p25 Count, p26 Count, p27 Count, p28 Count, p29 Count, p30 Count, p31 Count, p32 Count, p33 Count, p34 Count, p35 Count, p36 Count, p37 Count, p38 Count, p39 Count, p40 Count, p41 Count, p42 Count, p43 Count, p44 Count, p45 Count, p46 Count, p47 Count, p48 Count, p49 Count, p50 Count, p51 Count, p52 Count, p53 Count, p54 Count, p55 Count, p56 Count, p57 Count, p58 Count, p59 Count, p60 Count, p61 Count) returns Count
		return try p0 + p1 + p2 + p3 + p4 + p5 + p6 + p7 + p8 + p9 + p10 + p11 + p12 + p13 + p14 + p15 + p16 + p17 + p18 + p19 + p20 + p21 + p22 + p23 + p24 + p25 + p26 + p27 + p28 + p29 + p30 + p31 + p32 + p33 + p34 + p35 + p36 + p37 + p38 + p39 + p40 + p41 + p42 + p43 + p44 + p45 + p46 + p47 + p48 + p49 + p50 + p51 + p52 + p53 + p54 + p55 + p56 + p57 + p58 + p59 + p60 + p61 otherwise panic("out of range")
	end 'sum'
end 'Holder'

typealias Small = int(0 to 100)

typealias IntHolder = Holder with Small

function main() returns ExitCode
	print("{IntHolder.sum(1, p1: 2, p2: 3, p3: 4, p4: 5, p5: 6, p6: 7, p7: 8, p8: 9, p9: 10, p10: 11, p11: 12, p12: 13, p13: 14, p14: 15, p15: 16, p16: 17, p17: 18, p18: 19, p19: 20, p20: 21, p21: 22, p22: 23, p23: 24, p24: 25, p25: 26, p26: 27, p27: 28, p28: 29, p29: 30, p30: 31, p31: 32, p32: 33, p33: 34, p34: 35, p35: 36, p36: 37, p37: 38, p38: 39, p39: 40, p40: 41, p41: 42, p42: 43, p43: 44, p44: 45, p45: 46, p46: 47, p47: 48, p48: 49, p49: 50, p50: 51, p51: 52, p52: 53, p53: 54, p54: 55, p55: 56, p56: 57, p57: 58, p58: 59, p59: 60, p60: 61, p61: 62)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1953
```

<!-- test: where-clauses.a-witness-only-static-called-through-self-from-an-instance-method -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Holder uses T where T implements Hashable and Equatable
	var v as T

	static function make(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'make'

	static function hashOf(v T) returns HashValue
		return v.hash()
	end 'hashOf'

	function viaSelf(x T) returns HashValue
		return Self.hashOf(x)
	end 'viaSelf'
end 'Holder'

typealias H = Holder with Integer

function main() returns ExitCode
	let value = 41 as Integer
	let h = H.make(value)
	print("{h.viaSelf(value) == value.hash()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
```

<!-- test: where-clauses.a-call-missing-its-descriptor-and-its-tables-is-refused-once -->
`main` names the bare `Holder`, so the call has no instance to take the type's size from or the `where` constraints from. It is one refusal, at the call.
```maxon
type Holder uses T where T implements Hashable and Equatable
	var v as T

	static function make(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'make'

	static function width(n Count) returns Count
		return try n + sizeof(T) otherwise panic("out of range")
	end 'width'
end 'Holder'

function main() returns ExitCode
	print("{Holder.width(1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3162: <fragment>:15:17: 'Holder' is named without type arguments and nothing binds its parameter 'T', so 'Holder.width' has no layout descriptor to be handed: the base has none, and neither does this function. Name the instance with a typealias, giving each of its parameters a type argument
```

<!-- test: where-clauses.a-static-at-the-argument-ceiling-that-reads-its-types-parameter-takes-every-argument -->
The same sixty-two parameters, but the static reads `sizeof(T)` as well: every argument arrives and the sum adds the size of `T`.
```maxon
type Holder uses T where T implements Hashable and Equatable
	var v as T

	static function sum(p0 Count, p1 Count, p2 Count, p3 Count, p4 Count, p5 Count, p6 Count, p7 Count, p8 Count, p9 Count, p10 Count, p11 Count, p12 Count, p13 Count, p14 Count, p15 Count, p16 Count, p17 Count, p18 Count, p19 Count, p20 Count, p21 Count, p22 Count, p23 Count, p24 Count, p25 Count, p26 Count, p27 Count, p28 Count, p29 Count, p30 Count, p31 Count, p32 Count, p33 Count, p34 Count, p35 Count, p36 Count, p37 Count, p38 Count, p39 Count, p40 Count, p41 Count, p42 Count, p43 Count, p44 Count, p45 Count, p46 Count, p47 Count, p48 Count, p49 Count, p50 Count, p51 Count, p52 Count, p53 Count, p54 Count, p55 Count, p56 Count, p57 Count, p58 Count, p59 Count, p60 Count, p61 Count) returns Count
		return try sizeof(T) + p0 + p1 + p2 + p3 + p4 + p5 + p6 + p7 + p8 + p9 + p10 + p11 + p12 + p13 + p14 + p15 + p16 + p17 + p18 + p19 + p20 + p21 + p22 + p23 + p24 + p25 + p26 + p27 + p28 + p29 + p30 + p31 + p32 + p33 + p34 + p35 + p36 + p37 + p38 + p39 + p40 + p41 + p42 + p43 + p44 + p45 + p46 + p47 + p48 + p49 + p50 + p51 + p52 + p53 + p54 + p55 + p56 + p57 + p58 + p59 + p60 + p61 otherwise panic("out of range")
	end 'sum'
end 'Holder'

typealias Small = int(0 to 100)

typealias IntHolder = Holder with Small

function main() returns ExitCode
	print("{IntHolder.sum(1, p1: 2, p2: 3, p3: 4, p4: 5, p5: 6, p6: 7, p7: 8, p8: 9, p9: 10, p10: 11, p11: 12, p12: 13, p13: 14, p14: 15, p15: 16, p16: 17, p17: 18, p18: 19, p19: 20, p20: 21, p21: 22, p22: 23, p23: 24, p24: 25, p25: 26, p26: 27, p27: 28, p28: 29, p29: 30, p30: 31, p31: 32, p32: 33, p33: 34, p34: 35, p35: 36, p36: 37, p37: 38, p38: 39, p39: 40, p40: 41, p41: 42, p42: 43, p43: 44, p44: 45, p45: 46, p46: 47, p47: 48, p48: 49, p49: 50, p50: 51, p51: 52, p52: 53, p53: 54, p54: 55, p55: 56, p56: 57, p57: 58, p58: 59, p59: 60, p60: 61, p61: 62)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1961
```

<!-- test: where-clauses.a-closure-written-for-a-descriptor-it-never-reads-leaves-its-static-a-non-carrier -->
The closure calls a sibling static of the generic type; the sibling reads nothing of the type's parameters, so a call through the bare name has nothing to supply.
```maxon
type Box uses T where T implements Hashable and Equatable
	var v as T

	static function make(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'make'

	static function plain() returns Count
		return 1
	end 'plain'

	static function viaClosure() returns Count
		let f = function() gives Self.plain()
		return f()
	end 'viaClosure'
end 'Box'

function main() returns ExitCode
	print("{Box.viaClosure()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: error.a-built-in-type-whose-built-in-method-a-conformance-may-not-use-is-told-to-be-wrapped -->
A built-in type that no extension can make implement the interface, since the built-in method that would meet its
requirement is checked where it is called (a service owner's `shutdown`), is told only to be wrapped in a type of the
program's own: an extension of it would be refused (E3016).
```maxon
service Quiet
	var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'
end 'Quiet'

interface Shuts
	function shutdown(consumes self)
end 'Shuts'

function go(consumes v X) uses X where X implements Shuts
	v.shutdown()
end 'go'

function main() returns ExitCode
	go(spawn Quiet.create())
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.a-built-in-type-whose-built-in-method-a-conformance-may-not-use-is-told-to-be-wrapped.maxon:19:2: 'Quiet.owner' is built in and implements no interface, so it cannot be Shuts for 'X'; wrap it in a type of your own that declares 'implements Shuts'
```

<!-- test: error.a-library-method-whose-where-a-conformance-does-not-give-is-met-by-declaring-that-where -->
A library method whose 'where' bounds the type's parameters meets a requirement of a conformance only where the
conformance's conditions give that 'where': the refusal names it, and never tells a program to change the library's method.
```maxon
typealias Digit = int(0 to 99)

interface Anys
	function awaitAny(mutates self) returns ElementIndex
end 'Anys'

extension Slots implements Anys
end 'Slots'

function first(mutates a X) uses X returns ElementIndex where X implements Anys
	return a.awaitAny()
end 'first'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/where-clauses/error.a-library-method-whose-where-a-conformance-does-not-give-is-met-by-declaring-that-where.maxon:8:11: 'Slots' says it implements Anys, but its method 'awaitAny' adds a 'where' on the type's parameters, so 'Slots' would implement Anys only for some instances: declare the conformance where T implements Awaitable
```

<!-- test: error.a-built-in-method-whose-bounds-a-conformance-does-not-give-is-met-by-declaring-them -->
A promise's cancel, whose row bounds the result and the error Droppable, meets a requirement of a conformance only where
the conformance's conditions give those bounds: the refusal names them.
```maxon
typealias Digit = int(0 to 99)

interface Stops
	function cancel(consumes self)
end 'Stops'

extension Promise implements Stops
end 'Promise'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/where-clauses/error.a-built-in-method-whose-bounds-a-conformance-does-not-give-is-met-by-declaring-them.maxon:8:11: 'Promise' says it implements Stops, but its method 'cancel' adds a 'where' on the type's parameters, so 'Promise' would implement Stops only for some instances: declare the conformance where T implements Droppable, E implements Droppable
```

<!-- test: error.an-array-of-owners-cleared-is-told-to-end-each-owner -->
The clear of an array of owners of services would drop them: the refusal says to take each owner out and end it, and then
end the empty array with `dropEmpty()`.
```maxon
typealias Digit = int(0 to 99)

service Quiet
	var id as Digit

	static function create() returns Self
		return Self{id: 1}
	end 'create'
end 'Quiet'

typealias Owners = Array with Quiet.owner

function main() returns ExitCode
	var owners = Owners.create(0)
	owners.push(spawn Quiet.create())
	owners.clear()
	owners.dropEmpty()
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.an-array-of-owners-cleared-is-told-to-end-each-owner.maxon:17:9: the type argument 'Quiet.owner' for 'Element' must be Droppable, but 'Quiet.owner' is the owner of a service, the one value that ends it: take each value out and end it, then end the empty collection with 'dropEmpty()'
```

<!-- test: error.a-holder-of-a-promise-of-a-linear-value-is-refused-where-it-declares-an-interface-that-extends-droppable -->
A type that holds a promise of a value only a destructor ends cannot be dropped, so it cannot say it implements an
interface that extends `Droppable`.
```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias P = Promise with Resp

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

interface Droppy extends Droppable
	function name() returns String
end 'Droppy'

type Hold2 implements Droppy
	var p as P

	static function make(consumes p P) returns Hold2
		return Hold2{p: p}
	end 'make'

	function name() returns String
		return "crew"
	end 'name'
end 'Hold2'

function lose(consumes v T) uses T where T implements Droppy
	print("lost {v.name()}\n")
end 'lose'

function main() returns ExitCode
	lose(Hold2.make(async make(1)))
	sleep(20)
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/where-clauses/error.a-holder-of-a-promise-of-a-linear-value-is-refused-where-it-declares-an-interface-that-extends-droppable.maxon:27:6: 'Hold2' cannot implement Droppy, which extends Droppable: 'Hold2' holds 'Promise with Resp' in its field 'p'; 'Promise with Resp' holds 'Resp' as its result; 'Resp' has a destructor; `await` the promise and end the value it gives
```

<!-- test: error.a-promise-does-not-meet-a-copyable-bound -->
A promise has exactly one owner that awaits it, so it is not `Copyable`.
```maxon
typealias Digit = int(0 to 99)

function num(code Digit) returns Digit
	print("ran {code}\n")
	return code
end 'num'

function lose(consumes v T) uses T where T implements Copyable
	print("lost\n")
end 'lose'

function main() returns ExitCode
	lose(async num(1))
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.a-promise-does-not-meet-a-copyable-bound.maxon:14:2: the type argument 'Promise with Digit' for 'T' must be Copyable, but 'Promise with Digit' owns a coroutine, which exactly one owner awaits: 'await' the promise, and copy or drop a value that holds its result
```

<!-- test: error.a-type-whose-parameter-is-bound-droppable-is-not-given-a-promise-of-a-linear-value -->
The bound is checked wherever the type is used: in a field, in a parameter and in an alias, each given a promise of a
value with a destructor.
```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias P = Promise with Resp

type Box uses T where T implements Droppable
	var v as T

	static function of(consumes v T) returns Self
		return Self{v: v}
	end 'of'

	function set(mutates self, consumes w T)
		self.v = w
	end 'set'
end 'Box'

type Outer
	var b as Box with P
end 'Outer'

typealias BP = Box with Promise with Resp

function f(consumes b Box with P)
end 'f'

function main() returns ExitCode
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.a-type-whose-parameter-is-bound-droppable-is-not-given-a-promise-of-a-linear-value.maxon:31:11: the type argument 'Promise with Resp' for 'T' must be Droppable, but 'Promise with Resp' holds 'Resp' as its result; 'Resp' has a destructor: `await` the promise and end the value it gives
error E3017: specs/where-clauses/error.a-type-whose-parameter-is-bound-droppable-is-not-given-a-promise-of-a-linear-value.maxon:34:11: the type argument 'Promise with Resp' for 'T' must be Droppable, but 'Promise with Resp' holds 'Resp' as its result; 'Resp' has a destructor: `await` the promise and end the value it gives
error E3017: specs/where-clauses/error.a-type-whose-parameter-is-bound-droppable-is-not-given-a-promise-of-a-linear-value.maxon:36:23: the type argument 'Promise with Resp' for 'T' must be Droppable, but 'Promise with Resp' holds 'Resp' as its result; 'Resp' has a destructor: `await` the promise and end the value it gives
```

<!-- test: error.an-arrays-clear-meets-no-requirement-of-an-interface-unless-the-conformance-says-the-elements-are-droppable -->
`clear` drops the elements, so it needs `Element implements Droppable`, which a conformance that does not say so does
not give.
```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias P = Promise with Resp

typealias Ps = Array with P

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

interface Clears
	function clear(mutates self)
end 'Clears'

extension Array implements Clears
end 'Array'

function wipe(mutates a X) uses X where X implements Clears
	a.clear()
end 'wipe'

function main() returns ExitCode
	var ps = Ps.create(0)
	ps.push(async make(1))
	sleep(5)
	wipe(ps)
	ps.dropEmpty()
	var rs = Array.create(0) as Array with Resp
	rs.push(make(2))
	wipe(rs)
	rs.dropEmpty()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/where-clauses/error.an-arrays-clear-meets-no-requirement-of-an-interface-unless-the-conformance-says-the-elements-are-droppable.maxon:29:11: 'Array' says it implements Clears, but its method 'clear' adds a 'where' on the type's parameters, so 'Array' would implement Clears only for some instances: declare the conformance where Element implements Droppable
```

<!-- test: error.a-slots-put-meets-no-requirement-of-an-interface-unless-the-conformance-says-the-element-is-droppable -->
`put` drops what a full slot refuses, so it needs the element droppable, which the conformance does not say.
```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias P = Promise with Resp

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

interface Puts uses T
	function put(mutates self, at ElementIndex, consumes value T) throws SlotError
end 'Puts'

extension Slots implements Puts with T
end 'Slots'

function fill(mutates s X, consumes v P) uses X where X implements Puts with P
	try s.put(0, value: v) otherwise ignore
end 'fill'

function main() returns ExitCode
	var s = Slots.create(1) as Slots with P
	fill(s, v: async make(1))
	fill(s, v: async make(2))
	sleep(5)
	(await (try s.take(0) otherwise panic("x"))).fin()
	s.dropEmpty()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/where-clauses/error.a-slots-put-meets-no-requirement-of-an-interface-unless-the-conformance-says-the-element-is-droppable.maxon:27:11: 'Slots' says it implements Puts, but its method 'put' adds a 'where' on the type's parameters, so 'Slots' would implement Puts only for some instances: declare the conformance where T implements Droppable
```

<!-- test: error.a-promise-is-refused-where-it-declares-an-interface-that-extends-droppable -->
A program's extension of `Promise` cannot make it `Droppable` through an interface: a promise owns a coroutine that one
owner awaits.
```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

interface Droppy extends Droppable
end 'Droppy'

extension Promise implements Droppy
end 'Promise'

function lose(consumes v T) uses T where T implements Droppy
	print("lost\n")
end 'lose'

function main() returns ExitCode
	lose(async make(1))
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/where-clauses/error.a-promise-is-refused-where-it-declares-an-interface-that-extends-droppable.maxon:24:11: 'Promise with (T, E)' cannot implement Droppy, which extends Droppable: 'Promise with (T, E)' owns a coroutine, which exactly one owner awaits; 'await' the promise, and copy or drop a value that holds its result
```

<!-- test: error.a-type-whose-header-declares-a-droppable-interface-is-not-droppable-at-an-owner -->
The conformance is declared in the header of `Box`, under the condition that its element is `Droppable`, and an owner is
not.
```maxon
typealias Digit = int(0 to 99)

service Quiet implements Ends
	var id as Digit

	static function create() returns Self
		print("made owner\n")
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

interface Droppy extends Droppable
end 'Droppy'

type Box uses T implements Droppy where T implements Droppable
	var v as T

	static function of(consumes w T) returns Self
		return Self{v: w}
	end 'of'
end 'Box'

function lose(consumes v T) uses T where T implements Droppy
	print("lost\n")
end 'lose'

function main() returns ExitCode
	lose(Box.of(spawn Quiet.create()))
	sleep(5)
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.a-type-whose-header-declares-a-droppable-interface-is-not-droppable-at-an-owner.maxon:37:11: the type argument 'Quiet.owner' for 'T' must be Droppable, but 'Quiet.owner' is the owner of a service, the one value that ends it: take a handle of the service with '.handle' of the owner, which a handle sends to as the owner does
```

<!-- test: error.a-conformance-of-promise-under-droppable-conditions-does-not-hold-at-a-promise-of-a-value-with-a-destructor -->
The extension says a promise implements an interface that extends `Droppable` where its result and error are
`Droppable`, and a `Resp` is not.
```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

interface Droppy extends Droppable
end 'Droppy'

function lose(consumes v T) uses T where T implements Droppy
	print("lost\n")
end 'lose'

extension Promise implements Droppy where T implements Droppable, E implements Droppable
end 'Promise'

function main() returns ExitCode
	let p = async make(1)
	sleep(5)
	lose(p)
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.a-conformance-of-promise-under-droppable-conditions-does-not-hold-at-a-promise-of-a-value-with-a-destructor.maxon:34:2: the type argument 'Promise with Resp' for 'T' must be Droppable, which Droppy extends, but 'Promise with Resp' holds 'Resp' as its result; 'Resp' has a destructor: `await` the promise and end the value it gives
```

<!-- test: error.a-conditional-conformance-does-not-make-a-box-of-a-promise-of-a-linear-value-droppable -->
A box under the condition that its element is `Droppable` holds a promise whose value only a destructor ends.
```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

interface Droppy extends Droppable
end 'Droppy'

function lose(consumes v T) uses T where T implements Droppy
	print("lost\n")
end 'lose'

type Box uses T
	var v as T

	static function of(consumes w T) returns Self
		return Self{v: w}
	end 'of'
end 'Box'

extension Box implements Droppy where T implements Droppable
end 'Box'

function main() returns ExitCode
	let p = async make(1)
	sleep(5)
	lose(Box.of(p))
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.a-conditional-conformance-does-not-make-a-box-of-a-promise-of-a-linear-value-droppable.maxon:42:2: the type argument 'Box with (Promise with Resp)' for 'T' must be Droppable, which Droppy extends, but 'Box with (Promise with Resp)' holds 'Promise with Resp' in its field 'v'; 'Promise with Resp' holds 'Resp' as its result; 'Resp' has a destructor: `await` the promise and end the value it gives
```

<!-- test: error.a-conformance-that-adds-a-condition-is-refused-at-an-instance-that-does-not-meet-it -->
The extension says a promise is `Nameable` only where its result is `Equatable`, and the call has a promise of a type
that is not.
```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

interface Nameable
	function name() returns String
end 'Nameable'

extension Promise implements Nameable where T implements Equatable
	function name() returns String
		return "p"
	end 'name'
end 'Promise'

function nm(v X) uses X where X implements Nameable
	print("{v.name()}\n")
end 'nm'

function main() returns ExitCode
	let p = async make(1)
	nm(p)
	(await p).fin()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.a-conformance-that-adds-a-condition-is-refused-at-an-instance-that-does-not-meet-it.maxon:37:2: 'Promise with Resp' must be Nameable for 'X', but the extension that says 'Promise' implements Nameable says it only where its type arguments meet its 'where', and those of 'Promise with Resp' do not: give it type arguments that do, or wrap it in a type of your own that implements Nameable
```

<!-- test: error.an-interface-that-extends-the-one-a-cancel-request-would-meet-is-refused-too -->
The request to cancel is the library's, and an interface that inherits the requirement meets no more of it than the
interface that declares it.
```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

interface Rc
	function requestCancel()
end 'Rc'

interface Rc2 extends Rc
end 'Rc2'

extension Promise implements Rc2
end 'Promise'

function go(p X) uses X where X implements Rc2
	p.requestCancel()
end 'go'

function main() returns ExitCode
	let p = async make(1)
	go(p)
	(await p).fin()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3185: specs/where-clauses/error.an-interface-that-extends-the-one-a-cancel-request-would-meet-is-refused-too.maxon:28:11: '.requestCancel()' read from outside the library tiers: a coroutine is asked to end early while its promise is kept only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — await the promise and end the value it gives
```

<!-- test: error.a-conformance-under-another-condition-does-not-give-the-bound-of-an-arrays-clear -->
The conformance says the elements are `Equatable`, which does not give the `Droppable` that `clear` needs.
```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

extension Resp implements Equatable
	function equals(other Self) returns bool
		return self.code == other.code
	end 'equals'
end 'Resp'

interface Clears
	function clear(mutates self)
end 'Clears'

extension Array implements Clears where Element implements Equatable
end 'Array'

function wipe(mutates v X) uses X where X implements Clears
	v.clear()
end 'wipe'

function main() returns ExitCode
	var rs = Array.create(0) as Array with Resp
	rs.push(make(1))
	wipe(rs)
	rs.dropEmpty()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/where-clauses/error.a-conformance-under-another-condition-does-not-give-the-bound-of-an-arrays-clear.maxon:31:11: 'Array' says it implements Clears where Element implements Equatable, but its method 'clear' needs where Element implements Droppable, which those do not give: declare the conformance with that 'where'
```

<!-- test: error.a-conformance-of-promise-that-bounds-the-result-alone-does-not-give-the-bound-of-its-cancel -->
A promise's cancel needs the result and the error `Droppable`, and the conformance bounds the result only.
```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Back implements Error
	refused(r Resp)
end 'Back'

function failing(code Digit) returns Digit throws Back
	throw Back.refused(Resp.create(code))
end 'failing'

interface Stops
	function cancel(consumes self)
end 'Stops'

extension Promise implements Stops where T implements Droppable
end 'Promise'

function stop(consumes p X) uses X where X implements Stops
	p.cancel()
end 'stop'

function main() returns ExitCode
	let p = async failing(1)
	stop(p)
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/where-clauses/error.a-conformance-of-promise-that-bounds-the-result-alone-does-not-give-the-bound-of-its-cancel.maxon:28:11: 'Promise' says it implements Stops where T implements Droppable, but its method 'cancel' needs where T implements Droppable, E implements Droppable, which those do not give: declare the conformance with that 'where'
```

<!-- test: error.an-interface-that-extends-one-that-extends-droppable-is-not-met-by-a-box-with-a-destructor -->
The conformance is to a sub-interface of the one that extends `Droppable`, so a box that has a destructor does not meet
it at a bound.
```maxon
typealias Digit = int(0 to 99)

interface Droppy extends Droppable
end 'Droppy'

interface Sub extends Droppy
end 'Sub'

type Tag implements Sub
	var n as Digit

	static function of(n Digit) returns Self
		return Self{n: n}
	end 'of'
end 'Tag'

type Box uses V
	var v as V

	static function of(consumes v V) returns Self
		return Self{v: v}
	end 'of'

	function fin(destructs self)
		print("box fin\n")
	end 'fin'
end 'Box'

extension Box implements Sub where V implements Sub
end 'Box'

function keep(consumes v T) uses T where T implements Droppy
	print("dropping\n")
end 'keep'

function main() returns ExitCode
	keep(Box.of(Tag.of(1)))
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.an-interface-that-extends-one-that-extends-droppable-is-not-met-by-a-box-with-a-destructor.maxon:38:2: the type argument 'Box with Tag' for 'T' must be Droppable, which Droppy extends, but 'Box with Tag' has a destructor: a 'Box with Tag' is ended only by calling one of its destructors; remove them if its values may be copied and dropped
```

<!-- test: error.a-conformance-under-another-condition-does-not-give-the-bound-of-an-arrays-set -->
The conformance says the elements are `Hashable`, which does not give the `Droppable` that `set` needs.
```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

extension Resp implements Hashable
	function hash() returns HashValue
		return self.code as HashValue
	end 'hash'
end 'Resp'

interface Sets uses Item
	function set(mutates self, index ElementIndex, consumes value Item) throws ArrayError
end 'Sets'

extension Array implements Sets with Element where Element implements Hashable
end 'Array'

function put(mutates v X, consumes r Resp) uses X where X implements Sets with Resp
	try v.set(0, value: r) otherwise panic("set")
end 'put'

function main() returns ExitCode
	var rs = Array.create(0) as Array with Resp
	rs.push(make(1))
	put(rs, r: make(2))
	for r in rs.drain() 'd'
		r.fin()
	end 'd'
	rs.dropEmpty()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/where-clauses/error.a-conformance-under-another-condition-does-not-give-the-bound-of-an-arrays-set.maxon:31:11: 'Array' says it implements Sets where Element implements Hashable, but its method 'set' needs where Element implements Droppable, which those do not give: declare the conformance with that 'where'
```

<!-- test: error.a-method-added-where-a-promise-is-droppable-is-not-found-at-a-promise-of-a-linear-value -->
The refusal says the method exists only as a conditional extension, and names the bound the instance does not meet.
```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

extension Promise where T implements Droppable, E implements Droppable
	function stopIt(consumes self)
		self.cancel()
	end 'stopIt'
end 'Promise'

function main() returns ExitCode
	let p = async make(1)
	p.stopIt()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E4006: specs/where-clauses/error.a-method-added-where-a-promise-is-droppable-is-not-found-at-a-promise-of-a-linear-value.maxon:29:4: Type 'Promise' has no field named 'stopIt' ('stopIt' is available as a conditional extension where T implements Droppable, E implements Droppable, but 'Resp' does not implement 'Droppable')
```

<!-- test: error.a-conformance-to-a-copyable-interface-does-not-bind-a-box-declared-noncopyable -->
The box is declared `is noncopyable`, so it does not meet the `Copyable` bound that its interface extends, whatever its
element does.
```maxon
typealias Digit = int(0 to 99)

function num(code Digit) returns Digit
	print("ran {code}\n")
	return code
end 'num'

interface Twin extends Copyable
	function num() returns Digit
end 'Twin'

type Tag implements Twin
	var n as Digit

	static function of(n Digit) returns Self
		return Self{n: n}
	end 'of'

	function num() returns Digit
		return self.n
	end 'num'
end 'Tag'

type Box is noncopyable uses V
	var v as V

	static function of(consumes v V) returns Self
		return Self{v: v}
	end 'of'
end 'Box'

extension Box implements Twin where V implements Twin
	function num() returns Digit
		return self.v.num()
	end 'num'
end 'Box'

function twice(v T) uses T where T implements Twin
	let a = v.clone()
	let b = v.clone()
	print("cloned {a.num()} {b.num()}\n")
end 'twice'

function main() returns ExitCode
	let b = Box.of(Tag.of(1))
	twice(b)
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.a-conformance-to-a-copyable-interface-does-not-bind-a-box-declared-noncopyable.maxon:47:2: the type argument 'Box with Tag' for 'T' must be Copyable, which Twin extends, but 'Box with Tag' is declared 'is noncopyable': remove 'is noncopyable' from 'Box with Tag' if its values can be copied
```

<!-- test: error.a-noncopyable-box-is-not-put-in-an-interface-value-that-extends-copyable -->
A value of the box in an interface value that is `Copyable` would be copied by `clone`, which the box does not allow.
```maxon
typealias Digit = int(0 to 99)

function num(code Digit) returns Digit
	print("ran {code}\n")
	return code
end 'num'

interface Twin extends Copyable
	function num() returns Digit
end 'Twin'

type Tag implements Twin
	var n as Digit

	static function of(n Digit) returns Self
		return Self{n: n}
	end 'of'

	function num() returns Digit
		return self.n
	end 'num'
end 'Tag'

type Box is noncopyable uses V
	var v as V

	static function of(consumes v V) returns Self
		return Self{v: v}
	end 'of'
end 'Box'

extension Box implements Twin where V implements Twin
	function num() returns Digit
		return self.v.num()
	end 'num'
end 'Box'

function main() returns ExitCode
	let t = Box.of(Tag.of(1)) as Twin
	let u = t.clone()
	print("{t.num()} {u.num()}\n")
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3918: specs/where-clauses/error.a-noncopyable-box-is-not-put-in-an-interface-value-that-extends-copyable.maxon:40:28: a value of 'Box with Tag' cannot be put in a 'Twin' value, which every value of is Copyable: 'Box with Tag' is declared 'is noncopyable'; remove 'is noncopyable' from 'Box with Tag' if its values can be copied
```

<!-- test: error.a-method-of-an-interface-extension-is-refused-at-a-type-whose-field-has-a-destructor -->
The method clones its receiver, so it is called only on a type that is `Copyable`, and a field with a destructor makes
the box not.
```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function num(code Digit) returns Digit
	print("ran {code}\n")
	return code
end 'num'

interface Twin extends Copyable
	function num() returns Digit
end 'Twin'

extension Twin
	function both() returns Digit
		let c = self.clone()
		return c.num()
	end 'both'
end 'Twin'

type Tag implements Twin
	var n as Digit

	static function of(n Digit) returns Self
		return Self{n: n}
	end 'of'

	function num() returns Digit
		return self.n
	end 'num'
end 'Tag'

type Box uses V
	var v as V
	var r as Resp

	static function of(consumes v V) returns Self
		return Self{v: v, r: make(7)}
	end 'of'

	function done(consumes self)
		self.r.fin()
	end 'done'
end 'Box'

extension Box implements Twin where V implements Twin
	function num() returns Digit
		return self.v.num()
	end 'num'
end 'Box'

function main() returns ExitCode
	let b = Box.of(Tag.of(1))
	print("{b.both()}\n")
	b.done()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.a-method-of-an-interface-extension-is-refused-at-a-type-whose-field-has-a-destructor.maxon:70:12: the type argument 'Box with Tag' for 'Self' must be Copyable, which Twin extends, but 'Box with Tag' holds 'Resp' in its field 'r'; 'Resp' has a destructor: a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped
```

<!-- test: error.a-conformance-to-a-sub-interface-under-a-copyable-condition-is-not-used-at-an-instance-that-is-not-copyable -->
The conformance is to an interface that extends the one the bound names, and the type it boxes is declared `is
noncopyable`.
```maxon
typealias Digit = int(0 to 99)

type Lone is noncopyable
	var n as Digit

	static function create(n Digit) returns Self
		return Self{n: n}
	end 'create'
end 'Lone'

function hold(consumes v T) uses T where T implements Droppable
	print("held a copy\n")
end 'hold'

interface Dups
	function dup() returns Digit
end 'Dups'

interface Dups2 extends Dups
end 'Dups2'

type Box uses V
	var v as V

	static function of(consumes v V) returns Self
		return Self{v: v}
	end 'of'
end 'Box'

extension Box implements Dups2 where V implements Copyable
	function dup() returns Digit
		let other = self.v.clone()
		hold(other)
		return 2
	end 'dup'
end 'Box'

function go(v X) uses X returns Digit where X implements Dups
	return v.dup()
end 'go'

function main() returns ExitCode
	let b = Box.of(Lone.create(1))
	print("{go(b)}\n")
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.a-conformance-to-a-sub-interface-under-a-copyable-condition-is-not-used-at-an-instance-that-is-not-copyable.maxon:45:10: the type argument 'Lone' for 'V' must be Copyable, but 'Lone' is declared 'is noncopyable': remove 'is noncopyable' from 'Lone' if its values can be copied
```

<!-- test: error.a-promise-is-refused-where-it-declares-an-interface-that-extends-copyable -->
A promise has one owner, so it cannot be `Copyable` through an interface, and neither can its value be put in one.
```maxon
typealias Digit = int(0 to 99)

function num(code Digit) returns Digit
	print("ran {code}\n")
	return code
end 'num'

interface Twin extends Copyable
	function n() returns Digit
end 'Twin'

extension int implements Twin
	function n() returns Digit
		return 1
	end 'n'
end 'int'

extension Promise implements Twin where T implements Twin
	function n() returns Digit
		return 5
	end 'n'
end 'Promise'

function main() returns ExitCode
	let t = (async num(1)) as Twin
	let u = t.clone()
	print("{t.n()} {u.n()}\n")
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3918: specs/where-clauses/error.a-promise-is-refused-where-it-declares-an-interface-that-extends-copyable.maxon:19:11: 'Promise with (T, E)' cannot implement Twin, which extends Copyable: 'Promise with (T, E)' owns a coroutine, which exactly one owner awaits; 'await' the promise, and copy or drop a value that holds its result
error E3919: specs/where-clauses/error.a-promise-is-refused-where-it-declares-an-interface-that-extends-copyable.maxon:26:25: a value of 'Promise with Digit' cannot be put in a 'Twin' value, which crosses between threads with what it holds: 'Promise with Digit' is a promise, whose coroutine belongs to the strand that started it; keep it at 'Promise with Digit'
```

<!-- test: error.a-generic-interface-that-extends-droppable-is-not-met-by-a-box-with-a-destructor -->
The interface has a type parameter of its own, and the conformance under the condition that the element is `Droppable`
still does not make a box with a destructor so.
```maxon
typealias Digit = int(0 to 99)

interface Keeps uses Item extends Droppable
	function item() returns Item
end 'Keeps'

type Box uses V
	var v as V

	static function of(consumes v V) returns Self
		return Self{v: v}
	end 'of'

	function fin(destructs self)
		print("box fin\n")
	end 'fin'
end 'Box'

extension Box implements Keeps with Digit where V implements Droppable
	function item() returns Digit
		return 4
	end 'item'
end 'Box'

function keep(consumes v X) uses X where X implements Keeps with Digit
	print("dropping {v.item()}\n")
end 'keep'

function main() returns ExitCode
	keep(Box.of(3 as Digit))
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.a-generic-interface-that-extends-droppable-is-not-met-by-a-box-with-a-destructor.maxon:31:2: the type argument 'Box with Digit' for 'X' must be Droppable, which Keeps extends, but 'Box with Digit' has a destructor: a 'Box with Digit' is ended only by calling one of its destructors; remove them if its values may be copied and dropped
```

<!-- test: error.a-service-handles-shutdown-meets-no-requirement-of-an-interface -->
A handle's `shutdown` is checked where it is called, so a conformance of the handle to an interface that asks for it is
refused.
```maxon
typealias Digit = int(0 to 99)

service Quiet implements Ends
	var id as Digit

	static function create() returns Self
		print("made owner\n")
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

interface Shuts
	function shutdown()
end 'Shuts'

extension __ServiceHandle implements Shuts
end '__ServiceHandle'

function stopIt(h X) uses X where X implements Shuts
	h.shutdown()
end 'stopIt'

function main() returns ExitCode
	let q = spawn Quiet.create()
	stopIt(q.handle)
	q.wait()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/where-clauses/error.a-service-handles-shutdown-meets-no-requirement-of-an-interface.maxon:25:11: '__ServiceHandle' says it implements Shuts, but its built-in method 'shutdown' is checked where it is called, which a call through Shuts skips: wrap '__ServiceHandle' in a type of your own whose method calls it
```

<!-- test: error.an-awaitable-condition-is-not-met-by-slots-of-a-plain-value -->
The conformance holds where the element is `Awaitable`, which only a promise is.
```maxon
typealias Digit = int(0 to 99)

interface Anys
	function awaitAny(mutates self) returns ElementIndex
end 'Anys'

extension Slots implements Anys where T implements Awaitable
end 'Slots'

function aa(mutates a X) uses X returns ElementIndex where X implements Anys
	return a.awaitAny()
end 'aa'

function main() returns ExitCode
	var s = Slots.create(2) as Slots with Digit
	try s.put(0, value: 5) otherwise panic("put")
	print("{aa(s) as Count}\n")
	_ = try s.take(0) otherwise panic("take")
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.an-awaitable-condition-is-not-met-by-slots-of-a-plain-value.maxon:18:10: the type argument 'Digit' for 'T' must be Awaitable, but only a promise is: use a 'Promise with ...' here
```

<!-- test: error.an-array-views-contains-meets-no-requirement-of-an-interface -->
`contains` of a view is checked where it is called, and a view holds a borrow, so it cannot stand for a type parameter
either.
```maxon
typealias Digit = int(0 to 99)

interface Has uses Item
	function contains(element Item) returns bool
end 'Has'

extension ArrayView implements Has with Element where Element implements Equatable
end 'ArrayView'

function has(v X, d Digit) uses X returns bool where X implements Has with Digit
	return v.contains(d)
end 'has'

function main() returns ExitCode
	let a = [1 as Digit, 2, 3]
	let v = try a.slice(0, endIndex: 2) otherwise panic("slice")
	print("{has(v, d: 2)} {has(v, d: 3)}\n")
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/where-clauses/error.an-array-views-contains-meets-no-requirement-of-an-interface.maxon:8:11: 'ArrayView' says it implements Has, but its built-in method 'contains' is checked where it is called, which a call through Has skips: wrap 'ArrayView' in a type of your own whose method calls it
error E3927: specs/where-clauses/error.an-array-views-contains-meets-no-requirement-of-an-interface.maxon:18:10: 'ArrayView with Digit' holds a borrow, so it cannot stand for the type parameter 'X', whose code may store, return or box its values; keep the value in a local and pass it to the functions that use it, or walk the collection with 'for'
error E3927: specs/where-clauses/error.an-array-views-contains-meets-no-requirement-of-an-interface.maxon:18:25: 'ArrayView with Digit' holds a borrow, so it cannot stand for the type parameter 'X', whose code may store, return or box its values; keep the value in a local and pass it to the functions that use it, or walk the collection with 'for'
```

<!-- test: error.a-cancel-in-generic-code-needs-a-droppable-error-too -->
The promise's error has a bound of its own, and the refusal names it as it names the result's.
```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Back implements Error
	refused(r Resp)
end 'Back'

function failing(code Digit) returns Digit throws Back
	throw Back.refused(Resp.create(code))
end 'failing'

function stop(consumes p Promise with (T, E)) uses T, E where E implements Error
	p.cancel()
end 'stop'

function main() returns ExitCode
	stop(async failing(1))
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.a-cancel-in-generic-code-needs-a-droppable-error-too.maxon:25:4: the type argument 'E' for 'E' must be Droppable, but the type parameter 'E' is not known to be Droppable: add the bound 'where E implements Droppable'
error E3017: specs/where-clauses/error.a-cancel-in-generic-code-needs-a-droppable-error-too.maxon:25:4: the type argument 'T' for 'T' must be Droppable, but the type parameter 'T' is not known to be Droppable: add the bound 'where T implements Droppable'
```

<!-- test: error.a-library-method-that-is-not-exported-meets-no-requirement-of-an-interface -->
The requirement would be met by a method of `String` that the library does not export. For a program `String` has no
such method, so the requirement is unmet.
```maxon
interface Graphemes
	function hasSingleByteGraphemes() returns bool
end 'Graphemes'

extension String implements Graphemes
end 'String'

function g(v X) uses X returns bool where X implements Graphemes
	return v.hasSingleByteGraphemes()
end 'g'

function main() returns ExitCode
	print("{g("abc")}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/where-clauses/error.a-library-method-that-is-not-exported-meets-no-requirement-of-an-interface.maxon:6:11: Partial interface implementation: type 'String' is missing 1 method(s):
  - hasSingleByteGraphemes() returns bool: 'String' has a method 'hasSingleByteGraphemes' which its module does not export, and the extension can declare its own
```

<!-- test: error.a-slot-keys-word-is-the-librarys-and-meets-no-requirement-of-an-interface -->
A conformance of `SlotKey` that its `word` would meet is refused as a call of it is.
```maxon
interface Worded
	function word() returns Count
end 'Worded'

extension SlotKey implements Worded
end 'SlotKey'

function main() returns ExitCode
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3185: specs/where-clauses/error.a-slot-keys-word-is-the-librarys-and-meets-no-requirement-of-an-interface.maxon:6:11: '.word()' read from outside the library tiers: a slot key's word is read only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — compare slot keys with '=='
```

<!-- test: error.a-service-owners-wait-meets-no-requirement-of-an-interface -->
The owner's `wait` is checked where it is called, so a conformance of the owner that it would meet is refused.
```maxon
typealias Digit = int(0 to 99)

service Quiet implements Ends
	var id as Digit

	static function create() returns Self
		print("made owner\n")
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

interface Waits
	function wait(consumes self)
end 'Waits'

extension __ServiceOwner implements Waits
end '__ServiceOwner'

function w(consumes v X) uses X where X implements Waits
	v.wait()
end 'w'

function main() returns ExitCode
	let q = spawn Quiet.create()
	w(q)
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/where-clauses/error.a-service-owners-wait-meets-no-requirement-of-an-interface.maxon:25:11: '__ServiceOwner' says it implements Waits, but its built-in method 'wait' is checked where it is called, which a call through Waits skips: wrap '__ServiceOwner' in a type of your own whose method calls it
```

<!-- test: error.a-service-owners-shutdown-meets-no-requirement-of-an-interface -->
The owner's `shutdown` is checked where it is called, so a conformance of the owner that it would meet is refused.
```maxon
typealias Digit = int(0 to 99)

service Quiet implements Ends
	var id as Digit

	static function create() returns Self
		print("made owner\n")
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

interface Shuts
	function shutdown(consumes self)
end 'Shuts'

extension __ServiceOwner implements Shuts
end '__ServiceOwner'

function go(consumes v X) uses X where X implements Shuts
	v.shutdown()
end 'go'

function main() returns ExitCode
	go(spawn Quiet.create())
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/where-clauses/error.a-service-owners-shutdown-meets-no-requirement-of-an-interface.maxon:25:11: '__ServiceOwner' says it implements Shuts, but its built-in method 'shutdown' is checked where it is called, which a call through Shuts skips: wrap '__ServiceOwner' in a type of your own whose method calls it
```

<!-- test: error.an-arrays-contains-meets-no-requirement-of-an-unconditional-conformance -->
`contains` compares the elements with `equals`, so the conformance must say the elements are `Equatable`.
```maxon
typealias Digit = int(0 to 99)

interface Has uses Element
	function contains(x Element) returns bool
end 'Has'

extension Array implements Has with Element
end 'Array'

function has(a X, x Digit) uses X returns bool where X implements Has with Digit
	return a.contains(x)
end 'has'

function main() returns ExitCode
	let ns = [1 as Digit, 2, 3]
	print("{has(ns, x: 2)}\n")
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/where-clauses/error.an-arrays-contains-meets-no-requirement-of-an-unconditional-conformance.maxon:8:11: 'Array' says it implements Has, but its built-in method 'contains' compares the elements by their own 'equals' where Element implements Equatable, which those do not give: declare the conformance with that 'where'
```

<!-- test: error.a-generic-type-that-holds-an-owner-is-not-droppable-through-a-conditional-conformance -->
The conformance is under the condition that the type argument is `Droppable`, and the box holds an owner in a field of
its own.
```maxon
typealias Digit = int(0 to 99)

service Quiet implements Ends
	var id as Digit

	static function create() returns Self
		print("made owner\n")
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

interface Droppy extends Droppable
end 'Droppy'

function lose(consumes v T) uses T where T implements Droppy
	print("lost\n")
end 'lose'

type Box uses V
	var v as V
	var worker as Quiet.owner

	static function of(consumes v V, consumes worker Quiet.owner) returns Self
		return Self{v: v, worker: worker}
	end 'of'
end 'Box'

extension Box implements Droppy where V implements Droppable
end 'Box'

function main() returns ExitCode
	lose(Box.of(3 as Digit, worker: spawn Quiet.create()))
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.a-generic-type-that-holds-an-owner-is-not-droppable-through-a-conditional-conformance.maxon:41:2: the type argument 'Box with Digit' for 'T' must be Droppable, which Droppy extends, but 'Box with Digit' holds 'Quiet.owner' in its field 'worker'; 'Quiet.owner' is the owner of a service, the one value that ends it: take a handle of the service with '.handle' of the owner, which a handle sends to as the owner does
```

<!-- test: error.a-conformance-under-a-copyable-condition-is-not-used-at-a-bound-by-an-instance-with-a-destructor -->
A value with a destructor is not `Copyable`, so the conformance declared where the box's element is `Copyable` does not
hold at the bound.
```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

type Box uses V
	var v as V

	static function of(consumes v V) returns Self
		return Self{v: v}
	end 'of'

	function out(consumes self) returns V
		return self.v
	end 'out'
end 'Box'

interface Twins
	function twin() returns Digit
end 'Twins'

extension Box implements Twins where V implements Copyable
	function twin() returns Digit
		var all = Array.create(0) as Array with V
		all.push(self.v.clone())
		all.push(self.v.clone())
		all.clear()
		return 2
	end 'twin'
end 'Box'

function go(v X) uses X returns Digit where X implements Twins
	return v.twin()
end 'go'

function main() returns ExitCode
	let b = Box.of(make(1))
	print("{go(b)}\n")
	b.out().fin()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.a-conformance-under-a-copyable-condition-is-not-used-at-a-bound-by-an-instance-with-a-destructor.maxon:53:10: the type argument 'Resp' for 'V' must be Copyable, but 'Resp' has a destructor: a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped
```

<!-- test: error.a-box-of-a-value-with-a-destructor-is-not-put-in-an-interface-value-under-a-copyable-condition -->
The interface value drops what it holds, so a box of a value with a destructor is not put in it, whatever the condition
of the conformance says.
```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

type Box uses V
	var v as V

	static function of(consumes v V) returns Self
		return Self{v: v}
	end 'of'

	function out(consumes self) returns V
		return self.v
	end 'out'
end 'Box'

interface Twins
	function twin() returns Digit
end 'Twins'

extension Box implements Twins where V implements Copyable
	function twin() returns Digit
		var all = Array.create(0) as Array with V
		all.push(self.v.clone())
		all.push(self.v.clone())
		all.clear()
		return 2
	end 'twin'
end 'Box'

function main() returns ExitCode
	let t = Box.of(make(1)) as Twins
	print("{t.twin()}\n")
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/where-clauses/error.a-box-of-a-value-with-a-destructor-is-not-put-in-an-interface-value-under-a-copyable-condition.maxon:48:26: a value of 'Box with Resp' cannot be put in a 'Twins' value, which drops what it holds: 'Box with Resp' holds 'Resp' in its field 'v'; 'Resp' has a destructor; a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped
```

<!-- test: error.a-widened-box-of-a-value-with-a-destructor-is-not-put-in-an-interface-value-that-drops-what-it-holds -->
The interface value is dropped by whoever holds it, so what the box holds must be droppable.
```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

type Box uses V
	var v as V

	static function of(consumes v V) returns Self
		return Self{v: v}
	end 'of'

	function out(consumes self) returns V
		return self.v
	end 'out'
end 'Box'

interface Names
	function name() returns String
end 'Names'

interface Wide extends Names
end 'Wide'

extension Box implements Wide where V implements Droppable
	function name() returns String
		return "box"
	end 'name'
end 'Box'

function show(consumes n Names)
	print("{n.name()}\n")
end 'show'

function main() returns ExitCode
	let w = Box.of(make(1)) as Wide
	show(w)
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/where-clauses/error.a-widened-box-of-a-value-with-a-destructor-is-not-put-in-an-interface-value-that-drops-what-it-holds.maxon:51:26: a value of 'Box with Resp' cannot be put in a 'Wide' value, which drops what it holds: 'Box with Resp' holds 'Resp' in its field 'v'; 'Resp' has a destructor; a 'Resp' is ended only by calling one of its destructors; remove them if its values may be copied and dropped
```

<!-- test: error.an-arrays-read-word-meets-no-requirement-of-an-interface -->
`readWord64` is checked where it is called, for a byte array, and a call through the interface skips that.
```maxon
interface Words
	function readWord64(at Count) returns Word64 throws ArrayError
end 'Words'

extension Array implements Words
end 'Array'

function go(a X) uses X where X implements Words
	let w = try a.readWord64(0) otherwise 0
	print("{w}\n")
end 'go'

function main() returns ExitCode
	var ns = ["string 0 long enough to have a place of its own in the heap", "string 1 long enough to have a place of its own in the heap", "string 2 long enough to have a place of its own in the heap", "string 3 long enough to have a place of its own in the heap", "string 4 long enough to have a place of its own in the heap", "string 5 long enough to have a place of its own in the heap", "string 6 long enough to have a place of its own in the heap", "string 7 long enough to have a place of its own in the heap", "string 8 long enough to have a place of its own in the heap", "string 9 long enough to have a place of its own in the heap"]
	go(ns)

	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/where-clauses/error.an-arrays-read-word-meets-no-requirement-of-an-interface.maxon:6:11: 'Array' says it implements Words, but its built-in method 'readWord64' is checked where it is called, which a call through Words skips: wrap 'Array' in a type of your own whose method calls it
```

<!-- test: error.an-arrays-append-word-meets-no-requirement-of-an-interface -->
`appendWord64` is checked where it is called, for a byte array, and a call through the interface skips that.
```maxon
interface Words
	function appendWord64(mutates self, value Word64)
end 'Words'

extension Array implements Words
end 'Array'

function go(mutates a X) uses X where X implements Words
	a.appendWord64(4886718345)
end 'go'

function main() returns ExitCode
	var ns = ["string 0 long enough to have a place of its own in the heap", "string 1 long enough to have a place of its own in the heap", "string 2 long enough to have a place of its own in the heap", "string 3 long enough to have a place of its own in the heap", "string 4 long enough to have a place of its own in the heap", "string 5 long enough to have a place of its own in the heap", "string 6 long enough to have a place of its own in the heap", "string 7 long enough to have a place of its own in the heap", "string 8 long enough to have a place of its own in the heap", "string 9 long enough to have a place of its own in the heap"]
	go(ns)
	for s in ns 'each'
		print("{s}\n")
	end 'each'
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/where-clauses/error.an-arrays-append-word-meets-no-requirement-of-an-interface.maxon:6:11: 'Array' says it implements Words, but its built-in method 'appendWord64' is checked where it is called, which a call through Words skips: wrap 'Array' in a type of your own whose method calls it
```

<!-- test: a-widened-box-meets-the-copyable-condition-of-its-conformance-for-an-instance-that-is-copyable -->
A desk widened to an interface value through a conformance declared where its element is `Copyable` meets that condition
for an element that is: `open` copies the element and the answer is read through the interface.
```maxon
typealias Digit = int(0 to 99)

function hold(consumes v T) uses T where T implements Droppable
	print("held a copy\n")
end 'hold'

interface Cursor uses Element
	function current() returns Element
end 'Cursor'

interface Source uses Element, Iter
	function open(tag String) returns Iter
end 'Source'

type Note implements Cursor with String
	let text as String

	static function create(consumes text String) returns Self
		return Self{text: text}
	end 'create'

	function current() returns String
		return "{self.text}!"
	end 'current'
end 'Note'

type Desk uses V
	var v as V

	static function of(consumes v V) returns Self
		return Self{v: v}
	end 'of'
end 'Desk'

extension Desk implements Source with (String, Note) where V implements Copyable
	function open(tag String) returns Note
		let other = self.v.clone()
		hold(other)
		return Note.create(tag.clone())
	end 'open'
end 'Desk'

typealias Notes = Source with (String, Cursor with String)

function read(source Notes) returns String
	return source.open("a").current()
end 'read'

function main() returns ExitCode
	print("{read(Desk.of(3 as Digit))}\n")
	print("done\n")
	return 0
end 'main'
```
```stdout
held a copy
a!
done
```
```exitcode
0
```

<!-- test: an-arrays-drop-empty-meets-a-requirement-and-panics-at-an-element -->
`dropEmpty` is the array's own method, so it meets the requirement of an interface, and an array that still holds an
element panics.
```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

interface Ender
	function dropEmpty(consumes self)
end 'Ender'

extension Array implements Ender
end 'Array'

function finish(consumes v X) uses X where X implements Ender
	v.dropEmpty()
end 'finish'

function main() returns ExitCode
	var rs = Array.create(0) as Array with Resp
	rs.push(make(1))
	finish(rs)
	print("done\n")
	return 0
end 'main'
```
```stdout
made 1
```
```stderr
panic: dropEmpty of a collection that still holds an element
```
```exitcode
2
```

<!-- test: a-promises-is-complete-meets-a-requirement-of-an-interface -->
`isComplete` takes no bound on the result, so a promise meets the requirement for any result.
```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

interface Done
	function isComplete() returns bool
end 'Done'

extension Promise implements Done
end 'Promise'

function d(v X) uses X returns bool where X implements Done
	return v.isComplete()
end 'd'

function main() returns ExitCode
	let p = async make(1)
	_ = d(p)
	(await p).fin()
	print("done\n")
	return 0
end 'main'
```
```stdout
made 1
fin 1
done
```
```exitcode
0
```

<!-- test: a-cancel-at-a-copyable-bound-is-accepted -->
A copyable result is droppable, so generic code bound by `Copyable` may cancel the promise.
```maxon
typealias Digit = int(0 to 99)

function num(code Digit) returns Digit
	print("ran {code}\n")
	return code
end 'num'

function stop(consumes p Promise with T) uses T where T implements Copyable
	p.cancel()
end 'stop'

function main() returns ExitCode
	stop(async num(1))
	print("done\n")
	return 0
end 'main'
```
```stdout
done
```
```exitcode
0
```

<!-- test: a-frozen-value-of-a-box-declared-noncopyable-is-given-to-a-copyable-bound -->
A frozen value is read by every holder, so it meets the `Copyable` bound that the box it holds declares away.
```maxon
typealias Digit = int(0 to 99)

interface Twin extends Copyable
	function num() returns Digit
end 'Twin'

type Tag implements Twin
	var n as Digit

	static function of(n Digit) returns Self
		return Self{n: n}
	end 'of'

	function num() returns Digit
		return self.n
	end 'num'
end 'Tag'

type Box is noncopyable uses V
	var v as V
	var name as String

	static function of(consumes v V) returns Self
		return Self{v: v, name: "box"}
	end 'of'
end 'Box'

extension Box implements Twin where V implements Twin
	function num() returns Digit
		return self.v.num()
	end 'num'
end 'Box'

function twice(v T) uses T where T implements Twin
	let a = v.clone()
	let b = a.clone()
	print("cloned {a.num()} {b.num()}\n")
end 'twice'

function main() returns ExitCode
	let f = freeze(Box.of(Tag.of(4)))
	twice(f)
	twice(f)
	print("done\n")
	return 0
end 'main'
```
```stdout
cloned 4 4
cloned 4 4
done
```
```exitcode
0
```

<!-- test: a-conformance-under-a-droppable-condition-is-used-at-an-array-of-a-plain-value -->
`clear` meets the requirement where the elements are `Droppable`, and an array of numbers is cleared through it.
```maxon
typealias Digit = int(0 to 99)

interface Clears
	function clear(mutates self)
end 'Clears'

extension Array implements Clears where Element implements Droppable
end 'Array'

function wipe(mutates v X) uses X where X implements Clears
	v.clear()
end 'wipe'

function main() returns ExitCode
	var ns = [1 as Digit, 2]
	wipe(ns)
	print("{ns.count()}\n")
	return 0
end 'main'
```
```stdout
0
```
```exitcode
0
```

<!-- test: an-extension-of-a-service-owner-may-declare-a-conformance-it-never-uses -->
Declaring that the owner implements an interface is accepted while nothing calls through it.
```maxon
interface Pings
	function pong()
end 'Pings'

extension __ServiceOwner implements Pings
	function pong()
		print("pong\n")
	end 'pong'
end '__ServiceOwner'

function main() returns ExitCode
	print("x\n")
	print("done\n")
	return 0
end 'main'
```
```stdout
x
done
```
```exitcode
0
```

<!-- test: an-extension-of-a-service-handle-may-declare-a-conformance-it-never-uses -->
Declaring that the handle implements an interface is accepted while nothing calls through it.
```maxon
interface Pings
	function pong()
end 'Pings'

extension __ServiceHandle implements Pings
	function pong()
		print("pong\n")
	end 'pong'
end '__ServiceHandle'

function main() returns ExitCode
	print("x\n")
	print("done\n")
	return 0
end 'main'
```
```stdout
x
done
```
```exitcode
0
```

<!-- test: an-extension-of-a-reply-may-declare-a-conformance-it-never-uses -->
Declaring that a reply implements an interface is accepted while nothing calls through it.
```maxon
interface Pings
	function pong()
end 'Pings'

extension Reply implements Pings
	function pong()
		print("pong\n")
	end 'pong'
end 'Reply'

function main() returns ExitCode
	print("x\n")
	print("done\n")
	return 0
end 'main'
```
```stdout
x
done
```
```exitcode
0
```

<!-- test: an-extension-of-a-reply-may-declare-a-conformance-with-a-type-parameter-it-never-uses -->
A reply's conformance that gives the answer's type is accepted while nothing calls through it.
```maxon
interface Answers uses Given
	function answer(consumes self, consumes value Given)
end 'Answers'

extension Reply implements Answers with T
end 'Reply'

function main() returns ExitCode
	print("x\n")
	print("done\n")
	return 0
end 'main'
```
```stdout
x
done
```
```exitcode
0
```

<!-- test: error.a-conformance-declared-in-another-module-is-held-to-the-same-bounds -->
A module exports an interface that extends `Droppable`, a conditional conformance to it and a generic function bound by
it. A box with a destructor is not `Droppable` through the conformance, and the program that uses them is refused at the
call of the module's function as it is at the call of its own function bound by `Droppable`.
```maxon
// --- file: kit/kit.maxon
export typealias Digit = int(0 to 99)

export interface Droppy extends Droppable
end 'Droppy'

export type Tag implements Droppy
	export var n as Digit

	export static function of(n Digit) returns Self
		return Self{n: n}
	end 'of'
end 'Tag'

export type Box uses V where V implements Droppable
	export var v as V

	export static function of(consumes v V) returns Self
		return Self{v: v}
	end 'of'

	export function fin(destructs self)
		print("box fin\n")
	end 'fin'
end 'Box'

export extension Box implements Droppy where V implements Droppy
end 'Box'

export function keep(consumes v T) uses T where T implements Droppy
	print("dropping\n")
end 'keep'

// --- file: main.maxon
function keepHere(consumes v T) uses T where T implements Droppable
	print("dropping here\n")
end 'keepHere'

function main() returns ExitCode
	kit.keep(kit.Box.of(kit.Tag.of(1)))
	keepHere(kit.Box.of(kit.Tag.of(2)))
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.a-conformance-declared-in-another-module-is-held-to-the-same-bounds.maxon:41:6: the type argument 'Box with Tag' for 'T' must be Droppable, which Droppy extends, but 'Box with Tag' has a destructor: a 'Box with Tag' is ended only by calling one of its destructors; remove them if its values may be copied and dropped
error E3017: specs/where-clauses/error.a-conformance-declared-in-another-module-is-held-to-the-same-bounds.maxon:42:2: the type argument 'Box with Tag' for 'T' must be Droppable, but 'Box with Tag' has a destructor: a 'Box with Tag' is ended only by calling one of its destructors; remove them if its values may be copied and dropped
```

### Which bounded parameters of an interface may hold a borrow

A type parameter of an interface that its `where` bounds may stand for a type that holds a borrow, such as a cursor or a view,
only where an instance requirement returns it by value, alone or inside its result, or where the interface passes it to a
parameter, of an interface it extends, that may borrow. Every other one stands only for types that hold none, so an extension
may store and return its values, and a conformance that binds it to a type that holds a borrow is refused there (`E3927`).

<!-- test: an-extension-stores-and-returns-a-bounded-parameter-that-no-requirement-returns -->
No requirement of `Bag` returns an `Item`, so its extension makes a `FixedArray` of the values it is given and returns one
of them: `5 + 7 + 2`.
```maxon
typealias Int = int(i64.min to i64.max)

interface Bag uses Item where Item implements Hashable and Copyable
	typealias Slots = FixedArray with 3 Item
	function size() returns Int
end 'Bag'

extension Bag
	function spread(consumes item Item) returns Slots
		return Slots.create(value: item)
	end 'spread'

	function echo(item Item) returns Item
		let slots = spread(item.clone())
		return slots.get(2).clone()
	end 'echo'
end 'Bag'

type Tally implements Bag with Int
	typealias Slots = FixedArray with 3 Int
	var n as Int

	static function make(n Int) returns Self
		return Self{n: n}
	end 'make'

	function size() returns Int
		return n
	end 'size'
end 'Tally'

function main() returns ExitCode
	let t = Tally.make(2)
	let slots = t.spread(5)
	let back = t.echo(7)
	return try slots.get(0) + back + t.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
14
```

<!-- test: error.a-conformance-binds-a-parameter-that-no-requirement-returns-to-a-cursor -->
An array's iterator holds a cursor into the array, and no requirement of `Bag` returns an `Item`: the conformance is refused
where it binds the parameter.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Ints = Array with Int

typealias Walk = ArrayIterator with Int

interface Bag uses Item where Item implements Copyable
	function size() returns Int
end 'Bag'

type Lens implements Bag with Walk
	var items as Ints

	static function make() returns Self
		return Self{items: [3, 4, 5]}
	end 'make'

	function size() returns Int
		return items.count() as Int
	end 'size'
end 'Lens'

function main() returns ExitCode
	return try Lens.make().size() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3927: specs/where-clauses/error.a-conformance-binds-a-parameter-that-no-requirement-returns-to-a-cursor.maxon:12:22: 'ArrayIterator with Int' holds a borrow, so it cannot stand for the type parameter 'Item' of 'Bag', which may hold a borrow only where a 'where' bounds it and a requirement of 'Bag', or of an interface it extends, returns it by value: bind 'Item' to a type that owns what it holds
```

<!-- test: error.a-conformance-binds-a-parameter-that-no-requirement-returns-to-a-view -->
A view of an array borrows the array as a cursor does.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Ints = Array with Int

typealias Part = ArrayView with Int

interface Bag uses Item where Item implements Copyable
	function size() returns Int
end 'Bag'

type Lens implements Bag with Part
	var items as Ints

	static function make() returns Self
		return Self{items: [3, 4, 5]}
	end 'make'

	function size() returns Int
		return items.count() as Int
	end 'size'
end 'Lens'

function main() returns ExitCode
	return try Lens.make().size() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3927: specs/where-clauses/error.a-conformance-binds-a-parameter-that-no-requirement-returns-to-a-view.maxon:12:22: 'ArrayView with Int' holds a borrow, so it cannot stand for the type parameter 'Item' of 'Bag', which may hold a borrow only where a 'where' bounds it and a requirement of 'Bag', or of an interface it extends, returns it by value: bind 'Item' to a type that owns what it holds
```

<!-- test: error.a-borrowed-result-and-a-parameter-of-a-requirement-do-not-let-a-parameter-borrow -->
A requirement that lends an `Item` with `returns borrowed`, or takes one, hands out no value of it, so `Item` still stands
only for types that hold none.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Ints = Array with Int

typealias Walk = ArrayIterator with Int

interface Peeker uses Item where Item implements Copyable
	function peek() returns borrowed Item
	function take(item Item) returns Int
end 'Peeker'

type Row implements Peeker with Walk
	var walk as Walk

	static function over(items Ints) returns Self throws IterationError
		return Self{walk: try items.createIterator()}
	end 'over'

	function peek() returns borrowed Walk
		return walk
	end 'peek'

	function take(item Walk) returns Int
		return item.current()
	end 'take'
end 'Row'

function main() returns ExitCode
	let items = [3, 4, 5] as Ints
	let r = try Row.over(items) otherwise panic("empty")
	return try r.take(r.peek()) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3927: specs/where-clauses/error.a-borrowed-result-and-a-parameter-of-a-requirement-do-not-let-a-parameter-borrow.maxon:13:21: 'ArrayIterator with Int' holds a borrow, so it cannot stand for the type parameter 'Item' of 'Peeker', which may hold a borrow only where a 'where' bounds it and a requirement of 'Peeker', or of an interface it extends, returns it by value: bind 'Item' to a type that owns what it holds
```

<!-- test: a-bounded-parameter-that-a-requirement-returns-may-be-bound-to-a-cursor -->
`first()` returns an `Item` by value, which a signature cannot tell from `Iterable`'s `createIterator()`, so `Item` may stand
for an array's iterator, and the extension's code over it is checked as code over a value that holds a borrow: `4 + 1`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Ints = Array with Int

typealias Walk = ArrayIterator with Int

interface Opener uses Item where Item implements Copyable
	function first() returns Item throws IterationError
end 'Opener'

extension Opener
	function opens() returns bool
		_ = try first() otherwise return false
		return true
	end 'opens'
end 'Opener'

type Row implements Opener with Walk
	var items as Ints

	static function make() returns Self
		return Self{items: [3, 4, 5]}
	end 'make'

	function first() returns Walk throws IterationError
		return try items.createIterator()
	end 'first'
end 'Row'

function main() returns ExitCode
	let r = Row.make()
	var it = try r.first() otherwise panic("empty")
	try it.advance() otherwise panic("short")
	let n = it.current()
	return try (n + (1 if r.opens() else 0)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: an-iterables-iterator-may-borrow-directly-and-through-an-interface-that-extends-it -->
`Iterable` returns its `Iter` from `createIterator()`, so `Line` binds it to an array's iterator, and `Walkable` passes its
own bounded `I` to it, so `Row` binds that one to the same iterator: `3 + 3 + 1 + 2`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Ints = Array with Int

typealias Walk = ArrayIterator with Int

interface Walkable uses E, I extends Iterable with (E, I) where I implements Iterator with E
	function size() returns Int
end 'Walkable'

extension Walkable
	function steps() returns Int
		var n = 0 as Int
		for _ in self 'walk'
			n = try n + 1 otherwise panic("too many")
		end 'walk'
		return n
	end 'steps'
end 'Walkable'

type Row implements Walkable with (Int, Walk)
	var items as Ints

	static function make() returns Self
		return Self{items: [3, 4, 5]}
	end 'make'

	function createIterator() returns Walk throws IterationError
		return try items.createIterator()
	end 'createIterator'

	function size() returns Int
		return items.count() as Int
	end 'size'
end 'Row'

type Line implements Iterable with (Int, Walk)
	var items as Ints

	static function make() returns Self
		return Self{items: [1, 2]}
	end 'make'

	function createIterator() returns Walk throws IterationError
		return try items.createIterator()
	end 'createIterator'
end 'Line'

function main() returns ExitCode
	let r = Row.make()
	let l = Line.make()
	var total = 0 as Int
	for x in l 'each'
		total = try total + x otherwise panic("out of range")
	end 'each'
	return try r.steps() + r.size() + total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

<!-- test: error.a-copyable-bound-is-not-offered-where-it-would-let-the-parameter-borrow -->
`Twin` asks for a `Copyable` element, which `Element` is not known to be, but a bound in the `where` of `Sized` would let
`Element`, which `first()` returns by value, stand for a type that holds a borrow, which `Twin` refuses: the refusal says so
in place of offering the bound.
```maxon
typealias Int = int(i64.min to i64.max)

type Twin uses T where T implements Copyable
	var a as T
end 'Twin'

interface Sized uses Element
	typealias Pair = Twin with Element
	function first() returns Element
end 'Sized'

type Bag implements Sized with Int
	typealias Pair = Twin with Int

	static function make() returns Self
		return Self{}
	end 'make'

	function first() returns Int
		return 1
	end 'first'
end 'Bag'

function main() returns ExitCode
	return try Bag.make().first() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.a-copyable-bound-is-not-offered-where-it-would-let-the-parameter-borrow.maxon:9:12: the type argument 'Element' for 'T' must be Copyable, but the type parameter 'Element' is not known to be Copyable, and a bound in the 'where' of 'Sized' does not make it fit: a requirement of the interface 'Sized', or of one it extends, returns 'Element' by value, so the bound lets 'Element' stand for a type that holds a borrow, and 'Twin' stands only for types that hold none
```

<!-- test: error.no-copyable-bound-is-offered-for-a-parameter-that-may-borrow -->
`Element` is `Hashable` and `first()` returns it by value, so it may stand for a type that holds a borrow: no bound makes it
fit `Twin`, and the refusal says why in place of offering `Copyable`.
```maxon
typealias Int = int(i64.min to i64.max)

type Twin uses T where T implements Copyable
	var a as T
end 'Twin'

interface Sized uses Element where Element implements Hashable
	typealias Pair = Twin with Element
	function first() returns Element
end 'Sized'

type Bag implements Sized with Int
	typealias Pair = Twin with Int

	static function make() returns Self
		return Self{}
	end 'make'

	function first() returns Int
		return 1
	end 'first'
end 'Bag'

function main() returns ExitCode
	return try Bag.make().first() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.no-copyable-bound-is-offered-for-a-parameter-that-may-borrow.maxon:9:12: the type argument 'Element' for 'T' must be Copyable, but the type parameter 'Element' is not known to be Copyable, and no bound makes it fit: 'Element' may stand for a type that holds a borrow, because a requirement of the interface 'Sized', or of one it extends, returns it by value, and 'Twin' stands only for types that hold none
error E3927: specs/where-clauses/error.no-copyable-bound-is-offered-for-a-parameter-that-may-borrow.maxon:9:19: 'Element' may stand for a type that holds a borrow, because a requirement of the interface 'Sized', or of one it extends, returns it by value, and 'Twin' stands only for types that hold none, so it cannot stand for the type parameter 'T', whose code may store, return or box its values; keep the value in a local and pass it to the functions that use it, or walk the collection with 'for'
```

<!-- test: error.no-copyable-bound-is-offered-where-another-use-of-the-parameter-takes-no-borrow -->
`Opener`'s `Item` may borrow, so a bound would make `Element` fit it, but the bound would let `Element` stand for a type that
holds a borrow, which `GHold` refuses: the refusal names `GHold` in place of offering the bound.
```maxon
typealias Int = int(i64.min to i64.max)

type GHold uses T
	var t as T
end 'GHold'

interface Opener uses Item where Item implements Copyable
	function first() returns Item
end 'Opener'

interface Sized uses Element
	typealias Op = Opener with Element
	typealias Held = GHold with Element
	function first() returns Element
end 'Sized'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.no-copyable-bound-is-offered-where-another-use-of-the-parameter-takes-no-borrow.maxon:13:12: the type argument 'Element' for 'Item' must be Copyable, but the type parameter 'Element' is not known to be Copyable, and a bound in the 'where' of 'Sized' does not make it fit: a requirement of the interface 'Sized', or of one it extends, returns 'Element' by value, so the bound lets 'Element' stand for a type that holds a borrow, and 'GHold' stands only for types that hold none
```

<!-- test: error.no-copyable-bound-is-offered-where-an-interface-that-takes-it-has-a-use-that-takes-no-borrow -->
`Deeper` passes its `E` to `Sized`, so a bound in the `where` of `Sized` would bound `E` too, and `Deeper`'s `GHold` of it
refuses a type that holds a borrow.
```maxon
typealias Int = int(i64.min to i64.max)

type GHold uses T
	var t as T
end 'GHold'

interface Opener uses Item where Item implements Copyable
	function first() returns Item
end 'Opener'

interface Sized uses Element
	typealias Op = Opener with Element
	function first() returns Element
end 'Sized'

interface Deeper uses E extends Sized with E
	typealias Held = GHold with E
end 'Deeper'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.no-copyable-bound-is-offered-where-an-interface-that-takes-it-has-a-use-that-takes-no-borrow.maxon:13:12: the type argument 'Element' for 'Item' must be Copyable, but the type parameter 'Element' is not known to be Copyable, and a bound in the 'where' of 'Sized' does not make it fit: a requirement of the interface 'Sized', or of one it extends, returns 'Element' by value, so the bound lets 'Element' stand for a type that holds a borrow, and 'GHold' stands only for types that hold none
```

### An interface's parameters take the bounds of the interfaces it extends

A type parameter that an interface passes to one it extends has the bound that the extended interface's `where` states for
it, substituted and transitively, in the interface itself: code over it calls the bound's methods, and it may hold a borrow
where the parameter it is passed to may.

<!-- test: an-interfaces-parameter-has-the-bound-of-the-interface-it-extends -->
Neither `Walkable` nor `Deeper`, which extends it, writes a `where`, and each passes its `I` on to `Iterable`, so `I` has
`Iterator`'s methods in an extension of each, and in a generic type bounded by one, in whatever order the three are
declared: `4 + 4 + 4`.
```maxon
typealias Int = int(i64.min to i64.max)

type Reader uses S, E, I where S implements Deeper with (E, I), E implements Copyable
	static function read(it I) returns E
		return it.current().clone()
	end 'read'
end 'Reader'

extension Deeper
	function deeper(it I) returns E where E implements Copyable
		return it.current().clone()
	end 'deeper'
end 'Deeper'

interface Deeper uses E, I extends Walkable with (E, I)
	function depth() returns Int
end 'Deeper'

interface Walkable uses E, I extends Iterable with (E, I)
	function size() returns Int
end 'Walkable'

extension Walkable
	function under(it I) returns E where E implements Copyable
		return it.current().clone()
	end 'under'
end 'Walkable'

type Counting implements Iterator with Int
	var at as Int

	static function from(at Int) returns Self
		return Self{at: at}
	end 'from'

	function current() returns borrowed Int
		return at
	end 'current'

	function advance(mutates self) throws IterationError
		if at >= 9 then throw IterationError.exhausted
		at = at + 1
	end 'advance'
end 'Counting'

type Row implements Deeper with (Int, Counting)
	static function make() returns Self
		return Self{}
	end 'make'

	function createIterator() returns Counting throws IterationError
		return Counting.from(3)
	end 'createIterator'

	function size() returns Int
		return 6
	end 'size'

	function depth() returns Int
		return 2
	end 'depth'
end 'Row'

typealias Reads = Reader with (Row, Int, Counting)

function main() returns ExitCode
	let r = Row.make()
	var it = try r.createIterator() otherwise panic("empty")
	try it.advance() otherwise panic("short")
	let total = try r.under(it) + r.deeper(it) + Reads.read(it) otherwise panic("out of range")
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
12
```

<!-- test: a-cursor-may-be-bound-to-a-parameter-that-takes-its-bound-from-an-extended-interface -->
`Walkable`'s `I` is `Iterable`'s `Iter`, bounded and able to hold a borrow as that one is, so `Row` binds it to an array's
iterator: `4 + 3`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Ints = Array with Int

typealias Walk = ArrayIterator with Int

interface Walkable uses E, I extends Iterable with (E, I)
	function size() returns Int
end 'Walkable'

extension Walkable
	function under(it I) returns E where E implements Copyable
		return it.current().clone()
	end 'under'
end 'Walkable'

type Row implements Walkable with (Int, Walk)
	var items as Ints

	static function make() returns Self
		return Self{items: [3, 4, 5]}
	end 'make'

	function createIterator() returns Walk throws IterationError
		return try items.createIterator()
	end 'createIterator'

	function size() returns Int
		return items.count() as Int
	end 'size'
end 'Row'

function main() returns ExitCode
	let r = Row.make()
	var it = try r.createIterator() otherwise panic("empty")
	try it.advance() otherwise panic("short")
	let total = try r.under(it) + r.size() otherwise panic("out of range")
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: a-parameter-takes-the-bound-of-an-interface-of-another-module -->
```maxon
// --- file: shapes/walk.maxon
export interface Walkable uses E, I extends Iterable with (E, I)
	function cursor() returns I throws IterationError
end 'Walkable'

// --- file: main.maxon
typealias Int = int(i64.min to i64.max)

typealias Ints = Array with Int

typealias Walk = ArrayIterator with Int

interface Deeper uses E, I extends shapes.Walkable with (E, I)
	function size() returns Int
end 'Deeper'

extension Deeper
	function deeper(it I) returns E where E implements Copyable
		return it.current().clone()
	end 'deeper'
end 'Deeper'

extension shapes.Walkable
	function under(it I) returns E where E implements Copyable
		return it.current().clone()
	end 'under'
end 'Walkable'

type Row implements Deeper with (Int, Walk)
	var items as Ints

	static function make() returns Self
		return Self{items: [3, 4, 5]}
	end 'make'

	export function createIterator() returns Walk throws IterationError
		return try items.createIterator()
	end 'createIterator'

	export function cursor() returns Walk throws IterationError
		return try items.createIterator()
	end 'cursor'

	function size() returns Int
		return items.count() as Int
	end 'size'
end 'Row'

function main() returns ExitCode
	let r = Row.make()
	var it = try r.cursor() otherwise panic("empty")
	try it.advance() otherwise panic("short")
	let total = try r.deeper(it) + r.under(it) + r.size() otherwise panic("out of range")
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
11
```

<!-- test: error.an-inherited-bound-and-a-written-one-are-at-one-binding -->
`Iterable`'s `where` binds `Iterator` to `E` for `I`, which `Walkable`'s own binds to `F`.
```maxon
interface Walkable uses E, F, I extends Iterable with (E, I) where I implements Iterator with F
	function size() returns bool
end 'Walkable'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3995: specs/where-clauses/error.an-inherited-bound-and-a-written-one-are-at-one-binding.maxon:2:41: 'I' is bound by 'stdlib.core.Iterator' twice, as 'stdlib.core.Iterator with F' directly and as 'stdlib.core.Iterator with E' through 'stdlib.core.Iterable's where, which no type meets, since a type implements an interface once, at one binding: bind it alike in both, or drop one of the bounds
```

<!-- test: error.an-instance-is-held-to-an-inherited-bound -->
`I` takes `Iterable`'s bound in `Walkable`, so an instance that binds it to a type that is no iterator is refused.
```maxon
typealias Int = int(i64.min to i64.max)

interface Walkable uses E, I extends Iterable with (E, I)
	function size() returns Int
end 'Walkable'

typealias Numbers = Walkable with (Int, Int)

function sizeOf(n Numbers) returns Int
	return n.size()
end 'sizeOf'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.an-instance-is-held-to-an-inherited-bound.maxon:8:11: 'Int' is built in and implements no interface, so it cannot be Iterator for 'I'; declare 'extension int implements stdlib.core.Iterator with Int', or wrap it in a type of your own that declares 'implements stdlib.core.Iterator with Int'
```

<!-- test: error.an-instance-is-held-to-a-bound-that-names-a-typealias -->
`Holder`'s bound names a typealias, so it is given to `T` after the typealiases are declared, and the instance that one of
them names is held to it all the same.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Ints = Array with Int

type Holder uses T where T implements Iterator with Ints
	var n as Int
end 'Holder'

typealias Numbers = Holder with Int

function countOf(h Numbers) returns Int
	return h.n
end 'countOf'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/where-clauses/error.an-instance-is-held-to-a-bound-that-names-a-typealias.maxon:10:11: 'Int' is built in and implements no interface, so it cannot be Iterator for 'T'; declare 'extension int implements stdlib.core.Iterator with (Array with Int)', or wrap it in a type of your own that declares 'implements stdlib.core.Iterator with (Array with Int)'
```

### Stored code takes the conformances of the declaration that holds it

<!-- test: where-clauses.stored-code-is-built-with-the-conformances-of-the-declaration-that-holds-it -->
A parameter's default, and a field's default built through a static let of the type, construct `Set with T` where they
are read, from `main`, which was given no conformance for `T`.
```maxon
typealias Count = int(0 to 1000)

type Wrapper uses T where T implements Hashable and Equatable and Copyable
	typealias Keys = Set with T

	var held = Keys.create()

	static let origin = Self{}

	static function make() returns Self
		return Self{}
	end 'make'

	function count() returns Count
		return try self.held.count() as Count otherwise 0
	end 'count'

	function seeded(consumes item T, into Keys = Keys.create()) returns Count
		var keys = into.clone()
		keys.insert(item)
		return try keys.count() as Count otherwise 0
	end 'seeded'
end 'Wrapper'

typealias Names = Wrapper with String

function main() returns ExitCode
	print("{Names.make().seeded("a")} {Names.origin.count()}\n")
	return 0
end 'main'
```
```stdout
1 0
```
```exitcode
0
```

### A default that needs a bound that nothing states

<!-- test: error.a-default-that-needs-a-bound-nothing-states-is-refused-in-either-order -->
`dflt`'s default builds an array of `T` and drops it, and neither `dflt` nor its type says `T` is `Droppable`:
a method with that bound, before it or after, gives it none.
```maxon
typealias Count = int(0 to 1000)

type Before uses T
	var held = "w"

	static function size(k Array with T) returns Count
		return try k.count() as Count otherwise 0
	end 'size'

	function other() returns Count where T implements Droppable
		return 1
	end 'other'

	function dflt(n Count = Self.size(Array.create(0))) returns Count
		return n
	end 'dflt'
end 'Before'

type After uses T
	var held = "w"

	static function size(k Array with T) returns Count
		return try k.count() as Count otherwise 0
	end 'size'

	function dflt(n Count = Self.size(Array.create(0))) returns Count
		return n
	end 'dflt'

	function other() returns Count where T implements Droppable
		return 1
	end 'other'
end 'After'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:15:42: this value is dropped when the statement ends, because nothing takes it, but 'Array with T' cannot be dropped ('Array with T' holds 'T' as its elements; the type parameter 'T' is not known to be Droppable); add the bound 'where T implements Droppable', or end it with one of its destructors or move it on; a parameter's default has the bounds of its function and of its type alone, so write the 'where' on 'dflt' or on 'Before'
error E3919: <fragment>:27:42: this value is dropped when the statement ends, because nothing takes it, but 'Array with T' cannot be dropped ('Array with T' holds 'T' as its elements; the type parameter 'T' is not known to be Droppable); add the bound 'where T implements Droppable', or end it with one of its destructors or move it on; a parameter's default has the bounds of its function and of its type alone, so write the 'where' on 'dflt' or on 'After'
```

### Statics that need a type's bounds

<!-- test: where-clauses.statics-under-a-types-where-run-at-the-instance-that-reads-them -->
A static let that names a parameter is one for each instance, and a closure written in one calls through the
type's bounds.
```maxon
typealias Count = int(0 to 1000)

interface Keyed
	function key() returns String
end 'Keyed'

type Sized uses T where T implements Equatable and Hashable and Copyable and Droppable
	typealias Items = Array with T

	static let empty = Items.create(0)
	static let same = Self.empty == Self.empty
	static let sized = sizeof(T) if Self.empty == Self.empty else 3
end 'Sized'

type Closures uses T where T implements Hashable and Equatable and Keyed
	typealias Keys = Set with T

	static let has = function(k Keys, t T) returns bool gives k.contains(t)
	static let none = function() returns Keys gives Keys.create()
	static let word = function(t T) returns String gives t.key()
end 'Closures'

type Word implements Keyed, Hashable, Equatable
	var text as String

	static function make(text String) returns Self
		return Self{text: text.clone()}
	end 'make'

	function key() returns String
		return self.text.clone()
	end 'key'

	function hash() returns HashValue
		return self.text.hash()
	end 'hash'

	function equals(other Word) returns bool
		return self.text == other.text
	end 'equals'
end 'Word'

typealias Sizes = Sized with String

typealias Words = Closures with Word

function main() returns ExitCode
	let none = Words.none
	let has = Words.has
	let word = Words.word
	var keys = none()
	keys.insert(Word.make("b"))
	print("{Sizes.same} {Sizes.sized > 0} {has(keys, Word.make("b"))} {has(keys, Word.make("a"))} {word(Word.make("w"))}\n")
	return 0
end 'main'
```
```stdout
true true true false w
```
```exitcode
0
```

### Stored code takes the conformances of the module that runs it

<!-- test: where-clauses.stored-code-takes-the-conformances-of-the-module-that-runs-it -->
`a` and `b` each say `Token` is `Keyed` in their own way. Defaults and static lets of `wrap` run in each with its
own.
```maxon
// --- file: base/base.maxon
export typealias Count = int(0 to 1000)

export interface Keyed
	function key() returns String
end 'Keyed'

export type Token
	export var n = 1 as Count

	export static function make() returns Self
		return Self{}
	end 'make'
end 'Token'

// --- file: wrap/wrap.maxon
export type Wrapper uses T
	export var item as T

	export static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'
end 'Wrapper'

extension Wrapper where T implements base.Keyed
	export typealias Fn = function(T) returns String

	export function told(f Fn = function(x T) returns String gives x.key()) returns String
		return "{f(self.item)}/{self.item.key()}"
	end 'told'

	export function outer() returns String
		return self.told()
	end 'outer'
end 'Wrapper'

export function nested(x U) uses U returns String where U implements base.Keyed
	return Fixed.told2(x)
end 'nested'

export type Fixed uses K where K implements base.Keyed
	export typealias Fn = function(K) returns String

	export var item as K
	export static let df = function(x K) returns String gives x.key()
	export var f = Self.df as Fn

	export static function make(consumes item K) returns Self
		return Self{item: item}
	end 'make'

	export static function told2(x K, f Fn = function(y K) returns String gives y.key()) returns String
		return "{f(x)}/{x.key()}"
	end 'told2'

	export function told() returns String
		return "{(self.f)(self.item)}{Self.df(self.item)}/{self.item.key()}"
	end 'told'
end 'Fixed'

// --- file: a/a.maxon
extension base.Token implements base.Keyed
	function key() returns String
		return "A"
	end 'key'
end 'Token'

export typealias Toks = wrap.Wrapper with base.Token

typealias Fix = wrap.Fixed with base.Token

export function make() returns Toks
	return Toks.make(base.Token.make())
end 'make'

function fix() returns Fix
	return Fix.make(base.Token.make())
end 'fix'

export function run() returns String
	let t = make()
	let written = t.told(function(x base.Token) returns String gives x.key())
	return "{t.told()} {written} {t.outer()} {wrap.Fixed.told2(base.Token.make())} {wrap.nested(base.Token.make())} {fix().told()}"
end 'run'

// --- file: b/b.maxon
extension base.Token implements base.Keyed
	function key() returns String
		return "B"
	end 'key'
end 'Token'

typealias Toks = wrap.Wrapper with base.Token

typealias Fix = wrap.Fixed with base.Token

function make() returns Toks
	return Toks.make(base.Token.make())
end 'make'

function fix() returns Fix
	return Fix.make(base.Token.make())
end 'fix'

export function run() returns String
	let t = make()
	let written = t.told(function(x base.Token) returns String gives x.key())
	return "{t.told()} {written} {t.outer()} {wrap.Fixed.told2(base.Token.make())} {wrap.nested(base.Token.make())} {fix().told()}"
end 'run'

export function other(t wrap.Wrapper with base.Token) returns String
	return "{t.told()} {t.outer()}"
end 'other'

// --- file: main.maxon
function main() returns ExitCode
	print("{a.run()}\n{b.run()}\n{b.other(a.make())}\n")
	return 0
end 'main'
```
```stdout
A/A A/A A/A A/A A/A AA/A
B/B B/B B/B B/B B/B BB/B
B/B B/B
```
```exitcode
0
```

### A closure in a static let calls a bounded generic at the type's parameter

<!-- test: where-clauses.a-closure-in-a-static-let-calls-a-bounded-generic-at-the-types-parameter -->
The body of the closure is built for the instance that calls it, with what the type's `where` gives.
```maxon
typealias Count = int(0 to 1000)

function sized(k Array with X) uses X returns Count where X implements Droppable
	return try k.count() as Count otherwise 0
end 'sized'

type Wrapper uses T where T implements Droppable
	typealias Items = Array with T

	static let s = function() returns Count gives sized(Items.create(0))

	static function call() returns Count
		let x = Wrapper.s
		return x()
	end 'call'
end 'Wrapper'

typealias Strs = Wrapper with String

function main() returns ExitCode
	print("{Strs.call()}\n")
	return 0
end 'main'
```
```stdout
0
```
```exitcode
0
```
