---
feature: types
status: stable
keywords: [type, field, let, var, mutability, instance]
category: type-system
---

# Types

## Documentation

Types define custom data types with named fields.

### Declaration

```maxon
typealias Score = int(i64.min to i64.max)

type Point
	export var x as Score
	export var y as Score
end 'Point'
```

Fields must use `let` (immutable) or `var` (mutable), and can be `export` for external access:
```maxon
typealias Score = int(i64.min to i64.max)

type Config
	export let version as Score    // Cannot be changed after initialization, accessible externally
	export var count as Score      // Can be modified, accessible externally
	var internal as Score          // Private - only accessible in methods
end 'Config'
```

### Instantiation

Create type instances with literal syntax:
```maxon
let p = Point.create(10, y: 20)
let config = Config.create(1, count: 0)
```

### Instance Mutability

A `var` name can be reassigned, and a `let` name cannot:

**var type** - Can modify `var` fields:
```maxon
function main() returns ExitCode
	var p = Point.create(10, y: 20)
	p.x = 30   // OK: type is mutable, field is var
	return 0
end 'main'
```

**let type** - Cannot be reassigned, but its `var` fields can be written through it:
```maxon
let p = Point.create(10, y: 20)
p.x = 30       // OK: `let` forbids reassigning `p`, not writing the record it names
// p = Point.create(1, y: 2)   // ERROR: 'p' is a let and cannot be reassigned
```

### Field Mutability

Even on a `var` type, `let` fields cannot be modified:
```maxon
function main() returns ExitCode
	var c = Config.create(1, count: 0)
	c.count = 5     // OK: field is var
	// c.version = 2   // ERROR: field is let
	return 0
end 'main'
```

## Tests

<!-- test: var-struct-field-assign -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function main() returns ExitCode
	var p = Point.create(10, y: 20)
	p.x = 30
	return p.x
end 'main'
```
```exitcode
30
```

<!-- test: var-field-assign -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Config
	export let version as Integer
	export var count as Integer

	static function create(version Integer, count Integer) returns Self
		return Self{version: version, count: count}
	end 'create'
end 'Config'

function main() returns ExitCode
	var c = Config.create(1, count: 0)
	c.count = 5
	return c.count
end 'main'
```
```exitcode
5
```

<!-- test: let-struct-field-assign -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function main() returns ExitCode
	var p = Point.create(10, y: 20)
	p.x = 30
	return p.x
end 'main'
```
```exitcode
30
```

<!-- test: error.let-field-assign -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Config
	export let version as Integer
	export var count as Integer

	static function create(version Integer, count Integer) returns Self
		return Self{version: version, count: count}
	end 'create'
end 'Config'

function main() returns ExitCode
	var c = Config.create(1, count: 0)
	c.version = 2
	return c.version
end 'main'
```
```maxoncstderr
error E2013: specs/structs/error.let-field-assign.maxon:16:2: 'version' is a let field and cannot be reassigned
```

<!-- test: simple-type -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function main() returns ExitCode
	let p = Point.create(3, y: 4)
	return try p.x + p.y otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: struct-field-access -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Rect
	export var width as Integer
	export var height as Integer

	static function create(width Integer, height Integer) returns Self
		return Self{width: width, height: height}
	end 'create'
end 'Rect'

function main() returns ExitCode
	let r = Rect.create(5, height: 10)
	return try r.width * r.height otherwise panic("out of range")
end 'main'
```
```exitcode
50
```

<!-- test: struct-param -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Vec2
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Vec2'

function dot(a Vec2, b Vec2) returns Integer
	return try a.x * b.x + a.y * b.y otherwise panic("out of range")
end 'dot'

function main() returns ExitCode
	let v1 = Vec2.create(3, y: 4)
	let v2 = Vec2.create(2, y: 1)
	return try dot(v1, b: v2) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: struct-return -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Pair
	export var first as Integer
	export var second as Integer

	static function create(first Integer, second Integer) returns Self
		return Self{first: first, second: second}
	end 'create'
end 'Pair'

function makePair(a Integer, b Integer) returns Pair
	return Pair.create(a, second: b)
end 'makePair'

function main() returns ExitCode
	let p = makePair(5, b: 7)
	return try p.first + p.second otherwise panic("out of range")
end 'main'
```
```exitcode
12
```

<!-- test: struct-literal-as-arg -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function acceptPoint(p Point) returns Integer
	return try p.x + p.y otherwise panic("out of range")
end 'acceptPoint'

function main() returns ExitCode
	return try acceptPoint(Point.create(3, y: 4)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: struct-field-default -->
```maxon
type Counter
	export var value = 0 as CounterValue
	export var step = 1 as CounterStep

	static function create() returns Self
		return Self{}
	end 'create'

	static function createWith(value CounterValue, step CounterStep) returns Self
		return Self{value: value, step: step}
	end 'createWith'
end 'Counter'

typealias CounterValue = int(0 to u64.max)

typealias CounterStep = int(0 to u64.max)

function main() returns ExitCode
	let c1 = Counter.create()
	let c2 = Counter.createWith(40, step: 1)
	let c3 = Counter.createWith(10, step: 2)
	return try c1.value + c2.value + (c3.step as CounterValue) otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: struct-field-inferred-type -->
```maxon
type Settings
	export let maxRetries = 5 as Retries
	export var timeout = 50.0 as Seconds

	static function create() returns Self
		return Self{}
	end 'create'
end 'Settings'

function main() returns ExitCode
	let s = Settings.create()
	return try s.maxRetries + trunc(s.timeout) as Retries otherwise panic("out of range")
end 'main'

typealias Retries = int(0 to u64.max)

typealias Seconds = float(f64.min to f64.max)
```
```exitcode
55
```

<!-- test: error.return-wrong-struct -->
Returning a DIFFERENT struct than declared is a memory-safety hole, not merely a wrong answer.
The value passes the scalar tag check — two structs share the `structRef` tag — and would be
handed back and dropped under the DECLARED return type's destructor: a wild free (exit 139).
Struct identity is the interned name, and a struct
is never a subtype of another, so the mismatch is rejected outright.
```maxon
typealias Integer = int(i64.min to i64.max)

type BoxA
	export var s as String

	static function create(x Integer) returns Self
		return Self{s: "v{x}"}
	end 'create'
end 'BoxA'

type BoxB
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'BoxB'

function bad() returns BoxA
	return BoxB.create(9)
end 'bad'

function main() returns ExitCode
	let b = bad()
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/structs/error.return-wrong-struct.maxon:21:2: Cannot return 'BoxB' from function declared to return 'BoxA'
```

<!-- test: error.return-union-as-scalar -->
Returning a boxed union where a scalar type is declared (returns Integer) is a memory-safety hole.
The ValueTypeTag.named tag is overloaded: a boxed union value and a ranged-int alias share
it, so the tag check alone would agree and the union box would be dropped under the scalar return's
absent destructor, a leak. The aggregate-name check runs after the tag check and catches this case (a real
aggregate meeting a scalar) via the shared namedAggregatesConflict, which fires when exactly
one side is an aggregate.
```maxon
typealias Integer = int(i64.min to i64.max)

type BoxA
	export var s as String

	static function create(x Integer) returns Self
		return Self{s: "v{x}"}
	end 'create'
end 'BoxA'

union Holder
	holds(inner BoxA)
end 'Holder'

function bad() returns Integer
	return Holder.holds(BoxA.create(9))
end 'bad'

function main() returns ExitCode
	let r = bad()
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/structs/error.return-union-as-scalar.maxon:17:2: Cannot return 'Holder' from function declared to return 'Integer'
```

<!-- test: error.callarg-wrong-struct-consumed -->
<!-- positions: moved -->
Passing a DIFFERENT struct than the parameter declares is a memory-safety hole, not merely a wrong
answer. At a CONSUMING call site — `WrapA.create` moves its `BoxA` argument into a
managed field — the wrong struct passes the scalar tag check (two structs share the `structRef` tag)
and is then dropped under the DECLARED parameter type's destructor, which reads `BoxB`'s scalar `n` as
a `String` pointer and frees it: a wild free (without the check this program compiles clean and
exits 139). Struct identity is the interned name, EXACT — a struct is never a subtype of another — and the
check is at the call argument, which every call passes through, so it is caught regardless of ownership.
```maxon
typealias Integer = int(i64.min to i64.max)

type BoxA
	export var label as String
end 'BoxA'

type BoxB
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'BoxB'

type WrapA
	export var inner as BoxA

	static function create(inner BoxA) returns Self
		return Self{inner: inner.clone()}
	end 'create'
end 'WrapA'

function main() returns ExitCode
	let b = BoxB.create(7)
	let w = WrapA.create(b)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/structs/error.callarg-wrong-struct-consumed.maxon:26:16: argument type mismatch for 'inner': expected 'BoxA', got 'BoxB'
```

<!-- test: error.callarg-wrong-struct-borrowed -->
The identity check is ownership-independent: a wrong struct handed to a plain BORROWING parameter is a
type error too — the callee would read the wrong type's field layout — so it is rejected at the call
argument exactly as the consuming case is, not only at a consuming move. Here both structs are
scalar-only, so nothing crashes; the value read is simply wrong (this returned 5, `BoxB.b` read through
`BoxA.a`, before the check).
```maxon
typealias Integer = int(i64.min to i64.max)

type BoxA
	export var a as Integer

	static function create(a Integer) returns Self
		return Self{a: a}
	end 'create'
end 'BoxA'

type BoxB
	export var b as Integer

	static function create(b Integer) returns Self
		return Self{b: b}
	end 'create'
end 'BoxB'

function readA(x BoxA) returns Integer
	return x.a
end 'readA'

function main() returns ExitCode
	let bb = BoxB.create(5)
	return readA(bb) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/structs/error.callarg-wrong-struct-borrowed.maxon:26:9: argument type mismatch for 'x': expected 'BoxA', got 'BoxB'
```

<!-- test: self-returned-from-a-method -->
The receiver itself is a value. `return self` hands the caller the box the method was called on, so a
chainable method (`bump()` mutates and gives the instance back) reads through the returned handle.
```maxon

typealias Integer = int(i64.min to i64.max)

type Counter
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'

	function bump(mutates self) returns Counter
		self.value = try self.value + 1 otherwise panic("out of range")
		return self.clone()
	end 'bump'
end 'Counter'

function main() returns ExitCode
	var c = Counter.create(41)
	let d = c.bump()
	return try d.value as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: self-returned-aliases-the-receiver -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
⭐ **THE OWNERSHIP RULING, PINNED AS A VALUE.** `return self` is REFERENCE semantics: the returned handle
is the SAME box, co-owned through an `__mm_retain`, not a copy. A write through the returned handle is
therefore visible through the receiver. A COPY answer returns 41 here and an alias answer returns 42, so
the case cannot pass for the wrong reason. It is the same answer `var q = p` on a borrowed struct
parameter already gives.
```maxon

typealias Integer = int(i64.min to i64.max)

type Counter
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'

	function bump() returns Counter
		self.value = self.value + 1
		return self
	end 'bump'
end 'Counter'

function main() returns ExitCode
	let c = Counter.create(40)
	let d = c.bump()
	d.value = d.value + 1
	return c.value as ExitCode
end 'main'
```
```exitcode
42
```

<!-- test: self-returned-with-a-managed-field -->
A struct holding a MANAGED field is the case a bare pointer copy would get wrong twice over: the box's
`String` is owned by the box, so a returned `self` must co-own the box rather than duplicate ownership of
its field. Both handles read the one live String, and the box is freed exactly once at scope exit — a
double free crashes here and a missed drop exits 101.
```maxon

type Tag
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'

	function itself() returns Tag
		return self.clone()
	end 'itself'
end 'Tag'

function main() returns ExitCode
	let a = Tag.create("probe")
	let b = a.itself()
	print("{a.name}/{b.name}")
	return try (a.name.count() + b.name.count()) as ExitCode otherwise panic("out of range")
end 'main'
```
```stdout
probe/probe
```
```exitcode
10
```

<!-- test: self-passed-as-an-argument -->
`self` is a value in every position a struct value may occupy, not only after `return`: it is passed as
an ARGUMENT here, and the borrowed struct PARAMETERS it lands in are returned in their turn (`pick`
gives back whichever of its two borrowed arguments is larger). One rule — a borrowed aggregate handed
across a call boundary is co-owned — covers the receiver, a parameter and a merge of the two.
```maxon

typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'

	function tally(p Point) returns Integer
		return try self.x + p.x otherwise panic("out of range")
	end 'tally'

	function combineWith(other Point) returns Integer
		return other.tally(self)
	end 'combineWith'
end 'Point'

function pick(a Point, b Point) returns Point
	if a.x > b.x 'bigger'
		return a.clone()
	end 'bigger' else 'smaller'
		return b.clone()
	end 'smaller'
end 'pick'

function main() returns ExitCode
	let p = Point.create(11)
	let q = Point.create(31)
	let w = pick(p, b: q)
	return try (p.combineWith(q) + w.x) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
73
```

<!-- test: borrowed-struct-field-returned -->
A struct-typed FIELD read through the receiver is a borrowed aggregate exactly as `self` is, and it
escapes through the same door: `return self.leaf` co-owns the inner box, so the chain `t.branch().tally`
reads a live `Leaf` while the `Trunk` that owns it is still alive, and the inner box is freed once.
```maxon

typealias Integer = int(i64.min to i64.max)

type Leaf
	export var tally as Integer

	static function create(tally Integer) returns Self
		return Self{tally: tally}
	end 'create'
end 'Leaf'

type Trunk
	export var leaf as Leaf

	static function create(leaf Leaf) returns Self
		return Self{leaf: leaf.clone()}
	end 'create'

	function branch() returns Leaf
		return self.leaf.clone()
	end 'branch'
end 'Trunk'

function main() returns ExitCode
	let t = Trunk.create(Leaf.create(42))
	return try t.branch().tally as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: self-returned-in-a-loop -->
The co-ownership is BALANCED per trip, not per program: a `return self` inside a loop retains once and
the caller drops once on every iteration. An unbalanced retain leaks the box (exit 101) and an
unbalanced drop frees it under the still-live receiver.
```maxon

typealias Integer = int(i64.min to i64.max)

type Tally
	export var n as Integer
	export var label as String

	static function create(n Integer) returns Self
		return Self{n: n, label: "t"}
	end 'create'

	function itself() returns Tally
		return self.clone()
	end 'itself'
end 'Tally'

function main() returns ExitCode
	let t = Tally.create(3)
	var sum = 0 as Integer
	for _ in 0 upto 14 'trip'
		let handle = t.itself()
		sum = try sum + handle.n + (handle.label.count() as Integer) otherwise panic("out of range")
	end 'trip'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
56
```

<!-- test: error.return-a-let-declared-global -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The negative control, and the one thing the widened door must still refuse — **at the BINDING**.
RETURNING a `let`-declared global's record is legal when the result is declared `returns immutable` (from an
unmarked result it is E3209): `expose()` compiles, and a caller that only reads what it hands back is a working
program (the next case). What is refused is `var b = expose()`, because the `var` would be a writable name for a
global the program declared immutable. The caller can know this only because the return is summarised
whole-program — `expose`'s body may be in another file.
```maxon
typealias Names = Array with String

let A = ["ab", "cde"]

function expose() returns frozen with Names
	return A
end 'expose'

function main() returns ExitCode
	var b = expose()
	b.push("zz")
	return A.count()
end 'main'
```
```maxoncstderr
error E3207: <fragment>:12:4: 'push' needs a writable receiver; 'b' is immutable
```

<!-- test: a-let-declared-global-returned-by-a-call-is-read -->
The accepted twin: the returned record is bound to a `let`, read, and never written.
```maxon
typealias Names = Array with String

let A = ["ab", "cde"]

function expose() returns frozen with Names
	return freeze(A)
end 'expose'

function main() returns ExitCode
	let b = expose()
	return try b.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: error.mismatched-type-end-label -->
A label written after `end` must repeat the type's name.
```maxon
typealias Coord = int(0 to 100)

type Point
	export var x as Coord

	static function create(x Coord) returns Self
		return Self{x: x}
	end 'create'
end 'Pointer'

function main() returns ExitCode
	let p = Point.create(7)
	return p.x
end 'main'
```
```maxoncstderr
error E2008: <fragment>:10:1: Mismatched end label: expected 'Point', got 'Pointer'
```
