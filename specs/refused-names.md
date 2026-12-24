---
feature: refused-names
status: stable
keywords: [E2073, E3008, E3011, consequence, recovery]
category: diagnostics
---

# Names the resolve refuses

## Documentation

A name that the resolve refuses (one that the named module does not declare, one that it hides, or one that is no type
where a type is written) breaks its module alone: every module that does not reach it is checked in full. A use of what
the refused name would have given follows from that error, and only the error at the name is reported. So does what a type is
then found to lack: a method, a conformance, an operator, a `toString`, a way to be walked or a literal `init` that a method
of a refused signature would give, or an extension that was refused, one of a typealias among them.

## Tests

<!-- test: error.a-name-its-module-does-not-declare-breaks-that-module-alone -->
`low.fo` in a value, `low.Fx` in a type and `low.Fx.make` at a static call each break the module that writes them:
the module is checked on, `main`, which names all three, is checked, and so is `side`, which names none.
```maxon
// --- file: low/low.maxon
export type Fo
	export var a as Count

	export static function make() returns Fo
		return Fo{a: 1}
	end 'make'
end 'Fo'

type Hid
	var a as Count
end 'Hid'

export interface Ifo
	function go() returns Count
end 'Ifo'

export function foo(n Count) returns Count
	return n
end 'foo'

function hidden(n Count) returns Count
	return n
end 'hidden'

// --- file: side/side.maxon
export function wrong() returns Count
	return "no"
end 'wrong'

// --- file: value/value.maxon
export function v() returns Count
	return low.fo(1)
end 'v'

// --- file: typed/typed.maxon
export function t() returns Count
	var x as low.Fx
	return 1
end 't'

// --- file: made/made.maxon
export function m() returns Count
	let x = low.Fx.make()
	return x.a
end 'm'

// --- file: main.maxon
function main() returns ExitCode
	print("{value.v()} {typed.t()} {made.m()}")
	print("{side.wrong()}")
	return 0
end 'main'
```
```maxoncstderr
error E2073: made/specs/refused-names/error.a-name-its-module-does-not-declare-breaks-that-module-alone.maxon:45:14: module low declares no 'Fx'
error E3005: side/specs/refused-names/error.a-name-its-module-does-not-declare-breaks-that-module-alone.maxon:29:2: Cannot return 'String' from function declared to return 'Count'
error E2073: typed/specs/refused-names/error.a-name-its-module-does-not-declare-breaks-that-module-alone.maxon:39:11: module low declares no 'Fx'
error E2073: value/specs/refused-names/error.a-name-its-module-does-not-declare-breaks-that-module-alone.maxon:34:13: module low declares no 'fo'
```

<!-- test: error.a-hidden-name-breaks-its-module-alone -->
A declaration that `low` does not export, named through it as a value and as a type, breaks the module that names it.
```maxon
// --- file: low/low.maxon
export type Fo
	export var a as Count

	export static function make() returns Fo
		return Fo{a: 1}
	end 'make'
end 'Fo'

type Hid
	var a as Count
end 'Hid'

export interface Ifo
	function go() returns Count
end 'Ifo'

export function foo(n Count) returns Count
	return n
end 'foo'

function hidden(n Count) returns Count
	return n
end 'hidden'

// --- file: side/side.maxon
export function wrong() returns Count
	return "no"
end 'wrong'

// --- file: value/value.maxon
export function v() returns Count
	let n = low.hidden(1)
	return n + 1
end 'v'

// --- file: typed/typed.maxon
export function t() returns Count
	var x as low.Hid
	return x.a
end 't'

// --- file: main.maxon
function main() returns ExitCode
	print("{value.v()} {typed.t()}")
	print("{side.wrong()}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: side/specs/refused-names/error.a-hidden-name-breaks-its-module-alone.maxon:29:2: Cannot return 'String' from function declared to return 'Count'
error E3008: typed/specs/refused-names/error.a-hidden-name-breaks-its-module-alone.maxon:40:11: 'Hid' is not exported from module low: mark it 'export' to use it from module typed
error E3008: value/specs/refused-names/error.a-hidden-name-breaks-its-module-alone.maxon:34:14: 'hidden' is not exported from module low: mark it 'export' to use it from module value
```

<!-- test: error.a-name-that-is-no-type-breaks-its-module-alone -->
A function written where a type is, bare or through its module, breaks the module that writes it there.
```maxon
// --- file: low/low.maxon
export type Fo
	export var a as Count

	export static function make() returns Fo
		return Fo{a: 1}
	end 'make'
end 'Fo'

type Hid
	var a as Count
end 'Hid'

export interface Ifo
	function go() returns Count
end 'Ifo'

export function foo(n Count) returns Count
	return n
end 'foo'

function hidden(n Count) returns Count
	return n
end 'hidden'

// --- file: side/side.maxon
export function wrong() returns Count
	return "no"
end 'wrong'

// --- file: bare/bare.maxon
function w() returns Count
	return 1
end 'w'

export function b() returns Count
	var x as w
	return x.a + w()
end 'b'

// --- file: qualified/qualified.maxon
export function q() returns Count
	var x as low.foo
	return x.a
end 'q'

// --- file: main.maxon
function main() returns ExitCode
	print("{bare.b()} {qualified.q()}")
	print("{side.wrong()}")
	return 0
end 'main'
```
```maxoncstderr
error E3011: bare/specs/refused-names/error.a-name-that-is-no-type-breaks-its-module-alone.maxon:38:11: 'w' is not a type
error E3011: qualified/specs/refused-names/error.a-name-that-is-no-type-breaks-its-module-alone.maxon:44:11: 'low.foo' is not a type
error E3005: side/specs/refused-names/error.a-name-that-is-no-type-breaks-its-module-alone.maxon:29:2: Cannot return 'String' from function declared to return 'Count'
```

<!-- test: error.what-a-refused-name-declares-is-no-second-error -->
A parameter, a result, a field, a typealias, a constant and an `implements` clause that each hold a refused name are
used from `main`: each use follows from the error at the name.
```maxon
// --- file: low/low.maxon
export type Fo
	export var a as Count

	export static function make() returns Fo
		return Fo{a: 1}
	end 'make'
end 'Fo'

type Hid
	var a as Count
end 'Hid'

export interface Ifo
	function go() returns Count
end 'Ifo'

export function foo(n Count) returns Count
	return n
end 'foo'

function hidden(n Count) returns Count
	return n
end 'hidden'

// --- file: side/side.maxon
export function wrong() returns Count
	return "no"
end 'wrong'

// --- file: top/top.maxon
export typealias Many = Array with low.Fx

export let limit = low.kx

export type Holder
	export var f as low.Fx
	export var g as Count

	export static function make() returns Holder
		return Holder{f: 1, g: 2}
	end 'make'
end 'Holder'

export type Goer implements low.Ifx
	var g as Count

	export static function make() returns Goer
		return Goer{g: 1}
	end 'make'

	export function go() returns Count
		return g
	end 'go'
end 'Goer'

export function take(a low.Fx) returns low.Fx
	let b = a.a + 1
	return a
end 'take'

// --- file: main.maxon
function main() returns ExitCode
	let v = top.take(1)
	var many as top.Many
	let h = top.Holder.make()
	print("{v} {v.a} {many.count()} {h.g} {h.f.a} {top.limit + 1} {top.Goer.make().go()}")
	print("{side.wrong()}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: side/specs/refused-names/error.what-a-refused-name-declares-is-no-second-error.maxon:29:2: Cannot return 'String' from function declared to return 'Count'
error E2073: top/specs/refused-names/error.what-a-refused-name-declares-is-no-second-error.maxon:33:36: module low declares no 'Fx'
error E2073: top/specs/refused-names/error.what-a-refused-name-declares-is-no-second-error.maxon:35:24: module low declares no 'kx'
error E2073: top/specs/refused-names/error.what-a-refused-name-declares-is-no-second-error.maxon:38:18: module low declares no 'Fx'
error E2073: top/specs/refused-names/error.what-a-refused-name-declares-is-no-second-error.maxon:46:29: module low declares no 'Ifx'
error E2073: top/specs/refused-names/error.what-a-refused-name-declares-is-no-second-error.maxon:58:24: module low declares no 'Fx'
error E2073: top/specs/refused-names/error.what-a-refused-name-declares-is-no-second-error.maxon:58:40: module low declares no 'Fx'
```

<!-- test: error.a-refused-requirement-or-bound-is-no-second-error -->
An interface loses a requirement whose signature holds a refused name, and a type parameter a bound that does: a call
through either follows from that error. A `where` that names no type parameter is refused by name alone.
```maxon
// --- file: low/low.maxon
export type Fo
	export var a as Count

	export static function make() returns Fo
		return Fo{a: 1}
	end 'make'
end 'Fo'

type Hid
	var a as Count
end 'Hid'

export interface Ifo
	function go() returns Count
end 'Ifo'

export function foo(n Count) returns Count
	return n
end 'foo'

function hidden(n Count) returns Count
	return n
end 'hidden'

// --- file: side/side.maxon
export function wrong() returns Count
	return "no"
end 'wrong'

// --- file: top/top.maxon
export interface Takes
	function take(a low.Fx) returns Count
	function fail() returns Count throws low.Ex
end 'Takes'

export type Taker implements Takes
	var g as Count

	export static function make() returns Taker
		return Taker{g: 1}
	end 'make'

	export function take(a Count) returns Count
		return a
	end 'take'

	export function fail() returns Count
		return g
	end 'fail'
end 'Taker'

export function through(v T) uses T returns Count where T implements Takes
	return v.take(1)
end 'through'

export function bounded(x T) uses T returns Count where T implements low.Ifx
	return x.go()
end 'bounded'

export function unnamed(x T) uses T returns Count where U implements low.Ifo
	return 1
end 'unnamed'

export type Box uses T
	export var v as T

	export static function make(consumes v T) returns Box with T
		return Box{v: v}
	end 'make'
end 'Box'

extension Box where T implements low.Ifx
	export function g() returns Count
		return v.go()
	end 'g'
end 'Box'

export typealias Counted = Box with Count

// --- file: main.maxon
function main() returns ExitCode
	var held as top.Takes
	held = top.Taker.make()
	print("{top.through(top.Taker.make())} {held.take(1)} {top.bounded(1)} {top.Counted.make(1).g()}")
	print("{side.wrong()}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: side/specs/refused-names/error.a-refused-requirement-or-bound-is-no-second-error.maxon:29:2: Cannot return 'String' from function declared to return 'Count'
error E2073: top/specs/refused-names/error.a-refused-requirement-or-bound-is-no-second-error.maxon:34:18: module low declares no 'Fx'
error E2073: top/specs/refused-names/error.a-refused-requirement-or-bound-is-no-second-error.maxon:35:39: module low declares no 'Ex'
error E2073: top/specs/refused-names/error.a-refused-requirement-or-bound-is-no-second-error.maxon:58:70: module low declares no 'Ifx'
error E3916: top/specs/refused-names/error.a-refused-requirement-or-bound-is-no-second-error.maxon:62:57: 'U' is not a type parameter of 'unnamed': declare it with 'uses U', or constrain one that 'unnamed' declares
error E2073: top/specs/refused-names/error.a-refused-requirement-or-bound-is-no-second-error.maxon:74:34: module low declares no 'Ifx'
```

<!-- test: error.what-an-extension-of-a-refused-type-would-give-is-no-second-error -->
The extension's target is refused, so what it declares may be any type's: a method, a typealias or a conformance that
a type lacks, in its module or in one that reaches it, follows from that error.
```maxon
// --- file: low/low.maxon
export type Fo
	export var a as Count

	export static function make() returns Fo
		return Fo{a: 1}
	end 'make'
end 'Fo'

type Hid
	var a as Count
end 'Hid'

export interface Ifo
	function go() returns Count
end 'Ifo'

export function foo(n Count) returns Count
	return n
end 'foo'

function hidden(n Count) returns Count
	return n
end 'hidden'

// --- file: side/side.maxon
export function wrong() returns Count
	return "no"
end 'wrong'

// --- file: top/top.maxon
extension low.Fx implements low.Ifo
	export typealias Element = Count

	export function go() returns Count
		return 1
	end 'go'

	export function more() returns Count
		return 1
	end 'more'
end 'Fx'

export function use(v T) uses T returns Count where T implements low.Ifo
	return v.go()
end 'use'

export function methods() returns Count
	let n = 1 as Count
	return low.Fo.make().more() + n.more()
end 'methods'

export function element() returns Count
	var e as low.Fo.Element
	return e
end 'element'

export function bound() returns Count
	return use(low.Fo.make())
end 'bound'

export function held() returns Count
	var x as low.Ifo
	x = low.Fo.make()
	return x.go()
end 'held'

// --- file: main.maxon
function main() returns ExitCode
	print("{top.methods()} {top.element()} {top.bound()} {top.held()} {low.Fo.make().more()} {top.use(low.Fo.make())}")
	print("{side.wrong()}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: side/specs/refused-names/error.what-an-extension-of-a-refused-type-would-give-is-no-second-error.maxon:29:2: Cannot return 'String' from function declared to return 'Count'
error E2073: top/specs/refused-names/error.what-an-extension-of-a-refused-type-would-give-is-no-second-error.maxon:33:11: module low declares no 'Fx'
```

<!-- test: error.a-conformance-a-refused-clause-would-give-is-no-second-error -->
The extension's `implements` names a refused interface: a value of the type put where an interface is expected, or at
a bound, follows from that error.
```maxon
// --- file: low/low.maxon
export type Fo
	export var a as Count

	export static function make() returns Fo
		return Fo{a: 1}
	end 'make'
end 'Fo'

type Hid
	var a as Count
end 'Hid'

export interface Ifo
	function go() returns Count
end 'Ifo'

export function foo(n Count) returns Count
	return n
end 'foo'

function hidden(n Count) returns Count
	return n
end 'hidden'

// --- file: side/side.maxon
export function wrong() returns Count
	return "no"
end 'wrong'

// --- file: top/top.maxon
extension low.Fo implements low.Ifx
	export function go() returns Count
		return a
	end 'go'
end 'Fo'

export function use(v T) uses T returns Count where T implements low.Ifo
	return v.go()
end 'use'

export function held() returns Count
	var x as low.Ifo
	x = low.Fo.make()
	return x.go()
end 'held'

// --- file: main.maxon
function main() returns ExitCode
	print("{top.held()} {top.use(low.Fo.make())}")
	print("{side.wrong()}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: side/specs/refused-names/error.a-conformance-a-refused-clause-would-give-is-no-second-error.maxon:29:2: Cannot return 'String' from function declared to return 'Count'
error E2073: top/specs/refused-names/error.a-conformance-a-refused-clause-would-give-is-no-second-error.maxon:33:29: module low declares no 'Ifx'
```

<!-- test: error.a-refused-name-in-a-call-or-a-precondition-is-no-second-error -->
A function typealias over a refused type, a `spawn` of a refused name, a `requires` clause that compares one, and
`export` or a module written as a value are each refused once.
```maxon
// --- file: low/low.maxon
export type Fo
	export var a as Count

	export static function make() returns Fo
		return Fo{a: 1}
	end 'make'
end 'Fo'

type Hid
	var a as Count
end 'Hid'

export interface Ifo
	function go() returns Count
end 'Ifo'

export function foo(n Count) returns Count
	return n
end 'foo'

function hidden(n Count) returns Count
	return n
end 'hidden'

// --- file: low/sub/sub.maxon
export function one() returns Count
	return 1
end 'one'

// --- file: side/side.maxon
export function wrong() returns Count
	return "no"
end 'wrong'

// --- file: top/top.maxon
export typealias Step = function(low.Fx) returns low.Fx

export function apply(f Step) returns Count
	let v = f(1)
	return v.a
end 'apply'

export function spawned() returns Count
	let h = spawn low.nope.create()
	return 1
end 'spawned'

export function bounded(n Count) returns Count requires n < low.nope
	return n
end 'bounded'

export function rooted() returns Count
	let r = export
	return 1
end 'rooted'

export function moduled() returns Count
	let m = low.sub
	return 1
end 'moduled'

// --- file: main.maxon
function main() returns ExitCode
	print("{top.apply(function(x) gives x)} {top.spawned()} {top.bounded(1)} {top.rooted()} {top.moduled()}")
	print("{side.wrong()}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: side/specs/refused-names/error.a-refused-name-in-a-call-or-a-precondition-is-no-second-error.maxon:34:2: Cannot return 'String' from function declared to return 'Count'
error E2073: top/specs/refused-names/error.a-refused-name-in-a-call-or-a-precondition-is-no-second-error.maxon:38:34: module low declares no 'Fx'
error E2073: top/specs/refused-names/error.a-refused-name-in-a-call-or-a-precondition-is-no-second-error.maxon:38:50: module low declares no 'Fx'
error E2073: top/specs/refused-names/error.a-refused-name-in-a-call-or-a-precondition-is-no-second-error.maxon:46:20: module low declares no 'nope'
error E2073: top/specs/refused-names/error.a-refused-name-in-a-call-or-a-precondition-is-no-second-error.maxon:50:65: module low declares no 'nope'
error E2004: top/specs/refused-names/error.a-refused-name-in-a-call-or-a-precondition-is-no-second-error.maxon:55:10: 'export' is the root module, not a value: name one of its declarations, as in 'export.limit'
error E2004: top/specs/refused-names/error.a-refused-name-in-a-call-or-a-precondition-is-no-second-error.maxon:60:10: 'low.sub' is a module, not a value
```

<!-- test: error.a-refused-name-s-dependency-may-close-a-cycle -->
`export.nosuch` names the root module, which names `top`: the qualifier is not refused, so the cycle stands whatever
the name after it.
```maxon
// --- file: top/top.maxon
export function t() returns Count
	return export.nosuch
end 't'

// --- file: main.maxon
function main() returns ExitCode
	print("{top.t()}")
	return 0
end 'main'
```
```maxoncstderr
error E2012: top/specs/refused-names/error.a-refused-name-s-dependency-may-close-a-cycle.maxon:4:16: modules depend on each other in a cycle: root module -> top -> root module
error E2073: top/specs/refused-names/error.a-refused-name-s-dependency-may-close-a-cycle.maxon:4:16: module root module declares no 'nosuch'
```

<!-- test: error.a-missing-library-name-and-a-hidden-one-are-each-refused-once -->
A name that no module of the library declares and one that the library hides, which is unknown to the program, in a module
beside `side`'s finding. The hidden one stands in a function of its own, since a body that a refused name halts reports no
call of an undefined function (`E3004`).
```maxon
// --- file: side/side.maxon
export function wrong() returns Count
	return "no"
end 'wrong'

// --- file: top/top.maxon
export function masked() returns Count
	return maskOf(ProcessPriority.normal)
end 'masked'

export function t() returns Count
	return stdlib.nosuch(2)
end 't'

export function u() returns Count
	return stdlib.nosuch(1)
end 'u'

// --- file: main.maxon
function main() returns ExitCode
	print("{top.masked()} {top.t()} {top.u()}")
	print("{side.wrong()}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: side/specs/refused-names/error.a-missing-library-name-and-a-hidden-one-are-each-refused-once.maxon:4:2: Cannot return 'String' from function declared to return 'Count'
error E3004: top/specs/refused-names/error.a-missing-library-name-and-a-hidden-one-are-each-refused-once.maxon:9:9: call to undefined function 'maskOf'
error E2073: top/specs/refused-names/error.a-missing-library-name-and-a-hidden-one-are-each-refused-once.maxon:13:16: module <stdlib> declares no 'nosuch'
error E2073: top/specs/refused-names/error.a-missing-library-name-and-a-hidden-one-are-each-refused-once.maxon:17:16: module <stdlib> declares no 'nosuch'
```

<!-- test: error.what-a-signature-a-syntax-error-refused-would-give-is-no-second-error -->
Each type has a method, or an interface a requirement, whose signature a syntax error refused. That a type then has no
`==`, no `toString`, no way to be walked and no `init` follows from that error. What no refused member could give is
reported: a `+`, a `not`, a call of the value itself, and a walk through an interface whose refused requirement is no part
of the iteration protocol.
```maxon
// --- file: its/its.maxon
export type V implements Equatable, Stringable
	var n as Count

	export static function make() returns Self
		return Self{n: 1}
	end 'make'

	export function equals(other Self returns bool
		return true
	end 'equals'

	export function toString( returns String
		return "a"
	end 'toString'
end 'V'

export type Steps implements Iterator with Count
	var n as Count

	export function current() returns Count
		return n
	end 'current'

	export function advance(mutates self) throws IterationError
		n = 0
		throw IterationError.exhausted
	end 'advance'
end 'Steps'

export type Upto implements Iterable with (Count, Steps)
	var n as Count

	export static function make() returns Self
		return Self{n: 1}
	end 'make'

	export function createIterator() returns
		return self
	end 'createIterator'
end 'Upto'

export type Cursor
	var n as Count

	export static function make() returns Self
		return Self{n: 1}
	end 'make'

	export function current( returns Count
		return n
	end 'current'

	export function advance() throws IterationError
		throw IterationError.exhausted
	end 'advance'
end 'Cursor'

export type Text implements InitableFromStringLiteral
	var n as Count

	export static function init(value String returns Self
		return Self{n: 1}
	end 'init'
end 'Text'

export interface Shown
	function shown( returns String
end 'Shown'

// --- file: main.maxon
function adds(a its.V)
	let b = a + a
	_ = b
end 'adds'

function compares(a its.V) returns bool
	return a == a
end 'compares'

function shows(a its.V)
	print("{a}")
end 'shows'

function negates(a its.V) returns bool
	return not a
end 'negates'

function calls(a its.V) returns Count
	return a(1)
end 'calls'

function walks()
	for x in its.Upto.make() 'each'
		print("{x}")
	end 'each'
end 'walks'

function steps()
	for x in its.Cursor.make() 'each'
		print("{x}")
	end 'each'
end 'steps'

function writes() returns its.Text
	return its.Text from "abc"
end 'writes'

function dispatches(s its.Shown)
	for x in s 'each'
		print("{x}")
	end 'each'
end 'dispatches'

function bounded(x T) uses T where T implements its.Shown
	for y in x 'each'
		print("{y}")
	end 'each'
end 'bounded'

function wrong() returns Count
	return "no"
end 'wrong'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: its/specs/refused-names/error.what-a-signature-a-syntax-error-refused-would-give-is-no-second-error.maxon:10:36: Expected ')' but got 'returns'
error E2010: its/specs/refused-names/error.what-a-signature-a-syntax-error-refused-would-give-is-no-second-error.maxon:14:42: Expected ')' but got '\n'
error E2010: its/specs/refused-names/error.what-a-signature-a-syntax-error-refused-would-give-is-no-second-error.maxon:39:42: Expected 'Self', 'export', 'int', '(' or a name but got '\n'
error E2010: its/specs/refused-names/error.what-a-signature-a-syntax-error-refused-would-give-is-no-second-error.maxon:51:40: Expected ')' but got '\n'
error E2010: its/specs/refused-names/error.what-a-signature-a-syntax-error-refused-would-give-is-no-second-error.maxon:63:43: Expected ')' but got 'returns'
error E2010: its/specs/refused-names/error.what-a-signature-a-syntax-error-refused-would-give-is-no-second-error.maxon:69:32: Expected ')' but got '\n'
error E3005: specs/refused-names/error.what-a-signature-a-syntax-error-refused-would-give-is-no-second-error.maxon:74:12: operator '+' is not defined for type 'V'
error E3005: specs/refused-names/error.what-a-signature-a-syntax-error-refused-would-give-is-no-second-error.maxon:87:9: operator 'not' requires integer operands, but this one is V
error E3004: specs/refused-names/error.what-a-signature-a-syntax-error-refused-would-give-is-no-second-error.maxon:91:9: a value of V is not a function, so it cannot be called
error E2015: specs/refused-names/error.what-a-signature-a-syntax-error-refused-would-give-is-no-second-error.maxon:111:2: Unsupported: `for … in` over a value dispatched through `Shown`, which supplies neither the cursor protocol `current()` + `advance() throws IterationError` nor a `createIterator()` factory as a zero-argument requirement — the traversal goes through what the interface requires, so add the requirement; a conformer declaring it is not enough
error E2015: specs/refused-names/error.what-a-signature-a-syntax-error-refused-would-give-is-no-second-error.maxon:117:2: Unsupported: `for … in` over a value dispatched through `T`, which supplies neither the cursor protocol `current()` + `advance() throws IterationError` nor a `createIterator()` factory as a zero-argument requirement — the traversal goes through what the interface requires, so add the requirement; a conformer declaring it is not enough
error E3005: specs/refused-names/error.what-a-signature-a-syntax-error-refused-would-give-is-no-second-error.maxon:123:2: Cannot return 'String' from function declared to return 'Count'
```

<!-- test: error.what-a-signature-that-names-an-unknown-type-would-give-is-no-second-error -->
```maxon
// --- file: its/its.maxon
export type V implements Equatable, Stringable
	var n as Count

	export static function make() returns Self
		return Self{n: 1}
	end 'make'

	export function equals(other Self) returns Nope
		return true
	end 'equals'

	export function toString() returns Nope
		return "a"
	end 'toString'
end 'V'

export type Steps implements Iterator with Count
	var n as Count

	export function current() returns Count
		return n
	end 'current'

	export function advance(mutates self) throws IterationError
		n = 0
		throw IterationError.exhausted
	end 'advance'
end 'Steps'

export type Upto implements Iterable with (Count, Steps)
	var n as Count

	export static function make() returns Self
		return Self{n: 1}
	end 'make'

	export function createIterator() returns Nope
		return self
	end 'createIterator'
end 'Upto'

export type Cursor
	var n as Count

	export static function make() returns Self
		return Self{n: 1}
	end 'make'

	export function current() returns Nope
		return n
	end 'current'

	export function advance() throws IterationError
		throw IterationError.exhausted
	end 'advance'
end 'Cursor'

// --- file: main.maxon
function adds(a its.V)
	let b = a + a
	_ = b
end 'adds'

function compares(a its.V) returns bool
	return a == a
end 'compares'

function shows(a its.V)
	print("{a}")
end 'shows'

function walks()
	for x in its.Upto.make() 'each'
		print("{x}")
	end 'each'
end 'walks'

function steps()
	for x in its.Cursor.make() 'each'
		print("{x}")
	end 'each'
end 'steps'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: its/specs/refused-names/error.what-a-signature-that-names-an-unknown-type-would-give-is-no-second-error.maxon:10:45: Unknown type 'Nope'
error E3011: its/specs/refused-names/error.what-a-signature-that-names-an-unknown-type-would-give-is-no-second-error.maxon:14:37: Unknown type 'Nope'
error E3011: its/specs/refused-names/error.what-a-signature-that-names-an-unknown-type-would-give-is-no-second-error.maxon:39:43: Unknown type 'Nope'
error E3011: its/specs/refused-names/error.what-a-signature-that-names-an-unknown-type-would-give-is-no-second-error.maxon:51:36: Unknown type 'Nope'
error E3005: specs/refused-names/error.what-a-signature-that-names-an-unknown-type-would-give-is-no-second-error.maxon:62:12: operator '+' is not defined for type 'V'
```

<!-- test: error.what-an-extension-s-refused-signature-would-give-is-no-second-error -->
```maxon
// --- file: its/its.maxon
export type V
	export var n as Count

	export static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'V'

// --- file: ext/ext.maxon
extension its.V implements Equatable, Stringable
	export function equals(other Self returns bool
		return true
	end 'equals'

	export function toString() returns Nope
		return "a"
	end 'toString'

	export function createIterator( returns Self
		return self.clone()
	end 'createIterator'
end 'V'

export function make() returns its.V
	return its.V.make()
end 'make'

// --- file: main.maxon
function compares() returns bool
	let a = ext.make()
	return a == a
end 'compares'

function shows()
	print("{ext.make()}")
end 'shows'

function walks()
	for x in ext.make() 'each'
		print("{x}")
	end 'each'
end 'walks'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: ext/specs/refused-names/error.what-an-extension-s-refused-signature-would-give-is-no-second-error.maxon:13:36: Expected ')' but got 'returns'
error E3011: ext/specs/refused-names/error.what-an-extension-s-refused-signature-would-give-is-no-second-error.maxon:17:37: Unknown type 'Nope'
error E2010: ext/specs/refused-names/error.what-an-extension-s-refused-signature-would-give-is-no-second-error.maxon:21:46: Expected ')' but got '\n'
```

<!-- test: error.an-extension-of-a-typealias-is-the-only-error-at-its-uses -->
```maxon
// --- file: its/its.maxon
export type Box uses T
	var item as T

	export static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Box'

export typealias Held = int(0 to 10)

export typealias HeldBox = Box with Held

export interface Shown
	function shown() returns String
end 'Shown'

export function render(x T) uses T returns String where T implements Shown
	return x.shown()
end 'render'

// --- file: main.maxon
extension its.HeldBox implements its.Shown
	export function shown() returns String
		return "a"
	end 'shown'
end 'HeldBox'

function calls()
	let b = its.HeldBox.create(1)
	print(b.shown())
end 'calls'

function passes()
	print(its.render(its.HeldBox.create(1)))
end 'passes'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/refused-names/error.an-extension-of-a-typealias-is-the-only-error-at-its-uses.maxon:24:11: Unsupported: `extension its.HeldBox` — 'its.HeldBox' is a typealias, which declares no methods of its own; extend the `type`, `enum`, `union`, `interface` or primitive it names
```

<!-- test: error.a-service-whose-interface-is-unknown-is-refused-once-where-it-is-stopped -->
```maxon
// --- file: its/its.maxon
typealias Count = int(0 to 10)

export service Counter implements Nope has stopPolicy Drain
	var n as Count

	export static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function get() returns Count
		return n
	end 'get'
end 'Counter'

// --- file: main.maxon
function main() returns ExitCode
	let c = spawn its.Counter.create()
	c.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3015: its/specs/refused-names/error.a-service-whose-interface-is-unknown-is-refused-once-where-it-is-stopped.maxon:5:16: type 'Counter' implements unknown interface 'Nope'
```

<!-- test: error.an-extension-of-an-unknown-type-leaves-the-errors-no-extension-could-mend -->
An extension of a type that no declaration names may give a member to any type, by the name it declares. No extension
gives an operator on a built-in value, a `not` or the call of a value, so those are reported.
```maxon
extension Nope
	function zed()
		print("a")
	end 'zed'
end 'Nope'

function neg() returns bool
	return not "abc"
end 'neg'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: specs/refused-names/error.an-extension-of-an-unknown-type-leaves-the-errors-no-extension-could-mend.maxon:2:11: Unknown type 'Nope'
error E3005: specs/refused-names/error.an-extension-of-an-unknown-type-leaves-the-errors-no-extension-could-mend.maxon:9:9: operator 'not' requires integer operands, but this one is String
```

<!-- test: error.a-refused-method-leaves-every-other-lack-of-its-type -->
A method whose signature an error refused is missing by its name alone.
```maxon
type Fo
	static function make() returns Fo
		return Fo{}
	end 'make'

	function bad(x Nope)
		print("a")
	end 'bad'
end 'Fo'

function main() returns ExitCode
	Fo.make().typo()
	print("{Fo.make()}")
	return 0
end 'main'
```
```maxoncstderr
error E3011: specs/refused-names/error.a-refused-method-leaves-every-other-lack-of-its-type.maxon:7:17: Unknown type 'Nope'
error E4006: specs/refused-names/error.a-refused-method-leaves-every-other-lack-of-its-type.maxon:13:12: Type 'Fo' has no method named 'typo'
```

<!-- test: error.an-unknown-extension-silences-only-the-names-it-declares -->
Every error below is the one the program gives without the extension, which declares `zed` alone.
```maxon
// --- file: low/low.maxon
export typealias Count = int(0 to 1000)
export type Fo
	export var a as Count

	export static function make() returns Fo
		return Fo{a: 1}
	end 'make'

	export function good() returns Count
		return a
	end 'good'
end 'Fo'
// --- file: main.maxon
extension Nope
	export function zed() returns low.Count
		return 1
	end 'zed'
end 'Nope'

union U
	one
	two
end 'U'

function a1() returns bool
	return not "abc"
end 'a1'

function a2() returns low.Count
	let s = "abc"
	return s(1)
end 'a2'

function a3() returns low.Count
	return 1 + "x"
end 'a3'

function a4() returns bool
	return 1 == "x"
end 'a4'

function a5()
	let s = "abc"
	_ = -s
end 'a5'

function a6() returns bool
	return U.one == U.two
end 'a6'

function a7() returns low.Count
	return low.Fo.make().typo()
end 'a7'

function a8() returns low.Count
	return low.Fo.make().typo
end 'a8'

function a9() returns low.Count
	let n = 5
	return n()
end 'a9'

function b1()
	for x in true 'l'
		print("a")
	end 'l'
end 'b1'

function b2() returns bool
	return true + false
end 'b2'

function b3() returns bool
	return "a" and true
end 'b3'

function b4() returns bool
	if 5 then return true
	return false
end 'b4'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: specs/refused-names/error.an-unknown-extension-silences-only-the-names-it-declares.maxon:16:11: Unknown type 'Nope'
error E3005: specs/refused-names/error.an-unknown-extension-silences-only-the-names-it-declares.maxon:28:9: operator 'not' requires integer operands, but this one is String
error E3004: specs/refused-names/error.an-unknown-extension-silences-only-the-names-it-declares.maxon:33:9: a value of String is not a function, so it cannot be called
error E2004: specs/refused-names/error.an-unknown-extension-silences-only-the-names-it-declares.maxon:37:11: Cannot operate on int and String
error E3005: specs/refused-names/error.an-unknown-extension-silences-only-the-names-it-declares.maxon:41:11: type mismatch: 'cannot compare int with String'
error E2004: specs/refused-names/error.an-unknown-extension-silences-only-the-names-it-declares.maxon:46:6: Cannot negate String
error E3066: specs/refused-names/error.an-unknown-extension-silences-only-the-names-it-declares.maxon:50:15: cannot compare union values using '==', use 'match' instead
error E4006: specs/refused-names/error.an-unknown-extension-silences-only-the-names-it-declares.maxon:54:23: Type 'Fo' has no method named 'typo'
error E3018: specs/refused-names/error.an-unknown-extension-silences-only-the-names-it-declares.maxon:58:23: type 'Fo' has no field named 'typo'
error E3004: specs/refused-names/error.an-unknown-extension-silences-only-the-names-it-declares.maxon:63:9: a value of int is not a function, so it cannot be called
error E2015: specs/refused-names/error.an-unknown-extension-silences-only-the-names-it-declares.maxon:67:2: Unsupported: `for … in` over a `bool` value — the compiler iterates an `Array`, a `FixedArray`, a `List`, a `Map`'s `(key, value)` entries, a `String`'s grapheme clusters, the counted ranges `<lo> to <hi>` / `<lo> upto <hi>`, and any type declaring the cursor protocol `current()` + `advance() throws IterationError`
error E3005: specs/refused-names/error.an-unknown-extension-silences-only-the-names-it-declares.maxon:73:14: operator '+' is not defined for type 'bool'
error E3005: specs/refused-names/error.an-unknown-extension-silences-only-the-names-it-declares.maxon:77:13: operator 'and' requires both operands to be the same type (both bool or both int)
error E3005: specs/refused-names/error.an-unknown-extension-silences-only-the-names-it-declares.maxon:81:5: 'if' requires a bool condition, got 'int'
```

<!-- test: error.refused-methods-silence-only-their-own-names -->
`Fo.bad` and the extension's `named` are refused. Every error below is the one the program gives without them.
```maxon
// --- file: low/low.maxon
export typealias Count = int(0 to 1000)
export type Fo
	export var a as Count

	export static function make() returns Fo
		return Fo{a: 1}
	end 'make'

	export function good() returns Count
		return a
	end 'good'

	export function bad(x Nope) returns Count
		return a
	end 'bad'
end 'Fo'

export type Plain
	export var a as Count
	export static function make() returns Plain
		return Plain{a: 1}
	end 'make'
end 'Plain'
// --- file: main.maxon
extension low.Plain
	export function named(x Nope) returns low.Count
		return a
	end 'named'
end 'Plain'

function a1() returns low.Count
	return low.Fo.make().typo()
end 'a1'

function a2() returns low.Count
	return low.Fo.make().typo
end 'a2'

function a3() returns low.Count
	return low.Plain.make().typo()
end 'a3'

function a4() returns low.Count
	return low.Plain.make().typo
end 'a4'

function a5() returns bool
	return low.Fo.make() + low.Fo.make()
end 'a5'

function a6()
	print("{low.Fo.make()}")
end 'a6'

function a7() returns low.Count
	return low.Fo.make().good(5)
end 'a7'

function a8() returns low.Count
	let f = low.Fo.make()
	return f(1)
end 'a8'

function a9()
	for x in low.Fo.make() 'l'
		print("a")
	end 'l'
end 'a9'

function b1() returns low.Fo
	return low.Fo from "abc"
end 'b1'

function b2() returns low.Count
	return low.Fo.typo()
end 'b2'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: low/specs/refused-names/error.refused-methods-silence-only-their-own-names.maxon:15:24: Unknown type 'Nope'
error E3011: specs/refused-names/error.refused-methods-silence-only-their-own-names.maxon:28:26: Unknown type 'Nope'
error E4006: specs/refused-names/error.refused-methods-silence-only-their-own-names.maxon:34:23: Type 'Fo' has no method named 'typo'
error E3018: specs/refused-names/error.refused-methods-silence-only-their-own-names.maxon:38:23: type 'Fo' has no field named 'typo'
error E4006: specs/refused-names/error.refused-methods-silence-only-their-own-names.maxon:42:26: Type 'Plain' has no method named 'typo'
error E3018: specs/refused-names/error.refused-methods-silence-only-their-own-names.maxon:46:26: type 'Plain' has no field named 'typo'
error E3005: specs/refused-names/error.refused-methods-silence-only-their-own-names.maxon:50:23: operator '+' is not defined for type 'Fo'
error E3016: specs/refused-names/error.refused-methods-silence-only-their-own-names.maxon:54:17: Type 'Fo' used in string interpolation must have a toString method
error E3036: specs/refused-names/error.refused-methods-silence-only-their-own-names.maxon:58:23: 'Fo.good' expects 0 argument(s) but 1 were provided
error E3004: specs/refused-names/error.refused-methods-silence-only-their-own-names.maxon:63:9: a value of Fo is not a function, so it cannot be called
error E2015: specs/refused-names/error.refused-methods-silence-only-their-own-names.maxon:67:2: Unsupported: `for … in` over a `Fo` value — the compiler iterates an `Array`, a `FixedArray`, a `List`, a `Map`'s `(key, value)` entries, a `String`'s grapheme clusters, the counted ranges `<lo> to <hi>` / `<lo> upto <hi>`, and any type declaring the cursor protocol `current()` + `advance() throws IterationError`
error E3005: specs/refused-names/error.refused-methods-silence-only-their-own-names.maxon:73:9: Type 'Fo' does not conform to InitableFromStringLiteral
error E4006: specs/refused-names/error.refused-methods-silence-only-their-own-names.maxon:77:16: Type 'Fo' has no method named 'typo'
```

<!-- test: error.an-argument-for-a-parameter-of-a-refused-type-is-checked -->
The argument is typed with no expected type, across modules.
```maxon
// --- file: low/low.maxon
export typealias N = int(0 to 9)

export function f(a Nope, b N) returns N
	return b
end 'f'
// --- file: main.maxon
function g() returns low.N
	return low.f(nosuch, b: 3)
end 'g'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: low/specs/refused-names/error.an-argument-for-a-parameter-of-a-refused-type-is-checked.maxon:5:21: Unknown type 'Nope'
error E2004: specs/refused-names/error.an-argument-for-a-parameter-of-a-refused-type-is-checked.maxon:10:15: Undefined variable 'nosuch'
```

<!-- test: error.an-argument-for-a-refused-parameter-of-the-same-module-is-checked -->
The argument is typed with no expected type. A closure that leaves its parameter's type to the expected one is no
error of its own.
```maxon
typealias N = int(0 to 9)

function f(a Nope, b N) returns N
	return b
end 'f'

function g() returns N
	return f(nosuch, b: 3)
end 'g'

function h() returns N
	return f(function(x) gives x, b: 3)
end 'h'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: specs/refused-names/error.an-argument-for-a-refused-parameter-of-the-same-module-is-checked.maxon:4:14: Unknown type 'Nope'
error E2004: specs/refused-names/error.an-argument-for-a-refused-parameter-of-the-same-module-is-checked.maxon:9:11: Undefined variable 'nosuch'
```

<!-- test: error.a-raw-value-that-calls-a-refused-name-is-one-error -->
What the call is cannot be told, so the rule of what a raw value calls is not judged.
```maxon
// --- file: low/low.maxon
export typealias Count = int(0 to 1000)

export function die()
	panic("x")
end 'die'

// --- file: main.maxon
enum Ins
	load = low.nope(1)
end 'Ins'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2073: specs/refused-names/error.a-raw-value-that-calls-a-refused-name-is-one-error.maxon:11:13: module low declares no 'nope'
```

<!-- test: error.a-handle-of-a-service-whose-interface-is-refused-is-no-second-error -->
The refused `implements` may be the conformance that the handle wants.
```maxon
// --- file: low/low.maxon
export typealias Count = int(0 to 1000)

export interface Ifo
	function go() returns Count
end 'Ifo'

// --- file: main.maxon
service Mine implements low.Nope has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function go() returns low.Count
		return 9
	end 'go'
end 'Mine'

function ask(i low.Ifo.handle) returns low.Count
	return try await i.go() otherwise 0
end 'ask'

export function use()
	let b = spawn Mine.create()
	print("{ask(b.handle)}")
	b.stop()
end 'use'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2073: specs/refused-names/error.a-handle-of-a-service-whose-interface-is-refused-is-no-second-error.maxon:10:25: module low declares no 'Nope'
```

<!-- test: error.a-function-that-ends-in-a-refused-call-is-not-judged-to-come-back -->
Whether `stop` comes back cannot be told, so neither its caller nor the `otherwise` that calls it is refused for it.
```maxon
// --- file: low/low.maxon
export typealias Count = int(0 to 1000)

export enum Bad implements Error
	empty
end 'Bad'

export function risky(n Count) returns Count throws Bad
	if n == 0 then throw Bad.empty
	return n
end 'risky'

// --- file: main.maxon
function stop()
	low.nope()
end 'stop'

function checked(n low.Count) returns low.Count
	if n > 3 then return n
	stop()
end 'checked'

function tried(n low.Count) returns low.Count
	return try low.risky(n) otherwise stop()
end 'tried'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2073: specs/refused-names/error.a-function-that-ends-in-a-refused-call-is-not-judged-to-come-back.maxon:16:6: module low declares no 'nope'
```

<!-- test: error.a-bare-name-a-refused-extension-may-give-is-no-second-error -->
The extension of `low.Nope` may have been meant for `Fo`, so a bare `label` in a member of `Fo` may be its method. A name
it does not declare is reported.
```maxon
// --- file: low/low.maxon
export typealias Count = int(0 to 1000)

export type Fo
	export var a as Count

	export static function make() returns Fo
		return Fo{a: 1}
	end 'make'
end 'Fo'

// --- file: ext/ext.maxon
extension low.Nope
	export function label() returns low.Count
		return 1
	end 'label'
end 'Nope'

export let one = 1 as low.Count

// --- file: main.maxon
extension low.Fo
	export function relabel() returns low.Count
		return label() + ext.one
	end 'relabel'

	export function misspelled() returns low.Count
		return lable() + ext.one
	end 'misspelled'
end 'Fo'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2073: ext/specs/refused-names/error.a-bare-name-a-refused-extension-may-give-is-no-second-error.maxon:14:11: module low declares no 'Nope'
error E3004: specs/refused-names/error.a-bare-name-a-refused-extension-may-give-is-no-second-error.maxon:29:10: call to undefined function 'lable'
```

<!-- test: error.type-arguments-on-an-abandoned-declaration-are-no-second-error -->
The requirement written at the margin ends `Peeks` early. A declaration that a syntax error abandoned says nothing of the
type parameters it has.
```maxon
// --- file: low/low.maxon
export typealias Level = int(0 to 200)

export interface Peeks uses Item
	function item() returns Item
function level() returns Level
	return 1
end 'level'
// --- file: main.maxon
function bounded(x T) uses T returns String where T implements low.Peeks with String
	return x.item()
end 'bounded'

function held(x low.Peeks with String) returns String
	return x.item()
end 'held'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: low/specs/refused-names/error.type-arguments-on-an-abandoned-declaration-are-no-second-error.maxon:7:1: Expected 'end' but got 'function'
```

<!-- test: error.a-mismatched-end-label-leaves-no-missing-return -->
The `end` that closes `level` names another declaration, so whether the function ends there cannot be told.
```maxon
// --- file: low/low.maxon
export typealias Level = int(0 to 200)

export interface Peeks uses Item
	function item() returns Item
function level() returns Level
end 'Peeks'
// --- file: main.maxon
function bounded(x T) uses T returns String where T implements low.Peeks with String
	return x.item()
end 'bounded'

function held(x low.Peeks with String) returns String
	return x.item()
end 'held'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: low/specs/refused-names/error.a-mismatched-end-label-leaves-no-missing-return.maxon:7:1: Expected 'end' but got 'function'
error E2008: low/specs/refused-names/error.a-mismatched-end-label-leaves-no-missing-return.maxon:8:1: Mismatched end label: expected 'level', got 'Peeks'
```

<!-- test: error.a-refused-requirement-leaves-every-other-lack-of-its-interface -->
An operator, an interpolation or a `for` that would call a refused requirement is a consequence of its error. What no
refused requirement could give is reported.
```maxon
typealias N = int(0 to 9)

interface Same
	function equals(other Self) returns Nope
	function toString() returns Nope
	function createIterator() returns Nope
end 'Same'

interface Ordered
	function compare(other Self) returns Nope
end 'Ordered'

function eq(a T, b T) uses T returns bool where T implements Same
	return a == b
end 'eq'

function less(a T, b T) uses T returns bool where T implements Ordered
	return a < b
end 'less'

function shows(a T) uses T where T implements Same
	print("{a}")
end 'shows'

function walks(a T) uses T where T implements Same
	for x in a 'each'
		print("{x}")
	end 'each'
end 'walks'

function valueEq(a Same, b Same) returns bool
	return a == b
end 'valueEq'

function valueShows(a Same)
	print("{a}")
end 'valueShows'

function typo(a Same)
	a.typo()
end 'typo'

function other(a T, b T) uses T returns bool where T implements Ordered
	return a == b
end 'other'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: specs/refused-names/error.a-refused-requirement-leaves-every-other-lack-of-its-interface.maxon:5:38: Unknown type 'Nope'
error E3011: specs/refused-names/error.a-refused-requirement-leaves-every-other-lack-of-its-interface.maxon:6:30: Unknown type 'Nope'
error E3011: specs/refused-names/error.a-refused-requirement-leaves-every-other-lack-of-its-interface.maxon:7:36: Unknown type 'Nope'
error E3011: specs/refused-names/error.a-refused-requirement-leaves-every-other-lack-of-its-interface.maxon:11:39: Unknown type 'Nope'
error E3005: specs/refused-names/error.a-refused-requirement-leaves-every-other-lack-of-its-interface.maxon:33:11: type mismatch: 'cannot compare Same with Same'
error E3004: specs/refused-names/error.a-refused-requirement-leaves-every-other-lack-of-its-interface.maxon:41:4: 'Same' has no method 'typo': a value of an interface has the methods the interface requires and those that the extensions of it that are seen here add, and no others
error E3005: specs/refused-names/error.a-refused-requirement-leaves-every-other-lack-of-its-interface.maxon:45:11: Operator '==' requires type parameter 'T' to be constrained with 'where T is Equatable'
```
