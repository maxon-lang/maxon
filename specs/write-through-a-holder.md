---
feature: write-through-a-holder
keywords: [mutation, parameter, let, holder, struct, tuple, field, keep, clone]
category: semantics
---

# A Record Stored Into a Holder Is Kept by the Holder

## Documentation

A record stored into a struct field or a tuple slot becomes a value of its own, because a value has one owner: storing a
parameter takes a copy (`b.clone()`), or the value itself when the parameter is taken `consumes`. A function that stores
one of its parameters there, directly or through a factory function or a method that does, or that pushes it into a
container, therefore keeps a copy. A write through the holder, by its own method, by a callee, or earlier in a loop
body, reaches that copy and never the `let` handed in, which a read afterwards finds unchanged.

A method that writes its own receiver, called directly on a `mutates` parameter, writes that parameter
(`parameter-mutation.md`), and the caller's `var` takes the write.

## Tests

<!-- test: write-through-a-holder.a-parameter-stored-in-a-struct-is-kept-as-a-copy-written-by-the-holders-method -->
`bump` stores a copy of its parameter into a `var` field of a struct, so the holder keeps its own record, and the holder's method writes that copy: the `let` handed to `bump` and read afterwards still reads 2.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'

	function clear(mutates self) returns Count
		n = 0
		return 0
	end 'clear'
end 'Box'

type Env
	export var b as Box
	export var hits as Count

	static function create(b Box) returns Self
		return Self{b: b.clone(), hits: 0}
	end 'create'

	function run(mutates self) returns Count
		return self.b.clear()
	end 'run'

	function bumpHits(mutates self)
		hits = try hits + 1 otherwise panic("out of range")
	end 'bumpHits'
end 'Env'

function bump(b Box) returns Count
	var e = Env.create(b)
	return e.run()
end 'bump'

function main() returns ExitCode
	let a = Box.create(2)
	let r = bump(a)
	print("{a.n}{r}\n")
	return 0
end 'main'
```
```stdout
20
```
```exitcode
0
```

<!-- test: write-through-a-holder.a-parameter-stored-in-a-struct-is-kept-as-a-copy-written-through-its-field-by-a-callee -->
The holder reaches a callee whole; `bump` keeps a copy of its parameter in the holder, and the callee that writes the holder's field writes that copy, not the `let`.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'

	function clear(mutates self) returns Count
		n = 0
		return 0
	end 'clear'
end 'Box'

function zero(mutates b Box) returns Count
	b.n = 0
	return 0
end 'zero'

type Env
	export var b as Box
	export var hits as Count

	static function create(b Box) returns Self
		return Self{b: b.clone(), hits: 0}
	end 'create'

	function run(mutates self) returns Count
		return self.b.clear()
	end 'run'

	function bumpHits(mutates self)
		hits = try hits + 1 otherwise panic("out of range")
	end 'bumpHits'
end 'Env'

function zeroHeld(mutates e Env) returns Count
	return zero(e.b)
end 'zeroHeld'

function bump(b Box) returns Count
	var e = Env.create(b)
	return zeroHeld(e)
end 'bump'

function main() returns ExitCode
	let a = Box.create(2)
	let r = bump(a)
	print("{a.n}{r}\n")
	return 0
end 'main'
```
```stdout
20
```
```exitcode
0
```

<!-- test: write-through-a-holder.a-parameter-stored-in-a-tuple-is-kept-as-a-copy-written-by-a-callee -->
A tuple holds what it was built from, so `bump` keeps a copy of its parameter in the tuple, and the callee that writes the tuple's first slot writes that copy.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'

	function clear(mutates self) returns Count
		n = 0
		return 0
	end 'clear'
end 'Box'

function zero(mutates b Box) returns Count
	b.n = 0
	return 0
end 'zero'

function zeroFirst(mutates t (Box, Count)) returns Count
	return zero(t.0)
end 'zeroFirst'

function bump(b Box) returns Count
	var t = (b.clone(), 1 as Count)
	return zeroFirst(t)
end 'bump'

function main() returns ExitCode
	let a = Box.create(2)
	let r = bump(a)
	print("{a.n}{r}\n")
	return 0
end 'main'
```
```stdout
20
```
```exitcode
0
```

<!-- test: write-through-a-holder.a-parameter-held-by-a-record-another-function-returned-is-kept-as-a-copy-and-written -->
The holder comes back from a factory function that keeps a copy of its parameter, and `bump` writes the holder's record: the `let` handed to `bump` is untouched.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'

	function clear(mutates self) returns Count
		n = 0
		return 0
	end 'clear'
end 'Box'

function zero(mutates b Box) returns Count
	b.n = 0
	return 0
end 'zero'

type Env
	export var b as Box
	export var hits as Count

	static function create(b Box) returns Self
		return Self{b: b.clone(), hits: 0}
	end 'create'

	function run(mutates self) returns Count
		return self.b.clear()
	end 'run'

	function bumpHits(mutates self)
		hits = try hits + 1 otherwise panic("out of range")
	end 'bumpHits'
end 'Env'

function make(b Box) returns Env
	return Env.create(b)
end 'make'

function bump(b Box) returns Count
	var e = make(b)
	return zero(e.b)
end 'bump'

function main() returns ExitCode
	let a = Box.create(2)
	let r = bump(a)
	print("{a.n}{r}\n")
	return 0
end 'main'
```
```stdout
20
```
```exitcode
0
```

<!-- test: write-through-a-holder.a-parameter-attached-to-a-holder-by-a-method-is-kept-as-a-copy-and-written -->
A method that stores a copy of its argument into the holder's field keeps it as a constructor does, so the write through the holder reaches the copy and not the parameter.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'

	function clear(mutates self) returns Count
		n = 0
		return 0
	end 'clear'
end 'Box'

type Slot
	export var held as Box

	static function create() returns Self
		return Self{held: Box.create(0)}
	end 'create'

	function attach(mutates self, b Box)
		held = b.clone()
	end 'attach'

	function run(mutates self) returns Count
		return self.held.clear()
	end 'run'
end 'Slot'

function bump(b Box) returns Count
	var s = Slot.create()
	s.attach(b)
	return s.run()
end 'bump'

function main() returns ExitCode
	let a = Box.create(2)
	let r = bump(a)
	print("{a.n}{r}\n")
	return 0
end 'main'
```
```stdout
20
```
```exitcode
0
```

<!-- test: write-through-a-holder.a-parameter-held-two-frames-down-is-kept-as-a-copy-and-written -->
The holder passes through an intermediate function; `bump` keeps a copy of its parameter in the holder, and the write two frames down reaches the copy.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'

	function clear(mutates self) returns Count
		n = 0
		return 0
	end 'clear'
end 'Box'

type Env
	export var b as Box
	export var hits as Count

	static function create(b Box) returns Self
		return Self{b: b.clone(), hits: 0}
	end 'create'

	function run(mutates self) returns Count
		return self.b.clear()
	end 'run'

	function bumpHits(mutates self)
		hits = try hits + 1 otherwise panic("out of range")
	end 'bumpHits'
end 'Env'

function relay(mutates e Env) returns Count
	return e.run()
end 'relay'

function bump(b Box) returns Count
	var e = Env.create(b)
	return relay(e)
end 'bump'

function main() returns ExitCode
	let a = Box.create(2)
	let r = bump(a)
	print("{a.n}{r}\n")
	return 0
end 'main'
```
```stdout
20
```
```exitcode
0
```

<!-- test: write-through-a-holder.a-local-let-stored-in-a-struct-is-kept-as-a-copy-written-by-the-holders-method -->
`Env.create` keeps a copy of its parameter in a `var` field, and `a` is read afterwards: the holder writes its own record and `a` still reads 2.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'

	function clear(mutates self) returns Count
		n = 0
		return 0
	end 'clear'
end 'Box'

type Env
	export var b as Box
	export var hits as Count

	static function create(b Box) returns Self
		return Self{b: b.clone(), hits: 0}
	end 'create'

	function run(mutates self) returns Count
		return self.b.clear()
	end 'run'

	function bumpHits(mutates self)
		hits = try hits + 1 otherwise panic("out of range")
	end 'bumpHits'
end 'Env'

function main() returns ExitCode
	let a = Box.create(2)
	var e = Env.create(a)
	let r = e.run()
	print("{a.n}{r}\n")
	return 0
end 'main'
```
```stdout
20
```
```exitcode
0
```

<!-- test: write-through-a-holder.a-local-let-stored-in-a-var-field-is-kept-as-a-copy-written-by-a-method-of-the-holder -->
The holder is a `var`, so it may be written, and `Env.create` keeps a copy of the `let`'s record in a `var` field: the method writes the copy and `a` still reads 2.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Env
	export var b as Box

	static function create(b Box) returns Self
		return Self{b: b.clone()}
	end 'create'

	function bump(mutates self)
		self.b.n = 5
	end 'bump'
end 'Env'

function main() returns ExitCode
	let a = Box.create(2)
	var e = Env.create(a)
	e.bump()
	print("{a.n}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: write-through-a-holder.a-let-kept-by-a-holder-is-read-after-its-method-writes-another-field -->
`Env.create` keeps a copy of the `let`'s record in a `var` field and `a` is read afterwards, whichever field the method writes.
```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Env
	export var b as Box
	export var c as Box

	static function create(b Box) returns Self
		return Self{b: b.clone(), c: Box.create(9)}
	end 'create'

	function bump(mutates self)
		self.c.n = 5
	end 'bump'
end 'Env'

function main() returns ExitCode
	let a = Box.create(2)
	var e = Env.create(a)
	e.bump()
	print("{a.n}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: write-through-a-holder.a-let-handed-to-a-parameter-kept-in-a-holder-is-read-after-the-holder-writes-only-its-own-field -->
`bump` keeps a copy of its parameter in a `var` field of the holder, and the holder's method writes only the holder's own counter: the `let` handed to `bump` and read afterwards is untouched.
```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'

	function clear(mutates self) returns Count
		n = 0
		return 0
	end 'clear'
end 'Box'

type Env
	export var b as Box
	export var hits as Count

	static function create(b Box) returns Self
		return Self{b: b.clone(), hits: 0}
	end 'create'

	function run(mutates self) returns Count
		return self.b.clear()
	end 'run'

	function bumpHits(mutates self)
		hits = try hits + 1 otherwise panic("out of range")
	end 'bumpHits'
end 'Env'

function bump(b Box) returns Count
	var e = Env.create(b)
	e.bumpHits()
	return e.hits
end 'bump'

function main() returns ExitCode
	let a = Box.create(2)
	let r = bump(a)
	print("{a.n}{r}\n")
	return 0
end 'main'
```
```stdout
21
```
```exitcode
0
```

<!-- test: write-through-a-holder.a-let-handed-to-a-parameter-kept-in-one-of-two-fields-of-the-same-type-is-accepted -->
`bump` keeps a copy of its parameter in the first field of the pair, and the method clears only the second: the `let` handed to `bump` and read afterwards is untouched.
```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'

	function clear(mutates self) returns Count
		n = 0
		return 0
	end 'clear'
end 'Box'

type Pair
	export var first as Box
	export var second as Box

	static function create(first Box, second Box) returns Self
		return Self{first: first.clone(), second: second.clone()}
	end 'create'

	function clearSecond(mutates self) returns Count
		return self.second.clear()
	end 'clearSecond'
end 'Pair'

function bump(b Box) returns Count
	let other = Box.create(5)
	var p = Pair.create(b, second: other)
	return p.clearSecond()
end 'bump'

function main() returns ExitCode
	let a = Box.create(2)
	let r = bump(a)
	print("{a.n}{r}\n")
	return 0
end 'main'
```
```stdout
20
```
```exitcode
0
```

<!-- test: write-through-a-holder.a-method-writing-its-own-field-on-a-let-parameter-is-accepted -->
Calling a self-writing method on a `mutates` parameter writes the record handed in: the caller's `var` reads 0 afterwards.
```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'

	function clear(mutates self) returns Count
		n = 0
		return 0
	end 'clear'
end 'Box'

function bump(mutates b Box) returns Count
	return b.clear()
end 'bump'

function main() returns ExitCode
	var a = Box.create(2)
	let r = bump(a)
	print("{a.n}{r}\n")
	return 0
end 'main'
```
```stdout
00
```
```exitcode
0
```

<!-- test: write-through-a-holder.a-read-only-method-on-a-holder-leaves-the-parameter-unwritten -->
Reading through the holder writes nothing: the holder keeps a copy of the parameter and `run` only reads it.
```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'

	function clear(mutates self) returns Count
		n = 0
		return 0
	end 'clear'
end 'Box'

type Env
	export let b as Box
	export var hits as Count

	static function create(b Box) returns Self
		return Self{b: b.clone(), hits: 0}
	end 'create'

	function run() returns Count
		return self.b.n
	end 'run'

	function bumpHits(mutates self)
		hits = try hits + 1 otherwise panic("out of range")
	end 'bumpHits'
end 'Env'

function bump(b Box) returns Count
	let e = Env.create(b)
	return e.run()
end 'bump'

function main() returns ExitCode
	let a = Box.create(2)
	let r = bump(a)
	print("{a.n}{r}\n")
	return 0
end 'main'
```
```stdout
22
```
```exitcode
0
```

<!-- test: write-through-a-holder.a-let-handed-to-a-parameter-pushed-after-the-holder-is-written-is-accepted -->
`stashAfterZero` writes a copy of the holder's first element and then pushes a copy of `b` into the holder's array, so the `let` handed to it and read afterwards is untouched, wherever the write sits.
```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Reg
	export var items as Boxes

	static function create() returns Self
		return Self{items: Boxes.create(0)}
	end 'create'
end 'Reg'

function zeroFirst(reg Reg)
	var w = (try reg.items.get(0) otherwise return).clone()
	w.n = 0
end 'zeroFirst'

function stashAfterZero(mutates reg Reg, b Box)
	zeroFirst(reg)
	reg.items.push(b.clone())
end 'stashAfterZero'

function main() returns ExitCode
	var reg = Reg.create()
	let a = Box.create(2)
	stashAfterZero(reg, b: a)
	print("{a.n}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: write-through-a-holder.a-let-handed-to-a-parameter-pushed-in-one-arm-is-accepted -->
`stashArms` either writes a copy of the holder's first element or pushes a copy of `b` into the holder's array, and the `let` handed to it is read afterwards.
```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Reg
	export var items as Boxes

	static function create() returns Self
		return Self{items: Boxes.create(0)}
	end 'create'
end 'Reg'

function zeroFirst(reg Reg)
	var w = (try reg.items.get(0) otherwise return).clone()
	w.n = 0
end 'zeroFirst'

function stashArms(mutates reg Reg, b Box, first bool)
	if first 'zeroes'
		zeroFirst(reg)
	end 'zeroes' else 'stores'
		reg.items.push(b.clone())
	end 'stores'
end 'stashArms'

function main() returns ExitCode
	var reg = Reg.create()
	let a = Box.create(2)
	stashArms(reg, b: a, first: true)
	print("{a.n}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: write-through-a-holder.a-let-parked-in-a-holders-field-is-accepted-beside-a-record-the-callee-creates-and-stores -->
`add` pushes a copy of `made` and then returns it, and `parkAndGrow` keeps a copy of `b` in `reg.last`, so the write `growAndBump` makes to the record `add` returned does not reach the `let` handed in.
```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Reg
	export var items as Boxes
	export var last as Box

	static function create(seed Box) returns Self
		return Self{items: Boxes.create(0), last: seed.clone()}
	end 'create'

	function add(mutates self, n Count) returns Box
		let made = Box.create(n)
		items.push(made.clone())
		return made
	end 'add'
end 'Reg'

function growAndKeep(mutates reg Reg)
	let kept = reg.add(7)
	reg.last = kept
end 'growAndKeep'

function growAndBump(mutates reg Reg)
	var fresh = reg.add(1)
	fresh.n = 2
end 'growAndBump'

function parkAndGrow(mutates reg Reg, b Box)
	reg.last = b.clone()
	growAndBump(reg)
end 'parkAndGrow'

function main() returns ExitCode
	var reg = Reg.create(Box.create(0))
	growAndKeep(reg)
	let a = Box.create(5)
	parkAndGrow(reg, b: a)
	print("{a.n}\n")
	return 0
end 'main'
```
```stdout
5
```
```exitcode
0
```

<!-- test: write-through-a-holder.a-parameter-stored-in-a-holders-container-and-then-written-as-a-copy-by-the-same-function -->
`stashAndZero` pushes a copy of `b` into the container its holder parameter holds, then writes the first element of that container: the holder's record reads 0 and the `let` handed to it still reads 2.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Reg
	export var items as Boxes

	static function create() returns Self
		return Self{items: Boxes.create(0)}
	end 'create'
end 'Reg'

function zeroFirst(mutates reg Reg)
	var w = (try reg.items.get(0) otherwise return).clone()
	w.n = 0
	try reg.items.set(0, value: w) otherwise return
end 'zeroFirst'

function stashAndZero(mutates reg Reg, b Box)
	reg.items.push(b.clone())
	zeroFirst(reg)
end 'stashAndZero'

function main() returns ExitCode
	var reg = Reg.create()
	let a = Box.create(2)
	stashAndZero(reg, b: a)
	let kept = try reg.items.get(0) otherwise panic("kept")
	print("{a.n}{kept.n}\n")
	return 0
end 'main'
```
```stdout
20
```
```exitcode
0
```

<!-- test: write-through-a-holder.a-write-earlier-in-a-loop-body-reaches-the-copy-stored-on-the-trip-before -->
`stashLoop` pushes a copy of `b` into the holder's container on every trip and writes the first element before each push: the first copy is zeroed on the second trip, and the `let` handed to it still reads 2.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Reg
	export var items as Boxes

	static function create() returns Self
		return Self{items: Boxes.create(0)}
	end 'create'
end 'Reg'

function zeroFirst(mutates reg Reg)
	var w = (try reg.items.get(0) otherwise return).clone()
	w.n = 0
	try reg.items.set(0, value: w) otherwise return
end 'zeroFirst'

function stashLoop(mutates reg Reg, b Box, times Count)
	var left = times
	while left > 0 'each'
		zeroFirst(reg)
		reg.items.push(b.clone())
		left = left - 1
	end 'each'
end 'stashLoop'

function main() returns ExitCode
	var reg = Reg.create()
	let a = Box.create(2)
	stashLoop(reg, b: a, times: 3)
	let kept = try reg.items.get(0) otherwise panic("kept")
	print("{a.n}{kept.n}\n")
	return 0
end 'main'
```
```stdout
20
```
```exitcode
0
```
