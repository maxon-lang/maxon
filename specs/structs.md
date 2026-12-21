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
	export let version as Score // Cannot be changed after initialization, accessible externally
	export var count as Score // Can be modified, accessible externally
	var internal as Score // Private - only accessible in methods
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
	p.x = 30 // OK: type is mutable, field is var
	return 0
end 'main'
```

**let type** - A `let` name is a read-only place: it cannot be reassigned, and a field cannot be written through it:
```maxon
let p = Point.create(10, y: 20)

// p.x = 30                    // ERROR: 'p' is a let; declare it with 'var'
// p = Point.create(1, y: 2)   // ERROR: 'p' is a let and cannot be reassigned
```

### Field Mutability

Even on a `var` type, `let` fields cannot be modified:
```maxon
function main() returns ExitCode
	var c = Config.create(1, count: 0)
	c.count = 5 // OK: field is var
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
Returning a different struct than the function declares is refused (E3005): a struct is never a subtype of another, so the mismatch is rejected outright.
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
Returning a union where a scalar type is declared (`returns Integer`) is refused (E3005): a union and a ranged integer are different types.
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
Passing a different struct than the parameter declares is refused at the call (E3005), where `WrapA.create` takes its `BoxA` argument into a managed field: a struct is never a subtype of another, so the argument is rejected with the parameter's name.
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
The refusal does not depend on ownership: a wrong struct handed to a plain borrowing parameter is a type error too, rejected at the call argument as in the case above.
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
A chainable method gives the instance back as a copy: `bump(mutates self)` writes the receiver and returns `self.clone()`, and the caller reads the returned copy.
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

<!-- test: error.a-method-that-mutates-self-does-not-return-it -->
A method that takes `mutates self` borrows its receiver, so `return self` cannot hand the receiver on as a second owner of it: it is refused (E3900), whose message names the fixes, a copy with `self.clone()` or `consumes self`.
```maxon

typealias Integer = int(i64.min to i64.max)

type Counter
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'

	function bump(mutates self) returns Counter
		self.value = try self.value + 1 otherwise panic("out of range")
		return self
	end 'bump'
end 'Counter'

function main() returns ExitCode
	var c = Counter.create(40)
	var d = c.bump()
	d.value = try d.value + 1 otherwise panic("out of range")
	return try c.value as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:14:10: 'self' is borrowed, not owned, so it cannot be moved into the return value; use 'self.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: self-returned-with-a-managed-field -->
A struct holding a managed field is copied whole by `self.clone()`: the copy has its own `String`, both handles read the same text, and each is freed once at scope exit, so the run ends with no leak.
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
`self` is a value in every position a struct value may occupy: it is passed as an argument here, and the borrowed struct parameters it lands in are returned as copies in their turn (`pick` gives back a copy of whichever of its two borrowed arguments is larger).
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
A struct-typed field read through the receiver is returned as a copy with `self.leaf.clone()`, so the chain `t.branch().tally` reads a live `Leaf` while the `Trunk` that owns the original is still alive.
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
A copy returned from a method inside a loop is its own value on every trip: each trip's copy is read and freed, so the run ends with no leak.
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

<!-- test: error.a-frozen-global-handed-back-is-not-written-through -->
A `let`-declared global's record is handed back as a `frozen` value (`expose()` compiles, and a caller that only reads what it hands back is a working program, the next case). What is refused is `b.push("zz")` through `var b = expose()`: the contents of a frozen value are immutable and owned by it, so writing them is E3197, whose message names the fix, a copy with `thaw`.
```maxon
typealias Names = Array with String

let A = ["ab", "cde"]

function expose() returns frozen with Names
	return freeze(A)
end 'expose'

function main() returns ExitCode
	var b = expose()
	b.push("zz")
	return try A.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3197: <fragment>:12:4: 'push' takes its receiver as mutates, and the contents of a frozen value are immutable and owned by it; call it on a copy: 'thaw(x).push(...)' gives an owned value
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
