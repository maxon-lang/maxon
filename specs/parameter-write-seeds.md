---
feature: parameter-write-seeds
status: experimental
keywords: [mutation, parameter, mutates, let parameter, field chain, function value, interface requirement, match binding, consumes, E2013, E3900]
category: semantics
---

# What Makes a Function Write Its Parameter

## Documentation

A function changes a parameter only when it takes it `mutates`. Any other parameter is a borrowed `let` parameter, and a write through it is refused where it is written (`E2013`): a field of it, an array within it, a payload bound by a `match` on it, and a call on it through an interface requirement declared `mutates self`. Handing the parameter, or a place within it, to a `mutates` parameter, directly or through a function value, is refused at the call (`E2013`).

A borrowed parameter cannot be moved into a variable, a result, a field or a `consumes` parameter (`E3900`), so no second name reaches the caller's value and writes it, and a function that did not take a resource's ownership cannot end it. A function that pushes only into an array it creates writes no parameter, and takes a constant argument.

## Tests

<!-- test: error.a-parameter-handed-back-on-one-path-is-refused-at-the-return -->
`pick` hands back its parameter on one path, and a borrowed parameter cannot be moved into a result, so no caller holds a name for the record it lent and writes it through `c`.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(p Box, flag bool) returns Box
	if flag 'useParameter'
		return p
	end 'useParameter'
	return Box.create(0)
end 'pick'

function edit(b Box)
	var c = pick(b, flag: true)
	c.n = 5
end 'edit'

function main() returns ExitCode
	let frozen = freeze(Box.create(7))
	edit(frozen)
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:14:10: 'p' is borrowed, not owned, so it cannot be moved into the return value; use 'p.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-parameter-moved-into-a-variable-on-one-path-is-refused-at-the-assignment -->
`target` is a fresh array, and on one path the assignment would make it the parameter's array. A borrowed parameter cannot be moved into a variable, so the push never writes the caller's array.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function grow(d IntArray, flag bool)
	var target = IntArray.create(0)
	if flag 'useParameter'
		target = d
	end 'useParameter'
	target.push(9)
end 'grow'

function main() returns ExitCode
	let a = [1 as Integer]
	grow(a, flag: true)
	print("{a.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:9:12: 'd' is borrowed, not owned, so it cannot be moved into variable 'target'; use 'd.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-write-through-a-field-chain-of-a-let-parameter-is-refused-in-the-callee -->
The array `s.items` lies within the `let` parameter `s`, so pushing onto it is a write of `s`, refused where it is written: a function changes a parameter only when it takes it `mutates`, and no caller's frozen shelf is reached.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Shelf
	export var items as IntArray

	static function create() returns Self
		return Self{items: IntArray.create(0)}
	end 'create'
end 'Shelf'

function stock(s Shelf)
	s.items.push(9)
end 'stock'

function main() returns ExitCode
	let frozen = freeze(Shelf.create())
	stock(frozen)
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:15:4: 's.items' cannot be changed because 's' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: error.an-argument-within-a-let-parameter-handed-to-a-mutates-parameter-is-refused-at-the-call -->
`grow` takes its array `mutates`, and `s.items` lies within the `let` parameter `s`, so `feed` cannot hand it over: only a parameter that is itself `mutates` passes a place within it on to a `mutates` parameter.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Shelf
	export var items as IntArray

	static function create() returns Self
		return Self{items: IntArray.create(0)}
	end 'create'
end 'Shelf'

function grow(mutates d IntArray)
	d.push(9)
end 'grow'

function feed(s Shelf)
	grow(s.items)
end 'feed'

function main() returns ExitCode
	let frozen = freeze(Shelf.create())
	feed(frozen)
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:19:9: 's.items' cannot be changed because 's' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: error.an-argument-within-a-let-parameter-handed-to-a-function-value-that-mutates-is-refused-at-the-call -->
The function value `f` is `grow`, whose parameter is `mutates`, and the call through `f` is refused as the direct call is: `s.items` lies within the `let` parameter `s`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Shelf
	export var items as IntArray

	static function create() returns Self
		return Self{items: IntArray.create(0)}
	end 'create'
end 'Shelf'

function grow(mutates d IntArray)
	d.push(9)
end 'grow'

function feed(s Shelf)
	let f = grow
	f(s.items)
end 'feed'

function main() returns ExitCode
	let frozen = freeze(Shelf.create())
	feed(frozen)
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:20:6: 's.items' cannot be changed because 's' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: error.a-method-the-requirement-declares-mutates-is-refused-on-a-let-parameter -->
`Grows.grow` declares `mutates self`, so `g.grow(5)` through the interface value changes `g`, and `g` is a `let` parameter: the call is refused, and no frozen bag is ever handed to `stretch` to be changed.

```maxon
typealias Tally = int(0 to u64.max)

interface Grows
	function grow(mutates self, by Tally)
end 'Grows'

type Bag implements Grows
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	function grow(mutates self, by Tally)
		self.total = try self.total + by otherwise panic("overflow")
	end 'grow'
end 'Bag'

function stretch(g Grows)
	g.grow(5)
end 'stretch'

function main() returns ExitCode
	let frozen = freeze(Bag.create())
	stretch(frozen)
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:21:2: 'g' cannot be changed because 'g' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: error.a-segment-is-not-released-through-a-borrowed-parameter -->
A `SharedSegment` is released by ending it, and `release` consumes it. `retire` only borrows `s`, so it cannot hand the segment on: a function that did not take the mapping's ownership cannot unmap it.

```maxon
function release(consumes s SharedSegment)
end 'release'

function retire(s SharedSegment)
	release(s)
end 'retire'

function main() returns ExitCode
	let segment = try SharedSegment.create("maxon-spec-write-seeds", bytes: 4096) otherwise panic("no segment")
	retire(segment)
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:6:10: 's' is borrowed, not owned, so it cannot be moved into parameter 's'; 'SharedSegment' cannot be copied ('SharedSegment' is declared 'is noncopyable'), so move the whole value instead of copying it
```

<!-- test: error.a-write-through-a-match-binding-of-a-payload-is-refused -->
`label` borrows the array the union `t` holds, so the push is a write of the match subject, refused: a binding of the subject is not changed, and no frozen union is reached.

```maxon
union Target
	none
	named(label ByteArray)
end 'Target'

function poke(t Target)
	match t 'm'
		none then break
		named(label) then label.push(65)
	end 'm'
end 'poke'

function main() returns ExitCode
	let frozen = freeze(Target.named("x".toByteArray()))
	poke(frozen)
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:10:21: 'label' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = label.clone()', or change the subject itself instead of a binding of it
```

<!-- test: error.a-field-of-a-parameter-moved-into-a-variable-on-one-path-is-refused-at-the-assignment -->
`list` is a fresh array, and on one path the assignment would make it the array inside `t`. What lies within a borrowed parameter cannot be moved into a variable, so the push never writes inside `t`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Shelf
	export var items as IntArray

	static function create() returns Self
		return Self{items: IntArray.create(0)}
	end 'create'
end 'Shelf'

type Holder
	export var inner as Shelf

	static function create() returns Self
		return Self{inner: Shelf.create()}
	end 'create'
end 'Holder'

function poke(t Holder, deep bool)
	var list = IntArray.create(0)
	if deep 'fromInner'
		list = t.inner.items
	end 'fromInner'
	list.push(1)
end 'poke'

function main() returns ExitCode
	let frozen = freeze(Holder.create())
	poke(frozen, deep: true)
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:25:18: 't.inner.items' is borrowed, not owned, so it cannot be moved into variable 'list'; use 't.inner.items.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-callee-that-pushes-into-a-fresh-array-leaves-the-parameter-alone -->
The negative control: `grow` pushes into an array it creates and only reads `d`, so no parameter is written and a constant array is accepted.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function grow(d IntArray, flag bool) returns Integer
	var target = IntArray.create(0)
	if flag 'copyOne'
		target.push(try d.get(0) otherwise 0)
	end 'copyOne'
	target.push(9)
	return target.count() as Integer
end 'grow'

function main() returns ExitCode
	let a = [1 as Integer]
	let total = grow(a, flag: true)
	print("{total} {a.count()}\n")
	return 0
end 'main'
```
```stdout
2 1
```
```exitcode
0
```

<!-- test: a-callee-that-writes-an-array-held-by-a-fresh-record-leaves-the-parameter-alone -->
The control for the within seed: `held` stores the parameter's array in a record it builds but pushes only into the record's own fresh array, which lies within nothing the parameter holds.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Shelf
	export var items as IntArray

	static function create() returns Self
		return Self{items: IntArray.create(0)}
	end 'create'
end 'Shelf'

function build(s Shelf) returns Shelf
	var made = Shelf.create()
	made.items.push(try s.items.get(0) otherwise 0)
	return made
end 'build'

function main() returns ExitCode
	var source = Shelf.create()
	source.items.push(4)
	var made = build(source)
	made.items.push(5)
	print("{made.items.count()} {source.items.count()}\n")
	return 0
end 'main'
```
```stdout
2 1
```
```exitcode
0
```

<!-- test: error.a-field-of-a-let-parameter-is-not-moved-into-a-consumes-parameter -->
`middle` stores its `consumes` parameter `v` into the box `b` names, and `outer` hands `middle` the item `src.item` holds. `src` is borrowed, so the item inside it cannot be moved into the `consumes` parameter: nothing keeps a value read from `src` in a writable slot.

```maxon
typealias Tally = int(0 to u64.max)

type Item
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Item'

type Box
	export var item as Item

	static function create(consumes item Item) returns Self
		return Self{item: item}
	end 'create'
end 'Box'

type Holder
	export var item as Item

	static function create(consumes item Item) returns Self
		return Self{item: item}
	end 'create'
end 'Holder'

function middle(mutates b Box, consumes v Item)
	b.item = v
end 'middle'

function outer(mutates b Box, src Holder)
	middle(b, v: src.item)
end 'outer'

function main() returns ExitCode
	var box = Box.create(Item.create(0))
	let frozen = freeze(Holder.create(Item.create(1)))
	outer(box, src: frozen)
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:33:19: 'src.item' is borrowed, not owned, so it cannot be moved into parameter 'v'; use 'src.item.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-callee-that-writes-a-mutates-parameter-shows-every-push-to-the-callers-var -->
A `mutates` parameter handed on to another `mutates` parameter, by a direct call, through a function value and on one arm of an `if`, is the caller's own array each time: the caller's `var` sees all three pushes.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function grow(mutates d IntArray)
	d.push(1)
end 'grow'

function viaCall(mutates d IntArray)
	grow(d)
end 'viaCall'

function viaValue(mutates d IntArray)
	let f = grow
	f(d)
end 'viaValue'

function viaBranch(mutates d IntArray, flag bool)
	if flag 'useParameter'
		grow(d)
	end 'useParameter'
end 'viaBranch'

function main() returns ExitCode
	var items = IntArray.create(0)
	viaCall(items)
	viaValue(items)
	viaBranch(items, flag: true)
	print("{items.count()}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```
