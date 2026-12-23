---
feature: default-values
status: experimental
keywords: [default, default-values, parameters, string-default, array-default, enum-default, bool-default]
category: core
---

# Default Parameter Values

## Documentation

Function parameters can have default values that are used when the argument is omitted at the call site. Default values can be any literal: integers, floats, booleans, strings, arrays, and enum cases.

### Integer Defaults

```text
typealias Count = int(0 to 1000)

function repeat(value Count, times Count = 1) returns Count
  return value * times
end 'repeat'

let result = repeat(7)  // times defaults to 1, result is 7
```

### String Defaults

```text
function greet(name String = "World") returns ExitCode
  print("Hello, {name}!")
  return 0
end 'greet'

greet()                    // prints "Hello, World!"
greet("Maxon")       // prints "Hello, Maxon!"
```

### Array Defaults

```text
typealias Integer = int(i64.min to i64.max)
typealias IntArray = Array with Integer

function sum(items IntArray = [1, 2, 3]) returns Integer
  var total = 0
  for item in items 'loop'
    total = total + item
  end 'loop'
  return total
end 'sum'

let result = sum()  // uses default [1, 2, 3], result is 6
```

### Enum Defaults

```text
enum Color
  red
  green
  blue
end 'Color'

function paint(color Color = Color.blue) returns ExitCode
  return color.rawValue
end 'paint'

let result = paint()  // uses default Color.blue, result is 2
```

### A Defaulted First Parameter May Be Named

A call's first argument may carry a `name:` label when the callee's first parameter (after a method's
receiver, or a message's `self`) has a default. A default may sit on any parameter, before or after the
required ones:

```text
function connect(port Integer = 80, retries Integer = 3)
connect()             // port 80, retries 3
connect(8080)         // port 8080, retries 3
connect(port: 8080)   // port 8080, retries 3
connect(retries: 5)   // port 80, retries 5

function place(a Integer = 1, b Integer) returns Integer
place(b: 2)           // a is 1
```

A first argument whose parameter is required stays positional; labelling it is `E2052`.

## Tests

<!-- test: default-values.string-default-omitted -->
```maxon
function greet(name String = "World") returns ExitCode
	print("Hello, {name}!")
	return 0
end 'greet'

function main() returns ExitCode
	return greet()
end 'main'
```
```stdout
Hello, World!
```
```exitcode
0
```

<!-- test: default-values.string-default-provided -->
```maxon
function greet(name String = "World") returns ExitCode
	print("Hello, {name}!")
	return 0
end 'greet'

function main() returns ExitCode
	return greet("Maxon")
end 'main'
```
```stdout
Hello, Maxon!
```
```exitcode
0
```

<!-- test: default-values.string-default-empty -->
```maxon
function show(label String = "") returns ExitCode
	print("[{label}]")
	return 0
end 'show'

function main() returns ExitCode
	return show()
end 'main'
```
```stdout
[]
```
```exitcode
0
```

<!-- test: default-values.array-default-omitted -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function sum(items IntArray = [10, 20, 12]) returns Integer
	var total = 0 as Integer
	for item in items 'loop'
		total = try total + item otherwise panic("out of range")
	end 'loop'
	return total
end 'sum'

function main() returns ExitCode
	return try sum() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: default-values.array-default-provided -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function sum(items IntArray = [10, 20, 12]) returns Integer
	var total = 0 as Integer
	for item in items 'loop'
		total = try total + item otherwise panic("out of range")
	end 'loop'
	return total
end 'sum'

function main() returns ExitCode
	return try sum([1, 2, 3]) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: default-values.bool-default-omitted -->
```maxon
typealias Integer = int(i64.min to i64.max)

function choose(flag bool = true, a Integer = 40, b Integer = 10) returns Integer
	if flag 'check'
		return try a + 2 otherwise panic("out of range")
	end 'check' else 'other'
		return b
	end 'other'
end 'choose'

function main() returns ExitCode
	return try choose() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: default-values.enum-default-omitted -->
```maxon
enum Color
	red
	green
	blue
end 'Color'

function paint(color Color = Color.blue) returns ExitCode
	return try color.rawValue as ExitCode otherwise panic("out of range")
end 'paint'

function main() returns ExitCode
	return paint()
end 'main'
```
```exitcode
2
```

<!-- test: default-values.mixed-defaults -->
```maxon
typealias Integer = int(i64.min to i64.max)

function process(label String = "result", value Integer = 42) returns ExitCode
	print("{label}: {value}")
	return 0
end 'process'

function main() returns ExitCode
	return process()
end 'main'
```
```stdout
result: 42
```
```exitcode
0
```

<!-- test: default-values.string-default-with-escape -->
```maxon
function show(msg String = "line1\nline2") returns ExitCode
	print(msg)
	return 0
end 'show'

function main() returns ExitCode
	return show()
end 'main'
```
```stdout
line1
line2
```
```exitcode
0
```

<!-- test: default-values.float-default-omitted -->
A float default on a ranged float alias, interpolated.
```maxon
typealias Number = float(f64.min to f64.max)

function scale(factor Number = 2.5) returns ExitCode
	print("{factor}")
	return 0
end 'scale'

function main() returns ExitCode
	return scale()
end 'main'
```
```stdout
2.5
```
```exitcode
0
```

<!-- test: default-values.struct-default-omitted -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function sum(p Point = Point.create(10, y: 32)) returns Integer
	return try p.x + p.y otherwise panic("out of range")
end 'sum'

function main() returns ExitCode
	return try sum() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: default-values.struct-default-provided -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function sum(p Point = Point.create(10, y: 32)) returns Integer
	return try p.x + p.y otherwise panic("out of range")
end 'sum'

function main() returns ExitCode
	return try sum(Point.create(1, y: 2)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: default-values.char-default-omitted -->
```maxon
function initial(c Character = 'A') returns ExitCode
	print("{c}")
	return 0
end 'initial'

function main() returns ExitCode
	return initial()
end 'main'
```
```stdout
A
```
```exitcode
0
```

<!-- test: default-values.bytestring-default-omitted -->
```maxon
typealias Integer = int(i64.min to i64.max)

function checkLen(data ByteArray = b"hello") returns Integer
	return data.count()
end 'checkLen'

function main() returns ExitCode
	return try checkLen() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

### A top-level factory call fills its defaults too

⭐ **A DEFAULT IS THE DECLARATION'S, NOT THE CALL POSITION'S.** A global's initializer is the one place
a call is written outside a function body, and it walks the source itself rather than emitting ops — so
it has to fill omitted arguments on its own. Left out, a declaration with a defaulted parameter was
`E3036 expects 6 argument(s) but 5 were provided` at module scope for a call every body admits.

⚠ **BOTH ARENA SHAPES ARE HERE.** `Pair.create` is nothing but its own `Self{…}` over its parameters, so
it FOLDS into a construction and never runs; `Box.make` multiplies, so it stays an ordinary call
`__module_init` makes before `main`. The fill precedes that fork, which is what puts the two on one
footing.

<!-- test: default-values.factory-fills-defaults -->
```maxon
typealias Count = int(0 to 255)

type Box
	export let n as Count
	export let tag as String

	static function make(n Count, scale Count = 3, tag String = "d") returns Box
		return Self{n: try n * scale otherwise panic("out of range"), tag: tag.clone()}
	end 'make'
end 'Box'

type Pair
	export let a as Count
	export let b as Count

	static function create(a Count, b Count = 9) returns Pair
		return Self{a: a, b: b}
	end 'create'
end 'Pair'

function main() returns ExitCode
	let boxed = Box.make(2)
	let paired = Pair.create(1)
	print("{boxed.n} {boxed.tag} {paired.a} {paired.b}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6 d 1 9
```

### A defaulted container is materialized, and freed

⚠ **A DEFAULT MAY BE MANAGED, AND THE SLOT THEN OWNS WHAT THE CALL BORROWED.** `tags StringArray =
StringArray.create(0)` fills with a call to the parameter's synthesized helper, and the caller is
sole owner of the array that helper returns — so the exit-101 leak gate is what this case is really
asserting, over and above the count it prints.

<!-- test: default-values.factory-fills-a-managed-default -->
```maxon
typealias Names = Array with String

type Roster
	export let names as Names

	static function of(names Names = Names.create(0)) returns Roster
		return Self{names: names.clone()}
	end 'of'
end 'Roster'

function main() returns ExitCode
	let empty = Roster.of()
	return try empty.names.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

### Error: A default value must consume everything up to the `,` or `)` that ends it

The capture walks to the delimiter that ends the default, and the expression parsed out of that region
has to reach it. Anything left over is text the author wrote and the compiler was about to ignore —
`b Integer = 7 zzz` silently defaulted to 7, exactly as `"{7 zzz}"` silently printed 7.

<!-- test: default-values.error.param-default-trailing-tokens -->
```maxon
typealias Integer = int(i64.min to i64.max)

function f(a Integer, b Integer = 7 zzz) returns Integer
	return a + b
end 'f'

function main() returns ExitCode
	return f(1)
end 'main'
```
```maxoncstderr
error E2010: specs/default-values/default-values.error.param-default-trailing-tokens.maxon:4:37: Expected ')' but got 'zzz'
```

### Error: An exponent without a decimal point is not a float default either

`1e100` is the integer `1` followed by the identifier `e100` — a float literal must contain a decimal
point. Dropped, it made `b Real = 1e100` default to `1`: a hundred orders of magnitude, silently.
Write `1.0e100`.

<!-- test: default-values.error.param-default-exponent-without-point -->
```maxon
typealias Real = float(f64.min to f64.max)

function f(a Real, b Real = 1 e100) returns Real
	return a + b
end 'f'

function main() returns ExitCode
	print("{f(1.0)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2010: specs/default-values/default-values.error.param-default-exponent-without-point.maxon:4:31: Expected ')' but got 'e100'
```

### A defaulted first parameter may be named

<!-- test: default-values.a-defaulted-first-parameter-may-be-named -->
```maxon
typealias Integer = int(i64.min to i64.max)

function connect(port Integer = 80, retries Integer = 3)
	print("port={port} retries={retries}\n")
end 'connect'

function main() returns ExitCode
	connect()
	connect(8080)
	connect(port: 8080)
	connect(retries: 5)
	connect(retries: 5, port: 1)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
port=80 retries=3
port=8080 retries=3
port=8080 retries=3
port=80 retries=5
port=1 retries=5
```

<!-- test: default-values.a-method-with-a-defaulted-first-parameter-may-name-it -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Probe
	let base as Integer

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'

	function configure(retries Integer = 3, delay Integer = 10) returns String
		return "base={self.base} retries={retries} delay={delay}"
	end 'configure'
end 'Probe'

function main() returns ExitCode
	let p = Probe.create(1)
	let delayed = p.configure(delay: 7)
	let retried = p.configure(retries: 1)
	print("{delayed}\n")
	print("{retried}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
base=1 retries=3 delay=7
base=1 retries=1 delay=10
```

<!-- test: default-values.a-static-create-with-a-defaulted-first-parameter-may-name-it -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Grid
	export let size as Integer
	export let fill as Integer

	static function create(size Integer = 4, fill Integer = 0) returns Self
		return Self{size: size, fill: fill}
	end 'create'
end 'Grid'

function main() returns ExitCode
	let g = Grid.create(fill: 1)
	print("size={g.size} fill={g.fill}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
size=4 fill=1
```

<!-- test: default-values.an-omitted-defaulted-first-parameter-lets-a-required-one-be-named-first -->
```maxon
typealias Integer = int(i64.min to i64.max)

function place(a Integer = 1, b Integer) returns Integer
	return try a * 10 + b otherwise panic("out of range")
end 'place'

function main() returns ExitCode
	let omitted = place(b: 2)
	let given = place(5, b: 2)
	print("{omitted} {given}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
12 52
```

<!-- test: default-values.an-async-call-may-name-a-defaulted-first-parameter -->
```maxon
typealias Integer = int(i64.min to i64.max)

function fetch(retries Integer = 3, delay Integer = 10) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return try retries * 100 + delay otherwise panic("out of range")
end 'fetch'

function main() returns ExitCode
	let promise = async fetch(retries: 5)
	let result = await promise
	print("{result}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
510
```

<!-- test: default-values.a-local-may-name-a-defaulted-first-parameter -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Scaler
	export let factor as Integer
	export let offset as Integer

	static function make(scale Integer = 1, offset Integer = 0) returns Scaler
		return Self{factor: try scale * 2 otherwise panic("out of range"), offset: offset}
	end 'make'
end 'Scaler'

function main() returns ExitCode
	let tripled = Scaler.make(scale: 3)
	print("{tripled.factor} {tripled.offset}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6 0
```

<!-- test: default-values.a-generic-function-with-a-defaulted-first-parameter-may-name-it -->
```maxon
typealias Integer = int(i64.min to i64.max)

function pick(times Integer = 1, item T) uses T returns T where T implements Copyable
	print("times={times}\n")
	return item.clone()
end 'pick'

function main() returns ExitCode
	let s = pick(item: "x")
	let n = pick(times: 2, item: 7 as Integer)
	print("{s} {n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
times=1
times=2
x 7
```

<!-- test: default-values.a-generic-types-create-with-a-defaulted-first-parameter-may-name-it -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Crate uses T
	export let size as Integer
	export var item as T

	static function create(size Integer = 1, item T) returns Self where T implements Copyable
		return Self{size: size, item: item.clone()}
	end 'create'
end 'Crate'

typealias StringCrate = Crate with String

function main() returns ExitCode
	let c = StringCrate.create(item: "s")
	let d = StringCrate.create(size: 3, item: "t")
	print("{c.size} {c.item}\n{d.size} {d.item}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 s
3 t
```

### Error: A required first parameter stays positional

<!-- test: default-values.error.a-required-first-parameter-is-still-positional -->
```maxon
typealias Integer = int(i64.min to i64.max)

function shift(a Integer, b Integer = 2) returns Integer
	return try a + b otherwise panic("out of range")
end 'shift'

function main() returns ExitCode
	return shift(a: 1, b: 3)
end 'main'
```
```maxoncstderr
error E2052: <fragment>:9:15: the first argument cannot be named because its parameter has no default
```

<!-- test: default-values.error.a-module-scope-constant-may-not-name-a-required-first-parameter -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Window
	export let width as Integer
	export let height as Integer

	static function make(width Integer, height Integer = 1) returns Window
		return Self{width: width, height: height}
	end 'make'
end 'Window'

let wide = Window.make(width: 8, height: 2)

function main() returns ExitCode
	print("{wide.width} {wide.height}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2052: <fragment>:13:24: the first argument cannot be named because its parameter has no default
```

<!-- test: default-values.error.a-callee-without-defaults-keeps-its-first-argument-positional -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Couple
	let a as Integer
	let b as Integer

	static function create(a Integer, b Integer) returns Self
		return Self{a: a, b: b}
	end 'create'

	function combine(first Integer, second Integer) returns Integer
		return try a + b + first + second otherwise panic("out of range")
	end 'combine'
end 'Couple'

function main() returns ExitCode
	let p = Couple.create(1, b: 2)
	return p.combine(first: 3, second: 4)
end 'main'
```
```maxoncstderr
error E2052: <fragment>:19:19: the first argument cannot be named because its parameter has no default
```

### What an omitted default reads

What a default reads of its function's type parameters, the function that leaves the argument out reads too, at the call's
type arguments. The omitted form and the written form of a default have the same verdict.

<!-- test: default-values.error.an-omitted-default-that-builds-a-value-grows-the-recursion -->
The default builds a value of `Probe with A`, so `go` reads `A`, and its recursion grows `A` without end.
```maxon
typealias Tag = int(0 to 1000000)

type Probe uses U
	var k as Tag

	static function read() returns Tag
		let p = Self{k: 4}
		return p.k
	end 'read'
end 'Probe'

type Third uses B
	typealias P = Probe with B

	static function c(n Tag, m Tag = P.read()) returns Tag
		return m if n > 0 else 0
	end 'c'
end 'Third'

type Wrap uses T
	var inner as T
end 'Wrap'

type Grow uses A
	typealias T = Third with A
	typealias W = Wrap with A
	typealias G = Grow with W

	static function go(n Tag) returns Tag
		if n == 0 then return T.c(1)
		return G.go(n - 1)
	end 'go'
end 'Grow'

typealias Counted = Grow with Tag

function main() returns ExitCode
	print("{Counted.go(3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/default-values/default-values.error.an-omitted-default-that-builds-a-value-grows-the-recursion.maxon:32:10: Unsupported: 'Grow.go' is called on an instance of 'Grow' whose type arguments build on the type parameters of 'Grow', and whose methods reach 'Grow' again — so composing its layout descriptor at a concrete instantiation would build an unbounded chain of ever-deeper instances. Give that type argument a concrete type, or pass the value it wraps as a type parameter of its own
```

<!-- test: default-values.error.an-omitted-default-that-builds-a-value-grows-the-recursion-across-modules -->
```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export type Probe uses U
	export var k as Tag

	export static function read() returns Tag
		let p = Self{k: 4}
		return p.k
	end 'read'
end 'Probe'

export type Third uses B
	export typealias P = Probe with B

	export static function c(n Tag, m Tag = P.read()) returns Tag
		return m if n > 0 else 0
	end 'c'
end 'Third'

// --- file: main.maxon
type Wrap uses T
	var inner as T
end 'Wrap'

type Grow uses A
	typealias T = lib.Third with A
	typealias W = Wrap with A
	typealias G = Grow with W

	static function go(n lib.Tag) returns lib.Tag
		if n == 0 then return T.c(1)
		return G.go(n - 1)
	end 'go'
end 'Grow'

typealias Counted = Grow with lib.Tag

function main() returns ExitCode
	print("{Counted.go(3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/default-values/default-values.error.an-omitted-default-that-builds-a-value-grows-the-recursion-across-modules.maxon:34:10: Unsupported: 'Grow.go' is called on an instance of 'Grow' whose type arguments build on the type parameters of 'Grow', and whose methods reach 'Grow' again — so composing its layout descriptor at a concrete instantiation would build an unbounded chain of ever-deeper instances. Give that type argument a concrete type, or pass the value it wraps as a type parameter of its own
```

<!-- test: default-values.error.a-written-default-that-builds-a-value-grows-the-recursion -->
```maxon
typealias Tag = int(0 to 1000000)

type Probe uses U
	var k as Tag

	static function read() returns Tag
		let p = Self{k: 4}
		return p.k
	end 'read'
end 'Probe'

type Third uses B
	typealias P = Probe with B

	static function c(n Tag, m Tag = P.read()) returns Tag
		return m if n > 0 else 0
	end 'c'
end 'Third'

type Wrap uses T
	var inner as T
end 'Wrap'

type Grow uses A
	typealias T = Third with A
	typealias W = Wrap with A
	typealias G = Grow with W
	typealias Q = Probe with A

	static function go(n Tag) returns Tag
		if n == 0 then return T.c(1, m: Q.read())
		return G.go(n - 1)
	end 'go'
end 'Grow'

typealias Counted = Grow with Tag

function main() returns ExitCode
	print("{Counted.go(3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/default-values/default-values.error.a-written-default-that-builds-a-value-grows-the-recursion.maxon:33:10: Unsupported: 'Grow.go' is called on an instance of 'Grow' whose type arguments build on the type parameters of 'Grow', and whose methods reach 'Grow' again — so composing its layout descriptor at a concrete instantiation would build an unbounded chain of ever-deeper instances. Give that type argument a concrete type, or pass the value it wraps as a type parameter of its own
```

<!-- test: default-values.error.a-written-default-that-builds-a-value-grows-the-recursion-across-modules -->
```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export type Probe uses U
	export var k as Tag

	export static function read() returns Tag
		let p = Self{k: 4}
		return p.k
	end 'read'
end 'Probe'

export type Third uses B
	export typealias P = Probe with B

	export static function c(n Tag, m Tag = P.read()) returns Tag
		return m if n > 0 else 0
	end 'c'
end 'Third'

// --- file: main.maxon
type Wrap uses T
	var inner as T
end 'Wrap'

type Grow uses A
	typealias T = lib.Third with A
	typealias W = Wrap with A
	typealias G = Grow with W
	typealias Q = lib.Probe with A

	static function go(n lib.Tag) returns lib.Tag
		if n == 0 then return T.c(1, m: Q.read())
		return G.go(n - 1)
	end 'go'
end 'Grow'

typealias Counted = Grow with lib.Tag

function main() returns ExitCode
	print("{Counted.go(3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/default-values/default-values.error.a-written-default-that-builds-a-value-grows-the-recursion-across-modules.maxon:35:10: Unsupported: 'Grow.go' is called on an instance of 'Grow' whose type arguments build on the type parameters of 'Grow', and whose methods reach 'Grow' again — so composing its layout descriptor at a concrete instantiation would build an unbounded chain of ever-deeper instances. Give that type argument a concrete type, or pass the value it wraps as a type parameter of its own
```

<!-- test: default-values.error.an-omitted-default-that-reads-a-size-grows-the-recursion -->
```maxon
typealias Tag = int(0 to 1000000)

type Probe uses U
	var k as Tag

	static function read() returns Tag
		return try sizeof(U) as Tag otherwise 0
	end 'read'
end 'Probe'

type Third uses B
	typealias P = Probe with B

	static function c(n Tag, m Tag = P.read()) returns Tag
		return m if n > 0 else 0
	end 'c'
end 'Third'

type Wrap uses T
	var inner as T
end 'Wrap'

type Grow uses A
	typealias T = Third with A
	typealias W = Wrap with A
	typealias G = Grow with W

	static function go(n Tag) returns Tag
		if n == 0 then return T.c(1)
		return G.go(n - 1)
	end 'go'
end 'Grow'

typealias Counted = Grow with Tag

function main() returns ExitCode
	print("{Counted.go(3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/default-values/default-values.error.an-omitted-default-that-reads-a-size-grows-the-recursion.maxon:31:10: Unsupported: 'Grow.go' is called on an instance of 'Grow' whose type arguments build on the type parameters of 'Grow', and whose methods reach 'Grow' again — so composing its layout descriptor at a concrete instantiation would build an unbounded chain of ever-deeper instances. Give that type argument a concrete type, or pass the value it wraps as a type parameter of its own
```

<!-- test: default-values.error.an-omitted-default-that-reads-a-size-grows-the-recursion-across-modules -->
```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export type Probe uses U
	export var k as Tag

	export static function read() returns Tag
		return try sizeof(U) as Tag otherwise 0
	end 'read'
end 'Probe'

export type Third uses B
	export typealias P = Probe with B

	export static function c(n Tag, m Tag = P.read()) returns Tag
		return m if n > 0 else 0
	end 'c'
end 'Third'

// --- file: main.maxon
type Wrap uses T
	var inner as T
end 'Wrap'

type Grow uses A
	typealias T = lib.Third with A
	typealias W = Wrap with A
	typealias G = Grow with W

	static function go(n lib.Tag) returns lib.Tag
		if n == 0 then return T.c(1)
		return G.go(n - 1)
	end 'go'
end 'Grow'

typealias Counted = Grow with lib.Tag

function main() returns ExitCode
	print("{Counted.go(3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/default-values/default-values.error.an-omitted-default-that-reads-a-size-grows-the-recursion-across-modules.maxon:33:10: Unsupported: 'Grow.go' is called on an instance of 'Grow' whose type arguments build on the type parameters of 'Grow', and whose methods reach 'Grow' again — so composing its layout descriptor at a concrete instantiation would build an unbounded chain of ever-deeper instances. Give that type argument a concrete type, or pass the value it wraps as a type parameter of its own
```

<!-- test: default-values.error.a-written-default-that-reads-a-size-grows-the-recursion -->
```maxon
typealias Tag = int(0 to 1000000)

type Probe uses U
	var k as Tag

	static function read() returns Tag
		return try sizeof(U) as Tag otherwise 0
	end 'read'
end 'Probe'

type Third uses B
	typealias P = Probe with B

	static function c(n Tag, m Tag = P.read()) returns Tag
		return m if n > 0 else 0
	end 'c'
end 'Third'

type Wrap uses T
	var inner as T
end 'Wrap'

type Grow uses A
	typealias T = Third with A
	typealias W = Wrap with A
	typealias G = Grow with W
	typealias Q = Probe with A

	static function go(n Tag) returns Tag
		if n == 0 then return T.c(1, m: Q.read())
		return G.go(n - 1)
	end 'go'
end 'Grow'

typealias Counted = Grow with Tag

function main() returns ExitCode
	print("{Counted.go(3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/default-values/default-values.error.a-written-default-that-reads-a-size-grows-the-recursion.maxon:32:10: Unsupported: 'Grow.go' is called on an instance of 'Grow' whose type arguments build on the type parameters of 'Grow', and whose methods reach 'Grow' again — so composing its layout descriptor at a concrete instantiation would build an unbounded chain of ever-deeper instances. Give that type argument a concrete type, or pass the value it wraps as a type parameter of its own
```

<!-- test: default-values.error.a-written-default-that-reads-a-size-grows-the-recursion-across-modules -->
```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export type Probe uses U
	export var k as Tag

	export static function read() returns Tag
		return try sizeof(U) as Tag otherwise 0
	end 'read'
end 'Probe'

export type Third uses B
	export typealias P = Probe with B

	export static function c(n Tag, m Tag = P.read()) returns Tag
		return m if n > 0 else 0
	end 'c'
end 'Third'

// --- file: main.maxon
type Wrap uses T
	var inner as T
end 'Wrap'

type Grow uses A
	typealias T = lib.Third with A
	typealias W = Wrap with A
	typealias G = Grow with W
	typealias Q = lib.Probe with A

	static function go(n lib.Tag) returns lib.Tag
		if n == 0 then return T.c(1, m: Q.read())
		return G.go(n - 1)
	end 'go'
end 'Grow'

typealias Counted = Grow with lib.Tag

function main() returns ExitCode
	print("{Counted.go(3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/default-values/default-values.error.a-written-default-that-reads-a-size-grows-the-recursion-across-modules.maxon:34:10: Unsupported: 'Grow.go' is called on an instance of 'Grow' whose type arguments build on the type parameters of 'Grow', and whose methods reach 'Grow' again — so composing its layout descriptor at a concrete instantiation would build an unbounded chain of ever-deeper instances. Give that type argument a concrete type, or pass the value it wraps as a type parameter of its own
```

<!-- test: default-values.a-default-that-reads-nothing-leaves-a-recursion-finite -->
A default that reads no parameter leaves the recursion, which grows only `A`, one instance.
```maxon
typealias Tag = int(0 to 1000000)

type Probe uses U
	var k as Tag

	static function read() returns Tag
		return 4
	end 'read'
end 'Probe'

type Third uses B
	typealias P = Probe with B

	static function c(n Tag, m Tag = P.read()) returns Tag
		return m if n > 0 else 0
	end 'c'
end 'Third'

type Wrap uses T
	var inner as T
end 'Wrap'

type Grow uses A
	typealias T = Third with A
	typealias W = Wrap with A
	typealias G = Grow with W
	typealias Q = Probe with A

	static function go(n Tag) returns Tag
		if n == 0 'base'
			print("{T.c(1)} {T.c(1, m: Q.read())}\n")
			return 0
		end 'base'
		return G.go(n - 1)
	end 'go'
end 'Grow'

typealias Counted = Grow with Tag

function main() returns ExitCode
	_ = Counted.go(3)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 4
```

<!-- test: default-values.a-default-that-reads-nothing-leaves-a-recursion-finite-across-modules -->
```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export type Probe uses U
	export var k as Tag

	export static function read() returns Tag
		return 4
	end 'read'
end 'Probe'

export type Third uses B
	export typealias P = Probe with B

	export static function c(n Tag, m Tag = P.read()) returns Tag
		return m if n > 0 else 0
	end 'c'
end 'Third'

// --- file: main.maxon
type Wrap uses T
	var inner as T
end 'Wrap'

type Grow uses A
	typealias T = lib.Third with A
	typealias W = Wrap with A
	typealias G = Grow with W
	typealias Q = lib.Probe with A

	static function go(n lib.Tag) returns lib.Tag
		if n == 0 'base'
			print("{T.c(1)} {T.c(1, m: Q.read())}\n")
			return 0
		end 'base'
		return G.go(n - 1)
	end 'go'
end 'Grow'

typealias Counted = Grow with lib.Tag

function main() returns ExitCode
	_ = Counted.go(3)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 4
```

<!-- test: default-values.a-default-builds-what-its-caller-is-bound-to -->
```maxon
typealias Tag = int(0 to 1000000)

interface Tap
	function tap() returns Tag
end 'Tap'

type Quiet implements Tap
	var n as Tag

	static function make() returns Self
		return Self{n: 5}
	end 'make'

	function tap() returns Tag
		return self.n
	end 'tap'
end 'Quiet'

type Probe uses U where U implements Tap, U implements Droppable
	var k as Tag

	static function make() returns Self
		return Self{k: 7}
	end 'make'

	function run(consumes x U) returns Tag
		return x.tap() if self.k == 7 else 0
	end 'run'
end 'Probe'

type Third uses B where B implements Tap, B implements Droppable
	typealias P = Probe with B
	var k as Tag

	static function make() returns Self
		return Self{k: 0}
	end 'make'

	static function c(consumes x B, m P = P.make()) returns Tag
		return m.run(x)
	end 'c'

	function d(consumes x B, m P = P.make()) returns Tag
		return m.run(x) if self.k == 0 else 1
	end 'd'
end 'Third'

typealias Q = Third with Quiet

typealias QP = Probe with Quiet

type Outer uses A where A implements Tap, A implements Droppable
	typealias T = Third with A
	typealias AP = Probe with A
	var k as Tag

	static function first(consumes x A) returns Tag
		return T.c(x)
	end 'first'

	static function firstWritten(consumes x A) returns Tag
		return T.c(x, m: AP.make())
	end 'firstWritten'

	static function second(consumes x A) returns Tag
		let t = T.make()
		return t.d(x)
	end 'second'

	static function secondWritten(consumes x A) returns Tag
		let t = T.make()
		return t.d(x, m: AP.make())
	end 'secondWritten'
end 'Outer'

typealias O = Outer with Quiet

function main() returns ExitCode
	let q = Q.make()
	print("{Q.c(Quiet.make())} {q.d(Quiet.make())} {O.first(Quiet.make())} {O.second(Quiet.make())}\n")
	print("{Q.c(Quiet.make(), m: QP.make())} {q.d(Quiet.make(), m: QP.make())} {O.firstWritten(Quiet.make())} {O.secondWritten(Quiet.make())}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 5 5 5
5 5 5 5
```

<!-- test: default-values.a-default-builds-what-its-caller-is-bound-to-across-modules -->
```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export interface Tap
	function tap() returns Tag
end 'Tap'

export type Quiet implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 5}
	end 'make'

	export function tap() returns Tag
		return self.n
	end 'tap'
end 'Quiet'

export type Probe uses U where U implements Tap, U implements Droppable
	export var k as Tag

	export static function make() returns Self
		return Self{k: 7}
	end 'make'

	export function run(consumes x U) returns Tag
		return x.tap() if self.k == 7 else 0
	end 'run'
end 'Probe'

export type Third uses B where B implements Tap, B implements Droppable
	export typealias P = Probe with B
	export var k as Tag

	export static function make() returns Self
		return Self{k: 0}
	end 'make'

	export static function c(consumes x B, m P = P.make()) returns Tag
		return m.run(x)
	end 'c'

	export function d(consumes x B, m P = P.make()) returns Tag
		return m.run(x) if self.k == 0 else 1
	end 'd'
end 'Third'

// --- file: main.maxon
typealias Q = lib.Third with lib.Quiet

typealias QP = lib.Probe with lib.Quiet

type Outer uses A where A implements lib.Tap, A implements Droppable
	typealias T = lib.Third with A
	typealias AP = lib.Probe with A
	var k as lib.Tag

	static function first(consumes x A) returns lib.Tag
		return T.c(x)
	end 'first'

	static function firstWritten(consumes x A) returns lib.Tag
		return T.c(x, m: AP.make())
	end 'firstWritten'

	static function second(consumes x A) returns lib.Tag
		let t = T.make()
		return t.d(x)
	end 'second'

	static function secondWritten(consumes x A) returns lib.Tag
		let t = T.make()
		return t.d(x, m: AP.make())
	end 'secondWritten'
end 'Outer'

typealias O = Outer with lib.Quiet

function main() returns ExitCode
	let q = Q.make()
	print("{Q.c(lib.Quiet.make())} {q.d(lib.Quiet.make())} {O.first(lib.Quiet.make())} {O.second(lib.Quiet.make())}\n")
	print("{Q.c(lib.Quiet.make(), m: QP.make())} {q.d(lib.Quiet.make(), m: QP.make())} {O.firstWritten(lib.Quiet.make())} {O.secondWritten(lib.Quiet.make())}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 5 5 5
5 5 5 5
```

<!-- test: default-values.a-caller-reads-the-size-its-omitted-default-reads -->
```maxon
interface Tap
	function tap() returns String
end 'Tap'

type Quiet implements Tap
	var n as FullRangeInt

	static function make() returns Self
		return Self{n: 5}
	end 'make'

	function tap() returns String
		return "q"
	end 'tap'
end 'Quiet'

type Loud implements Tap
	var n as FullRangeInt
	var s as String

	static function make() returns Self
		return Self{n: 9, s: "x"}
	end 'make'

	function tap() returns String
		return "L"
	end 'tap'
end 'Loud'

type Each uses U
	var k as FullRangeInt

	static function size() returns String where U implements Tap
		return "s{sizeof(U)}"
	end 'size'

	static function sizeU() returns String
		return "u{sizeof(U)}"
	end 'sizeU'
end 'Each'

type Third uses B
	typealias P = Each with B

	static function d(n String = P.sizeU()) returns String
		return "{n}"
	end 'd'
end 'Third'

type Fourth uses C
	typealias TT = Third with C
	typealias PC = Each with C

	static function e() returns String
		return TT.d()
	end 'e'

	static function written() returns String
		return TT.d(n: PC.sizeU())
	end 'written'
end 'Fourth'

typealias Q = Fourth with Quiet

typealias L = Fourth with Loud

function main() returns ExitCode
	print("{Q.e()} {L.e()}\n")
	print("{Q.written()} {L.written()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
u8 u16
u8 u16
```

<!-- test: default-values.a-caller-reads-the-size-its-omitted-default-reads-across-modules -->
```maxon
// --- file: lib/lib.maxon
export interface Tap
	function tap() returns String
end 'Tap'

export type Quiet implements Tap
	export var n as FullRangeInt

	export static function make() returns Self
		return Self{n: 5}
	end 'make'

	export function tap() returns String
		return "q"
	end 'tap'
end 'Quiet'

export type Loud implements Tap
	export var n as FullRangeInt
	export var s as String

	export static function make() returns Self
		return Self{n: 9, s: "x"}
	end 'make'

	export function tap() returns String
		return "L"
	end 'tap'
end 'Loud'

export type Each uses U
	export var k as FullRangeInt

	export static function size() returns String where U implements Tap
		return "s{sizeof(U)}"
	end 'size'

	export static function sizeU() returns String
		return "u{sizeof(U)}"
	end 'sizeU'
end 'Each'

export type Third uses B
	export typealias P = Each with B

	export static function d(n String = P.sizeU()) returns String
		return "{n}"
	end 'd'
end 'Third'

export type Fourth uses C
	typealias TT = Third with C
	typealias PC = Each with C

	export static function e() returns String
		return TT.d()
	end 'e'

	export static function written() returns String
		return TT.d(n: PC.sizeU())
	end 'written'
end 'Fourth'

// --- file: main.maxon
typealias Q = lib.Fourth with lib.Quiet

typealias L = lib.Fourth with lib.Loud

function main() returns ExitCode
	print("{Q.e()} {L.e()}\n")
	print("{Q.written()} {L.written()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
u8 u16
u8 u16
```

<!-- test: default-values.a-caller-is-given-the-bound-its-omitted-default-calls-through -->
```maxon
interface Tap
	function tap() returns String
end 'Tap'

type Quiet implements Tap
	var n as FullRangeInt

	static function make() returns Self
		return Self{n: 5}
	end 'make'

	function tap() returns String
		return "q"
	end 'tap'
end 'Quiet'

type Loud implements Tap
	var n as FullRangeInt
	var s as String

	static function make() returns Self
		return Self{n: 9, s: "x"}
	end 'make'

	function tap() returns String
		return "L"
	end 'tap'
end 'Loud'

type Each uses U
	var k as FullRangeInt

	static function size() returns String where U implements Tap
		return "s{sizeof(U)}"
	end 'size'

	static function sizeU() returns String
		return "u{sizeof(U)}"
	end 'sizeU'
end 'Each'

type Third uses B where B implements Tap, B implements Droppable
	typealias P = Each with B

	static function d(n String = P.size()) returns String
		return "{n}"
	end 'd'
end 'Third'

type Fourth uses C where C implements Tap, C implements Droppable
	typealias TT = Third with C
	typealias PC = Each with C

	static function e() returns String
		return TT.d()
	end 'e'

	static function written() returns String
		return TT.d(n: PC.size())
	end 'written'
end 'Fourth'

typealias Q = Fourth with Quiet

typealias L = Fourth with Loud

function main() returns ExitCode
	print("{Q.e()} {L.e()}\n")
	print("{Q.written()} {L.written()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
s8 s16
s8 s16
```

<!-- test: default-values.a-caller-is-given-the-bound-its-omitted-default-calls-through-across-modules -->
```maxon
// --- file: lib/lib.maxon
export interface Tap
	function tap() returns String
end 'Tap'

export type Quiet implements Tap
	export var n as FullRangeInt

	export static function make() returns Self
		return Self{n: 5}
	end 'make'

	export function tap() returns String
		return "q"
	end 'tap'
end 'Quiet'

export type Loud implements Tap
	export var n as FullRangeInt
	export var s as String

	export static function make() returns Self
		return Self{n: 9, s: "x"}
	end 'make'

	export function tap() returns String
		return "L"
	end 'tap'
end 'Loud'

export type Each uses U
	export var k as FullRangeInt

	export static function size() returns String where U implements Tap
		return "s{sizeof(U)}"
	end 'size'

	export static function sizeU() returns String
		return "u{sizeof(U)}"
	end 'sizeU'
end 'Each'

export type Third uses B where B implements Tap, B implements Droppable
	export typealias P = Each with B

	export static function d(n String = P.size()) returns String
		return "{n}"
	end 'd'
end 'Third'

export type Fourth uses C where C implements Tap, C implements Droppable
	typealias TT = Third with C
	typealias PC = Each with C

	export static function e() returns String
		return TT.d()
	end 'e'

	export static function written() returns String
		return TT.d(n: PC.size())
	end 'written'
end 'Fourth'

// --- file: main.maxon
typealias Q = lib.Fourth with lib.Quiet

typealias L = lib.Fourth with lib.Loud

function main() returns ExitCode
	print("{Q.e()} {L.e()}\n")
	print("{Q.written()} {L.written()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
s8 s16
s8 s16
```

<!-- test: default-values.a-default-that-omits-a-default-is-read-through-both -->
```maxon
interface Tap
	function tap() returns String
end 'Tap'

type Quiet implements Tap
	var n as FullRangeInt

	static function make() returns Self
		return Self{n: 5}
	end 'make'

	function tap() returns String
		return "q"
	end 'tap'
end 'Quiet'

type Loud implements Tap
	var n as FullRangeInt
	var s as String

	static function make() returns Self
		return Self{n: 9, s: "x"}
	end 'make'

	function tap() returns String
		return "L"
	end 'tap'
end 'Loud'

type Each uses U
	var k as FullRangeInt

	static function size() returns String where U implements Tap
		return "s{sizeof(U)}"
	end 'size'

	static function sizeU() returns String
		return "u{sizeof(U)}"
	end 'sizeU'
end 'Each'

type Third uses B where B implements Tap, B implements Droppable
	typealias P = Each with B

	static function d(n String = P.size()) returns String
		return "{n}"
	end 'd'
end 'Third'

type Fourth uses C where C implements Tap, C implements Droppable
	typealias TT = Third with C
	typealias TL = Third with Loud

	static function e(t String = TT.d(), u String = TL.d(), v String = TT.d(n: TL.d())) returns String
		return "{t}{u}{v}"
	end 'e'
end 'Fourth'

type Fifth uses D where D implements Tap, D implements Droppable
	typealias TT = Fourth with D
	typealias PD = Each with D
	typealias PL = Each with Loud

	static function e() returns String
		return "[{TT.e()}]"
	end 'e'

	static function written() returns String
		return "[{TT.e(t: PD.size(), u: PL.size(), v: PL.size())}]"
	end 'written'
end 'Fifth'

typealias Q = Fifth with Quiet

typealias L = Fifth with Loud

function main() returns ExitCode
	print("{Q.e()} {L.e()}\n")
	print("{Q.written()} {L.written()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[s8s16s16] [s16s16s16]
[s8s16s16] [s16s16s16]
```

<!-- test: default-values.a-default-that-omits-a-default-is-read-through-both-across-modules -->
```maxon
// --- file: lib/lib.maxon
export interface Tap
	function tap() returns String
end 'Tap'

export type Quiet implements Tap
	export var n as FullRangeInt

	export static function make() returns Self
		return Self{n: 5}
	end 'make'

	export function tap() returns String
		return "q"
	end 'tap'
end 'Quiet'

export type Loud implements Tap
	export var n as FullRangeInt
	export var s as String

	export static function make() returns Self
		return Self{n: 9, s: "x"}
	end 'make'

	export function tap() returns String
		return "L"
	end 'tap'
end 'Loud'

export type Each uses U
	export var k as FullRangeInt

	export static function size() returns String where U implements Tap
		return "s{sizeof(U)}"
	end 'size'

	export static function sizeU() returns String
		return "u{sizeof(U)}"
	end 'sizeU'
end 'Each'

export type Third uses B where B implements Tap, B implements Droppable
	export typealias P = Each with B

	export static function d(n String = P.size()) returns String
		return "{n}"
	end 'd'
end 'Third'

export type Fourth uses C where C implements Tap, C implements Droppable
	typealias TT = Third with C
	typealias TL = Third with Loud

	export static function e(t String = TT.d(), u String = TL.d(), v String = TT.d(n: TL.d())) returns String
		return "{t}{u}{v}"
	end 'e'
end 'Fourth'

export type Fifth uses D where D implements Tap, D implements Droppable
	typealias TT = Fourth with D
	typealias PD = Each with D
	typealias PL = Each with Loud

	export static function e() returns String
		return "[{TT.e()}]"
	end 'e'

	export static function written() returns String
		return "[{TT.e(t: PD.size(), u: PL.size(), v: PL.size())}]"
	end 'written'
end 'Fifth'

// --- file: main.maxon
typealias Q = lib.Fifth with lib.Quiet

typealias L = lib.Fifth with lib.Loud

function main() returns ExitCode
	print("{Q.e()} {L.e()}\n")
	print("{Q.written()} {L.written()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[s8s16s16] [s16s16s16]
[s8s16s16] [s16s16s16]
```

<!-- test: default-values.error.an-omitted-default-reads-a-parameter-nothing-binds -->
Nothing binds `C` at a call through the bare name, and the default it leaves out reads it.
```maxon
interface Tap
	function tap() returns String
end 'Tap'

type Quiet implements Tap
	var n as FullRangeInt

	static function make() returns Self
		return Self{n: 5}
	end 'make'

	function tap() returns String
		return "q"
	end 'tap'
end 'Quiet'

type Loud implements Tap
	var n as FullRangeInt
	var s as String

	static function make() returns Self
		return Self{n: 9, s: "x"}
	end 'make'

	function tap() returns String
		return "L"
	end 'tap'
end 'Loud'

type Each uses U
	var k as FullRangeInt

	static function size() returns String where U implements Tap
		return "s{sizeof(U)}"
	end 'size'

	static function sizeU() returns String
		return "u{sizeof(U)}"
	end 'sizeU'
end 'Each'

type Third uses B, C where B implements Tap, B implements Droppable, C implements Tap, C implements Droppable
	typealias P = Each with C

	static function sz(x B, n String = P.size()) returns String
		return "{n}{x.tap()}"
	end 'sz'
end 'Third'

function main() returns ExitCode
	print("{Third.sz(Quiet.make())}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3162: specs/default-values/default-values.error.an-omitted-default-reads-a-parameter-nothing-binds.maxon:52:16: 'Third' is named without type arguments and nothing binds its parameter 'C', so 'Third.sz' has no layout descriptor to be handed: the base has none, and neither does this function. Name the instance with a typealias, giving each of its parameters a type argument
```

<!-- test: default-values.error.an-omitted-default-reads-a-parameter-nothing-binds-across-modules -->
```maxon
// --- file: lib/lib.maxon
export interface Tap
	function tap() returns String
end 'Tap'

export type Quiet implements Tap
	export var n as FullRangeInt

	export static function make() returns Self
		return Self{n: 5}
	end 'make'

	export function tap() returns String
		return "q"
	end 'tap'
end 'Quiet'

export type Loud implements Tap
	export var n as FullRangeInt
	export var s as String

	export static function make() returns Self
		return Self{n: 9, s: "x"}
	end 'make'

	export function tap() returns String
		return "L"
	end 'tap'
end 'Loud'

export type Each uses U
	export var k as FullRangeInt

	export static function size() returns String where U implements Tap
		return "s{sizeof(U)}"
	end 'size'

	export static function sizeU() returns String
		return "u{sizeof(U)}"
	end 'sizeU'
end 'Each'

export type Third uses B, C where B implements Tap, B implements Droppable, C implements Tap, C implements Droppable
	export typealias P = Each with C

	export static function sz(x B, n String = P.size()) returns String
		return "{n}{x.tap()}"
	end 'sz'
end 'Third'

// --- file: main.maxon
function main() returns ExitCode
	print("{lib.Third.sz(lib.Quiet.make())}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3162: specs/default-values/default-values.error.an-omitted-default-reads-a-parameter-nothing-binds-across-modules.maxon:54:20: 'Third' is named without type arguments and nothing binds its parameter 'C', so 'Third.sz' has no layout descriptor to be handed: the base has none, and neither does this function. Name the instance with a typealias, giving each of its parameters a type argument
```

<!-- test: default-values.error.a-written-default-reads-a-parameter-nothing-binds -->
```maxon
interface Tap
	function tap() returns String
end 'Tap'

type Quiet implements Tap
	var n as FullRangeInt

	static function make() returns Self
		return Self{n: 5}
	end 'make'

	function tap() returns String
		return "q"
	end 'tap'
end 'Quiet'

type Loud implements Tap
	var n as FullRangeInt
	var s as String

	static function make() returns Self
		return Self{n: 9, s: "x"}
	end 'make'

	function tap() returns String
		return "L"
	end 'tap'
end 'Loud'

type Each uses U
	var k as FullRangeInt

	static function size() returns String where U implements Tap
		return "s{sizeof(U)}"
	end 'size'

	static function sizeU() returns String
		return "u{sizeof(U)}"
	end 'sizeU'
end 'Each'

type Third uses B, C where B implements Tap, B implements Droppable, C implements Tap, C implements Droppable
	typealias P = Each with C

	static function sz(x B, n String = P.size()) returns String
		return "{n}{x.tap()}"
	end 'sz'
end 'Third'

function main() returns ExitCode
	print("{Third.sz(Quiet.make(), n: Each.size())}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3162: specs/default-values/default-values.error.a-written-default-reads-a-parameter-nothing-binds.maxon:52:41: 'Each' is named without type arguments and nothing binds its parameter 'U', so 'Each.size' has no layout descriptor to be handed: the base has none, and neither does this function. Name the instance with a typealias, giving each of its parameters a type argument
```

<!-- test: default-values.error.a-written-default-reads-a-parameter-nothing-binds-across-modules -->
```maxon
// --- file: lib/lib.maxon
export interface Tap
	function tap() returns String
end 'Tap'

export type Quiet implements Tap
	export var n as FullRangeInt

	export static function make() returns Self
		return Self{n: 5}
	end 'make'

	export function tap() returns String
		return "q"
	end 'tap'
end 'Quiet'

export type Loud implements Tap
	export var n as FullRangeInt
	export var s as String

	export static function make() returns Self
		return Self{n: 9, s: "x"}
	end 'make'

	export function tap() returns String
		return "L"
	end 'tap'
end 'Loud'

export type Each uses U
	export var k as FullRangeInt

	export static function size() returns String where U implements Tap
		return "s{sizeof(U)}"
	end 'size'

	export static function sizeU() returns String
		return "u{sizeof(U)}"
	end 'sizeU'
end 'Each'

export type Third uses B, C where B implements Tap, B implements Droppable, C implements Tap, C implements Droppable
	export typealias P = Each with C

	export static function sz(x B, n String = P.size()) returns String
		return "{n}{x.tap()}"
	end 'sz'
end 'Third'

// --- file: main.maxon
function main() returns ExitCode
	print("{lib.Third.sz(lib.Quiet.make(), n: lib.Each.size())}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3162: specs/default-values/default-values.error.a-written-default-reads-a-parameter-nothing-binds-across-modules.maxon:54:53: 'Each' is named without type arguments and nothing binds its parameter 'U', so 'Each.size' has no layout descriptor to be handed: the base has none, and neither does this function. Name the instance with a typealias, giving each of its parameters a type argument
```
