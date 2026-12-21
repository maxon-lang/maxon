---
feature: interface-dispatch
status: stable
keywords: [interface, dispatch, polymorphism, implements]
category: type-system
---

# Interface Dispatch

## Documentation

### Interface-Typed Positions

A value of an interface type holds any conforming value and calls the interface's methods on it. An interface type may stand wherever a type may: a function's or a method's parameter, a function's return, a field, a closure's or a function type's parameter or return, a tuple element, and a requirement's own parameter or return.

```text
interface Drawable
  function draw() returns int
end 'Drawable'

type Circle implements Drawable
  function draw() returns int
    return 1
  end 'draw'
end 'Circle'

function render(item Drawable) returns int
  return item.draw()
end 'render'
```

`render(myCircle)` runs `Circle.draw`; `render(mySquare)` runs `Square.draw`. Which implementation a call reaches is decided by the conformer the value holds, wherever the value came from: a parameter, a return, a field, a tuple element, or either arm of a branch.

### Ownership

An interface value owns the value it holds, so it is dropped with it. Storing a value at an interface type moves or co-owns it by the conformer's own rule, and a field of an interface type that is assigned again releases the value it held.

### Type Safety

At each call site the argument's type must implement the required interface; passing a type that does not is a compile error (E3005), as is returning one from a function declared to return the interface. Arguments of a call through an interface are checked against the requirement as arguments of a direct call are.

### Comparison

`==` between two values held at an interface type is a compile error (E3005).


## Tests

## Tests

## Tests

<!-- test: basic-interface-dispatch -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Greeter
	function greet() returns Integer
end 'Greeter'

type Hello implements Greeter
	let value as Integer

	function greet() returns Integer
		return try value + 1 otherwise panic("out of range")
	end 'greet'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Hello'

function callGreet(g Greeter) returns Integer
	return g.greet()
end 'callGreet'

function main() returns ExitCode
	let h = Hello.create(41)
	return try callGreet(h) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: dispatch-multiple-types -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Scorer
	function score() returns Integer
end 'Scorer'

type Alpha implements Scorer
	let n as Integer

	function score() returns Integer
		return try n * 2 otherwise panic("out of range")
	end 'score'

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Alpha'

type Beta implements Scorer
	let n as Integer

	function score() returns Integer
		return try n * 3 otherwise panic("out of range")
	end 'score'

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Beta'

function getScore(s Scorer) returns Integer
	return s.score()
end 'getScore'

function main() returns ExitCode
	let a = Alpha.create(10)
	let b = Beta.create(10)
	return try getScore(a) + getScore(b) otherwise panic("out of range")
end 'main'
```
```exitcode
50
```


<!-- test: dispatch-void-method -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Printer
	function show()
end 'Printer'

type Thing implements Printer
	let label as Integer

	function show()
		print("{label}\n")
	end 'show'

	static function create(label Integer) returns Self
		return Self{label: label}
	end 'create'
end 'Thing'

function display(p Printer)
	p.show()
end 'display'

function main() returns ExitCode
	let t = Thing.create(99)
	display(t)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
99
```


<!-- test: dispatch-with-method-args -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Adder
	function add(n Integer) returns Integer
end 'Adder'

type Accumulator implements Adder
	let total as Integer

	function add(n Integer) returns Integer
		return try total + n otherwise panic("out of range")
	end 'add'

	static function create(total Integer) returns Self
		return Self{total: total}
	end 'create'
end 'Accumulator'

function addVia(a Adder, n Integer) returns Integer
	return a.add(n)
end 'addVia'

function main() returns ExitCode
	let acc = Accumulator.create(30)
	return try addVia(acc, n: 12) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: dispatch-named-first-arg -->
```maxon

typealias Integer = int(i64.min to i64.max)

// An interface (or type-parameter) method call may name its FIRST argument
// whatever its defaults: the shared body has no concrete callee whose
// declaration could refuse the label, so it binds against the interface.
// A concrete receiver's call raises E2052 at parse time when the method's
// first parameter has no default.
interface Combiner
	function combine(first Integer, second Integer) returns Integer
end 'Combiner'

type Summer implements Combiner
	let bias as Integer

	function combine(first Integer, second Integer) returns Integer
		return try bias + first + second otherwise panic("out of range")
	end 'combine'

	static function create(bias Integer) returns Self
		return Self{bias: bias}
	end 'create'
end 'Summer'

function combineVia(c Combiner) returns Integer
	return c.combine(first: 12, second: 30)
end 'combineVia'

function main() returns ExitCode
	let s = Summer.create(0)
	return try combineVia(s) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: dispatch-error-missing-arg-label -->
The label grammar is the same at an interface dispatch as at a direct call: `parameter-labels` rules that the first argument is positional unless its parameter has a default, and every argument after it must carry a `name:` label. Only the first argument's label is optional here (see `dispatch-named-first-arg`); a dispatch is not a hole in the grammar. The refusal is `E2053`, anchored on the offending argument rather than on the call.
```maxon

typealias Integer = int(i64.min to i64.max)

interface Combiner
	function combine(first Integer, second Integer) returns Integer
end 'Combiner'

type Summer implements Combiner
	let bias as Integer

	function combine(first Integer, second Integer) returns Integer
		return try bias + first + second otherwise panic("out of range")
	end 'combine'

	static function create(bias Integer) returns Self
		return Self{bias: bias}
	end 'create'
end 'Summer'

function combineVia(c Combiner) returns Integer
	return c.combine(12, 30)
end 'combineVia'

function main() returns ExitCode
	let s = Summer.create(0)
	return try combineVia(s) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2053: <fragment>:22:23: the second and later arguments must be named ('name: value')
```


<!-- test: dispatch-error-unknown-arg-label -->
A label that names no parameter of the dispatched requirement is the same error it
is at a direct call. A dispatch path that consumed a label without reading it would
bind `bogus:` to `second` positionally and run — a wrong answer with no diagnostic,
which is the worst of the three ways this can go.

The compiler answers `E3037`, which names the requirement the label failed against.
```maxon

typealias Integer = int(i64.min to i64.max)

interface Combiner
	function combine(first Integer, second Integer) returns Integer
end 'Combiner'

type Summer implements Combiner
	let bias as Integer

	function combine(first Integer, second Integer) returns Integer
		return try bias + first + second otherwise panic("out of range")
	end 'combine'

	static function create(bias Integer) returns Self
		return Self{bias: bias}
	end 'create'
end 'Summer'

function combineVia(c Combiner) returns Integer
	return c.combine(12, bogus: 30)
end 'combineVia'

function main() returns ExitCode
	let s = Summer.create(0)
	return try combineVia(s) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3037: <fragment>:22:23: 'Combiner.combine' has no parameter named 'bogus'
```


<!-- test: dispatch-named-args-out-of-order -->
`parameter-labels` rules that named arguments may be supplied in ANY order, and a
dispatch binds each label to the parameter it NAMES rather than to the parameter at
the argument's source position. Subtraction is deliberately non-commutative so the
binding is observable in the exit code: bound by LABEL this returns 8, bound by
source POSITION it would return -8, which is not an exit code at all.
```maxon

typealias Integer = int(i64.min to i64.max)

interface Subtractor
	function subtract(minuend Integer, subtrahend Integer) returns Integer
end 'Subtractor'

type Difference implements Subtractor
	let bias as Integer

	function subtract(minuend Integer, subtrahend Integer) returns Integer
		return try minuend - subtrahend + bias otherwise panic("out of range")
	end 'subtract'

	static function create(bias Integer) returns Self
		return Self{bias: bias}
	end 'create'
end 'Difference'

function subtractVia(s Subtractor) returns Integer
	return s.subtract(subtrahend: 2, minuend: 10)
end 'subtractVia'

function main() returns ExitCode
	let d = Difference.create(0)
	return try subtractVia(d) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
8
```


<!-- test: dispatch-multiple-methods -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
	function perimeter() returns Integer
end 'Shape'

type Rect implements Shape
	let w as Integer
	let h as Integer

	function area() returns Integer
		return try w * h otherwise panic("out of range")
	end 'area'

	function perimeter() returns Integer
		return try 2 * (w + h) otherwise panic("out of range")
	end 'perimeter'

	static function create(w Integer, h Integer) returns Self
		return Self{w: w, h: h}
	end 'create'
end 'Rect'

function measure(s Shape) returns Integer
	return try s.area() + s.perimeter() otherwise panic("out of range")
end 'measure'

function main() returns ExitCode
	let r = Rect.create(3, h: 4)
	return try measure(r) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
26
```


<!-- test: dispatch-with-print -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Describable
	function describe() returns Integer
end 'Describable'

type Widget implements Describable
	let id as Integer

	function describe() returns Integer
		return id
	end 'describe'

	static function create(id Integer) returns Self
		return Self{id: id}
	end 'create'
end 'Widget'

type Gadget implements Describable
	let id as Integer

	function describe() returns Integer
		return try id * 10 otherwise panic("out of range")
	end 'describe'

	static function create(id Integer) returns Self
		return Self{id: id}
	end 'create'
end 'Gadget'

function showDescription(d Describable)
	print("{d.describe()}\n")
end 'showDescription'

function main() returns ExitCode
	let w = Widget.create(5)
	let g = Gadget.create(3)
	showDescription(w)
	showDescription(g)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5
30
```


<!-- test: dispatch-nonconforming-error -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Runnable
	function run() returns Integer
end 'Runnable'

type NotRunnable
	let x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'NotRunnable'

function execute(r Runnable) returns Integer
	return r.run()
end 'execute'

function main() returns ExitCode
	let n = NotRunnable.create(1)
	return execute(n)
end 'main'
```
```maxoncstderr
error E3005: specs/interface-dispatch/dispatch-nonconforming-error.maxon:23:9: argument type mismatch for 'r': type 'NotRunnable' does not implement interface 'Runnable'
```


<!-- test: dispatch-arg-ranged-widening -->
**The control for the two refusals below.** A `Small`-typed binding widening into an `Integer` parameter is legal, and it stays legal reached through an interface value as well as directly: an argument of a ranged alias is accepted where the formal is the wider type. Both spellings of the same call are here so the pair cannot come apart.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Small = int(0 to 10)

interface Runner
	function run(n Integer) returns Integer
end 'Runner'

type Direct implements Runner
	export var tag as Integer

	static function create() returns Direct
		return Self{tag: 0}
	end 'create'

	function run(n Integer) returns Integer
		return n
	end 'run'
end 'Direct'

function viaWitness(r Runner, s Small) returns Integer
	return r.run(s as Integer)
end 'viaWitness'

function main() returns ExitCode
	let d = Direct.create()
	let a = viaWitness(d, s: 5)
	let b = d.run(5)
	print("witness={a} direct={b}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
witness=5 direct=5
```


<!-- test: dispatch-arg-type-mismatch-error -->
**A call through an interface agrees with a direct call.** `r.run("nope")` at a `run(n Integer)` requirement is refused (`E3005`) exactly as the identical call by direct dispatch is: an argument of the wrong type never reaches the implementation.
```maxon

typealias Integer = int(i64.min to i64.max)

interface Runner
	function run(n Integer) returns Integer
end 'Runner'

type Direct implements Runner
	export var tag as Integer

	static function create() returns Direct
		return Self{tag: 0}
	end 'create'

	function run(n Integer) returns Integer
		return n
	end 'run'
end 'Direct'

function drive(r Runner) returns Integer
	return r.run("nope")
end 'drive'

function main() returns ExitCode
	let v = drive(Direct.create())
	print("v={v}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:22:11: argument type mismatch for 'n': expected 'Integer', got 'String'
```


<!-- test: dispatch-arg-wrong-function-shape-error -->
The function-shape half of the same rule. Two different function types are two different types, so a two-parameter function handed to a one-parameter formal is refused (`E3005`) at an interface call as it is at a direct call.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias OneArg = function(Integer) returns Integer

interface Runner
	function run(f OneArg) returns Integer
end 'Runner'

type Direct implements Runner
	export var tag as Integer

	static function create() returns Direct
		return Self{tag: 0}
	end 'create'

	function run(f OneArg) returns Integer
		return f(7)
	end 'run'
end 'Direct'

function twoArg(a Integer, b Integer) returns Integer
	return try a + b otherwise panic("out of range")
end 'twoArg'

function drive(r Runner) returns Integer
	return r.run(twoArg)
end 'drive'

function main() returns ExitCode
	let v = drive(Direct.create())
	print("v={v}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/interface-dispatch/dispatch-arg-wrong-function-shape-error.maxon:28:11: argument type mismatch for 'f': expected 'fn(Integer) returns Integer', got 'fn(Integer, Integer) returns Integer'
```


<!-- test: dispatch-throwing-arg-widening -->
The `try` half of the argument check, positive side. A throwing requirement called under `try` through an interface value takes its argument as a plain call does, and gives the success value, 42 (control).
```maxon

typealias Integer = int(i64.min to i64.max)

enum Boom implements Error
	bad
end 'Boom'

interface Risky
	function risk(n Integer) returns Integer throws Boom
end 'Risky'

type Safe implements Risky
	export var tag as Integer

	static function create() returns Safe
		return Self{tag: 0}
	end 'create'

	function risk(n Integer) returns Integer throws Boom
		return try n + 1 otherwise panic("out of range")
	end 'risk'
end 'Safe'

function drive(r Risky) returns Integer
	return try r.risk(41) otherwise 0
end 'drive'

function main() returns ExitCode
	print("v={drive(Safe.create())}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
v=42
```


<!-- test: dispatch-throwing-arg-type-mismatch-error -->
And the refusal through the same op shape. The `try` decides how the error flag travels and says nothing
about what may be passed, so the argument rule is the plain dispatch's, unchanged.
```maxon

typealias Integer = int(i64.min to i64.max)

enum Boom implements Error
	bad
end 'Boom'

interface Risky
	function risk(n Integer) returns Integer throws Boom
end 'Risky'

type Safe implements Risky
	export var tag as Integer

	static function create() returns Safe
		return Self{tag: 0}
	end 'create'

	function risk(n Integer) returns Integer throws Boom
		return try n + 1 otherwise panic("out of range")
	end 'risk'
end 'Safe'

function drive(r Risky) returns Integer
	return try r.risk("no") otherwise 0
end 'drive'

function main() returns ExitCode
	print("v={drive(Safe.create())}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:26:15: argument type mismatch for 'n': expected 'Integer', got 'String'
```


<!-- test: dispatch-extended-interface -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Base
	function base() returns Integer
end 'Base'

interface Derived extends Base
	function derived() returns Integer
end 'Derived'

type Impl implements Derived
	let n as Integer

	function base() returns Integer
		return n
	end 'base'

	function derived() returns Integer
		return try n * 2 otherwise panic("out of range")
	end 'derived'

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Impl'

function callBase(b Base) returns Integer
	return b.base()
end 'callBase'

function callDerived(d Derived) returns Integer
	return d.derived()
end 'callDerived'

function main() returns ExitCode
	let i = Impl.create(10)
	return try callBase(i) + callDerived(i) otherwise panic("out of range")
end 'main'
```
```exitcode
30
```


<!-- test: dispatch-same-type-twice -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Counter
	function count() returns Integer
end 'Counter'

type SimpleCounter implements Counter
	let n as Integer

	function count() returns Integer
		return n
	end 'count'

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'SimpleCounter'

function getCount(c Counter) returns Integer
	return c.count()
end 'getCount'

function main() returns ExitCode
	let c1 = SimpleCounter.create(17)
	let c2 = SimpleCounter.create(25)
	return try getCount(c1) + getCount(c2) otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: dispatch-three-types -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Valued
	function value() returns Integer
end 'Valued'

type One implements Valued
	function value() returns Integer
		return 1
	end 'value'

	static function create() returns Self
		return Self{}
	end 'create'
end 'One'

type Two implements Valued
	function value() returns Integer
		return 2
	end 'value'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Two'

type Three implements Valued
	function value() returns Integer
		return 3
	end 'value'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Three'

function getValue(v Valued) returns Integer
	return v.value()
end 'getValue'

function main() returns ExitCode
	let a = One.create()
	let b = Two.create()
	let c = Three.create()
	return try getValue(a) + getValue(b) + getValue(c) otherwise panic("out of range")
end 'main'
```
```exitcode
6
```


<!-- test: dispatch-interface-return-type -->
**An interface return.** A function may return an interface type: the caller holds a value of it and dispatches through it, whichever conformer the function returned. A function that throws may return one as well (`a-function-that-throws-may-return-an-interface`).
```maxon

typealias Integer = int(i64.min to i64.max)

interface Producer
	function produce() returns Integer
end 'Producer'

type Widget implements Producer
	let value as Integer

	function produce() returns Integer
		return value
	end 'produce'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Widget'

type Factory
	let seed as Integer

	function make() returns Producer
		return Widget.create(seed)
	end 'make'

	static function create(seed Integer) returns Self
		return Self{seed: seed}
	end 'create'
end 'Factory'

function consume(p Producer) returns Integer
	return p.produce()
end 'consume'

function main() returns ExitCode
	let f = Factory.create(42)
	let p = f.make()
	return try consume(p) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: interface-return-forwards-an-existential-parameter -->
The forwarding half of an interface return. The returned value is already an interface value, a parameter threaded onward, so the caller dispatches on the conformer it arrived as, whatever the declared interface of the function it came through.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Producer
	function produce() returns Integer
end 'Producer'

type Widget implements Producer
	let value as Integer

	function produce() returns Integer
		return value
	end 'produce'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Widget'

function passThrough(consumes p Producer) returns Producer
	return p
end 'passThrough'

function consume(p Producer) returns Integer
	return p.produce()
end 'consume'

function main() returns ExitCode
	let w = Widget.create(42)
	let p = passThrough(w)
	return try consume(p) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: interface-return-of-a-field-read -->
An interface-typed field read handed back through an interface return, the field and return positions meeting. The caller dispatches on the conformer the field held, and the exit code is 42.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Producer
	function produce() returns Integer
end 'Producer'

type Widget implements Producer
	let value as Integer

	function produce() returns Integer
		return value
	end 'produce'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Widget'

type Holder
	let inner as Producer

	function get(consumes self) returns Producer
		return inner
	end 'get'

	static function create(consumes inner Producer) returns Self
		return Self{inner: inner}
	end 'create'
end 'Holder'

function wrap(consumes p Producer) returns Holder
	return Holder.create(p)
end 'wrap'

function main() returns ExitCode
	let h = wrap(Widget.create(42))
	let g = h.get()
	return try g.produce() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: interface-return-dispatches-per-conformer -->
**The answer an interface return is for.** One interface-returning function, two conformers, two different `produce` bodies, so the conformer that came back decides which one runs. 10 through `Widget` plus 16×2 through `Gizmo` is 42; an answer taken from the declared type rather than from the returned value would be 26 or 52.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Producer
	function produce() returns Integer
end 'Producer'

type Widget implements Producer
	let value as Integer

	function produce() returns Integer
		return value
	end 'produce'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Widget'

type Gizmo implements Producer
	let value as Integer

	function produce() returns Integer
		return try value * 2 otherwise panic("out of range")
	end 'produce'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Gizmo'

function make(flag bool, seed Integer) returns Producer
	if flag 'whichConformer'
		return Widget.create(seed)
	end 'whichConformer'
	return Gizmo.create(seed)
end 'make'

function consume(p Producer) returns Integer
	return p.produce()
end 'consume'

function main() returns ExitCode
	let a = make(true, seed: 10)
	let b = make(false, seed: 16)
	return try (consume(a) + consume(b)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: interface-return-into-a-reassigned-var -->
A returned existential is OWNED, so the `var` that holds one must DROP what it held before it takes the
next. The first `make` result is unreachable after the reassignment and its box must be released exactly
once — a leak or a double free here is an exit 101 or a crash, not a wrong number.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Producer
	function produce() returns Integer
end 'Producer'

type Widget implements Producer
	let value as Integer

	function produce() returns Integer
		return value
	end 'produce'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Widget'

function make(seed Integer) returns Producer
	return Widget.create(seed)
end 'make'

function consume(p Producer) returns Integer
	return p.produce()
end 'consume'

function main() returns ExitCode
	var p = make(10)
	p = make(42)
	return try consume(p) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: interface-return-of-two-conformers-beside-an-owned-local -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Greeter
	function greet() returns String
end 'Greeter'

type English implements Greeter
	let name as String

	function greet() returns String
		return "hello {name}"
	end 'greet'

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'English'

type French implements Greeter
	let name as String

	function greet() returns String
		return "bonjour {name}"
	end 'greet'

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'French'

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function pick(formal bool, who String) returns Greeter
	let note = "picked {who}"
	if formal 'formal'
		return French.create(who)
	end 'formal'
	print("{note}\n")
	return English.create(who)
end 'pick'

function main() returns ExitCode
	let a = pick(opaque(1) > 0, who: "ann{opaque(1)}")
	let b = pick(opaque(0) > 0, who: "bob{opaque(2)}")
	print("{a.greet()}\n")
	print("{b.greet()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
picked bob2
bonjour ann1
hello bob2
```


<!-- test: a-function-that-throws-may-return-an-interface -->
A throwing function may return an interface value. `make` hands back a `Widget` as a `Producer` on the success edge, and the first call dispatches through it (40); the second call takes the error edge, `MakeError.broken`, and its handler adds 2, so the exit code is 42.
```maxon
typealias Integer = int(i64.min to i64.max)

enum MakeError
	broken
end 'MakeError'

interface Producer
	function produce() returns Integer
end 'Producer'

type Widget implements Producer
	let value as Integer

	function produce() returns Integer
		return value
	end 'produce'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Widget'

function make(seed Integer) returns Producer throws MakeError
	if seed < 0 'negative'
		throw MakeError.broken
	end 'negative'
	return Widget.create(seed)
end 'make'

function main() returns ExitCode
	let first = try make(40) otherwise return 1
	let second = try make(-1) otherwise return try (first.produce() + 2) as ExitCode otherwise panic("out of range")
	print("{second.produce()}\n")
	return 3
end 'main'
```
```exitcode
42
```


<!-- test: error.interface-return-of-a-nonconformer -->
**A return of a type that does not implement the interface is refused.** A `returns <Interface>` function widens its result into the interface only for a conformer, so a concrete return of `Gadget`, which does not implement `Producer`, is refused (`E3005`).
```maxon
typealias Integer = int(i64.min to i64.max)

interface Producer
	function produce() returns Integer
end 'Producer'

type Gadget
	let value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Gadget'

function make(seed Integer) returns Producer
	return Gadget.create(seed)
end 'make'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/interface-dispatch/error.interface-return-of-a-nonconformer.maxon:17:2: return type mismatch: type 'Gadget' does not implement interface 'Producer'
```


<!-- test: error.interface-return-of-a-nonconformer-at-two-returns-beside-an-owned-local -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Producer
	function produce() returns Integer
end 'Producer'

type Gadget
	let value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Gadget'

function make(seed Integer) returns Producer
	let label = "seed {seed}"
	if seed > 0 'positive'
		return Gadget.create(seed)
	end 'positive'
	print("{label}\n")
	return Gadget.create(0)
end 'make'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/interface-dispatch/error.interface-return-of-a-nonconformer-at-two-returns-beside-an-owned-local.maxon:19:3: return type mismatch: type 'Gadget' does not implement interface 'Producer'
error E3005: specs/interface-dispatch/error.interface-return-of-a-nonconformer-at-two-returns-beside-an-owned-local.maxon:22:2: return type mismatch: type 'Gadget' does not implement interface 'Producer'
```


<!-- test: error.a-float-is-not-returned-as-an-interface-it-does-not-implement -->
A `float` is a value of `Ranked` only where an extension says it implements `Ranked`, so `pick` cannot return `2.5` where `Ranked` is declared: the return is refused (`E3005`).
```maxon
typealias Integer = int(i64.min to i64.max)

interface Ranked
	function rank() returns Integer
end 'Ranked'

function pick() returns Ranked
	return 2.5
end 'pick'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:9:2: return type mismatch: type 'float' does not implement interface 'Ranked'
```


<!-- test: a-function-value-may-return-an-interface -->
A function value may return an interface: `let f = make` names a function whose result is a `Producer`, and a call through `f` hands back a value that dispatches, so the exit code is 42.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Producer
	function produce() returns Integer
end 'Producer'

type Widget implements Producer
	let value as Integer

	function produce() returns Integer
		return value
	end 'produce'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Widget'

function make(seed Integer) returns Producer
	return Widget.create(seed)
end 'make'

function consume(p Producer) returns Integer
	return p.produce()
end 'consume'

function main() returns ExitCode
	let f = make
	return try consume(f(42)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: a-closure-may-return-an-interface -->
A closure may return an interface: its return type is inferred from the `gives` expression, here a `Producer`, and the call through the closure hands back a value that dispatches, so the exit code is 42.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Producer
	function produce() returns Integer
end 'Producer'

type Widget implements Producer
	let value as Integer

	function produce() returns Integer
		return value
	end 'produce'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Widget'

function make(seed Integer) returns Producer
	return Widget.create(seed)
end 'make'

function consume(p Producer) returns Integer
	return p.produce()
end 'consume'

function main() returns ExitCode
	let mk = function() gives make(42)
	return try consume(mk()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: dispatch-transitive-leak -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

interface Worker
	function process(values IntArray) returns Integer
end 'Worker'

type SumWorker implements Worker
	let tag as Integer

	function process(values IntArray) returns Integer
		var total = 0 as Integer
		var i = 0 as Count
		while i < values.count() 'loop'
			let v = try values.get(i as ElementIndex) otherwise 0
			total = try total + v otherwise panic("out of range")
			i = i + 1
		end 'loop'
		return total
	end 'process'

	static function create() returns Self
		return Self{tag: 0}
	end 'create'
end 'SumWorker'

// Level 3: leaf function that uses the interface and creates temporaries
function processOne(w Worker, value Integer) returns Integer
	var arr = IntArray.create(0)
	arr.push(value)
	return w.process(arr)
end 'processOne'

// Level 2: intermediate function that calls level 3
function processTwo(w Worker, a Integer, b Integer) returns Integer
	let r1 = processOne(w, value: a)
	let r2 = processOne(w, value: b)
	return try r1 + r2 otherwise panic("out of range")
end 'processTwo'

// Level 1: entry point that creates the concrete type and passes through
function doWork(w Worker) returns Integer
	return processTwo(w, a: 10, b: 32)
end 'doWork'

function main() returns ExitCode
	let worker = SumWorker.create()
	return try doWork(worker) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: interface-field-pass-as-arg -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Tagged
	function tag() returns Integer
end 'Tagged'

type Marker implements Tagged
	let n as Integer

	function tag() returns Integer
		return n
	end 'tag'

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Marker'

// Holder stores an interface-typed field. main() constructs a Holder
// over a Marker, then reads the field (h.t) and passes it to a
// function expecting the same interface type. The construction and
// the field-read happen in the same function so monomorphization can
// propagate the concrete type (`Marker`) through the Holder instance
// and rewrite the indirect dispatch in `callTag` to `Marker.tag`.
//
// Regression guard for two parser bugs around interface-typed fields,
// both diagnosed via the FunctionRegAllocator interface-field
// workaround in the self-hosted register allocator:
//   1. Field-access op produced a MaxonStruct with empty TypeName,
//      crashing FillDefaultArgs with NullReferenceException at the
//      call site (Dictionary.TryGetValue, key=null).
//   2. After fixing the empty TypeName, the call-site type-check
//      rejected the value with E3005 "type '' does not implement
//      interface 'Tagged'" because the value registered in the
//      variables table for the field still carried no struct-type
//      name, so the resolved MaxonStruct came back with an empty
//      TypeName at the next use.
type Holder
	export let t as Tagged

	static function create(consumes t Tagged) returns Self
		return Self{t: t}
	end 'create'
end 'Holder'

function callTag(t Tagged) returns Integer
	return t.tag()
end 'callTag'

function main() returns ExitCode
	let m = Marker.create(42)
	let h = Holder.create(m)
	return try callTag(h.t) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: interface-param-threaded-through-helpers -->
An interface-typed parameter passed down through several helper functions, each receiving it as a parameter and forwarding it, still dispatches its method at the innermost call.
```maxon
typealias Tick = int(0 to 100)

interface Counter
	function value() returns Tick
end 'Counter'

type Fixed implements Counter
	let n as Tick

	static function create(n Tick) returns Self
		return Self{n: n}
	end 'create'

	function value() returns Tick
		return n
	end 'value'
end 'Fixed'

// Innermost: dispatches the interface method on a value whose static type is
// the interface, reached only after two forwarding hops.
function deepest(c Counter) returns Tick
	return try c.value() + c.value() otherwise panic("out of range")
end 'deepest'

function middle(c Counter) returns Tick
	return deepest(c)
end 'middle'

function outer(c Counter) returns Tick
	return middle(c)
end 'outer'

function main() returns ExitCode
	let f = Fixed.create(5)
	return outer(f)
end 'main'
```
```exitcode
10
```


<!-- test: interface-param-declared-after-consumer -->
An interface used as a parameter type may be declared later in source than the function that consumes it, or in a later file. A concrete conformer passed to such a parameter compiles and dispatches correctly: `run(q OpQuery)` here precedes both `OpQuery` and its conformer `X64Query`, and `q.value()` dispatches on the conformer.
```maxon
typealias Num = int(0 to 100)

function run(q OpQuery) returns Num
	return q.value()
end 'run'

type X64Query implements OpQuery
	export var v as Num

	static function make(v Num) returns X64Query
		return X64Query{v: v}
	end 'make'

	function value() returns Num
		return self.v
	end 'value'
end 'X64Query'

interface OpQuery
	function value() returns Num
end 'OpQuery'

function main() returns ExitCode
	let q = X64Query.make(7)
	return run(q)
end 'main'
```
```exitcode
7
```

<!-- test: interface-self-field-passed-as-arg -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Tagged
	function tag() returns Integer
end 'Tagged'

type Marker implements Tagged
	let n as Integer

	function tag() returns Integer
		return n
	end 'tag'

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Marker'

function callTag(t Tagged) returns Integer
	return t.tag()
end 'callTag'

// Holder reads its OWN interface-typed field via a bare `tagged` reference
// inside a method (a selfFieldLoad) and passes it to a function expecting the
// interface. selfFieldLoad must pair the field's witness half (offset+8) the
// same way an explicit `h.field` load does — else passing it as an interface
// arg panics in `witnessForInterfaceArg` with "no witness paired".
type Holder
	let tagged as Tagged

	function dispatch() returns Integer
		return callTag(tagged)
	end 'dispatch'

	static function create(consumes tagged Tagged) returns Self
		return Self{tagged: tagged}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(Marker.create(9))
	return try h.dispatch() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

<!-- test: interface-borrowed-field-drop-in-loop -->
```maxon
typealias StrArray = Array with String

typealias Tag = int(0 to u64.max)

interface Query
	function score() returns bool
end 'Query'

type ConcreteQuery implements Query
	export let tag as Tag

	static function create(tag Tag) returns ConcreteQuery
		return Self{tag: tag}
	end 'create'

	function score() returns bool
		return self.tag >= 0
	end 'score'
end 'ConcreteQuery'

// `Allocator` stores a BORROWED interface value into a field, alongside enough
// fresh state that its constructor exceeds the inline budget (a real non-inlined
// constructor, like the compiler's own `FunctionRegAllocator`). The allocator is a
// short-lived local dropped at the end of `allocateFor`, and its synthesized
// destructor decrefs the interface field. The conformer passed in is OWNED by
// `main` and kept alive across the whole loop, so the field holds only a BORROW —
// the destructor must NOT release it: the borrowed value stored into the field takes
// its own store-incref, so the destructor's decref balances it. Runs under the
// suite's leak gate, so an over-release or leak fails it.
type Allocator
	export var query as Query
	export var f0 as StrArray
	export var f1 as StrArray
	export var f2 as StrArray
	export var f3 as StrArray
	export var f4 as StrArray
	export var f5 as StrArray

	static function create(consumes query Query) returns Allocator
		return Self{query: query, f0: StrArray.create(0), f1: StrArray.create(0), f2: StrArray.create(0), f3: StrArray.create(0), f4: StrArray.create(0), f5: StrArray.create(0)}
	end 'create'

	function run() returns bool
		return self.query.score() and self.f0.count() == 0
	end 'run'
end 'Allocator'

function allocateFor(consumes query Query) returns bool
	let allocator = Allocator.create(query)
	return allocator.run()
end 'allocateFor'

function main() returns ExitCode
	let concrete = ConcreteQuery.create(7)
	var trueCount = 0 as Count
	var i = 0 as Count
	while i < 4 'loop'
		if allocateFor(concrete.clone()) 'ok'
			trueCount = try trueCount + 1 otherwise panic("out of range")
		end 'ok'
		i = i + 1
	end 'loop'
	return try trueCount as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: fields-after-an-existential-read-at-the-right-offset -->
**An interface-typed field is one word, and the fields after it read at the right place.** `label` sits before the interface value and `extra` after it, so reading `extra` correctly is only possible if the field between them was counted. `sizeof(Holder)` is 24, a word for each of the three fields. The destructor drops a `String`, then the interface value, then skips the scalar, so the leak gate is what proves the three kinds of field line up.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Tagged
	function tag() returns Integer
end 'Tagged'

type Marker implements Tagged
	export let s as String
	let n as Integer

	function tag() returns Integer
		return try n + (self.s.byteLength() as Integer) otherwise panic("out of range")
	end 'tag'

	static function create(n Integer) returns Self
		return Self{s: "abc", n: n}
	end 'create'
end 'Marker'

type Holder
	export let label as String
	export let t as Tagged
	export let extra as Integer

	static function create(consumes t Tagged) returns Self
		return Self{label: "hi", t: t, extra: 5}
	end 'create'
end 'Holder'

function callTag(t Tagged) returns Integer
	return t.tag()
end 'callTag'

function main() returns ExitCode
	let h = Holder.create(Marker.create(3))
	print("size={sizeof(Holder)} label={h.label} extra={h.extra}\n")
	return try callTag(h.t) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```
```stdout
size=24 label=hi extra=5
```

<!-- test: interface-field-on-a-generic-type -->
A generic type may hold an interface-typed field of its own. `Box` carries a `Tagged` beside its `T`, and when the box is dropped both are released, the interface value through its conformer, under the leak gate.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntBox = Box with Integer

interface Tagged
	function tag() returns Integer
end 'Tagged'

type Marker implements Tagged
	let n as Integer

	function tag() returns Integer
		return n
	end 'tag'

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Marker'

type Box uses T
	export let t as Tagged
	export let v as T

	static function create(consumes t Tagged, v T) returns Self where T implements Copyable
		return Self{t: t, v: v.clone()}
	end 'create'

	function score() returns Integer
		return self.t.tag()
	end 'score'
end 'Box'

function main() returns ExitCode
	let b = IntBox.create(Marker.create(8), v: 1)
	return try b.score() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

<!-- test: interface-field-reassigned -->
A `var` interface-typed field may be reassigned. The value it was holding is released as the conformer it was, and the new one is stored in its place, so the next dispatch calls the new conformer's method on the new conformer's value; under the leak gate a value released twice, or never, fails as loudly as a wrong answer.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Tagged
	function tag() returns Integer
end 'Tagged'

type Marker implements Tagged
	let n as Integer

	function tag() returns Integer
		return n
	end 'tag'

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Marker'

type Holder
	export var t as Tagged

	static function create(consumes t Tagged) returns Self
		return Self{t: t}
	end 'create'

	function replace(mutates self, consumes other Tagged) returns Integer
		self.t = other
		return self.t.tag()
	end 'replace'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create(Marker.create(3))
	return try h.replace(Marker.create(9)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

<!-- test: error.a-borrowed-interface-value-is-no-second-owner -->
A `var` bound to a borrowed interface value would be a second owner of what it holds, and an interface value of an `int` is under the rule too. `h` is lent to `use`, so binding it to `v`, or assigning it to `v` again, is refused (`E3900`): move the whole value instead of copying it.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Tagged
	function tag() returns Integer
end 'Tagged'

extension int implements Tagged
	function tag() returns Integer
		return 7
	end 'tag'
end 'int'

function use(h Tagged, replace bool) returns Integer
	var v = h
	if replace 'maybe'
		v = h
	end 'maybe'
	return 11 if true else 12
end 'use'

function main() returns ExitCode
	return try use(7, replace: false) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:15:10: 'h' is borrowed, not owned, so it cannot be moved into variable 'v'; 'Tagged' cannot be copied (a 'Tagged' value holds a value of any type that implements 'Tagged', which need not be Copyable), so move the whole value instead of copying it
error E3900: <fragment>:17:7: 'h' is borrowed, not owned, so it cannot be moved into variable 'v'; 'Tagged' cannot be copied (a 'Tagged' value holds a value of any type that implements 'Tagged', which need not be Copyable), so move the whole value instead of copying it
```

<!-- test: literal-conformer-widened-to-an-owning-existential -->
**A `String` literal widened to an interface value is held as an owner of its own.** `widen` takes the literal as `Hashable`, which co-owns it, and discards the result; the literal is never released as though it were a heap record, so the program prints `A` and `B` around the call and exits 0. The discard is the whole shape, so `widen` has an effect: discarding a pure result is E3064 (`discarded-results.md`).
```maxon
typealias Tally = int(0 to 100)

// The discard below is the whole shape, so `widen` must have an effect — discarding a PURE result is
// E3064 (`discarded-results.md`) and the program would never reach the retain this case is about.
function widen(consumes h Hashable, mutates widenings Tally) returns Hashable
	widenings = try widenings + 1 otherwise panic("out of range")
	return h
end 'widen'

function main() returns ExitCode
	var widenings = 0 as Tally
	print("A")
	_ = widen("abc", widenings: widenings)
	print("B")
	return try widenings - 1 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```
```stdout
AB
```

<!-- test: literal-conformer-dispatched-and-dropped -->
The same widening carried all the way through: the widened value is bound, dropped at scope exit, and dispatched. A literal and the interpolation of the same five bytes answer the same hash, and the leak gate (exit 101) proves the extra reference was released exactly once.
```maxon
function widen(consumes h Hashable) returns Hashable
	return h
end 'widen'

function main() returns ExitCode
	let n = 1
	let heap = widen("ab{n}cd")
	let literal = widen("ab1cd")
	print("heap=literal: {heap.hash() == literal.hash()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
heap=literal: true
```

<!-- test: literal-conformer-stored-in-a-holder-field -->
The same widening one call boundary out: a `String` literal widened into a consumed argument reaches an interface-typed field, which outlives the frame and releases its value through its conformer when the holder is dropped. The field answers the literal's hash.
```maxon
type Holder
	export var h as Hashable

	static function create(consumes h Hashable) returns Self
		return Self{h: h}
	end 'create'
end 'Holder'

function hold(consumes h Hashable) returns Holder
	return Holder.create(h)
end 'hold'

function main() returns ExitCode
	let box = hold("ab1cd")
	print("held is the literal's hash: {box.h.hash() == "ab1cd".hash()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
held is the literal's hash: true
```

<!-- test: literal-conformer-stored-directly-in-an-interface-field -->
The same widening with no call at all: the struct literal is the widening site, so a borrowed `String` literal and an owned interpolation are each stored in the field by the conformer's own rule. Both hashes agree, and the leak gate proves each value is released once.
```maxon
type Holder
	export let literal as Hashable
	export let heap as Hashable

	static function create(n Integer) returns Self
		return Self{literal: "ab1cd", heap: "ab{n}cd"}
	end 'create'
end 'Holder'

typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	let box = Holder.create(1)
	print("literal=heap: {box.literal.hash() == box.heap.hash()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
literal=heap: true
```

<!-- test: borrowed-conformer-stored-directly-in-two-interface-fields -->
A borrowed conformer stored directly into two interface-typed fields is co-owned by each, and a later store through `self` replaces one of them: the displaced value is released as the conformer it was before the new one is dispatched. Under the leak gate a reference taken or released one time too many fails as loudly as a wrong answer. Returns `3 + 9 = 12`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Tagged
	function tag() returns Integer
end 'Tagged'

type Marker implements Tagged
	let n as Integer

	function tag() returns Integer
		return n
	end 'tag'

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Marker'

type Pair
	var first as Tagged
	let second as Tagged

	static function create(m Marker) returns Self
		return Self{first: m.clone(), second: m.clone()}
	end 'create'

	function total(mutates self) returns Integer
		self.first = Marker.create(9)
		return try self.second.tag() + self.first.tag() otherwise panic("out of range")
	end 'total'
end 'Pair'

function main() returns ExitCode
	let m = Marker.create(3)
	var p = Pair.create(m)
	return try p.total() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
12
```

<!-- test: scalar-conformer-stored-directly-in-an-interface-field -->
An `int` conforms intrinsically and is held at an interface as its own value, so storing one directly counts no reference and dropping it releases nothing.
```maxon
typealias Integer = int(i64.min to i64.max)

type Holder
	export let key as Hashable
	export let size as Integer

	static function create(size Integer) returns Self
		return Self{key: size, size: size}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(7)
	return try h.size as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: error.non-conformer-stored-directly-in-an-interface-field -->
A direct store asks the argument position's conformance verdict, naming the field.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Tagged
	function tag() returns Integer
end 'Tagged'

type Plain
	let n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Plain'

type Holder
	let t as Tagged

	static function create(n Integer) returns Self
		return Self{t: Plain.create(n)}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(4)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/interface-dispatch/error.non-conformer-stored-directly-in-an-interface-field.maxon:20:10: cannot assign to field 't' of 'Holder': type 'Plain' does not implement interface 'Tagged'
```

<!-- test: a-float-implementing-an-interface-is-stored-directly-in-an-interface-field -->
A `float` that an extension makes implement `Ranked` is stored straight into a field declared `Ranked`, and the call through the field reaches the extension's `rank`: it prints `5`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Real = float(f64.min to f64.max)

interface Ranked
	function rank() returns Integer
end 'Ranked'

extension float implements Ranked
	function rank() returns Integer
		return 5
	end 'rank'
end 'float'

type Holder
	let c as Ranked

	static function create(r Real) returns Self
		return Self{c: r}
	end 'create'

	function rank() returns Integer
		return self.c.rank()
	end 'rank'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(2.5)
	print("{h.rank()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5
```

<!-- test: interface-param-checked-divide-survives-specialization -->
A possibly-zero integer `/` in the body of a function that takes an interface-typed parameter is guarded by `try`, and the guarded division gives the right quotient for the concrete type the function is called with.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Scorer
	function score() returns Integer
end 'Scorer'

type Alpha implements Scorer
	let n as Integer

	function score() returns Integer
		return try n * 2 otherwise panic("out of range")
	end 'score'

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Alpha'

function opaque(x Integer) returns Integer
	return x
end 'opaque'

function ratioVia(s Scorer, d Integer) returns Integer
	let base = s.score()
	return try (base / d) otherwise panic("ratioVia: d was 0")
end 'ratioVia'

function main() returns ExitCode
	let a = Alpha.create(21)
	return try ratioVia(a, d: opaque(3)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
14
```

<!-- test: interface-param-checked-float-divide-survives-specialization -->
The float sibling of the integer case above: a possibly-zero float `/` in the body of a function that takes an interface-typed parameter is guarded by `try`, and the guarded division gives the right quotient for the concrete type the function is called with.
```maxon
typealias Real = float(f64.min to f64.max)

interface Scorer
	function score() returns Real
end 'Scorer'

type Alpha implements Scorer
	let n as Real

	function score() returns Real
		return n * 2.0
	end 'score'

	static function create(n Real) returns Self
		return Self{n: n}
	end 'create'
end 'Alpha'

function opaque(x Real) returns Real
	return x
end 'opaque'

function ratioVia(s Scorer, d Real) returns Real
	let base = s.score()
	return (base / d)
end 'ratioVia'

function main() returns ExitCode
	let a = Alpha.create(21.0)
	let r = ratioVia(a, d: opaque(3.0))
	return 14 if r == 14.0 else 1
end 'main'
```
```exitcode
14
```

<!-- test: dispatch-discriminating-merge -->
**The case that tells a correct interface value from a broken one.** Two different implementors reach a merge, and the condition cannot be folded (`pick` is a parameter). The branch is not taken, so the answer is `A`'s. An implementation that dispatched on the last conformer assigned in source order would return 2, `B`'s answer, where a control with one implementor for both parameters returns 1: the interface value carries its conformer across the merge, so the branch not taken cannot supply it.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shower
	function show() returns Integer
end 'Shower'

type A implements Shower
	function show() returns Integer
		return 1
	end 'show'

	static function create() returns Self
		return Self{}
	end 'create'
end 'A'

type B implements Shower
	function show() returns Integer
		return 2
	end 'show'

	static function create() returns Self
		return Self{}
	end 'create'
end 'B'

function run(consumes s Shower, consumes again Shower, pick Integer) returns Integer
	var t = s
	if pick > 0 'grow'
		t = again
	end 'grow'
	return t.show()
end 'run'

function main() returns ExitCode
	return try run(A.create(), again: B.create(), pick: 0) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: interface-dispatch.narrow-formal-through-existential -->
**A requirement whose formal is narrower than the machine word, dispatched through an interface value.** `ExitCode` is a `u32`, so `Runner.take` takes a 32-bit argument; a call through an `Exiter` hands it the same value a direct call would. Returns `31`. `ExitCode` is the one narrow type that can reach this: `bool` is a keyword, and `typealias Flag = bool` is refused (E2015).
```maxon
typealias Integer = int(i64.min to i64.max)

interface Exiter
	function take(c ExitCode) returns Integer
end 'Exiter'

type Runner implements Exiter
	let base as Integer

	function take(c ExitCode) returns Integer
		return try base + (c as Integer) otherwise panic("out of range")
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

function useExiter(e Exiter) returns Integer
	return e.take(11)
end 'useExiter'

function main() returns ExitCode
	return try useExiter(Runner.create(20)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

<!-- test: interface-dispatch.narrow-formal-through-type-parameter -->
The constrained-type-parameter twin of the case above, the other way to reach a requirement: the same narrow formal, dispatched on a type parameter bounded by the interface rather than on an interface value.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Exiter
	function take(c ExitCode) returns Integer
end 'Exiter'

type Runner implements Exiter
	let base as Integer

	function take(c ExitCode) returns Integer
		return try base + (c as Integer) otherwise panic("out of range")
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

type Box uses T where T implements Exiter
	let item as T

	function run() returns Integer
		return self.item.take(11)
	end 'run'

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Box'

typealias RunnerBox = Box with Runner

function main() returns ExitCode
	return try RunnerBox.create(Runner.create(20)).run() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

<!-- test: interface-dispatch.narrow-formal-through-throwing-requirement -->
The throwing twin: the same narrow formal on a requirement that throws, called under `try`. See `witness-throws.md` for the throwing requirement itself; this case is about the argument width.
```maxon
typealias Integer = int(i64.min to i64.max)

enum TakeError implements Error
	tooSmall
end 'TakeError'

interface Exiter
	function take(c ExitCode) returns Integer throws TakeError
end 'Exiter'

type Runner implements Exiter
	let base as Integer

	function take(c ExitCode) returns Integer throws TakeError
		if c < 5 'small'
			throw TakeError.tooSmall
		end 'small'
		return try base + (c as Integer) otherwise panic("out of range")
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Runner'

type Box uses T where T implements Exiter
	let item as T

	function run() returns Integer
		return try self.item.take(11) otherwise 55
	end 'run'

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Box'

typealias RunnerBox = Box with Runner

function main() returns ExitCode
	return try RunnerBox.create(Runner.create(20)).run() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

<!-- test: a-float-implementing-an-interface-is-passed-where-the-interface-is-held -->
A `float` that an extension makes implement `Ranked` is handed to a parameter declared `Ranked`, and the call through the parameter reaches the extension's `rank`: it prints `5`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Ranked
	function rank() returns Integer
end 'Ranked'

extension float implements Ranked
	function rank() returns Integer
		return 5
	end 'rank'
end 'float'

function show(item Ranked) returns Integer
	return item.rank()
end 'show'

function main() returns ExitCode
	print("{show(2.5)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5
```

<!-- test: error.a-float-is-not-passed-as-an-interface-it-does-not-implement -->
A `float` is a value of `Ranked` only where an extension says it implements `Ranked`, so `show(2.5)` cannot hand it to a parameter declared `Ranked`: the argument is refused (`E3005`).
```maxon
typealias Integer = int(i64.min to i64.max)

interface Ranked
	function rank() returns Integer
end 'Ranked'

function show(item Ranked) returns Integer
	return item.rank()
end 'show'

function main() returns ExitCode
	print("{show(2.5)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:13:10: argument type mismatch for 'item': type 'float' does not implement interface 'Ranked'
```

<!-- test: error.two-values-held-at-an-interface-are-not-compared -->
Two values held at one interface may have different dynamic types, and nothing proves they match, so `==` on them is refused (`E3005`) rather than answering with where they live; compare what a requirement answers instead.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Tagged
	function tag() returns Integer
end 'Tagged'

type Wrapped implements Tagged
	let v as Integer

	function tag() returns Integer
		return v
	end 'tag'

	static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'
end 'Wrapped'

function existEq(c Tagged, other Tagged) returns bool
	return c == other
end 'existEq'

function main() returns ExitCode
	return 0 if existEq(Wrapped.create(7), other: Wrapped.create(7)) else 1
end 'main'
```
```maxoncstderr
error E3005: <fragment>:21:11: type mismatch: 'cannot compare Tagged with Tagged'
```

<!-- test: a-closure-parameter-may-be-an-interface -->
A closure parameter may be declared at an interface type: `f` takes a `Shape`, and the call hands it a `Sq` that dispatches, so the exit code is 7. The closure is bound to a local rather than passed at a declared function type.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
end 'Shape'

type Sq implements Shape
	let s as Integer

	function area() returns Integer
		return self.s
	end 'area'

	static function create(s Integer) returns Self
		return Self{s: s}
	end 'create'
end 'Sq'

function main() returns ExitCode
	let f = function(t Shape) gives t.area()
	return try f(Sq.create(7)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: an-interface-typed-requirement-parameter-dispatches -->
A requirement may take an interface-typed parameter. `Runner.run` takes a `Shape`, `R` implements it, and a call through a `Runner` hands it a `Sq` that dispatches inside the implementation: 20 + 11, so the exit code is 31.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
end 'Shape'

type Sq implements Shape
	let s as Integer

	function area() returns Integer
		return self.s
	end 'area'

	static function create(s Integer) returns Self
		return Self{s: s}
	end 'create'
end 'Sq'

interface Runner
	function run(c Shape) returns Integer
end 'Runner'

type R implements Runner
	let base as Integer

	function run(c Shape) returns Integer
		return try self.base + c.area() otherwise panic("out of range")
	end 'run'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'R'

function useIt(r Runner) returns Integer
	return r.run(Sq.create(11))
end 'useIt'

function main() returns ExitCode
	return try useIt(R.create(20)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

<!-- test: an-interface-typed-requirement-parameter-dispatches-through-a-type-parameter -->
The same requirement reached through a type parameter bounded by the interface: `Box.go` dispatches `run` on its `T`, which is an `R`, and passes a `Sq` as the interface-typed parameter, so the exit code is 31 through this door as through an interface value.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
end 'Shape'

type Sq implements Shape
	let s as Integer

	function area() returns Integer
		return self.s
	end 'area'

	static function create(s Integer) returns Self
		return Self{s: s}
	end 'create'
end 'Sq'

interface Runner
	function run(c Shape) returns Integer
end 'Runner'

type R implements Runner
	let base as Integer

	function run(c Shape) returns Integer
		return try self.base + c.area() otherwise panic("out of range")
	end 'run'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'R'

type Box uses T where T implements Runner
	let item as T

	function go() returns Integer
		return self.item.run(Sq.create(11))
	end 'go'

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Box'

typealias RBox = Box with R

function main() returns ExitCode
	return try RBox.create(R.create(20)).go() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

<!-- test: an-interface-typed-parameter-on-a-throwing-requirement-dispatches -->
A throwing requirement may take an interface-typed parameter: `Runner.run` takes a `Shape` and throws `RunError`, `R` implements it, and a call through a `Runner` hands it a `Sq` that dispatches inside the implementation (20 + 11), so the success edge gives exit code 31; the handler is the other edge.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
end 'Shape'

type Sq implements Shape
	let s as Integer

	function area() returns Integer
		return self.s
	end 'area'

	static function create(s Integer) returns Self
		return Self{s: s}
	end 'create'
end 'Sq'

enum RunError implements Error
	tooSmall
end 'RunError'

interface Runner
	function run(c Shape) returns Integer throws RunError
end 'Runner'

type R implements Runner
	let base as Integer

	function run(c Shape) returns Integer throws RunError
		if self.base < 5 'small'
			throw RunError.tooSmall
		end 'small'
		return try self.base + c.area() otherwise panic("out of range")
	end 'run'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'R'

function useIt(r Runner) returns Integer
	return try r.run(Sq.create(11)) otherwise 55
end 'useIt'

function main() returns ExitCode
	return try useIt(R.create(20)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

<!-- test: interface-dispatch.interface-parameter-on-a-plain-function-still-compiles -->
An interface-typed parameter of a plain function, of a method and of a static function each dispatch correctly (`20 + 11`): every position that takes a parameter takes an interface value, a requirement's among them.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
end 'Shape'

type Sq implements Shape
	let s as Integer

	function area() returns Integer
		return self.s
	end 'area'

	static function create(s Integer) returns Self
		return Self{s: s}
	end 'create'
end 'Sq'

function takeShape(c Shape, base Integer) returns Integer
	return try base + c.area() otherwise panic("out of range")
end 'takeShape'

type Holder
	let base as Integer

	function measure(c Shape) returns Integer
		return try self.base + c.area() otherwise panic("out of range")
	end 'measure'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Holder'

type Helper
	static function measure(c Shape, base Integer) returns Integer
		return try base + c.area() otherwise panic("out of range")
	end 'measure'
end 'Helper'

function main() returns ExitCode
	return try (takeShape(Sq.create(11), base: 20) - Holder.create(20).measure(Sq.create(11)) + Helper.measure(Sq.create(11), base: 31)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-function-type-may-take-an-interface -->
A function type may take an interface-typed parameter. `ShapeFn` is `function(Shape) returns Integer`, `apply` calls one with a `Sq`, and `measure` is passed as the function value, so the call dispatches `area` through it and the exit code is 42.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
end 'Shape'

type Sq implements Shape
	let s as Integer

	function area() returns Integer
		return self.s
	end 'area'

	static function create(s Integer) returns Self
		return Self{s: s}
	end 'create'
end 'Sq'

typealias ShapeFn = function(Shape) returns Integer

function measure(c Shape) returns Integer
	return c.area()
end 'measure'

function apply(f ShapeFn, v Shape) returns Integer
	return f(v)
end 'apply'

function main() returns ExitCode
	return try apply(measure, v: Sq.create(42)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-function-value-may-take-an-interface -->
A function value may be taken off the name of a function whose parameter is an interface type: `let f = measure` and `f(Sq.create(42))` dispatches `area`, so the exit code is 42.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
end 'Shape'

type Sq implements Shape
	let s as Integer

	function area() returns Integer
		return self.s
	end 'area'

	static function create(s Integer) returns Self
		return Self{s: s}
	end 'create'
end 'Sq'

function measure(c Shape) returns Integer
	return c.area()
end 'measure'

function main() returns ExitCode
	let f = measure
	return try f(Sq.create(42)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: interface-dispatch.function-values-over-concrete-types-still-compile -->
A function type whose parameter is a concrete type, and a function value stored in a struct field and called back out of it, behave as every function value does, beside the function types that take an interface value (`a-function-type-may-take-an-interface`). `31 + 11`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
end 'Shape'

type Sq implements Shape
	let s as Integer

	function area() returns Integer
		return self.s
	end 'area'

	static function create(s Integer) returns Self
		return Self{s: s}
	end 'create'
end 'Sq'

typealias SqFn = function(Sq) returns Integer

function measure(v Sq) returns Integer
	return v.area()
end 'measure'

function apply(f SqFn, v Sq) returns Integer
	return f(v)
end 'apply'

type Holder
	let f as SqFn

	static function create(consumes f SqFn) returns Self
		return Self{f: f}
	end 'create'

	function run(v Sq) returns Integer
		return self.f(v)
	end 'run'
end 'Holder'

function main() returns ExitCode
	return try (apply(measure, v: Sq.create(31)) + Holder.create(measure).run(Sq.create(11))) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-tuple-element-may-be-an-interface -->
A tuple element may be an interface type. `Pair` is `(Shape, Integer)`, a `Sq` is built into one and `take` reads its integer element, so the exit code is 42, and the interface value in the tuple is dropped with it.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
end 'Shape'

type Sq implements Shape
	let s as Integer

	function area() returns Integer
		return self.s
	end 'area'

	static function create(s Integer) returns Self
		return Self{s: s}
	end 'create'
end 'Sq'

typealias Pair = (Shape, Integer)

function take(p Pair) returns Integer
	return p.1
end 'take'

function main() returns ExitCode
	let pair = (Sq.create(30), 42) as Pair
	return try take(pair) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-tuple-element-may-be-an-interface-in-a-parameter -->
The same tuple written inline in a parameter position, with no `typealias`: `take((Sq.create(30), 42))` reads the integer element, so the exit code is 42.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
end 'Shape'

type Sq implements Shape
	let s as Integer

	function area() returns Integer
		return self.s
	end 'area'

	static function create(s Integer) returns Self
		return Self{s: s}
	end 'create'
end 'Sq'

function take(p (Shape, Integer)) returns Integer
	return p.1
end 'take'

function main() returns ExitCode
	return try take((Sq.create(30), 42)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-tuple-element-may-be-an-interface-in-a-return -->
The same tuple written inline in a return position: `make` returns `(Shape, Integer)` holding a `Sq` and 2, and reading the integer element gives exit code 2.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
end 'Shape'

type Sq implements Shape
	let s as Integer

	function area() returns Integer
		return self.s
	end 'area'

	static function create(s Integer) returns Self
		return Self{s: s}
	end 'create'
end 'Sq'

function make() returns (Shape, Integer)
	return (Sq.create(1), 2)
end 'make'

function main() returns ExitCode
	let pair = make()
	return try pair.1 as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: interface-dispatch.tuples-over-concrete-types-still-compile -->
A tuple whose elements are concrete types holds a conformer and answers, beside the tuples that hold an interface value (`a-tuple-element-may-be-an-interface`).
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
end 'Shape'

type Sq implements Shape
	let s as Integer

	function area() returns Integer
		return self.s
	end 'area'

	static function create(s Integer) returns Self
		return Self{s: s}
	end 'create'
end 'Sq'

typealias Pair = (Sq, Integer)

function take(p Pair) returns Integer
	return try p.0.area() + p.1 otherwise panic("out of range")
end 'take'

function main() returns ExitCode
	return try take((Sq.create(11), 31)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: an-interface-typed-requirement-return-dispatches -->
A requirement may return an interface type. `Maker.make` returns a `Shape`, `SqMaker` implements it, and `build` dispatches `area` on the result of a call through a `Maker`, so the exit code is 42.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
end 'Shape'

type Sq implements Shape
	let s as Integer

	function area() returns Integer
		return self.s
	end 'area'

	static function create(s Integer) returns Self
		return Self{s: s}
	end 'create'
end 'Sq'

interface Maker
	function make() returns Shape
end 'Maker'

type SqMaker implements Maker
	let side as Integer

	function make() returns Shape
		return Sq.create(side)
	end 'make'

	static function create(side Integer) returns Self
		return Self{side: side}
	end 'create'
end 'SqMaker'

function build(m Maker) returns Integer
	let shape = m.make()
	return shape.area()
end 'build'

function main() returns ExitCode
	return try build(SqMaker.create(42)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-function-type-may-return-an-interface -->
A function type may return an interface type. `MakeFn` is `function(Integer) returns Shape`, `build` calls one and dispatches `area` on the result, and `makeSq` is passed as the function value, so the exit code is 42.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
end 'Shape'

type Sq implements Shape
	let s as Integer

	function area() returns Integer
		return self.s
	end 'area'

	static function create(s Integer) returns Self
		return Self{s: s}
	end 'create'
end 'Sq'

typealias MakeFn = function(Integer) returns Shape

function makeSq(n Integer) returns Shape
	return Sq.create(n)
end 'makeSq'

function build(make MakeFn, n Integer) returns Integer
	let shape = make(n)
	return shape.area()
end 'build'

function main() returns ExitCode
	return try build(makeSq, n: 42) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: dispatch-arg-per-instance-alias-mismatch-error -->
⭐ **A WITNESS DISPATCH AGREES WITH A DIRECT CALL, one identity KIND over.** `witnessFormalDeclaredType`
recovers the formal's pre-erasure identity for more than a boxed enum: a PER-INSTANCE ranged alias erases
to bare `integer` exactly as a boxed enum does, so with no carrier the formal would read as a plain int
and any int would satisfy it.

**The DIRECT call `im.take(n)` is `E3005: expected 'IntPool.Idx', got 'int'`, and the identical
requirement dispatched through a witness answers the same.** Otherwise `9999` — a value four orders of
magnitude outside the declared `int(0 to 15)` — would reach the formal, and a ranged type's guarantee
would be silently voided on one of the two routes.

The carrier is asked of `SemanticCheck.aggregateNameFor`, the whole-program
classifier this pass already owns, rather than of a classification of its own — LIVE first and PRE-ERASURE second — the same two steps
`checkOneArgType` takes for every other argument.
```maxon

typealias Integer = int(i64.min to i64.max)

type Pool uses T
	export typealias Idx = int(0 to 15)
	export var v as T

	static function create(v T) returns Pool where T implements Copyable
		return Self{v: v.clone()}
	end 'create'
end 'Pool'

typealias IntPool = Pool with Integer

interface Taker
	function take(i IntPool.Idx) returns Integer
end 'Taker'

type Impl implements Taker
	let base as Integer

	function take(i IntPool.Idx) returns Integer
		return try base + (i as Integer) otherwise panic("out of range")
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Impl'

type Box uses T where T implements Taker
	let item as T

	function go(n Integer) returns Integer
		return self.item.take(n)
	end 'go'

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Box'

typealias ImplBox = Box with Impl

function main() returns ExitCode
	print("v={ImplBox.create(Impl.create(20)).go(9999)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/interface-dispatch/dispatch-arg-per-instance-alias-mismatch-error.maxon:36:20: argument type mismatch for 'i': expected 'IntPool.Idx', got 'Integer' — 'IntPool.Idx' does not hold every value of 'Integer': cast it with 'as IntPool.Idx', which fails or converts a value outside 'IntPool.Idx', or give it a type that 'IntPool.Idx' holds
```

<!-- test: dispatch-arg-per-instance-alias-agrees -->
⚠ **THE FALSE-REFUSAL CONTROL for the case above.** The carrier must name the per-instance alias on BOTH
sides, so the legal call — a genuine `IntPool.Idx` actual at an `IntPool.Idx` formal, through a witness —
has to stay green. A cure that merely started refusing would take this program with it.
```maxon

typealias Integer = int(i64.min to i64.max)

type Pool uses T
	export typealias Idx = int(0 to 15)
	export var v as T

	static function create(v T) returns Pool where T implements Copyable
		return Self{v: v.clone()}
	end 'create'
end 'Pool'

typealias IntPool = Pool with Integer

interface Taker
	function take(i IntPool.Idx) returns Integer
end 'Taker'

type Impl implements Taker
	let base as Integer

	function take(i IntPool.Idx) returns Integer
		return try base + (i as Integer) otherwise panic("out of range")
	end 'take'

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'
end 'Impl'

type Box uses T where T implements Taker
	let item as T

	function go() returns Integer
		return self.item.take(3 as IntPool.Idx)
	end 'go'

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Box'

typealias ImplBox = Box with Impl

function main() returns ExitCode
	print("v={ImplBox.create(Impl.create(20)).go()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
v=23
```

### A conformer's implementation that reaches the library, through every route that uses a conformance

An implementation of a requirement is called by no call written in the program, only through an interface value or a constrained type parameter, so a library function it calls must be built even though no direct call reaches it. `print` is why this is pinned: a requirement implementation that prints is among the commonest shapes in the language, where one that sleeps is exotic.

These are three routes, not three spellings of one: a conformance is used when a value is widened at a call argument, when a value is widened at a return, and when a constrained method is called with the conformer. A rule keyed on dispatches alone leaves the other two uncovered, and one keyed on signatures would build every conformance in the program. What decides it is the conformer: a conformance of `T` is used only where a `T` value is.

The conformer's field is an `int`, so these three cases are about the implementation alone. A conformer with a managed field is dropped through its own destructor, which needs the library's string release on a program whose implementation calls into no library at all; `witness-conformer-with-a-managed-field-reaching-no-stdlib` pins that.

The dispatched route: the interface value is built and dispatched on.

<!-- test: witness-impl-reaching-stdlib-when-dispatched -->
```maxon
typealias Tag = int(0 to 100)

interface Printer
	function show()
end 'Printer'

type Thing implements Printer
	let label as Tag

	static function create(label Tag) returns Self
		return Self{label: label}
	end 'create'

	function show()
		print("shown: {label}\n")
	end 'show'
end 'Thing'

type Holder
	export let p as Printer
	export let n as ExitCode

	static function create(consumes p Printer, n ExitCode) returns Self
		return Self{p: p, n: n}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(Thing.create(7), n: 3)
	h.p.show()
	return h.n
end 'main'
```
```exitcode
3
```
```stdout
shown: 7
```

The widened-but-never-dispatched route: the same program with the one dispatch removed. `Thing.show` is still a conformer's implementation that calls into the library. Whether anything dispatches on an interface value is a separate question from whether one exists.

<!-- test: witness-impl-reaching-stdlib-when-only-boxed -->
```maxon
typealias Tag = int(0 to 100)

interface Printer
	function show()
end 'Printer'

type Thing implements Printer
	let label as Tag

	static function create(label Tag) returns Self
		return Self{label: label}
	end 'create'

	function show()
		print("never shown\n")
	end 'show'
end 'Thing'

type Holder
	let p as Printer
	export let n as ExitCode

	static function create(consumes p Printer, n ExitCode) returns Self
		return Self{p: p, n: n}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(Thing.create(7), n: 3)
	return h.n
end 'main'
```
```exitcode
3
```
```stdout
```

The return route. A value widens to an interface in two places in the language, a call argument and a return, and this is the other one: no interface-typed parameter appears anywhere.

<!-- test: witness-impl-reaching-stdlib-through-a-returned-existential -->
```maxon
typealias Tag = int(0 to 100)

interface Printer
	function show()
end 'Printer'

type Thing implements Printer
	let label as Tag

	static function create(label Tag) returns Self
		return Self{label: label}
	end 'create'

	function show()
		print("never shown\n")
	end 'show'
end 'Thing'

// The discard is the shape under test, so `box` must have an effect — see `discarded-results.md`.
function box(mutates boxes Tag) returns Printer
	boxes = try boxes + 1 otherwise panic("out of range")
	return Thing.create(7)
end 'box'

function main() returns ExitCode
	var boxes = 0 as Tag
	_ = box(boxes)
	return 2 + boxes
end 'main'
```
```exitcode
3
```
```stdout
```

The `where T implements Iface` constraint route: a constrained method called with a conformer works even when its body never touches `T`. `constantAnswer()` returns a literal, and `Point`'s `Digest` conformance, whose implementation calls into the library, is still used.

<!-- test: witness-impl-reaching-stdlib-through-an-untouched-constraint -->
```maxon
typealias Code = int(0 to 1000)

interface Digest
	function digest() returns Code
end 'Digest'

type Point implements Digest
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns Code
		print("never shown\n")
		return self.x
	end 'digest'
end 'Point'

type Box uses T where T implements Digest
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function constantAnswer() returns Code
		return 3
	end 'constantAnswer'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let b = PointBox.create(Point.create(7))
	return try b.constantAnswer() as ExitCode otherwise panic("b.constantAnswer() is not an exit code")
end 'main'
```
```exitcode
3
```
```stdout
```

And the same constraint dispatched, so the pair brackets the constraint route as the first two cases bracket the widening route.

<!-- test: witness-impl-reaching-stdlib-through-a-dispatched-constraint -->
```maxon
typealias Code = int(0 to 1000)

interface Digest
	function digest() returns Code
end 'Digest'

type Point implements Digest
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns Code
		print("digesting {self.x}\n")
		return self.x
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
	let b = PointBox.create(Point.create(3))
	return try b.itemDigest() as ExitCode otherwise panic("b.itemDigest() is not an exit code")
end 'main'
```
```exitcode
3
```
```stdout
digesting 3
```

<!-- test: a-witness-argument-of-a-contested-nominal-name-reads-the-interfaces-file -->
A witness call's formal names the type the interface's own file declares, not an unmarked alias of the same name in another directory.
```maxon
// --- file: a.maxon
typealias Integer = int(i64.min to i64.max)

union Msg
	ping(n Integer)
	quit
end 'Msg'

interface Sink
	function take(m Msg) returns Integer
end 'Sink'

type Counter implements Sink
	let base as Integer

	static function create() returns Self
		return Self{base: 0}
	end 'create'

	function take(m Msg) returns Integer
		match m 'which'
			ping(n) then return try self.base + n otherwise panic("out of range")
			quit then return self.base
		end 'which'
	end 'take'
end 'Counter'

type Post
	let sink as Sink

	static function create() returns Self
		return Self{sink: Counter.create()}
	end 'create'

	function send() returns Integer
		return self.sink.take(Msg.ping(1))
	end 'send'
end 'Post'

function main() returns ExitCode
	let post = Post.create()
	if post.send() == 1 and z.bothWays() 'sent'
		return 1
	end 'sent'
	return 0
end 'main'

// --- file: z/z.maxon
typealias Msg = int(0 to 3)

export function bothWays() returns bool
	let low = 1 as Msg
	return low == 1
end 'bothWays'
```
```exitcode
1
```

<!-- test: witness-conformer-with-a-managed-field-reaching-no-stdlib -->
```maxon
typealias Tag = int(0 to 100)

interface Sized
	function size() returns Tag
end 'Sized'

type Thing implements Sized
	let label as String

	static function create(label String) returns Self
		return Self{label: label.clone()}
	end 'create'

	function size() returns Tag
		return 7
	end 'size'
end 'Thing'

type Holder
	export let p as Sized
	export let n as ExitCode

	static function create(consumes p Sized, n ExitCode) returns Self
		return Self{p: p, n: n}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(Thing.create("a label"), n: 3)
	return try h.n + (h.p.size() as ExitCode) otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

A module-level `let` cannot hold an interface value (an initializer of an interface type is refused), so the global holds the concrete enum and the widening happens in `main`. The enum is named by nothing but the initializer of that `let`: no function body mentions `Color`, yet its `Named` conformance is used and its `name` implementation runs.

<!-- test: witness-impl-of-an-enum-named-only-by-a-global-initializer -->
```maxon
interface Named
	function name() returns String
end 'Named'

enum Color implements Named
	red

	function name() returns String
		return "red"
	end 'name'
end 'Color'

type Holder
	export let named as Named

	static function create(consumes named Named) returns Self
		return Self{named: named}
	end 'create'
end 'Holder'

let Fallback = Color.red

function main() returns ExitCode
	let holder = Holder.create(Fallback)
	print("{holder.named.name()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
red
```

The same route with the interface and the enum both in the standard library: the user's program names the enum only in the global's initializer.

<!-- test: witness-impl-of-a-library-enum-named-only-by-a-global-initializer -->
```maxon
// --- stdlib-overlay: system/console/Console.maxon
public interface ZNamed
	function name() returns String
end 'ZNamed'

public enum ZColor implements ZNamed
	red

	public function name() returns String
		return "red"
	end 'name'
end 'ZColor'
// --- file: main.maxon
type Holder
	export let named as ZNamed

	static function create(consumes named ZNamed) returns Self
		return Self{named: named}
	end 'create'
end 'Holder'

let Fallback = ZColor.red

function main() returns ExitCode
	let holder = Holder.create(Fallback)
	print("{holder.named.name()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
red
```

The same route when the requirement implementation itself reaches stdlib (`print`), the body the walk can credit only through the conformer.

<!-- test: witness-impl-reaching-stdlib-of-an-enum-named-only-by-a-global-initializer -->
```maxon
interface Speaker
	function speak()
end 'Speaker'

enum Mood implements Speaker
	calm

	function speak()
		print("calm\n")
	end 'speak'
end 'Mood'

type Holder
	export let speaker as Speaker

	static function create(consumes speaker Speaker) returns Self
		return Self{speaker: speaker}
	end 'create'
end 'Holder'

let Default = Mood.calm

function main() returns ExitCode
	let holder = Holder.create(Default)
	holder.speaker.speak()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
calm
```


<!-- test: interface-return-of-two-conformers-at-three-depths-of-owned-locals -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Herald
	function announce() returns String
end 'Herald'

type Welsh implements Herald
	let name as String

	function announce() returns String
		return "shwmae {name}"
	end 'announce'

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Welsh'

type Dutch implements Herald
	let name as String

	function announce() returns String
		return "hallo {name}"
	end 'announce'

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Dutch'

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function choose(n Integer) returns Herald
	let opening = "opening {n}"
	let middle = "middle {n}"
	if n == 1 'one'
		return Welsh.create(opening)
	end 'one'
	let closing = "closing {n}"
	if n == 2 'two'
		return Dutch.create(middle)
	end 'two'
	print("{opening} {middle} {closing}\n")
	return Welsh.create(closing)
end 'choose'

function main() returns ExitCode
	for n in 1 upto 4 'each'
		let herald = choose(opaque(n))
		print("{herald.announce()}\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
shwmae opening 1
hallo middle 2
opening 3 middle 3 closing 3
shwmae closing 3
```


<!-- test: interface-requirement-returning-byte-array-throws-through-two-conformers -->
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

function apply(t Transform, data ByteArray) returns ByteArray throws ProbeError
	let r = try t.run(data)
	return r
end 'apply'

function orEmpty(t Transform, data ByteArray) returns ByteArray
	let r = try t.run(data) otherwise ByteArray.create(0)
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
	let doubled = try apply(Doubler.create(8), data: data) otherwise ByteArray.create(0)
	show(doubled)
	let reversed = try apply(Reverser.create(8), data: data) otherwise ByteArray.create(0)
	show(reversed)
	let refused = try apply(Doubler.create(2), data: data) otherwise ByteArray.create(0)
	show(refused)
	show(orEmpty(Reverser.create(8), data: data))
	show(orEmpty(Doubler.create(2), data: data))
	show(orEmpty(Reverser.create(2), data: data))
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
0:
```

<!-- test: interface-requirement-returning-a-user-array-alias-through-two-conformers -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Numbers = Array with Integer

interface Source
	function nums(n Integer) returns Numbers
end 'Source'

type Counting implements Source
	let start as Integer

	static function create(start Integer) returns Self
		return Self{start: start}
	end 'create'

	function nums(n Integer) returns Numbers
		var out = Numbers.create(0)
		for i in 0 upto n 'each'
			out.push(try self.start + i otherwise panic("out of range"))
		end 'each'
		return out
	end 'nums'
end 'Counting'

type Squares implements Source
	let scale as Integer

	static function create(scale Integer) returns Self
		return Self{scale: scale}
	end 'create'

	function nums(n Integer) returns Numbers
		var out = Numbers.create(0)
		for i in 0 upto n 'each'
			out.push(try i * i * self.scale otherwise panic("out of range"))
		end 'each'
		return out
	end 'nums'
end 'Squares'

function report(s Source, n Integer)
	let size = s.nums(n).count()
	let xs = s.nums(n)
	print("{size} {xs.count()}:")
	for x in xs 'each'
		print(" {x}")
	end 'each'
	print("\n")
end 'report'

function main() returns ExitCode
	report(Counting.create(10), n: 3)
	report(Squares.create(2), n: 4)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 3: 10 11 12
4 4: 0 2 8 18
```

<!-- test: interface-requirements-returning-byte-array-and-a-map-alias-through-two-conformers -->
A requirement returning the stdlib `ByteArray` without `throws`, and one returning a user alias of a `Map`,
called through an interface-typed parameter: each result is the container its requirement declares, so its
`count()` and its element reads work for either conformer.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Tally = Map with (String, Integer)

interface Survey
	function packed() returns ByteArray
	function tally() returns Tally
end 'Survey'

type Small implements Survey
	let base as Integer

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'

	function packed() returns ByteArray
		return ByteArray from [9, 8, 7]
	end 'packed'

	function tally() returns Tally
		var t = Tally.create()
		t.upsert("x", value: try self.base * 10 otherwise panic("out of range"))
		return t
	end 'tally'
end 'Small'

type Large implements Survey
	let base as Integer

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'

	function packed() returns ByteArray
		var out = ByteArray.create(0)
		for i in 0 upto 4 'each'
			out.push((200 + i) as Byte)
		end 'each'
		return out
	end 'packed'

	function tally() returns Tally
		var t = Tally.create()
		t.upsert("x", value: self.base)
		t.upsert("y", value: try self.base + 5 otherwise panic("out of range"))
		return t
	end 'tally'
end 'Large'

function report(s Survey)
	let packed = s.packed()
	let first = try packed.get(0) otherwise 0
	let last = try packed.get(packed.count() - 1) otherwise 0
	print("packed {packed.count()}: {first} {last}\n")
	let tally = s.tally()
	let x = try tally.get("x") otherwise 0
	let y = try tally.get("y") otherwise -1
	print("tally {tally.count()}: {x} {y}\n")
end 'report'

function main() returns ExitCode
	report(Small.create(4))
	report(Large.create(7))
	return 0
end 'main'
```
```exitcode
0
```
```stdout
packed 3: 9 7
tally 1: 40 -1
packed 4: 200 203
tally 2: 7 12
```

<!-- test: error.interface-requirement-result-keeps-its-alias -->
A call through an interface-typed value is typed by the requirement's declared return alias, exactly as a
direct call to the conformer is: `Other` is a second alias of the same instance, so the result of `m.make()`
does not fit an `Other` parameter.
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

function viaInterface(m Maker) returns Integer
	return head(m.make())
end 'viaInterface'

function main() returns ExitCode
	return try viaInterface(Builder.create(42)) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3005: specs/interface-dispatch/error.interface-requirement-result-keeps-its-alias.maxon:31:9: argument type mismatch for 'xs': expected 'Other', got 'IntArray'
```

<!-- test: error.a-witness-argument-of-another-instance-is-refused -->
An argument to a call through an interface-typed value is judged against the requirement's declared
parameter alias, exactly as a direct call to the conformer judges it: a `Strings` is not an `IntArray`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias Strings = Array with String

interface Summer
	function total(xs IntArray) returns Integer
end 'Summer'

type Adder implements Summer
	let base as Integer

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'

	function total(xs IntArray) returns Integer
		var t = self.base
		for x in xs 'each'
			t = try t + x otherwise panic("out of range")
		end 'each'
		return t
	end 'total'
end 'Adder'

function viaInterface(s Summer) returns Integer
	return s.total(Strings.create(0))
end 'viaInterface'

function main() returns ExitCode
	return try viaInterface(Adder.create(0)) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3005: specs/interface-dispatch/error.a-witness-argument-of-another-instance-is-refused.maxon:29:11: argument type mismatch for 'xs': expected 'IntArray', got 'Strings'
```

<!-- test: error.a-witness-argument-of-another-alias-is-refused -->
`Other` is a second alias of the same instance as `IntArray`, so an `Other` argument does not fit the
requirement's `IntArray` parameter through the interface, as it does not fit it in a direct call.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias Other = Array with Integer

interface Summer
	function total(xs IntArray) returns Integer
end 'Summer'

type Adder implements Summer
	let base as Integer

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'

	function total(xs IntArray) returns Integer
		var t = self.base
		for x in xs 'each'
			t = try t + x otherwise panic("out of range")
		end 'each'
		return t
	end 'total'
end 'Adder'

function viaInterface(s Summer) returns Integer
	return s.total(Other.create(0))
end 'viaInterface'

function main() returns ExitCode
	return try viaInterface(Adder.create(0)) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3005: specs/interface-dispatch/error.a-witness-argument-of-another-alias-is-refused.maxon:29:11: argument type mismatch for 'xs': expected 'IntArray', got 'Other'
```

<!-- test: interface-requirement-returning-a-character-through-two-conformers -->
A requirement returning `Character` hands each conformer's grapheme back through the interface-typed value,
owned by the caller exactly as a direct call's result is.
```maxon
interface Glyphs
	function glyph() returns Character
end 'Glyphs'

type Letter implements Glyphs
	let ch as Character

	static function create(ch Character) returns Self
		return Self{ch: ch.clone()}
	end 'create'

	function glyph() returns Character
		return self.ch.clone()
	end 'glyph'
end 'Letter'

type Mark implements Glyphs
	let ch as Character

	static function create(ch Character) returns Self
		return Self{ch: ch.clone()}
	end 'create'

	function glyph() returns Character
		return self.ch.clone()
	end 'glyph'
end 'Mark'

function codeOf(g Glyphs) returns ExitCode
	let c = g.glyph()
	for cp in c.codepoints() 'first'
		return try cp as ExitCode otherwise panic("cp is not an exit code")
	end 'first'
	return 0
end 'codeOf'

function main() returns ExitCode
	return try codeOf(Letter.create('A')) + codeOf(Mark.create('B')) otherwise panic("out of range")
end 'main'
```
```exitcode
131
```

<!-- test: error.a-witness-argument-to-a-character-formal-is-refused -->
An argument to a requirement's `Character` parameter is judged through the interface exactly as a direct
call to the conformer judges it: an integer is not a `Character`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Sink
	function put(c Character) returns Integer
end 'Sink'

type Counter implements Sink
	let base as Integer

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'

	function put(c Character) returns Integer
		var n = self.base
		for _ in c.codepoints() 'each'
			n = try n + 1 otherwise panic("out of range")
		end 'each'
		return n
	end 'put'
end 'Counter'

function viaInterface(s Sink) returns Integer
	return s.put(5)
end 'viaInterface'

function main() returns ExitCode
	return try viaInterface(Counter.create(0)) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3005: specs/interface-dispatch/error.a-witness-argument-to-a-character-formal-is-refused.maxon:25:11: argument type mismatch for 'c': expected 'Character', got 'int'
```

<!-- test: interface-returning-function-with-a-panic-path -->
A function that returns an interface type may abort on a path of its own. The abort's dead return holds no
conformer, and the function still builds and runs.
```maxon
interface Speaker
	function speak() returns ExitCode
end 'Speaker'

type Dog implements Speaker
	let volume as ExitCode

	static function create(volume ExitCode) returns Self
		return Self{volume: volume}
	end 'create'

	function speak() returns ExitCode
		return self.volume
	end 'speak'
end 'Dog'

function adopt(volume ExitCode) returns Speaker
	if volume > 100 'tooLoud'
		panic("too loud")
	end 'tooLoud'
	return Dog.create(volume)
end 'adopt'

function main() returns ExitCode
	let speaker = adopt(7)
	return speaker.speak()
end 'main'
```
```exitcode
7
```

<!-- test: interface-returning-function-with-a-guarded-shift -->
The guard a shift by a count of unknown sign adds aborts on a path of its own, and a function returning an
interface type widens nothing there either.
```maxon
typealias Signed = int(i64.min to i64.max)

interface Speaker
	function speak() returns Signed
end 'Speaker'

type Dog implements Speaker
	let volume as Signed

	static function create(volume Signed) returns Self
		return Self{volume: volume}
	end 'create'

	function speak() returns Signed
		return self.volume
	end 'speak'
end 'Dog'

function adopt(volume Signed, count Signed) returns Speaker
	return Dog.create(try volume shl count otherwise panic("out of range"))
end 'adopt'

function main() returns ExitCode
	let speaker = adopt(3, count: 2)
	return try speaker.speak() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
12
```

<!-- test: interface-return-of-a-try-otherwise-panic-in-two-match-arms -->
A function declared to return an interface type returns a different conformer from each arm of a `match`,
each reached through `try … otherwise panic`.
```maxon
enum SpeakerError implements Error
	tooLoud
end 'SpeakerError'

interface Speaker
	function speak() returns ExitCode
end 'Speaker'

type Dog implements Speaker
	let volume as ExitCode

	static function create(volume ExitCode) returns Self throws SpeakerError
		if volume > 100 'tooLoud'
			throw SpeakerError.tooLoud
		end 'tooLoud'
		return Self{volume: volume}
	end 'create'

	function speak() returns ExitCode
		return self.volume
	end 'speak'
end 'Dog'

type Cat implements Speaker
	let volume as ExitCode

	static function create(volume ExitCode) returns Self throws SpeakerError
		if volume > 100 'tooLoud'
			throw SpeakerError.tooLoud
		end 'tooLoud'
		return Self{volume: volume}
	end 'create'

	function speak() returns ExitCode
		return try self.volume + 1 otherwise panic("out of range")
	end 'speak'
end 'Cat'

enum Kind
	dog
	cat
end 'Kind'

function adopt(kind Kind, volume ExitCode) returns Speaker
	match kind 'kind'
		dog then return try Dog.create(volume) otherwise panic("a dog of this volume was refused")
		cat then return try Cat.create(volume) otherwise panic("a cat of this volume was refused")
	end 'kind'
end 'adopt'

function main() returns ExitCode
	let first = adopt(Kind.dog, volume: 10)
	let second = adopt(Kind.cat, volume: 20)
	return try first.speak() + second.speak() otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

<!-- test: match-expression-returning-two-conformers-through-the-declared-interface -->
A `match` expression returned from a function declared to return an interface type gives a different
conformer from each arm.
```maxon
interface Speaker
	function speak() returns ExitCode
end 'Speaker'

type Dog implements Speaker
	let volume as ExitCode

	static function create(volume ExitCode) returns Self
		return Self{volume: volume}
	end 'create'

	function speak() returns ExitCode
		return self.volume
	end 'speak'
end 'Dog'

type Cat implements Speaker
	let volume as ExitCode

	static function create(volume ExitCode) returns Self
		return Self{volume: volume}
	end 'create'

	function speak() returns ExitCode
		return try self.volume + 1 otherwise panic("out of range")
	end 'speak'
end 'Cat'

enum Kind
	dog
	cat
end 'Kind'

function adopt(kind Kind, volume ExitCode) returns Speaker
	return match kind 'kind'
		dog gives Dog.create(volume)
		cat gives Cat.create(volume)
	end 'kind'
end 'adopt'

function main() returns ExitCode
	let first = adopt(Kind.dog, volume: 10)
	let second = adopt(Kind.cat, volume: 20)
	return try first.speak() + second.speak() otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

### A constant and a float boxed as an interface value

<!-- test: an-integer-constant-is-boxed-as-the-number-it-is -->
An integer constant boxed as an interface value is a value of the word its number takes, so one past `i64.max` is the number
it is in its box, whether passed, cast or held in an array.
```maxon
let Big = u64.max - 5

function show(x Stringable) returns String
	return x.toString()
end 'show'

function main() returns ExitCode
	let s = Big as Stringable
	let a = [Big as Stringable, 5 as Stringable]
	print("{show(Big)} {show(18446744073709551610)} {show(u64.max)} {show(0 - i64.min)} {s.toString()} {show(-3)}\n")
	print("{(try a.get(0) otherwise panic("none")).toString()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551610 18446744073709551610 18446744073709551615 9223372036854775808 18446744073709551610 -3
18446744073709551610
```

<!-- test: a-float-constant-is-boxed-as-an-interface-value -->
A float constant given as an interface value is boxed, as an integer constant is, and its method reads the float the box
holds.
```maxon
let F = 1.5

function show(x Stringable) returns String
	return x.toString()
end 'show'

function main() returns ExitCode
	print("{show(F)} {show(2.25)} {(F as Stringable).toString()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1.5 2.25 1.5
```

<!-- test: a-float-receiver-is-read-from-its-box -->
A call through an interface value passes the value its box holds as a word, so the method of a float type reads its
receiver there: a float of an alias, of a constant and of the float itself, through a parameter and through a bound.
```maxon
typealias Real = float(0.0 to 10.0)

function show(x Stringable) returns String
	return x.toString()
end 'show'

function viaBound(x T) uses T returns String where T implements Stringable
	return x.toString()
end 'viaBound'

function main() returns ExitCode
	let r = try 2.5 as Real otherwise 0.0
	let f = 0.0 - 7.25
	print("{show(r)} {show(f)} {show(3.0)} {r}\n")
	print("{viaBound(r)} {viaBound(f)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2.5 -7.25 3.0 2.5
2.5 -7.25
```
