---
feature: waits-of-types-that-bound-calls-make
status: experimental
keywords: [generic, interface, extension, associated type, wait, service, E3221]
category: concurrency
---

# What may wait among types that only a call through a bound makes

## Documentation

A method that an extension of an interface adds may call a method of the interface's associated type. What that type is, the
conformance says, which may build it of the type's own arguments: where `Rep with T` is a `Holder` of `Rep with (W with T)`, each call
is on a bigger type than the one before, though no call in the program writes any of them, and they have no end. The check of what a
message, a factory and a method that meets a requirement of an interface that requires service may wait for follows 512 different types
that such calls make from one function, and takes a call on one more for a call it cannot see. So such a method is refused, and code that
no such rule holds is not. The error gives that number and the call through a bound that starts the chain of the types, which is what to
shorten. What a function sends is looked for along the first 512 types of each chain apart, so that one without an end hides no send
beside it. The answer and the words are the same in whatever order the declarations stand, and however the program is split into
modules.

## Tests

<!-- test: a-bound-call-that-grows-its-type-is-refused-by-the-start-of-its-chain -->
`Rep with T` is a `Holder` of `Rep with (W with T)`, so the call that `Holder.tap` makes on what it holds has no last type. `K.route` meets a requirement of an interface that requires service, so it is refused for the chain, which the check does not follow to an end.

```maxon
export typealias Tag = int(0 to 1000)

export interface Tap
	function tap() returns Tag
end 'Tap'

export type W uses T
	export var inner as T
end 'W'

export type L
	var n as Tag

	export static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'L'

export interface Holder uses Element where Element implements Tap and Droppable
	function current() returns Element
end 'Holder'

extension Holder
	export function tap() returns Tag
		let c = self.current()
		return c.tap()
	end 'tap'
end 'Holder'

export type Rep uses T
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'Rep'

extension Rep implements Holder with (Rep with (W with T))
	export function current() returns Rep with (W with T)
		return Rep.make() as Rep with (W with T)
	end 'current'
end 'Rep'

extension Rep implements Tap
end 'Rep'

export function go(consumes x T) uses T returns Tag where T implements Tap, T implements Droppable
	return x.tap()
end 'go'

export interface Route requires service
	function route() returns Tag
end 'Route'

export type K uses Z implements Route
	var item as Tag

	export function route() returns Tag
		return go(Rep.make() as Rep with L)
	end 'route'
end 'K'

function main() returns ExitCode
	print("never\n")
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-of-types-that-bound-calls-make/a-bound-call-that-grows-its-type-is-refused-by-the-start-of-its-chain.maxon:56:13: 'K.route' meets 'Route.route', a requirement of an interface that requires service, so a message may call it, but calls through bounds make a chain of types that goes past the 512 which the check follows from one function, and it cannot see what is called there: shorten the chain, which starts at the call of 'Tap.tap' on 'Rep with L' in 'go' or in what it calls
```

<!-- test: a-bound-call-that-grows-its-type-is-refused-by-the-start-of-its-chain-reversed -->
The program above with its declarations in the reverse order.

```maxon
function main() returns ExitCode
	print("never\n")
	return 0
end 'main'

export type K uses Z implements Route
	var item as Tag

	export function route() returns Tag
		return go(Rep.make() as Rep with L)
	end 'route'
end 'K'

export interface Route requires service
	function route() returns Tag
end 'Route'

export function go(consumes x T) uses T returns Tag where T implements Tap, T implements Droppable
	return x.tap()
end 'go'

extension Rep implements Tap
end 'Rep'

extension Rep implements Holder with (Rep with (W with T))
	export function current() returns Rep with (W with T)
		return Rep.make() as Rep with (W with T)
	end 'current'
end 'Rep'

export type Rep uses T
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'Rep'

extension Holder
	export function tap() returns Tag
		let c = self.current()
		return c.tap()
	end 'tap'
end 'Holder'

export interface Holder uses Element where Element implements Tap and Droppable
	function current() returns Element
end 'Holder'

export type L
	var n as Tag

	export static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'L'

export type W uses T
	export var inner as T
end 'W'

export interface Tap
	function tap() returns Tag
end 'Tap'

export typealias Tag = int(0 to 1000)
```
```maxoncstderr
error E3221: specs/waits-of-types-that-bound-calls-make/a-bound-call-that-grows-its-type-is-refused-by-the-start-of-its-chain-reversed.maxon:7:13: 'K.route' meets 'Route.route', a requirement of an interface that requires service, so a message may call it, but calls through bounds make a chain of types that goes past the 512 which the check follows from one function, and it cannot see what is called there: shorten the chain, which starts at the call of 'Tap.tap' on 'Rep with L' in 'go' or in what it calls
```

<!-- test: a-bound-call-that-grows-its-type-is-refused-by-the-start-of-its-chain-split -->
The program above in two modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000)

export interface Tap
	function tap() returns Tag
end 'Tap'

export type W uses T
	export var inner as T
end 'W'

export type L
	var n as Tag

	export static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'L'

export interface Holder uses Element where Element implements Tap and Droppable
	function current() returns Element
end 'Holder'

extension Holder
	export function tap() returns Tag
		let c = self.current()
		return c.tap()
	end 'tap'
end 'Holder'

export type Rep uses T
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'Rep'

extension Rep implements Holder with (Rep with (W with T))
	export function current() returns Rep with (W with T)
		return Rep.make() as Rep with (W with T)
	end 'current'
end 'Rep'

extension Rep implements Tap
end 'Rep'

export function go(consumes x T) uses T returns Tag where T implements Tap, T implements Droppable
	return x.tap()
end 'go'

// --- file: main.maxon
export interface Route requires service
	function route() returns lib.Tag
end 'Route'

export type K uses Z implements Route
	var item as lib.Tag

	export function route() returns lib.Tag
		return lib.go(lib.Rep.make() as lib.Rep with lib.L)
	end 'route'
end 'K'

function main() returns ExitCode
	print("never\n")
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-of-types-that-bound-calls-make/a-bound-call-that-grows-its-type-is-refused-by-the-start-of-its-chain-split.maxon:58:13: 'K.route' meets 'Route.route', a requirement of an interface that requires service, so a message may call it, but calls through bounds make a chain of types that goes past the 512 which the check follows from one function, and it cannot see what is called there: shorten the chain, which starts at the call of 'Tap.tap' on 'Rep with L' in 'go' or in what it calls
```

<!-- test: two-types-that-grow-each-other-are-refused-by-the-start-of-their-chain -->
`A with T` holds a `B` of a bigger type, and `B with T` an `A` of its own. `K.route` meets a requirement of an interface that requires service, so it is refused for the chain, which the check does not follow to an end.

```maxon
export typealias Tag = int(0 to 1000)

export interface Tap
	function tap() returns Tag
end 'Tap'

export type W uses T
	export var inner as T
end 'W'

export type L
	var n as Tag

	export static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'L'

export interface Holder uses Element where Element implements Tap and Droppable
	function current() returns Element
end 'Holder'

extension Holder
	export function tap() returns Tag
		let c = self.current()
		return c.tap()
	end 'tap'
end 'Holder'

export type A uses T
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'A'

extension A implements Holder with (B with (W with T))
	export function current() returns B with (W with T)
		return B.make() as B with (W with T)
	end 'current'
end 'A'

extension A implements Tap
end 'A'

export type B uses T
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'B'

extension B implements Holder with (A with T)
	export function current() returns A with T
		return A.make() as A with T
	end 'current'
end 'B'

extension B implements Tap
end 'B'

export function go(consumes x T) uses T returns Tag where T implements Tap, T implements Droppable
	return x.tap()
end 'go'

export interface Route requires service
	function route() returns Tag
end 'Route'

export type K uses Z implements Route
	var item as Tag

	export function route() returns Tag
		return go(A.make() as A with L)
	end 'route'
end 'K'

function main() returns ExitCode
	print("never\n")
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-of-types-that-bound-calls-make/two-types-that-grow-each-other-are-refused-by-the-start-of-their-chain.maxon:73:13: 'K.route' meets 'Route.route', a requirement of an interface that requires service, so a message may call it, but calls through bounds make a chain of types that goes past the 512 which the check follows from one function, and it cannot see what is called there: shorten the chain, which starts at the call of 'Tap.tap' on 'A with L' in 'go' or in what it calls
```

<!-- test: two-types-that-grow-each-other-are-refused-by-the-start-of-their-chain-reversed -->
The program above with its declarations in the reverse order.

```maxon
function main() returns ExitCode
	print("never\n")
	return 0
end 'main'

export type K uses Z implements Route
	var item as Tag

	export function route() returns Tag
		return go(A.make() as A with L)
	end 'route'
end 'K'

export interface Route requires service
	function route() returns Tag
end 'Route'

export function go(consumes x T) uses T returns Tag where T implements Tap, T implements Droppable
	return x.tap()
end 'go'

extension B implements Tap
end 'B'

extension B implements Holder with (A with T)
	export function current() returns A with T
		return A.make() as A with T
	end 'current'
end 'B'

export type B uses T
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'B'

extension A implements Tap
end 'A'

extension A implements Holder with (B with (W with T))
	export function current() returns B with (W with T)
		return B.make() as B with (W with T)
	end 'current'
end 'A'

export type A uses T
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'A'

extension Holder
	export function tap() returns Tag
		let c = self.current()
		return c.tap()
	end 'tap'
end 'Holder'

export interface Holder uses Element where Element implements Tap and Droppable
	function current() returns Element
end 'Holder'

export type L
	var n as Tag

	export static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'L'

export type W uses T
	export var inner as T
end 'W'

export interface Tap
	function tap() returns Tag
end 'Tap'

export typealias Tag = int(0 to 1000)
```
```maxoncstderr
error E3221: specs/waits-of-types-that-bound-calls-make/two-types-that-grow-each-other-are-refused-by-the-start-of-their-chain-reversed.maxon:7:13: 'K.route' meets 'Route.route', a requirement of an interface that requires service, so a message may call it, but calls through bounds make a chain of types that goes past the 512 which the check follows from one function, and it cannot see what is called there: shorten the chain, which starts at the call of 'Tap.tap' on 'A with L' in 'go' or in what it calls
```

<!-- test: two-types-that-grow-each-other-are-refused-by-the-start-of-their-chain-split -->
The program above in two modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000)

export interface Tap
	function tap() returns Tag
end 'Tap'

export type W uses T
	export var inner as T
end 'W'

export type L
	var n as Tag

	export static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'L'

export interface Holder uses Element where Element implements Tap and Droppable
	function current() returns Element
end 'Holder'

extension Holder
	export function tap() returns Tag
		let c = self.current()
		return c.tap()
	end 'tap'
end 'Holder'

export type A uses T
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'A'

extension A implements Holder with (B with (W with T))
	export function current() returns B with (W with T)
		return B.make() as B with (W with T)
	end 'current'
end 'A'

extension A implements Tap
end 'A'

export type B uses T
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'B'

extension B implements Holder with (A with T)
	export function current() returns A with T
		return A.make() as A with T
	end 'current'
end 'B'

extension B implements Tap
end 'B'

export function go(consumes x T) uses T returns Tag where T implements Tap, T implements Droppable
	return x.tap()
end 'go'

// --- file: main.maxon
export interface Route requires service
	function route() returns lib.Tag
end 'Route'

export type K uses Z implements Route
	var item as lib.Tag

	export function route() returns lib.Tag
		return lib.go(lib.A.make() as lib.A with lib.L)
	end 'route'
end 'K'

function main() returns ExitCode
	print("never\n")
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-of-types-that-bound-calls-make/two-types-that-grow-each-other-are-refused-by-the-start-of-their-chain-split.maxon:75:13: 'K.route' meets 'Route.route', a requirement of an interface that requires service, so a message may call it, but calls through bounds make a chain of types that goes past the 512 which the check follows from one function, and it cannot see what is called there: shorten the chain, which starts at the call of 'Tap.tap' on 'A with L' in 'go' or in what it calls
```

<!-- test: a-type-that-grows-in-two-ways-is-refused-by-the-start-of-its-chain -->
`Rep with T` holds two that are bigger, each of which holds two, so that the types double at each step. `K.route` meets a requirement of an interface that requires service, so it is refused for the chain, which the check does not follow to an end.

```maxon
export typealias Tag = int(0 to 1000)

export interface Tap
	function tap() returns Tag
end 'Tap'

export type W uses T
	export var inner as T
end 'W'

export type V uses T
	export var inner as T
end 'V'

export type L
	var n as Tag

	export static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'L'

export interface Holder uses Element, Other where Element implements Tap and Droppable, Other implements Tap and Droppable
	function current() returns Element
	function other() returns Other
end 'Holder'

extension Holder
	export function tap() returns Tag
		let c = self.current()
		let d = self.other()
		if c.tap() == 2 then return 1
		return d.tap()
	end 'tap'
end 'Holder'

export type Rep uses T
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'Rep'

extension Rep implements Holder with (Rep with (W with T), Rep with (V with T))
	export function current() returns Rep with (W with T)
		return Rep.make() as Rep with (W with T)
	end 'current'

	export function other() returns Rep with (V with T)
		return Rep.make() as Rep with (V with T)
	end 'other'
end 'Rep'

extension Rep implements Tap
end 'Rep'

export function go(consumes x T) uses T returns Tag where T implements Tap, T implements Droppable
	return x.tap()
end 'go'

export interface Route requires service
	function route() returns Tag
end 'Route'

export type K uses Z implements Route
	var item as Tag

	export function route() returns Tag
		return go(Rep.make() as Rep with L)
	end 'route'
end 'K'

function main() returns ExitCode
	print("never\n")
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-of-types-that-bound-calls-make/a-type-that-grows-in-two-ways-is-refused-by-the-start-of-its-chain.maxon:67:13: 'K.route' meets 'Route.route', a requirement of an interface that requires service, so a message may call it, but calls through bounds make a chain of types that goes past the 512 which the check follows from one function, and it cannot see what is called there: shorten the chain, which starts at the call of 'Tap.tap' on 'Rep with L' in 'go' or in what it calls
```

<!-- test: a-type-that-grows-in-two-ways-is-refused-by-the-start-of-its-chain-reversed -->
The program above with its declarations in the reverse order.

```maxon
function main() returns ExitCode
	print("never\n")
	return 0
end 'main'

export type K uses Z implements Route
	var item as Tag

	export function route() returns Tag
		return go(Rep.make() as Rep with L)
	end 'route'
end 'K'

export interface Route requires service
	function route() returns Tag
end 'Route'

export function go(consumes x T) uses T returns Tag where T implements Tap, T implements Droppable
	return x.tap()
end 'go'

extension Rep implements Tap
end 'Rep'

extension Rep implements Holder with (Rep with (W with T), Rep with (V with T))
	export function current() returns Rep with (W with T)
		return Rep.make() as Rep with (W with T)
	end 'current'

	export function other() returns Rep with (V with T)
		return Rep.make() as Rep with (V with T)
	end 'other'
end 'Rep'

export type Rep uses T
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'Rep'

extension Holder
	export function tap() returns Tag
		let c = self.current()
		let d = self.other()
		if c.tap() == 2 then return 1
		return d.tap()
	end 'tap'
end 'Holder'

export interface Holder uses Element, Other where Element implements Tap and Droppable, Other implements Tap and Droppable
	function current() returns Element
	function other() returns Other
end 'Holder'

export type L
	var n as Tag

	export static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'L'

export type V uses T
	export var inner as T
end 'V'

export type W uses T
	export var inner as T
end 'W'

export interface Tap
	function tap() returns Tag
end 'Tap'

export typealias Tag = int(0 to 1000)
```
```maxoncstderr
error E3221: specs/waits-of-types-that-bound-calls-make/a-type-that-grows-in-two-ways-is-refused-by-the-start-of-its-chain-reversed.maxon:7:13: 'K.route' meets 'Route.route', a requirement of an interface that requires service, so a message may call it, but calls through bounds make a chain of types that goes past the 512 which the check follows from one function, and it cannot see what is called there: shorten the chain, which starts at the call of 'Tap.tap' on 'Rep with L' in 'go' or in what it calls
```

<!-- test: a-type-that-grows-in-two-ways-is-refused-by-the-start-of-its-chain-split -->
The program above in two modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000)

export interface Tap
	function tap() returns Tag
end 'Tap'

export type W uses T
	export var inner as T
end 'W'

export type V uses T
	export var inner as T
end 'V'

export type L
	var n as Tag

	export static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'L'

export interface Holder uses Element, Other where Element implements Tap and Droppable, Other implements Tap and Droppable
	function current() returns Element
	function other() returns Other
end 'Holder'

extension Holder
	export function tap() returns Tag
		let c = self.current()
		let d = self.other()
		if c.tap() == 2 then return 1
		return d.tap()
	end 'tap'
end 'Holder'

export type Rep uses T
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'Rep'

extension Rep implements Holder with (Rep with (W with T), Rep with (V with T))
	export function current() returns Rep with (W with T)
		return Rep.make() as Rep with (W with T)
	end 'current'

	export function other() returns Rep with (V with T)
		return Rep.make() as Rep with (V with T)
	end 'other'
end 'Rep'

extension Rep implements Tap
end 'Rep'

export function go(consumes x T) uses T returns Tag where T implements Tap, T implements Droppable
	return x.tap()
end 'go'

// --- file: main.maxon
export interface Route requires service
	function route() returns lib.Tag
end 'Route'

export type K uses Z implements Route
	var item as lib.Tag

	export function route() returns lib.Tag
		return lib.go(lib.Rep.make() as lib.Rep with lib.L)
	end 'route'
end 'K'

function main() returns ExitCode
	print("never\n")
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-of-types-that-bound-calls-make/a-type-that-grows-in-two-ways-is-refused-by-the-start-of-its-chain-split.maxon:69:13: 'K.route' meets 'Route.route', a requirement of an interface that requires service, so a message may call it, but calls through bounds make a chain of types that goes past the 512 which the check follows from one function, and it cannot see what is called there: shorten the chain, which starts at the call of 'Tap.tap' on 'Rep with L' in 'go' or in what it calls
```

<!-- test: a-function-value-that-goes-to-ever-bigger-types-is-refused-by-the-start-of-its-chain -->
What `go` hands its function value to hands it on to a bigger type, so whether anything calls it has no last answer. `K.route` meets a requirement of an interface that requires service, so it is refused for the chain, which the check does not follow to an end.

```maxon
export typealias Tag = int(0 to 1000)

export type W uses T
	export var inner as T
end 'W'

export type L
	var n as Tag

	export static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'L'

export typealias Work = function() returns Tag

export interface Eater uses V
	function eat(consumes v V) returns Tag
end 'Eater'

export interface Holder uses Element, V where Element implements Eater with V and Droppable
	function current() returns Element
end 'Holder'

extension Holder
	export function eat(consumes v V) returns Tag
		let c = self.current()
		return c.eat(v)
	end 'eat'
end 'Holder'

export type Rep uses T
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'Rep'

extension Rep implements Holder with (Rep with (W with T), Work)
	export function current() returns Rep with (W with T)
		return Rep.make() as Rep with (W with T)
	end 'current'
end 'Rep'

extension Rep implements Eater with Work
end 'Rep'

export function go(consumes x T, consumes w Work) uses T returns Tag where T implements Eater with Work, T implements Droppable
	return x.eat(w)
end 'go'

export function calm() returns Tag
	return 3
end 'calm'

export interface Route requires service
	function route() returns Tag
end 'Route'

export type K uses Z implements Route
	var item as Tag

	export function route() returns Tag
		return go(Rep.make() as Rep with L, w: calm)
	end 'route'
end 'K'

function main() returns ExitCode
	print("never\n")
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-of-types-that-bound-calls-make/a-function-value-that-goes-to-ever-bigger-types-is-refused-by-the-start-of-its-chain.maxon:62:13: 'K.route' meets 'Route.route', a requirement of an interface that requires service, so a message may call it, but calls through bounds make a chain of types that goes past the 512 which the check follows from one function, and it cannot see what is called there: shorten the chain, which starts at the call of 'Eater.eat' on 'Rep with L' in 'go' or in what it calls
```

<!-- test: a-function-value-that-goes-to-ever-bigger-types-is-refused-by-the-start-of-its-chain-reversed -->
The program above with its declarations in the reverse order.

```maxon
function main() returns ExitCode
	print("never\n")
	return 0
end 'main'

export type K uses Z implements Route
	var item as Tag

	export function route() returns Tag
		return go(Rep.make() as Rep with L, w: calm)
	end 'route'
end 'K'

export interface Route requires service
	function route() returns Tag
end 'Route'

export function calm() returns Tag
	return 3
end 'calm'

export function go(consumes x T, consumes w Work) uses T returns Tag where T implements Eater with Work, T implements Droppable
	return x.eat(w)
end 'go'

extension Rep implements Eater with Work
end 'Rep'

extension Rep implements Holder with (Rep with (W with T), Work)
	export function current() returns Rep with (W with T)
		return Rep.make() as Rep with (W with T)
	end 'current'
end 'Rep'

export type Rep uses T
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'Rep'

extension Holder
	export function eat(consumes v V) returns Tag
		let c = self.current()
		return c.eat(v)
	end 'eat'
end 'Holder'

export interface Holder uses Element, V where Element implements Eater with V and Droppable
	function current() returns Element
end 'Holder'

export interface Eater uses V
	function eat(consumes v V) returns Tag
end 'Eater'

export typealias Work = function() returns Tag

export type L
	var n as Tag

	export static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'L'

export type W uses T
	export var inner as T
end 'W'

export typealias Tag = int(0 to 1000)
```
```maxoncstderr
error E3221: specs/waits-of-types-that-bound-calls-make/a-function-value-that-goes-to-ever-bigger-types-is-refused-by-the-start-of-its-chain-reversed.maxon:7:13: 'K.route' meets 'Route.route', a requirement of an interface that requires service, so a message may call it, but calls through bounds make a chain of types that goes past the 512 which the check follows from one function, and it cannot see what is called there: shorten the chain, which starts at the call of 'Eater.eat' on 'Rep with L' in 'go' or in what it calls
```

<!-- test: a-function-value-that-goes-to-ever-bigger-types-is-refused-by-the-start-of-its-chain-split -->
The program above in two modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000)

export type W uses T
	export var inner as T
end 'W'

export type L
	var n as Tag

	export static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'L'

export typealias Work = function() returns Tag

export interface Eater uses V
	function eat(consumes v V) returns Tag
end 'Eater'

export interface Holder uses Element, V where Element implements Eater with V and Droppable
	function current() returns Element
end 'Holder'

extension Holder
	export function eat(consumes v V) returns Tag
		let c = self.current()
		return c.eat(v)
	end 'eat'
end 'Holder'

export type Rep uses T
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'Rep'

extension Rep implements Holder with (Rep with (W with T), Work)
	export function current() returns Rep with (W with T)
		return Rep.make() as Rep with (W with T)
	end 'current'
end 'Rep'

extension Rep implements Eater with Work
end 'Rep'

export function go(consumes x T, consumes w Work) uses T returns Tag where T implements Eater with Work, T implements Droppable
	return x.eat(w)
end 'go'

export function calm() returns Tag
	return 3
end 'calm'

// --- file: main.maxon
export interface Route requires service
	function route() returns lib.Tag
end 'Route'

export type K uses Z implements Route
	var item as lib.Tag

	export function route() returns lib.Tag
		return lib.go(lib.Rep.make() as lib.Rep with lib.L, w: lib.calm)
	end 'route'
end 'K'

function main() returns ExitCode
	print("never\n")
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-of-types-that-bound-calls-make/a-function-value-that-goes-to-ever-bigger-types-is-refused-by-the-start-of-its-chain-split.maxon:64:13: 'K.route' meets 'Route.route', a requirement of an interface that requires service, so a message may call it, but calls through bounds make a chain of types that goes past the 512 which the check follows from one function, and it cannot see what is called there: shorten the chain, which starts at the call of 'Eater.eat' on 'Rep with L' in 'go' or in what it calls
```

<!-- test: types-that-bound-calls-make-and-that-end-are-followed -->
`A` holds a `B`, `B` a `C` and `C` an `M`, whose method waits for nothing: each is made by a call through a bound, and there are three of them, so the check follows them all.

```maxon
typealias Tag = int(0 to 1000)

interface Tap
	function tap() returns Tag
end 'Tap'

type W uses T
	var inner as T
end 'W'

type M
	var n as Tag

	static function make() returns Self
		return Self{n: 1}
	end 'make'

	function tap() returns Tag
		return self.n
	end 'tap'
end 'M'

extension M implements Tap
end 'M'

type L
	var n as Tag

	static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'L'

interface Holder uses Element where Element implements Tap and Droppable
	function current() returns Element
end 'Holder'

extension Holder
	function tap() returns Tag
		let c = self.current()
		return c.tap()
	end 'tap'
end 'Holder'

type A uses T
	var q as Tag

	static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'A'

extension A implements Holder with (B with (W with T))
	function current() returns B with (W with T)
		return B.make() as B with (W with T)
	end 'current'
end 'A'

extension A implements Tap
end 'A'

type B uses T
	var q as Tag

	static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'B'

extension B implements Holder with (C with (W with T))
	function current() returns C with (W with T)
		return C.make() as C with (W with T)
	end 'current'
end 'B'

extension B implements Tap
end 'B'

type C uses T
	var q as Tag

	static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'C'

extension C implements Holder with (M)
	function current() returns M
		return M.make()
	end 'current'
end 'C'

extension C implements Tap
end 'C'

function go(consumes x T) uses T returns Tag where T implements Tap, T implements Droppable
	return x.tap()
end 'go'

interface Route requires service
	function route() returns Tag
end 'Route'

type K uses Z implements Route
	var item as Tag

	static function make(item Tag) returns Self
		return Self{item: item}
	end 'make'

	function route() returns Tag
		return go(A.make() as A with L)
	end 'route'
end 'K'

function main() returns ExitCode
	let k = K.make(3) as K with L
	print("{k.route()}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: types-that-bound-calls-make-and-that-end-are-followed-split -->
The program above in two modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000)

export interface Tap
	function tap() returns Tag
end 'Tap'

type W uses T
	var inner as T
end 'W'

type M
	var n as Tag

	export static function make() returns Self
		return Self{n: 1}
	end 'make'

	function tap() returns Tag
		return self.n
	end 'tap'
end 'M'

extension M implements Tap
end 'M'

export type L
	var n as Tag

	export static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'L'

interface Holder uses Element where Element implements Tap and Droppable
	function current() returns Element
end 'Holder'

extension Holder
	function tap() returns Tag
		let c = self.current()
		return c.tap()
	end 'tap'
end 'Holder'

export type A uses T
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'A'

extension A implements Holder with (B with (W with T))
	function current() returns B with (W with T)
		return B.make() as B with (W with T)
	end 'current'
end 'A'

extension A implements Tap
end 'A'

type B uses T
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'B'

extension B implements Holder with (C with (W with T))
	function current() returns C with (W with T)
		return C.make() as C with (W with T)
	end 'current'
end 'B'

extension B implements Tap
end 'B'

type C uses T
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'C'

extension C implements Holder with (M)
	function current() returns M
		return M.make()
	end 'current'
end 'C'

extension C implements Tap
end 'C'

// --- file: main.maxon
function go(consumes x T) uses T returns lib.Tag where T implements lib.Tap, T implements Droppable
	return x.tap()
end 'go'

interface Route requires service
	function route() returns lib.Tag
end 'Route'

type K uses Z implements Route
	var item as lib.Tag

	static function make(item lib.Tag) returns Self
		return Self{item: item}
	end 'make'

	function route() returns lib.Tag
		return go(lib.A.make() as lib.A with lib.L)
	end 'route'
end 'K'

function main() returns ExitCode
	let k = K.make(3) as K with lib.L
	print("{k.route()}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: a-chain-that-a-function-called-starts-is-named-by-its-start -->
`K.route` calls `mid`, which calls `go` on a `Rep`, where the chain begins. The error names that call, and not the one that the check did not follow.

```maxon
export typealias Tag = int(0 to 1000)

export interface Tap
	function tap() returns Tag
end 'Tap'

export type W uses T
	export var inner as T
end 'W'

export type L
	var n as Tag

	export static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'L'

export interface Holder uses Element where Element implements Tap and Droppable
	function current() returns Element
end 'Holder'

extension Holder
	export function tap() returns Tag
		let c = self.current()
		return c.tap()
	end 'tap'
end 'Holder'

export type Rep uses T
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'Rep'

extension Rep implements Holder with (Rep with (W with T))
	export function current() returns Rep with (W with T)
		return Rep.make() as Rep with (W with T)
	end 'current'
end 'Rep'

extension Rep implements Tap
end 'Rep'

export function go(consumes x T) uses T returns Tag where T implements Tap, T implements Droppable
	return x.tap()
end 'go'

export function mid() returns Tag
	return go(Rep.make() as Rep with (W with L))
end 'mid'

export interface Route requires service
	function route() returns Tag
end 'Route'

export type K uses Z implements Route
	var item as Tag

	export function route() returns Tag
		return mid()
	end 'route'
end 'K'

function main() returns ExitCode
	print("never\n")
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-of-types-that-bound-calls-make/a-chain-that-a-function-called-starts-is-named-by-its-start.maxon:60:13: 'K.route' meets 'Route.route', a requirement of an interface that requires service, so a message may call it, but calls through bounds make a chain of types that goes past the 512 which the check follows from one function, and it cannot see what is called there: shorten the chain, which starts at the call of 'Tap.tap' on 'Rep with (W with L)' in 'go' or in what it calls
```

<!-- test: a-chain-that-a-function-called-starts-is-named-by-its-start-split -->
The program above in three modules, with the same words: the module of `mid` finds the chain and publishes where it starts, and that of `K` reads it.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000)

export interface Tap
	function tap() returns Tag
end 'Tap'

export type W uses T
	export var inner as T
end 'W'

export type L
	var n as Tag

	export static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'L'

export interface Holder uses Element where Element implements Tap and Droppable
	function current() returns Element
end 'Holder'

extension Holder
	export function tap() returns Tag
		let c = self.current()
		return c.tap()
	end 'tap'
end 'Holder'

export type Rep uses T
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'Rep'

extension Rep implements Holder with (Rep with (W with T))
	export function current() returns Rep with (W with T)
		return Rep.make() as Rep with (W with T)
	end 'current'
end 'Rep'

extension Rep implements Tap
end 'Rep'

export function go(consumes x T) uses T returns Tag where T implements Tap, T implements Droppable
	return x.tap()
end 'go'

// --- file: middle/middle.maxon
export function mid() returns lib.Tag
	return lib.go(lib.Rep.make() as lib.Rep with (lib.W with lib.L))
end 'mid'

// --- file: main.maxon
export interface Route requires service
	function route() returns lib.Tag
end 'Route'

export type K uses Z implements Route
	var item as lib.Tag

	export function route() returns lib.Tag
		return middle.mid()
	end 'route'
end 'K'

function main() returns ExitCode
	print("never\n")
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-of-types-that-bound-calls-make/a-chain-that-a-function-called-starts-is-named-by-its-start-split.maxon:63:13: 'K.route' meets 'Route.route', a requirement of an interface that requires service, so a message may call it, but calls through bounds make a chain of types that goes past the 512 which the check follows from one function, and it cannot see what is called there: shorten the chain, which starts at the call of 'Tap.tap' on 'Rep with (W with L)' in 'go' or in what it calls
```

<!-- test: a-message-that-reaches-a-chain-is-refused-by-its-start -->
<!-- unsupported-targets: wasm32-wasi -->
A message is refused in the same words.

```maxon
export typealias Tag = int(0 to 1000)

export interface Tap
	function tap() returns Tag
end 'Tap'

export type W uses T
	export var inner as T
end 'W'

export type L
	var n as Tag

	export static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'L'

export interface Holder uses Element where Element implements Tap and Droppable
	function current() returns Element
end 'Holder'

extension Holder
	export function tap() returns Tag
		let c = self.current()
		return c.tap()
	end 'tap'
end 'Holder'

export type Rep uses T
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'Rep'

extension Rep implements Holder with (Rep with (W with T))
	export function current() returns Rep with (W with T)
		return Rep.make() as Rep with (W with T)
	end 'current'
end 'Rep'

extension Rep implements Tap
end 'Rep'

export function go(consumes x T) uses T returns Tag where T implements Tap, T implements Droppable
	return x.tap()
end 'go'

export function mid() returns Tag
	return go(Rep.make() as Rep with (W with L))
end 'mid'

service Asker drains
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function ask() returns Tag
		return mid()
	end 'ask'
end 'Asker'

function main() returns ExitCode
	print("never\n")
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-of-types-that-bound-calls-make/a-message-that-reaches-a-chain-is-refused-by-its-start.maxon:63:2: the message 'ask' may wait on another party while holding its own service: calls through bounds make a chain of types that goes past the 512 which the check follows from one function, and it cannot see what is called there: shorten the chain, which starts at the call of 'Tap.tap' on 'Rep with (W with L)' in 'go' or in what it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-message-that-reaches-a-chain-is-refused-by-its-start-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in three modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000)

export interface Tap
	function tap() returns Tag
end 'Tap'

export type W uses T
	export var inner as T
end 'W'

export type L
	var n as Tag

	export static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'L'

export interface Holder uses Element where Element implements Tap and Droppable
	function current() returns Element
end 'Holder'

extension Holder
	export function tap() returns Tag
		let c = self.current()
		return c.tap()
	end 'tap'
end 'Holder'

export type Rep uses T
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'Rep'

extension Rep implements Holder with (Rep with (W with T))
	export function current() returns Rep with (W with T)
		return Rep.make() as Rep with (W with T)
	end 'current'
end 'Rep'

extension Rep implements Tap
end 'Rep'

export function go(consumes x T) uses T returns Tag where T implements Tap, T implements Droppable
	return x.tap()
end 'go'

// --- file: middle/middle.maxon
export function mid() returns lib.Tag
	return lib.go(lib.Rep.make() as lib.Rep with (lib.W with lib.L))
end 'mid'

// --- file: main.maxon
service Asker drains
	var n as lib.Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function ask() returns lib.Tag
		return middle.mid()
	end 'ask'
end 'Asker'

function main() returns ExitCode
	print("never\n")
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-of-types-that-bound-calls-make/a-message-that-reaches-a-chain-is-refused-by-its-start-split.maxon:66:2: the message 'ask' may wait on another party while holding its own service: calls through bounds make a chain of types that goes past the 512 which the check follows from one function, and it cannot see what is called there: shorten the chain, which starts at the call of 'Tap.tap' on 'Rep with (W with L)' in 'go' or in what it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-function-value-that-two-types-hand-each-other-is-called-by-neither -->
`A` hands the function value to a `B` and `B` to an `A`, of the same size each time, and no method calls it. So the check has followed it once it was at both.

```maxon
typealias Tag = int(0 to 1000)

type L
	var n as Tag

	static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'L'

typealias Work = function() returns Tag

interface Eater uses V
	function eat(consumes v V) returns Tag
end 'Eater'

interface Holder uses Element, V where Element implements Eater with V and Droppable
	function current() returns Element
end 'Holder'

extension Holder
	function eat(consumes v V) returns Tag
		let c = self.current()
		return c.eat(v)
	end 'eat'
end 'Holder'

type A uses T
	var q as Tag

	static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'A'

extension A implements Holder with (B with T, Work)
	function current() returns B with T
		return B.make() as B with T
	end 'current'
end 'A'

extension A implements Eater with Work
end 'A'

type B uses T
	var q as Tag

	static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'B'

extension B implements Holder with (A with T, Work)
	function current() returns A with T
		return A.make() as A with T
	end 'current'
end 'B'

extension B implements Eater with Work
end 'B'

function go(consumes x T, consumes w Work) uses T returns Tag where T implements Eater with Work, T implements Droppable
	return x.eat(w)
end 'go'

function calm() returns Tag
	return 3
end 'calm'

interface Route requires service
	function route() returns Tag
end 'Route'

type K uses Z implements Route
	var item as Tag

	static function make(item Tag) returns Self
		return Self{item: item}
	end 'make'

	function route() returns Tag
		return go(A.make() as A with L, w: calm)
	end 'route'

	function kept() returns Tag
		return self.item
	end 'kept'
end 'K'

function main() returns ExitCode
	let k = K.make(3) as K with L
	print("{k.kept()}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: a-function-value-that-two-types-hand-each-other-is-called-by-neither-reversed -->
The program above with its declarations in the reverse order.

```maxon
function main() returns ExitCode
	let k = K.make(3) as K with L
	print("{k.kept()}\n")
	return 0
end 'main'

type K uses Z implements Route
	var item as Tag

	static function make(item Tag) returns Self
		return Self{item: item}
	end 'make'

	function route() returns Tag
		return go(A.make() as A with L, w: calm)
	end 'route'

	function kept() returns Tag
		return self.item
	end 'kept'
end 'K'

interface Route requires service
	function route() returns Tag
end 'Route'

function calm() returns Tag
	return 3
end 'calm'

function go(consumes x T, consumes w Work) uses T returns Tag where T implements Eater with Work, T implements Droppable
	return x.eat(w)
end 'go'

extension B implements Eater with Work
end 'B'

extension B implements Holder with (A with T, Work)
	function current() returns A with T
		return A.make() as A with T
	end 'current'
end 'B'

type B uses T
	var q as Tag

	static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'B'

extension A implements Eater with Work
end 'A'

extension A implements Holder with (B with T, Work)
	function current() returns B with T
		return B.make() as B with T
	end 'current'
end 'A'

type A uses T
	var q as Tag

	static function make() returns Self
		return Self{q: 1}
	end 'make'
end 'A'

extension Holder
	function eat(consumes v V) returns Tag
		let c = self.current()
		return c.eat(v)
	end 'eat'
end 'Holder'

interface Holder uses Element, V where Element implements Eater with V and Droppable
	function current() returns Element
end 'Holder'

typealias Work = function() returns Tag

interface Eater uses V
	function eat(consumes v V) returns Tag
end 'Eater'

typealias Tag = int(0 to 1000)

type L
	var n as Tag

	static function make() returns Self
		return Self{n: 1}
	end 'make'
end 'L'
```
```stdout
3
```
```exitcode
0
```

<!-- test: a-chain-without-an-end-hides-no-send-beside-it -->
<!-- unsupported-targets: wasm32-wasi -->
`taps` calls a value that sends `Early.record`, one whose types have no end, and one that sends `Late.record`. The method that calls it is refused for the chain, and for each kind, since what a function sends is looked for along each chain apart.

```maxon
export typealias Tag = int(0 to 1000)

export interface Tap
	function tap() returns Tag
end 'Tap'

export interface Holder uses Element where Element implements Tap and Droppable
	function current() returns Element
end 'Holder'

extension Holder
	export function tap() returns Tag
		let c = self.current()
		return c.tap()
	end 'tap'
end 'Holder'

export interface Fork uses One, Other where One implements Tap and Droppable, Other implements Tap and Droppable
	function first() returns One
	function second() returns Other
end 'Fork'

extension Fork
	export function tap() returns Tag
		let c = self.first()
		if c.tap() == 2 then return 1
		let d = self.second()
		return d.tap()
	end 'tap'
end 'Fork'

export type Quiet implements Tap
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'

	export function tap() returns Tag
		return 1
	end 'tap'
end 'Quiet'

export service Early drains
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Early'

export type Sooner implements Tap
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'

	export function tap() returns Tag
		let log = spawn Early.create()
		try log.record(1) otherwise ignore
		log.shutdown()
		return 1
	end 'tap'
end 'Sooner'

export service Late drains
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Late'

export type Later implements Tap
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'

	export function tap() returns Tag
		let log = spawn Late.create()
		try log.record(1) otherwise ignore
		log.shutdown()
		return 1
	end 'tap'
end 'Later'

export type W uses T where T implements Tap, T implements Droppable
	var q as bool

	export static function make() returns Self
		return Self{q: true}
	end 'make'
end 'W'

export type Fin uses T where T implements Tap, T implements Droppable
	var q as bool

	export static function make() returns Self
		return Self{q: true}
	end 'make'
end 'Fin'

export type Fin2 uses T where T implements Tap, T implements Droppable
	var q as bool

	export static function make() returns Self
		return Self{q: true}
	end 'make'
end 'Fin2'

export type Two uses T where T implements Tap, T implements Droppable
	var q as bool

	export static function make() returns Self
		return Self{q: true}
	end 'make'
end 'Two'

extension W implements Holder with (T) where T implements Tap, T implements Droppable
	export function current() returns T
		panic("none is held")
	end 'current'
end 'W'

extension W implements Tap where T implements Tap, T implements Droppable
end 'W'

extension Fin implements Holder with (T) where T implements Tap, T implements Droppable
	export function current() returns T
		panic("none is held")
	end 'current'
end 'Fin'

extension Fin implements Tap where T implements Tap, T implements Droppable
end 'Fin'

extension Fin2 implements Holder with (W with (Fin with T)) where T implements Tap, T implements Droppable
	export function current() returns W with (Fin with T)
		panic("none is held")
	end 'current'
end 'Fin2'

extension Fin2 implements Tap where T implements Tap, T implements Droppable
end 'Fin2'

extension Two implements Fork with (Two with (W with T), Two with (Fin with T)) where T implements Tap, T implements Droppable
	export function first() returns Two with (W with T)
		panic("none is held")
	end 'first'

	export function second() returns Two with (Fin with T)
		panic("none is held")
	end 'second'
end 'Two'

extension Two implements Tap where T implements Tap, T implements Droppable
end 'Two'

export function taps(a A, b B, c C, n Tag) uses A, B, C returns Tag where A implements Tap, A implements Droppable, B implements Tap, B implements Droppable, C implements Tap, C implements Droppable
	if n == 0 then return a.tap()
	if n == 1 then return b.tap()
	return c.tap()
end 'taps'

interface Route requires service
	function route() returns Tag
end 'Route'

type K uses Z implements Route
	var item as Tag

	function route() returns Tag
		return taps(W.make() as W with (Fin2 with Sooner), b: Two.make() as Two with (W with Quiet), c: W.make() as W with (Fin2 with Later), n: 1)
	end 'route'
end 'K'

function main() returns ExitCode
	print("never\n")
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-of-types-that-bound-calls-make/a-chain-without-an-end-hides-no-send-beside-it.maxon:181:6: 'K.route' meets 'Route.route', a requirement of an interface that requires service, so a message may call it, but calls through bounds make a chain of types that goes past the 512 which the check follows from one function, and it cannot see what is called there: shorten the chain, which starts at the call of 'Tap.tap' on 'Two with (W with Quiet)' in 'taps' or in what it calls
error E3957: specs/waits-of-types-that-bound-calls-make/a-chain-without-an-end-hides-no-send-beside-it.maxon:181:6: 'K.route' meets 'Route.route', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Early.record', in a send that 'Sooner.tap' makes, which names no policy, so 'Early' must say what happens to that work when it falls behind. Put one of these on the line above 'export function record' (or your own, '@policy YourType', a type that implements 'OverloadPolicy'):
  @policy Keep         every message is handled; the source waits (clients wait, the kernel's buffers fill)
  @policy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  @policy DropNewest   a new message is thrown away and counted; for telemetry
  @policy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  @policy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/waits-of-types-that-bound-calls-make/a-chain-without-an-end-hides-no-send-beside-it.maxon:181:6: 'K.route' meets 'Route.route', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Late.record', in a send that 'Later.tap' makes, which names no policy, so 'Late' must say what happens to that work when it falls behind. Put one of these on the line above 'export function record' (or your own, '@policy YourType', a type that implements 'OverloadPolicy'):
  @policy Keep         every message is handled; the source waits (clients wait, the kernel's buffers fill)
  @policy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  @policy DropNewest   a new message is thrown away and counted; for telemetry
  @policy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  @policy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-chain-without-an-end-hides-no-send-beside-it-shuffled -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with its declarations in another order.

```maxon
extension Two implements Fork with (Two with (W with T), Two with (Fin with T)) where T implements Tap, T implements Droppable
	export function first() returns Two with (W with T)
		panic("none is held")
	end 'first'

	export function second() returns Two with (Fin with T)
		panic("none is held")
	end 'second'
end 'Two'

export type W uses T where T implements Tap, T implements Droppable
	var q as bool

	export static function make() returns Self
		return Self{q: true}
	end 'make'
end 'W'

function main() returns ExitCode
	print("never\n")
	return 0
end 'main'

extension Fin implements Tap where T implements Tap, T implements Droppable
end 'Fin'

export type Fin2 uses T where T implements Tap, T implements Droppable
	var q as bool

	export static function make() returns Self
		return Self{q: true}
	end 'make'
end 'Fin2'

export interface Tap
	function tap() returns Tag
end 'Tap'

export type Quiet implements Tap
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'

	export function tap() returns Tag
		return 1
	end 'tap'
end 'Quiet'

extension Fin2 implements Tap where T implements Tap, T implements Droppable
end 'Fin2'

extension Fork
	export function tap() returns Tag
		let c = self.first()
		if c.tap() == 2 then return 1
		let d = self.second()
		return d.tap()
	end 'tap'
end 'Fork'

export type Later implements Tap
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'

	export function tap() returns Tag
		let log = spawn Late.create()
		try log.record(1) otherwise ignore
		log.shutdown()
		return 1
	end 'tap'
end 'Later'

export type Sooner implements Tap
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'

	export function tap() returns Tag
		let log = spawn Early.create()
		try log.record(1) otherwise ignore
		log.shutdown()
		return 1
	end 'tap'
end 'Sooner'

interface Route requires service
	function route() returns Tag
end 'Route'

extension Fin implements Holder with (T) where T implements Tap, T implements Droppable
	export function current() returns T
		panic("none is held")
	end 'current'
end 'Fin'

export type Two uses T where T implements Tap, T implements Droppable
	var q as bool

	export static function make() returns Self
		return Self{q: true}
	end 'make'
end 'Two'

extension W implements Tap where T implements Tap, T implements Droppable
end 'W'

type K uses Z implements Route
	var item as Tag

	function route() returns Tag
		return taps(W.make() as W with (Fin2 with Sooner), b: Two.make() as Two with (W with Quiet), c: W.make() as W with (Fin2 with Later), n: 1)
	end 'route'
end 'K'

extension Two implements Tap where T implements Tap, T implements Droppable
end 'Two'

export typealias Tag = int(0 to 1000)

extension Fin2 implements Holder with (W with (Fin with T)) where T implements Tap, T implements Droppable
	export function current() returns W with (Fin with T)
		panic("none is held")
	end 'current'
end 'Fin2'

export interface Holder uses Element where Element implements Tap and Droppable
	function current() returns Element
end 'Holder'

export interface Fork uses One, Other where One implements Tap and Droppable, Other implements Tap and Droppable
	function first() returns One
	function second() returns Other
end 'Fork'

extension W implements Holder with (T) where T implements Tap, T implements Droppable
	export function current() returns T
		panic("none is held")
	end 'current'
end 'W'

export type Fin uses T where T implements Tap, T implements Droppable
	var q as bool

	export static function make() returns Self
		return Self{q: true}
	end 'make'
end 'Fin'

export function taps(a A, b B, c C, n Tag) uses A, B, C returns Tag where A implements Tap, A implements Droppable, B implements Tap, B implements Droppable, C implements Tap, C implements Droppable
	if n == 0 then return a.tap()
	if n == 1 then return b.tap()
	return c.tap()
end 'taps'

extension Holder
	export function tap() returns Tag
		let c = self.current()
		return c.tap()
	end 'tap'
end 'Holder'

export service Late drains
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Late'

export service Early drains
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Early'
```
```maxoncstderr
error E3221: specs/waits-of-types-that-bound-calls-make/a-chain-without-an-end-hides-no-send-beside-it-shuffled.maxon:115:6: 'K.route' meets 'Route.route', a requirement of an interface that requires service, so a message may call it, but calls through bounds make a chain of types that goes past the 512 which the check follows from one function, and it cannot see what is called there: shorten the chain, which starts at the call of 'Tap.tap' on 'Two with (W with Quiet)' in 'taps' or in what it calls
error E3957: specs/waits-of-types-that-bound-calls-make/a-chain-without-an-end-hides-no-send-beside-it-shuffled.maxon:115:6: 'K.route' meets 'Route.route', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Early.record', in a send that 'Sooner.tap' makes, which names no policy, so 'Early' must say what happens to that work when it falls behind. Put one of these on the line above 'export function record' (or your own, '@policy YourType', a type that implements 'OverloadPolicy'):
  @policy Keep         every message is handled; the source waits (clients wait, the kernel's buffers fill)
  @policy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  @policy DropNewest   a new message is thrown away and counted; for telemetry
  @policy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  @policy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/waits-of-types-that-bound-calls-make/a-chain-without-an-end-hides-no-send-beside-it-shuffled.maxon:115:6: 'K.route' meets 'Route.route', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Late.record', in a send that 'Later.tap' makes, which names no policy, so 'Late' must say what happens to that work when it falls behind. Put one of these on the line above 'export function record' (or your own, '@policy YourType', a type that implements 'OverloadPolicy'):
  @policy Keep         every message is handled; the source waits (clients wait, the kernel's buffers fill)
  @policy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  @policy DropNewest   a new message is thrown away and counted; for telemetry
  @policy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  @policy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-chain-without-an-end-hides-no-send-beside-it-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000)

export interface Tap
	function tap() returns Tag
end 'Tap'

export interface Holder uses Element where Element implements Tap and Droppable
	function current() returns Element
end 'Holder'

extension Holder
	export function tap() returns Tag
		let c = self.current()
		return c.tap()
	end 'tap'
end 'Holder'

export interface Fork uses One, Other where One implements Tap and Droppable, Other implements Tap and Droppable
	function first() returns One
	function second() returns Other
end 'Fork'

extension Fork
	export function tap() returns Tag
		let c = self.first()
		if c.tap() == 2 then return 1
		let d = self.second()
		return d.tap()
	end 'tap'
end 'Fork'

export type Quiet implements Tap
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'

	export function tap() returns Tag
		return 1
	end 'tap'
end 'Quiet'

export service Early drains
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Early'

export type Sooner implements Tap
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'

	export function tap() returns Tag
		let log = spawn Early.create()
		try log.record(1) otherwise ignore
		log.shutdown()
		return 1
	end 'tap'
end 'Sooner'

export service Late drains
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Late'

export type Later implements Tap
	var q as Tag

	export static function make() returns Self
		return Self{q: 1}
	end 'make'

	export function tap() returns Tag
		let log = spawn Late.create()
		try log.record(1) otherwise ignore
		log.shutdown()
		return 1
	end 'tap'
end 'Later'

export type W uses T where T implements Tap, T implements Droppable
	var q as bool

	export static function make() returns Self
		return Self{q: true}
	end 'make'
end 'W'

export type Fin uses T where T implements Tap, T implements Droppable
	var q as bool

	export static function make() returns Self
		return Self{q: true}
	end 'make'
end 'Fin'

export type Fin2 uses T where T implements Tap, T implements Droppable
	var q as bool

	export static function make() returns Self
		return Self{q: true}
	end 'make'
end 'Fin2'

export type Two uses T where T implements Tap, T implements Droppable
	var q as bool

	export static function make() returns Self
		return Self{q: true}
	end 'make'
end 'Two'

extension W implements Holder with (T) where T implements Tap, T implements Droppable
	export function current() returns T
		panic("none is held")
	end 'current'
end 'W'

extension W implements Tap where T implements Tap, T implements Droppable
end 'W'

extension Fin implements Holder with (T) where T implements Tap, T implements Droppable
	export function current() returns T
		panic("none is held")
	end 'current'
end 'Fin'

extension Fin implements Tap where T implements Tap, T implements Droppable
end 'Fin'

extension Fin2 implements Holder with (W with (Fin with T)) where T implements Tap, T implements Droppable
	export function current() returns W with (Fin with T)
		panic("none is held")
	end 'current'
end 'Fin2'

extension Fin2 implements Tap where T implements Tap, T implements Droppable
end 'Fin2'

extension Two implements Fork with (Two with (W with T), Two with (Fin with T)) where T implements Tap, T implements Droppable
	export function first() returns Two with (W with T)
		panic("none is held")
	end 'first'

	export function second() returns Two with (Fin with T)
		panic("none is held")
	end 'second'
end 'Two'

extension Two implements Tap where T implements Tap, T implements Droppable
end 'Two'

export function taps(a A, b B, c C, n Tag) uses A, B, C returns Tag where A implements Tap, A implements Droppable, B implements Tap, B implements Droppable, C implements Tap, C implements Droppable
	if n == 0 then return a.tap()
	if n == 1 then return b.tap()
	return c.tap()
end 'taps'

// --- file: main.maxon
interface Route requires service
	function route() returns lib.Tag
end 'Route'

type K uses Z implements Route
	var item as lib.Tag

	function route() returns lib.Tag
		return lib.taps(lib.W.make() as lib.W with (lib.Fin2 with lib.Sooner), b: lib.Two.make() as lib.Two with (lib.W with lib.Quiet), c: lib.W.make() as lib.W with (lib.Fin2 with lib.Later), n: 1)
	end 'route'
end 'K'

function main() returns ExitCode
	print("never\n")
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-of-types-that-bound-calls-make/a-chain-without-an-end-hides-no-send-beside-it-split.maxon:183:6: 'K.route' meets 'Route.route', a requirement of an interface that requires service, so a message may call it, but calls through bounds make a chain of types that goes past the 512 which the check follows from one function, and it cannot see what is called there: shorten the chain, which starts at the call of 'Tap.tap' on 'Two with (W with Quiet)' in 'taps' or in what it calls
error E3957: specs/waits-of-types-that-bound-calls-make/a-chain-without-an-end-hides-no-send-beside-it-split.maxon:183:6: 'K.route' meets 'Route.route', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Early.record', in a send that 'Sooner.tap' makes, which names no policy, so 'Early' must say what happens to that work when it falls behind. Put one of these on the line above 'export function record' (or your own, '@policy YourType', a type that implements 'OverloadPolicy'):
  @policy Keep         every message is handled; the source waits (clients wait, the kernel's buffers fill)
  @policy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  @policy DropNewest   a new message is thrown away and counted; for telemetry
  @policy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  @policy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/waits-of-types-that-bound-calls-make/a-chain-without-an-end-hides-no-send-beside-it-split.maxon:183:6: 'K.route' meets 'Route.route', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Late.record', in a send that 'Later.tap' makes, which names no policy, so 'Late' must say what happens to that work when it falls behind. Put one of these on the line above 'export function record' (or your own, '@policy YourType', a type that implements 'OverloadPolicy'):
  @policy Keep         every message is handled; the source waits (clients wait, the kernel's buffers fill)
  @policy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  @policy DropNewest   a new message is thrown away and counted; for telemetry
  @policy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  @policy Latest       only the newest message is kept; an older undelivered one is replaced
```
