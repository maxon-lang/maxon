---
feature: generic-opaque-owned-return
status: stable
keywords: [generics, type-parameter, ownership, return]
category: type-system
---

# Returning an OWNED value through a `returns <type parameter>` boundary

## Documentation

A shared generic body is checked ONCE against its bounds, whatever it is instantiated with, and the caller reads the DECLARED
return type, never the body. A body declared `returns <type parameter>` therefore returns a value of the parameter's own type:
a concrete `String` or `int` named at its `return` is claimed of every instantiation and is refused (`E3005`), in a generic
type's method, in a throwing one and in an interface extension alike, and the borrowed `self.value` or `self.held` it might
return instead cannot be moved into the return value (`E3900`).

What a `returns T` body can hand over is a value it owns: an element moved out of an `Array with T` field by `pop`, or a copy
(`self.value.clone()` where the parameter is `Copyable`). The caller owns what it is given and drops it once, as it drops any
managed return. A trivial instantiation behaves the same way.

## Tests

### A concrete `String` returned through an opaque `T`

`remade` is declared `returns Element` and returns `fresh()`, a `String`. One body serves every instantiation of `Holder`, so
a concrete type named at its `return` is claimed of every `with` in the program, and the `return` is refused (`E3005`).
Another `Holder with Integer` would have been given a `String`.

<!-- test: a-concrete-string-returned-through-an-opaque-return-is-refused -->
```maxon
type Holder uses Element
	export var value as Element

	static function create(consumes v Element) returns Self
		return Self{value: v}
	end 'create'

	function remade() returns Element
		return fresh()
	end 'remade'
end 'Holder'

typealias TextHolder = Holder with String

function fresh() returns String
	return "a fresh string long enough to force a heap allocation"
end 'fresh'

function main() returns ExitCode
	let t = TextHolder.create("a held string long enough to force a heap allocation")
	let got = t.remade()
	print("{got}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:10:3: Cannot return 'String' from function declared to return 'Element': one body serves every instantiation, so a concrete type named here is claimed of every 'with' in the program — true of at most one of them. Pass a value of the parameter's own type, or make the call from a concrete instantiation, where the type argument is known
```

### An element MOVED OUT of an opaque `Array with T` field is returned

`pop` hands back an element the body OWNS — the array released it. Returning it transfers that one
reference to the caller, whose `let` binding drops it at scope exit. The container still holds the other
element, and drops it when the container does.

<!-- test: opaque-owned-return-dropped-by-the-caller-immediately -->
`remade` returns a copy of the held value as an owned `Element`, and the caller reads its length in a condition and never binds it, so each of the hundred results is dropped at once; the program leaks none.
```maxon
type Holder uses Element
	export var value as Element

	static function create(v Element) returns Self where Element implements Copyable
		return Self{value: v.clone()}
	end 'create'

	function remade() returns Element where Element implements Copyable
		return self.value.clone()
	end 'remade'
end 'Holder'

typealias TextHolder = Holder with String

function main() returns ExitCode
	let t = TextHolder.create("a held string long enough to force a heap allocation")
	var i = 0 as Count
	while i < 100 'spin'
		if t.remade().byteLength() == 0 'empty'
			return 1
		end 'empty'
		i = i + 1
	end 'spin'
	print("done\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
done
```

<!-- test: opaque-array-element-moved-out-and-returned -->
```maxon
type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function push(mutates self, item Element) where Element implements Copyable
		self.items.push(item.clone())
	end 'push'

	function takeOne(mutates self) returns Element
		return try self.items.pop() otherwise panic("takeOne: empty")
	end 'takeOne'
end 'Container'

typealias StringContainer = Container with String

function main() returns ExitCode
	var sc = StringContainer.create()
	sc.push("alpha string long enough to force a heap allocation")
	sc.push("beta string long enough to force a heap allocation")
	let taken = sc.takeOne()
	print("{taken}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
beta string long enough to force a heap allocation
```

### A concrete `String` returned from a THROWING body declared `returns Element`

`remadeOrThrow` throws on one path and returns `fresh()`, a `String`, on the other; the body is checked once for every
instantiation, so the `return` is refused (`E3005`) whatever the throw does.

<!-- test: a-concrete-string-returned-from-a-throwing-opaque-return-is-refused -->
```maxon
enum MakeError
	refused
end 'MakeError'

type Holder uses Element
	export var value as Element

	static function create(consumes v Element) returns Self
		return Self{value: v}
	end 'create'

	function remadeOrThrow(ok bool) returns Element throws MakeError
		if not ok 'refuse'
			throw MakeError.refused
		end 'refuse'
		return fresh()
	end 'remadeOrThrow'
end 'Holder'

typealias TextHolder = Holder with String

function fresh() returns String
	return "a fresh string long enough to force a heap allocation"
end 'fresh'

function main() returns ExitCode
	let t = TextHolder.create("a held string long enough to force a heap allocation")
	let good = try t.remadeOrThrow(true) otherwise panic("remadeOrThrow refused a true request")
	print("{good}\n")
	let bad = try t.remadeOrThrow(false) otherwise "fallback"
	print("{bad}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:17:3: Cannot return 'String' from function declared to return 'Element': one body serves every instantiation, so a concrete type named here is claimed of every 'with' in the program — true of at most one of them. Pass a value of the parameter's own type, or make the call from a concrete instantiation, where the type argument is known
```

### A concrete `String` returned out of an INTERFACE EXTENSION body

An extension over an interface is the other shared body with an opaque return: it is checked once for every conformer and
its `Item` is the conformer's associated type. `remade` returns the `String` that `fresh()` gives, which is not `Item` for
every conformer, so it is refused (`E3005`); `TextHolder.get` returns a copy of `self.held`, so the refusal is the only error.

<!-- test: a-concrete-string-returned-out-of-an-interface-extension-is-refused -->
```maxon
interface Holder uses Item
	function get() returns Item
end 'Holder'

extension Holder
	function remade() returns Item
		return fresh()
	end 'remade'
end 'Holder'

type TextHolder implements Holder with String
	let held as String

	static function create(consumes held String) returns Self
		return Self{held: held}
	end 'create'

	function get() returns String
		return self.held.clone()
	end 'get'
end 'TextHolder'

function fresh() returns String
	return "a fresh string long enough to force a heap allocation"
end 'fresh'

function main() returns ExitCode
	let h = TextHolder.create("a held string long enough to force a heap allocation")
	let got = h.remade()
	print("{got}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:8:3: Cannot return 'String' from function declared to return 'Item': one body serves every instantiation, so a concrete type named here is claimed of every 'with' in the program — true of at most one of them. Pass a value of the parameter's own type, or make the call from a concrete instantiation, where the type argument is known
```

<!-- test: an-owned-result-runs-out-of-an-interface-extension -->
An extension member of an interface hands back the owned result of the conformer's `get`, which returns a copy of what the type holds: the caller binds it, prints it, and the held string is untouched and released once.
```maxon
interface Holder uses Item
	function get() returns Item
end 'Holder'

extension Holder
	function again() returns Item
		return self.get()
	end 'again'
end 'Holder'

type TextHolder implements Holder with String
	let held as String

	static function create(consumes held String) returns Self
		return Self{held: held}
	end 'create'

	function get() returns String
		return self.held.clone()
	end 'get'
end 'TextHolder'

function main() returns ExitCode
	let h = TextHolder.create("a held string long enough to force a heap allocation")
	let got = h.again()
	print("{got} {h.get().byteLength()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a held string long enough to force a heap allocation 52
```

### CONTROL — a BORROWED opaque return still hands back exactly one reference

The other half of the convention, and the one that already worked: the body returns a value the instance
still owns, so the reference the caller drops has to be taken somewhere. A hundred round trips make a
missed reference a poison fault and a doubled one a leak.

<!-- test: borrowed-opaque-return-hands-back-one-reference -->
```maxon
type Holder uses Element
	export var value as Element

	static function create(v Element) returns Self where Element implements Copyable
		return Self{value: v.clone()}
	end 'create'

	function get() returns Element where Element implements Copyable
		return self.value.clone()
	end 'get'
end 'Holder'

typealias TextHolder = Holder with String

function main() returns ExitCode
	let t = TextHolder.create("a held string long enough to force a heap allocation")
	var i = 0 as Count
	while i < 100 'spin'
		let got = t.get()
		print("{got}")
		i = i + 1
	end 'spin'
	print("{t.get()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocationa held string long enough to force a heap allocation

```

### CONTROL — a TRIVIAL instantiation: a concrete `int` returned through an opaque return, and a borrowed `self.value`

`remade` returns the literal `7` from a body declared `returns Element`, which one body serves for every instantiation, so it is
refused (`E3005`); `get` returns the borrowed `self.value`, which cannot be moved into the return value (`E3900`).

<!-- test: a-concrete-int-returned-through-an-opaque-return-is-refused -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Holder uses Element
	export var value as Element

	static function create(consumes v Element) returns Self
		return Self{value: v}
	end 'create'

	function get() returns Element
		return self.value
	end 'get'

	function remade() returns Element
		return 7
	end 'remade'
end 'Holder'

typealias IntHolder = Holder with Integer

function main() returns ExitCode
	let t = IntHolder.create(5)
	print("{t.get()} {t.remade()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:12:15: 'self.value' is borrowed, not owned, so it cannot be moved into the return value; use 'self.value.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3005: <fragment>:16:3: Cannot return 'int' from function declared to return 'Element': one body serves every instantiation, so a concrete type named here is claimed of every 'with' in the program — true of at most one of them. Pass a value of the parameter's own type, or make the call from a concrete instantiation, where the type argument is known
```

### COVERAGE — `Iterable.map` over an `Array with String`

The downstream shape the owned-return convention serves: `stdlib/Interfaces.maxon`'s `extension Iterable`
builds an `Array with Element` and pushes a transform's result into it, so every element crosses a
`returns Element` boundary out of a body compiled once for every conformer.

⚠ This case is COVERAGE and not a bug capture. `Array` is a
BUILTIN container whose element accessors the compiler synthesizes rather than compiles, so the elements never
travel through a user `returns T` body; what it pins is that the convention leaves undisturbed the
route the retirement of the synthesized `Array` will eventually send them down.

<!-- test: iterable-map-over-an-array-of-strings -->
```maxon
typealias Strings = Array with String

function main() returns ExitCode
	var xs = Strings.create(0)
	xs.push("alpha string long enough to force a heap allocation")
	xs.push("beta string long enough to force a heap allocation")
	let ys = xs.map(function(s) gives s.clone())
	print("{ys.count()}\n")
	for y in ys 'loop'
		print("{y}\n")
	end 'loop'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
alpha string long enough to force a heap allocation
beta string long enough to force a heap allocation
```
