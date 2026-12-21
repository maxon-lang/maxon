---
feature: managed-list-opaque-element
status: stable
keywords: [list, generic, type-parameter, ownership, drop]
category: ownership
---

# `List` at a bare type parameter

## Documentation

A generic type may hold a `List with Element`, a list whose element is the enclosing type's own parameter. The list is
created once per *instantiation*, and the element type is not known when the body is compiled: a shared generic body
compiles once for every instantiation.

### What releases the elements

When the list is cleared or dies it releases every element it still holds. For a concrete element that release is a
statically known callee. **For an opaque `Element` there is none at compile time**, so it comes from the enclosing
instantiation, the same way a managed `Array with <type parameter>` gets it. A list whose elements were never released
would be a leak that compiles, and the leak gate (exit 101) shows it.

### Why two instantiations in one program is the test that matters

A single instantiation cannot tell a *correct* release from a *lucky* one. Two instantiations of one generic body, one
managed and one trivial, share that body and must not share the release: the managed one must release its elements and the
trivial one must not walk anything. A test that instantiates once passes just as happily with the release hard-wired.

## Tests

<!-- test: a-list-at-an-opaque-element-holds-managed-values -->
The base case. Every element is a heap `String` the list owns; the run must end with nothing leaked,
which is what the exit code reports.
```maxon
typealias Count = int(0 to u64.max)

type Bag uses Element
	typealias EChain = List with Element
	var chain as EChain

	static function create() returns Self
		return Self{chain: EChain.create()}
	end 'create'

	function add(mutates self, consumes v Element)
		self.chain.append(v)
	end 'add'

	function size() returns Count
		return self.chain.count()
	end 'size'
end 'Bag'

typealias StringBag = Bag with String

function main() returns ExitCode
	var b = StringBag.create()
	b.add("alpha")
	b.add("beta")
	b.add("gamma")
	return try b.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: a-list-at-an-opaque-element-holds-trivial-values -->
The trivial control. The same generic body, an element with no destructor: the list must release nothing.
```maxon
typealias Count = int(0 to u64.max)

typealias Small = int(0 to 1000)

type Bag uses Element
	typealias EChain = List with Element
	var chain as EChain

	static function create() returns Self
		return Self{chain: EChain.create()}
	end 'create'

	function add(mutates self, consumes v Element)
		self.chain.append(v)
	end 'add'

	function size() returns Count
		return self.chain.count()
	end 'size'
end 'Bag'

typealias SmallBag = Bag with Small

function main() returns ExitCode
	var b = SmallBag.create()
	b.add(7)
	b.add(9)
	return try b.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: two-instantiations-of-one-list-body-carry-their-own-release -->
⭐⭐ **THE CONTROL THAT MATTERS.** One generic body, two instantiations, in one program. They share the
compiled body and must not share the element release: the `String` bag has to release its elements
and the `int` bag has to release nothing. A wrong release shows up here as a leak (exit 101) or a fault,
and shows up in neither test above on its own.
```maxon
typealias Count = int(0 to u64.max)

typealias Small = int(0 to 1000)

type Bag uses Element
	typealias EChain = List with Element
	var chain as EChain

	static function create() returns Self
		return Self{chain: EChain.create()}
	end 'create'

	function add(mutates self, consumes v Element)
		self.chain.append(v)
	end 'add'

	function size() returns Count
		return self.chain.count()
	end 'size'
end 'Bag'

typealias StringBag = Bag with String

typealias SmallBag = Bag with Small

function main() returns ExitCode
	var s = StringBag.create()
	s.add("alpha")
	s.add("beta")
	var n = SmallBag.create()
	n.add(1)
	n.add(2)
	n.add(3)
	return try (s.size() + n.size()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: clearing-a-list-of-opaque-managed-elements-releases-them -->
`clear()` releases every element still held. With an opaque element the release is the instantiation's, so this is the
case where a missing release leaks rather than merely being unused.
```maxon
typealias Count = int(0 to u64.max)

type Bag uses Element
	typealias EChain = List with Element
	var chain as EChain

	static function create() returns Self
		return Self{chain: EChain.create()}
	end 'create'

	function add(mutates self, consumes v Element)
		self.chain.append(v)
	end 'add'

	function drop(mutates self) where Element implements Droppable
		self.chain.clear()
	end 'drop'

	function size() returns Count
		return self.chain.count()
	end 'size'
end 'Bag'

typealias StringBag = Bag with String

function main() returns ExitCode
	var b = StringBag.create()
	b.add("alpha")
	b.add("beta")
	b.drop()
	return try (b.size() + 4) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: two-type-parameters-each-with-their-own-list -->
⭐⭐ **EACH PARAMETER RELEASES ITS OWN LIST.** A type with two type parameters holds two lists whose releases belong to
two different parameters. Taking the *other* parameter's release means either leaking every string or releasing an
integer as a string, which for `Small`-then-`String` is the case that shows it.
```maxon
typealias Count = int(0 to u64.max)

typealias Small = int(0 to 1000)

type Twin uses First, Second
	typealias FirstChain = List with First
	typealias SecondChain = List with Second
	var left as FirstChain
	var right as SecondChain

	static function create() returns Self
		return Self{left: FirstChain.create(), right: SecondChain.create()}
	end 'create'

	function addLeft(mutates self, consumes v First)
		self.left.append(v)
	end 'addLeft'

	function addRight(mutates self, consumes v Second)
		self.right.append(v)
	end 'addRight'

	function total() returns Count
		return try self.left.count() + self.right.count() otherwise panic("out of range")
	end 'total'
end 'Twin'

typealias SmallThenString = Twin with Small, String

function main() returns ExitCode
	var t = SmallThenString.create()
	t.addLeft(1)
	t.addLeft(2)
	t.addRight("alpha")
	return try t.total() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: removing-an-opaque-element-from-a-chain-releases-it -->
⭐⭐ **THE MOVE-OUT.** Taking an element *out* of a chain
makes the caller its sole owner, so an unbound one is released at scope exit through the
descriptor-gated `__drop_type_param` — and a method reserves that descriptor only if the pre-scan
recognises its call as a move-out. The pre-scan's roster (`Parser.containerMoveOutMethodAt`) carries the
chain surfaces' move-outs beside the `Array`'s two names (`pop`, `remove`); without the `List` surface's
`removeFirst` on it, this program, the exact twin of a `self.arr.pop()` that compiles, would be
**refused** with a sentence naming three shapes none of which is its own.
```maxon
typealias Count = int(0 to u64.max)

type Bag uses Element
	typealias EChain = List with Element
	var chain as EChain

	static function create() returns Self
		return Self{chain: EChain.create()}
	end 'create'

	function add(mutates self, v Element) where Element implements Copyable
		self.chain.append(v.clone())
	end 'add'

	// Nothing else in this body needs a layout descriptor, so the move-out has to ask for one itself.
	function drainOne(mutates self) throws ArrayError where Element implements Droppable
		_ = try self.chain.removeFirst()
	end 'drainOne'

	function size() returns Count
		return self.chain.count()
	end 'size'
end 'Bag'

typealias StringBag = Bag with String

function main() returns ExitCode
	var b = StringBag.create()
	b.add("alpha")
	b.add("beta")
	try b.drainOne() otherwise panic("drain")
	return try b.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: an-opaque-element-removed-from-one-chain-and-moved-into-another -->
The move-out's other half: the element the caller solely owns is handed straight on to a second
chain, so it must be **moved** rather than dropped-and-reinserted. One record, one release — a drop
here on top of the second chain's teardown walk is a double free, and no release at all is a leak.

⚠ **THIS CASE DOES NOT PIN THE ROSTER ABOVE, AND SAYING SO IS THE POINT.** With
`removeFirst` removed from `Parser.containerMoveOutMethodAt`, this one still passes, because the
`self.spare.append(moved)` one line down reserves the descriptor through the move-**in** roster. Its
subject is the ownership transfer, not the reservation; the case above is the one that goes red.
```maxon
typealias Count = int(0 to u64.max)

type Bag uses Element
	typealias EChain = List with Element
	var chain as EChain
	var spare as EChain

	static function create() returns Self
		return Self{chain: EChain.create(), spare: EChain.create()}
	end 'create'

	function add(mutates self, v Element) where Element implements Copyable
		self.chain.append(v.clone())
	end 'add'

	function shift(mutates self) throws ArrayError
		let moved = try self.chain.removeFirst()
		self.spare.append(moved)
	end 'shift'

	function total() returns Count
		return try self.chain.count() + self.spare.count() otherwise panic("out of range")
	end 'total'
end 'Bag'

typealias StringBag = Bag with String

function main() returns ExitCode
	var b = StringBag.create()
	b.add("alpha")
	b.add("beta")
	try b.shift() otherwise panic("shift")
	return try b.total() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```
