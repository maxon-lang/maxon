---
feature: let-escape
keywords: [let, store, keep, write, container, holder, static let, consumes, clone, frozen, E3900, E3102, E2013, E3005]
category: semantics
---

# A Record A Callee Keeps Has One Owner

## Documentation

A value has one owner. Storing a record in a container or a field, returning it, or handing it to a parameter declared
`consumes` moves it, and the name that held it is not read afterwards (`E3102`). A plain parameter borrows what the
caller passed, so the callee cannot store, assign or return it whole (`E3900`): it takes the parameter `consumes`, or
stores `clone()`, a record of its own that no other name reaches. A write through the container or the field then changes
the record the holder owns, and no name outside it reads that write.

A `let` is a read-only place, and so is a `let` field, a `let` parameter, a payload a `match` binds, and the binding of
what `get` lends: writing through one is `E2013`. A parameter the callee writes is declared `mutates`, and a function
value's parameter that its body writes is declared `mutates` as well.

A `static let` or module `let` record is a constant laid out in the data. A `var` that binds it, a container or a field
that stores it, and a `consumes` argument take a copy, so a write to the copy leaves the constant as it was. Frozen data
is a type of its own, `frozen with T`: it is not accepted where a plain record is held (`E3005`), and `thaw` gives an
owned copy.

## Tests

<!-- test: let-escape.a-global-container-written-before-the-let-is-stored-is-accepted -->
`register` stores the `let` record into a module container and `clobber` writes the container's first element. Neither call hands the `let` to a parameter the callee writes, so the program is accepted.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function register(b Box, mutates registry Boxes)
	registry.push(b.clone())
end 'register'

function clobber(mutates registry Boxes)
	var w = (try registry.get(0) otherwise return).clone()
	w.n = 99
end 'clobber'

function main() returns ExitCode
	var registry = Boxes.create(0)
	let a = Box.create(2)
	register(a, registry: registry)
	clobber(registry)
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```

<!-- test: let-escape.a-let-kept-in-a-global-container-of-another-type-and-read-again-is-accepted -->
`register` keeps its parameter in a container and `a` is read after the call: the call is accepted, whatever type the later write reaches.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Tag
	export var t as Count

	static function create(t Count) returns Self
		return Self{t: t}
	end 'create'
end 'Tag'

typealias Tags = Array with Tag

function register(b Box, mutates registry Boxes)
	registry.push(b.clone())
end 'register'

function retag(mutates tags Tags)
	tags.push(Tag.create(1))
	var w = (tags.get(0)).clone()
	w.t = 9
end 'retag'

function main() returns ExitCode
	var registry = Boxes.create(0)
	var tags = Tags.create(0)
	let a = Box.create(2)
	register(a, registry: registry)
	retag(tags)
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

<!-- test: let-escape.a-let-kept-in-one-container-of-a-holder-and-read-again-is-accepted -->
`stashLeft` keeps its parameter in one container of the holder and `a` is read after the call: the call is accepted, whichever container is written later.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Pair
	export var left as Boxes
	export var right as Boxes

	static function create() returns Self
		return Self{left: Boxes.create(0), right: Boxes.create(0)}
	end 'create'
end 'Pair'

function stashLeft(mutates p Pair, b Box)
	p.left.push(b.clone())
end 'stashLeft'

function resetRight(mutates p Pair)
	p.right.clear()
end 'resetRight'

function main() returns ExitCode
	var p = Pair.create()
	let a = Box.create(2)
	stashLeft(p, b: a)
	resetRight(p)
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

<!-- test: let-escape.a-sibling-record-method-that-never-runs-after-the-store-is-accepted -->
The write by the sibling record's method happens before the store, so the `let` is accepted.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Cursor
	export var current as Box
	export var steps as Count

	static function create(b Box) returns Self
		return Self{current: b.clone(), steps: 0}
	end 'create'

	function attach(mutates self, b Box)
		current = b.clone()
	end 'attach'

	function wipe(mutates self)
		current.n = 0
	end 'wipe'
end 'Cursor'

function main() returns ExitCode
	var c = Cursor.create(Box.create(1))
	let a = Box.create(2)
	c.attach(a)
	c.wipe()
	return 0
end 'main'
```
```stdout
```
```exitcode
0
```

<!-- test: let-escape.a-record-pushed-then-returned-without-a-write-is-accepted -->
The record is stored in a container and never written afterwards.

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

function build() returns Reg
	var reg = Reg.create()
	let a = Box.create(2)
	reg.items.push(a)
	return reg
end 'build'

function main() returns ExitCode
	let r = build()
	print("{r.items.count()}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: let-escape.a-builder-that-writes-before-it-stores-is-accepted -->
The builder writes its own field of the record before the record is stored anywhere, so the `let` is accepted.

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

function zeroBox(mutates w Box)
	w.n = 0
end 'zeroBox'

function build() returns Reg
	var reg = Reg.create()
	var a = Box.create(2)
	zeroBox(a)
	reg.items.push(a)
	return reg
end 'build'

function main() returns ExitCode
	let r = build()
	print("{r.items.count()}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: let-escape.a-let-kept-in-a-var-field-of-a-record-with-sixty-five-fields-is-accepted -->
`WideHold.create` keeps `box` in a `var` field and `a` is read after the call: the call is accepted however wide the holder is.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Wide
	export var f0 as Count
	export var f1 as Count
	export var f2 as Count
	export var f3 as Count
	export var f4 as Count
	export var f5 as Count
	export var f6 as Count
	export var f7 as Count
	export var f8 as Count
	export var f9 as Count
	export var f10 as Count
	export var f11 as Count
	export var f12 as Count
	export var f13 as Count
	export var f14 as Count
	export var f15 as Count
	export var f16 as Count
	export var f17 as Count
	export var f18 as Count
	export var f19 as Count
	export var f20 as Count
	export var f21 as Count
	export var f22 as Count
	export var f23 as Count
	export var f24 as Count
	export var f25 as Count
	export var f26 as Count
	export var f27 as Count
	export var f28 as Count
	export var f29 as Count
	export var f30 as Count
	export var f31 as Count
	export var f32 as Count
	export var f33 as Count
	export var f34 as Count
	export var f35 as Count
	export var f36 as Count
	export var f37 as Count
	export var f38 as Count
	export var f39 as Count
	export var f40 as Count
	export var f41 as Count
	export var f42 as Count
	export var f43 as Count
	export var f44 as Count
	export var f45 as Count
	export var f46 as Count
	export var f47 as Count
	export var f48 as Count
	export var f49 as Count
	export var f50 as Count
	export var f51 as Count
	export var f52 as Count
	export var f53 as Count
	export var f54 as Count
	export var f55 as Count
	export var f56 as Count
	export var f57 as Count
	export var f58 as Count
	export var f59 as Count
	export var f60 as Count
	export var f61 as Count
	export var f62 as Count
	export var f63 as Count
	export var f64 as Count
	export var f65 as Count
	export var f66 as Count
	export var f67 as Count
	export var f68 as Count
	export var f69 as Count

	static function create() returns Self
		return Self{f0: 0, f1: 0, f2: 0, f3: 0, f4: 0, f5: 0, f6: 0, f7: 0, f8: 0, f9: 0, f10: 0, f11: 0, f12: 0, f13: 0, f14: 0, f15: 0, f16: 0, f17: 0, f18: 0, f19: 0, f20: 0, f21: 0, f22: 0, f23: 0, f24: 0, f25: 0, f26: 0, f27: 0, f28: 0, f29: 0, f30: 0, f31: 0, f32: 0, f33: 0, f34: 0, f35: 0, f36: 0, f37: 0, f38: 0, f39: 0, f40: 0, f41: 0, f42: 0, f43: 0, f44: 0, f45: 0, f46: 0, f47: 0, f48: 0, f49: 0, f50: 0, f51: 0, f52: 0, f53: 0, f54: 0, f55: 0, f56: 0, f57: 0, f58: 0, f59: 0, f60: 0, f61: 0, f62: 0, f63: 0, f64: 0, f65: 0, f66: 0, f67: 0, f68: 0, f69: 0}
	end 'create'
end 'Wide'

type WideHold
	export var wide as Wide
	export var box as Box

	static function create(wide Wide, box Box) returns Self
		return Self{wide: wide.clone(), box: box.clone()}
	end 'create'
end 'WideHold'

function main() returns ExitCode
	let w = Wide.create()
	let a = Box.create(2)
	var h = WideHold.create(w, box: a)
	h.wide.f69 = 3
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

<!-- test: let-escape.a-let-kept-by-a-callee-while-a-task-runs-and-read-again-is-accepted -->
`register` keeps its parameter in a container while a task runs and `a` is read afterwards: the call is accepted, whatever the task does.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function register(b Box, mutates registry Boxes)
	registry.push(b.clone())
end 'register'

function quiet() returns Count
	sleep(1)
	return 1
end 'quiet'

function main() returns ExitCode
	var registry = Boxes.create(0)
	let a = Box.create(2)
	let handle = async quiet()
	register(a, registry: registry)
	let r = await handle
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

<!-- test: let-escape.a-let-the-callee-pushes-and-returns-is-accepted-at-the-push-though-the-caller-reads-it-before-the-write -->
`add` pushes `made` and then returns it: the push is accepted, and the `let` that binds the result names the record the container holds.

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

	function add(mutates self, n Count) returns Box
		let made = Box.create(n)
		items.push(made.clone())
		return made
	end 'add'
end 'Reg'

function touch(reg Reg)
	var w = (try reg.items.get(0) otherwise return).clone()
	w.n = 1
end 'touch'

function main() returns ExitCode
	var reg = Reg.create()
	let b = reg.add(7)
	print("{b.n}\n")
	touch(reg)
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: let-escape.a-static-lets-record-pushed-into-a-container-is-written-without-changing-the-static-let -->
A `static let` record is a constant laid out in the data, and each use of it is a value of its own. `register` pushes one into the array it is given, `remove` takes that element out, and the write to it leaves `Box.shared` at 7.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count
	static let shared = Self{n: 7}

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function register(mutates registry Boxes)
	registry.push(Box.shared)
end 'register'

function main() returns ExitCode
	var registry = Boxes.create(0)
	register(registry)
	var w = try registry.remove(0) otherwise return 1
	w.n = 99
	print("{Box.shared.n} {w.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 99
```

<!-- test: let-escape.a-static-lets-record-handed-to-a-callee-that-keeps-it-is-written-without-changing-the-static-let -->
`stash` takes the record `consumes`, pushes a `clone()` of it into the array and stores the record itself in the holder's field. The writes to the pushed copy and to the field leave `Box.shared` at 7.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count
	static let shared = Self{n: 7}

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create(consumes box Box) returns Self
		return Self{box: box}
	end 'create'
end 'Holder'

function stash(consumes b Box, mutates registry Boxes, mutates holder Holder)
	registry.push(b.clone())
	holder.box = b
end 'stash'

function main() returns ExitCode
	var registry = Boxes.create(0)
	var holder = Holder.create(Box.create(0))
	stash(Box.shared, registry: registry, holder: holder)
	var w = try registry.remove(0) otherwise return 1
	w.n = 99
	holder.box.n = 55
	print("{Box.shared.n} {w.n} {holder.box.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 99 55
```

<!-- test: let-escape.error.a-plain-parameter-is-refused-by-a-field-of-a-record-literal -->
`Holder.create` stores its plain parameter `box`, which borrows what its caller passed, in a field of the record it builds, so the store is refused; take the parameter `consumes`, or store `box.clone()`.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create(box Box) returns Self
		return Self{box: box}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create(Box.create(7))
	h.box.n = 99
	print("{h.box.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:16:20: 'box' is borrowed, not owned, so it cannot be moved into field 'box'; use 'box.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-escape.error.a-write-through-a-binding-of-an-elements-lend-is-refused -->
`try local.get(0)` lends the element to read, so the `var` that binds it cannot be written through, whatever was pushed; take the element out with `remove`, or write it in place with `for mutates`.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var local = Boxes.create(0)
	local.push(Box.create(7))
	var w = try local.get(0) otherwise return 1
	w.n = 99
	print("{w.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:18:2: 'w' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = w.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-escape.a-static-lets-record-in-a-literal-and-a-field-is-written-without-changing-the-static-let -->
An array literal's element and a `var` holder's field each take a value of their own from the `static let`, and the writes to them leave `Box.shared` at 7.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count
	static let shared = Self{n: 7}

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create(consumes box Box) returns Self
		return Self{box: box}
	end 'create'
end 'Holder'

function remember(mutates registry Holder)
	registry.box = Box.shared
end 'remember'

function bump(mutates registry Holder)
	registry.box.n = 99
end 'bump'

function main() returns ExitCode
	var registry = Holder.create(Box.create(0))
	var lit = [Box.shared]
	var w = try lit.remove(0) otherwise return 1
	w.n = 11
	remember(registry)
	bump(registry)
	print("{Box.shared.n} {w.n} {registry.box.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 11 99
```

<!-- test: let-escape.error.a-write-through-a-binding-of-a-maps-value-lend-is-refused -->
`try m.get(1)` lends the value to read, so the `var` that binds it cannot be written through; a map holds its values for reading, and a value is replaced with `upsert`.

```maxon
typealias Count = int(0 to 1000)

typealias BoxMap = Map with (Count, Box)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var m = BoxMap.create()
	m.upsert(1, value: Box.create(7))
	var mv = try m.get(1) otherwise return 1
	mv.n = 22
	print("{mv.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:18:2: 'mv' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = mv.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-escape.a-captured-let-pushed-into-a-holder-is-accepted-though-nothing-writes-its-type -->
`install` pushes `b` into the holder's container and then captures it in a closure, and `main` binds the element it reads back to a `let`: all accepted.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

typealias Show = function() returns Count

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Reg
	export var items as Boxes
	export var show as Show

	static function create() returns Self
		return Self{items: Boxes.create(0), show: function() gives 0}
	end 'create'
end 'Reg'

function install(mutates reg Reg)
	let b = Box.create(1)
	reg.items.push(b.clone())
	reg.show = function() gives b.n
end 'install'

function main() returns ExitCode
	var reg = Reg.create()
	install(reg)
	let w = try reg.items.get(0) otherwise return 1
	let f = reg.show
	print("{f()} {w.n}\n")
	return 0
end 'main'
```
```stdout
1 1
```
```exitcode
0
```

<!-- test: let-escape.a-string-let-stored-as-a-clone-is-accepted -->
The field holds a clone of the string, so the append leaves the `let` as it was.

```maxon
typealias Count = int(0 to 1000)

type H
	export var s as String

	static function create(s String) returns Self
		return Self{s: s.clone()}
	end 'create'
end 'H'

function grow(mutates h H)
	h.s = "{h.s}x"
end 'grow'

function runtimeText(n Count) returns String
	return "{n}"
end 'runtimeText'

function main() returns ExitCode
	let s = "a{runtimeText(7)}"
	var h = H.create("")
	h.s = s.clone()
	grow(h)
	print("{s}\n")
	return 0
end 'main'
```
```stdout
a7
```
```exitcode
0
```

<!-- test: let-escape.a-let-kept-in-a-module-container-across-a-yield-and-read-again-is-accepted -->
`register` keeps its parameter in a container and `b` is read afterwards: the call is accepted, whatever type the spawned task writes.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

typealias OtherBoxes = Array with Other

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Other
	export var m as Count

	static function create(m Count) returns Self
		return Self{m: m}
	end 'create'
end 'Other'

function register(b Box, mutates registry Boxes)
	registry.push(b.clone())
end 'register'

function wipeFirst(mutates others OtherBoxes) returns Count
	var w = (try others.get(0) otherwise return 1).clone()
	w.m = 0
	return 0
end 'wipeFirst'

function main() returns ExitCode
	var others = OtherBoxes.create(0)
	var registry = Boxes.create(0)
	others.push(Other.create(1))
	let task = async wipeFirst(others)
	let b = Box.create(2)
	register(b, registry: registry)
	Scheduler.yield()
	print("{b.n}\n")
	let r = await task
	return try r as ExitCode otherwise panic("r is not an exit code")
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: let-escape.a-static-lets-record-a-call-hands-back-is-stored-as-a-clone -->
`pick` returns frozen data made from the `static let`'s record. `thaw(pick().clone())` is an owned record, so storing it and writing through the field leaves the `static let` as it was.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count
	static let shared = Self{n: 7}

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create(box Box) returns Self
		return Self{box: box.clone()}
	end 'create'
end 'Holder'

function pick() returns frozen with Box
	return freeze(Box.shared)
end 'pick'

function adopt(mutates h Holder)
	h.box = thaw(pick().clone())
end 'adopt'

function bump(mutates h Holder)
	h.box.n = 99
end 'bump'

function main() returns ExitCode
	var h = Holder.create(Box.create(0))
	adopt(h)
	bump(h)
	print("{Box.shared.n} {h.box.n}\n")
	return 0
end 'main'
```
```stdout
7 99
```
```exitcode
0
```

<!-- test: let-escape.a-let-bound-to-a-record-a-var-holder-hands-back-is-accepted-though-another-container-is-written -->
`first` hands back an element of the holder's container, and the `let` bound to it is accepted, whichever container is written later.

```maxon
typealias Count = int(0 to 1000)

typealias Names = Set with Count

typealias Seen = Map with (Count, Count)

typealias Layouts = Array with Layout

type Layout
	export var names as Names

	static function create() returns Self
		return Self{names: Names.create()}
	end 'create'
end 'Layout'

type Holder
	var items as Layouts
	var seen as Seen

	static function create() returns Holder
		return Holder{items: Layouts.create(0), seen: Seen.create()}
	end 'create'

	function add(mutates self, layout Layout)
		self.items.push(layout.clone())
	end 'add'

	function first() returns Layout
		return try self.items.get(0).clone() otherwise panic("empty")
	end 'first'

	function note(mutates self, id Count)
		self.seen.upsert(id, value: id)
	end 'note'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.create()
	holder.add(Layout.create())
	let layout = holder.first()
	holder.note(7)
	print("{layout.names.count()}\n")
	return 0
end 'main'
```
```stdout
0
```
```exitcode
0
```

<!-- test: let-escape.a-let-bound-to-a-record-a-var-holder-hands-back-is-accepted-though-another-set-of-its-type-is-written -->
The same with a second `Set` of the very same type beside the records: the `let` of what `first` hands back from a `var` holder is accepted.

```maxon
typealias Count = int(0 to 1000)

typealias Names = Set with Count

typealias Seen = Set with Count

typealias Layouts = Array with Layout

type Layout
	export var names as Names

	static function create() returns Self
		return Self{names: Names.create()}
	end 'create'
end 'Layout'

type Holder
	var items as Layouts
	var seen as Seen

	static function create() returns Holder
		return Holder{items: Layouts.create(0), seen: Seen.create()}
	end 'create'

	function add(mutates self, layout Layout)
		self.items.push(layout.clone())
	end 'add'

	function first() returns Layout
		return try self.items.get(0).clone() otherwise panic("empty")
	end 'first'

	function note(mutates self, id Count)
		self.seen.insert(id)
	end 'note'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.create()
	holder.add(Layout.create())
	let layout = holder.first()
	holder.note(7)
	print("{layout.names.count()}\n")
	return 0
end 'main'
```
```stdout
0
```
```exitcode
0
```

<!-- test: let-escape.a-let-pushed-into-a-module-holder-and-read-again-is-accepted -->
The `let` record is pushed into a container of the holder and read afterwards: the push is accepted, whichever field of the holder is written later.

```maxon
typealias Count = int(0 to 1000)

typealias Names = Set with Count

typealias Seen = Set with Count

typealias Layouts = Array with Layout

type Layout
	export var names as Names

	static function create() returns Self
		return Self{names: Names.create()}
	end 'create'
end 'Layout'

type Holder
	export var items as Layouts
	export var seen as Seen

	static function create() returns Holder
		return Holder{items: Layouts.create(0), seen: Seen.create()}
	end 'create'
end 'Holder'

function note(mutates holder Holder, id Count)
	holder.seen.insert(id)
end 'note'

function main() returns ExitCode
	var holder = Holder.create()
	let layout = Layout.create()
	holder.items.push(layout.clone())
	note(holder, id: 7)
	print("{layout.names.count()}\n")
	return 0
end 'main'
```
```stdout
0
```
```exitcode
0
```

<!-- test: let-escape.a-getter-that-hands-back-a-clone-of-what-the-factory-minted-is-accepted -->
`grab` returns a clone of the record the holder keeps, so the `let` names a record of its own and the write in `grow` cannot reach it.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'
end 'Box'

type Holder
	var box as Box

	static function create() returns Holder
		return Holder{box: Box.create()}
	end 'create'

	function grab() returns Box
		return self.box.clone()
	end 'grab'

	function grow(mutates self)
		self.box.n = 5
	end 'grow'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.create()
	let box = holder.grab()
	holder.grow()
	print("{box.n}\n")
	return 0
end 'main'
```
```stdout
0
```
```exitcode
0
```

<!-- test: let-escape.a-getter-that-hands-back-a-clone-of-a-set-the-factory-minted-is-accepted -->
The same for a `Set`: the clone the getter returns is not the set the holder inserts into.

```maxon
typealias Count = int(0 to 1000)

typealias Names = Set with Count

type Holder
	var names as Names

	static function create() returns Holder
		return Holder{names: Names.create()}
	end 'create'

	function grab() returns Names
		return self.names.clone()
	end 'grab'

	function grow(mutates self, id Count)
		self.names.insert(id)
	end 'grow'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.create()
	let names = holder.grab()
	holder.grow(7)
	print("{names.count()}\n")
	return 0
end 'main'
```
```stdout
0
```
```exitcode
0
```

<!-- test: let-escape.a-let-bound-to-a-field-a-getter-hands-back-from-a-var-holder-is-accepted -->
`grab` hands back the holder's own field, and the `let` bound to it is accepted, whichever field `grow` writes.

```maxon
typealias Count = int(0 to 1000)

typealias Names = Array with Count

type Holder
	var names as Names
	var other as Names

	static function create() returns Holder
		return Holder{names: Names.create(0), other: Names.create(0)}
	end 'create'

	function grab() returns Names
		return self.names.clone()
	end 'grab'

	function grow(mutates self)
		self.other.push(5)
	end 'grow'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.create()
	let names = holder.grab()
	holder.grow()
	print("{names.count()}\n")
	return 0
end 'main'
```
```stdout
0
```
```exitcode
0
```

<!-- test: let-escape.a-let-kept-by-a-holders-method-and-read-again-is-accepted -->
`Holder.add` keeps its parameter in the holder's container and `layout` is read afterwards: the call is accepted, whatever `touch` writes.

```maxon
typealias Count = int(0 to 1000)

typealias Names = Set with Count

typealias Layouts = Array with Layout

type Layout
	export var names as Names

	static function create() returns Self
		return Self{names: Names.create()}
	end 'create'
end 'Layout'

type Holder
	var items as Layouts
	var extra as Layout

	static function create(extra Layout) returns Holder
		return Holder{items: Layouts.create(0), extra: extra.clone()}
	end 'create'

	function add(mutates self, layout Layout)
		self.items.push(layout.clone())
	end 'add'

	function touch(mutates self, id Count)
		self.extra.names.insert(id)
	end 'touch'
end 'Holder'

function main() returns ExitCode
	let layout = Layout.create()
	let other = Layout.create()
	var holder = Holder.create(other)
	holder.add(layout)
	holder.touch(7)
	print("{layout.names.count()}\n")
	return 0
end 'main'
```
```stdout
0
```
```exitcode
0
```

<!-- test: let-escape.a-let-handed-to-a-factory-that-stores-a-clone-is-accepted -->
The same factory storing `first.clone()`: the holder owns a record of its own, so the write through it cannot reach the `let` record.

```maxon
typealias Count = int(0 to 1000)

typealias Names = Set with Count

type Layout
	export var names as Names

	static function create() returns Self
		return Self{names: Names.create()}
	end 'create'
end 'Layout'

type Holder
	var first as Layout

	static function create(first Layout) returns Holder
		return Holder{first: first.clone()}
	end 'create'

	function touch(mutates self, id Count)
		self.first.names.insert(id)
	end 'touch'
end 'Holder'

function main() returns ExitCode
	let layout = Layout.create()
	var holder = Holder.create(layout)
	holder.touch(7)
	print("{layout.names.count()}\n")
	return 0
end 'main'
```
```stdout
0
```
```exitcode
0
```

<!-- test: let-escape.a-let-kept-two-factories-down-and-read-again-is-accepted -->
`Holder.create` hands `layout` to `Inner.create`, which keeps it in a `var` field, and `layout` is read afterwards: the call is accepted, whichever record `touch` writes.

```maxon
typealias Count = int(0 to 1000)

typealias Names = Set with Count

type Layout
	export var names as Names

	static function create() returns Self
		return Self{names: Names.create()}
	end 'create'
end 'Layout'

type Inner
	export var layout as Layout
	export var spare as Layout

	static function create(layout Layout, spare Layout) returns Inner
		return Inner{layout: layout.clone(), spare: spare.clone()}
	end 'create'
end 'Inner'

type Holder
	export var inner as Inner

	static function create(layout Layout, spare Layout) returns Holder
		return Holder{inner: Inner.create(layout, spare: spare)}
	end 'create'

	function touch(mutates self, id Count)
		self.inner.spare.names.insert(id)
	end 'touch'
end 'Holder'

function main() returns ExitCode
	let layout = Layout.create()
	let spare = Layout.create()
	var holder = Holder.create(layout, spare: spare)
	holder.touch(7)
	print("{layout.names.count()}\n")
	return 0
end 'main'
```
```stdout
0
```
```exitcode
0
```

<!-- test: let-escape.a-let-kept-after-the-write-into-a-holder-an-earlier-call-escaped-is-accepted -->
`attach` keeps its `args` in an edge it pushes into the block, and `carried` is read afterwards: the call is accepted, before or after any write.

```maxon
typealias Count = int(0 to 1000)

typealias Args = Array with Count

typealias Edges = Array with Edge

typealias Blocks = Array with Block

type Edge
	export var args as Args

	static function create(args Args) returns Self
		return Self{args: args.clone()}
	end 'create'
end 'Edge'

type Block
	export var edges as Edges

	static function create() returns Self
		return Self{edges: Edges.create(0)}
	end 'create'
end 'Block'

type Book
	export var blocks as Blocks

	static function create() returns Self
		return Self{blocks: Blocks.create(0)}
	end 'create'
end 'Book'

type Routed
	export var args as Args

	static function create() returns Self
		return Self{args: Args.create(0)}
	end 'create'
end 'Routed'

type World
	export var book as Book
	export var routed as Routed

	static function create() returns Self
		return Self{book: Book.create(), routed: Routed.create()}
	end 'create'

	function open(mutates self) returns Block
		let block = Block.create()
		self.book.blocks.push(block.clone())
		return block
	end 'open'

	function scribble(mutates self)
		self.routed.args.push(1)
	end 'scribble'
end 'World'

function attach(mutates block Block, args Args)
	block.edges.push(Edge.create(args))
end 'attach'

function wire(world World, mutates block Block)
	attach(block, args: world.routed.args)
end 'wire'

function run(mutates world World) returns Count
	let carried = Args.create(0)
	var block = world.open()
	world.scribble()
	attach(block, args: carried)
	return try carried.count() as Count otherwise panic("out of range")
end 'run'

function main() returns ExitCode
	var world = World.create()
	var other = world.open()
	wire(world, block: other)
	print("{run(world)}\n")
	return 0
end 'main'
```
```stdout
0
```
```exitcode
0
```

<!-- test: let-escape.a-let-minted-in-the-loop-kept-by-a-callee-and-read-again-is-accepted -->
`register` keeps its parameter in a container and `r` is read after the call: the call is accepted on every trip.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function register(b Box, mutates registry Boxes)
	registry.push(b.clone())
end 'register'

function clobber(mutates registry Boxes)
	var w = (try registry.get(0) otherwise return).clone()
	w.n = 99
end 'clobber'

function main() returns ExitCode
	var registry = Boxes.create(0)
	var i = 0 as Count
	while i < 2 'trips'
		let r = Box.create(2)
		clobber(registry)
		register(r, registry: registry)
		print("{r.n}\n")
		i = i + 1
	end 'trips'
	return 0
end 'main'
```
```stdout
2
2
```
```exitcode
0
```

<!-- test: let-escape.a-callee-writing-a-let-through-its-holders-own-method-is-accepted -->
`stash` keeps `a` in the container and `a` is read afterwards, and `bumpIt` writes the `let` it is handed through a method called on it: both calls are accepted.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'

	function bump(mutates self)
		n = try n + 1 otherwise panic("out of range")
	end 'bump'
end 'Box'

type Reg
	export var items as Boxes

	static function create() returns Self
		return Self{items: Boxes.create(0)}
	end 'create'
end 'Reg'

function stash(mutates reg Reg, b Box)
	reg.items.push(b.clone())
end 'stash'

function bumpIt(reg Reg, mutates b Box)
	if reg.items.count() > 100 'tooMany'
		return
	end 'tooMany'
	b.bump()
end 'bumpIt'

function main() returns ExitCode
	var reg = Reg.create()
	var a = Box.create(2)
	stash(reg, b: a)
	bumpIt(reg, b: a)
	print("{a.n}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: let-escape.a-let-stored-into-a-var-field-and-returned-is-accepted-though-only-another-map-is-written -->
`sigsOf` stores `made` into `world.memo` and then returns it: the store is accepted, whatever `fill` writes.

```maxon
typealias Count = int(0 to 1000)

typealias Names = Map with (String, Count)

type Sigs
	export var names as Names

	static function create() returns Self
		return Self{names: Names.create()}
	end 'create'
end 'Sigs'

type Memo
	export var sigs as Sigs

	static function create() returns Self
		return Self{sigs: Sigs.create()}
	end 'create'
end 'Memo'

type Cache
	export var names as Names

	static function create() returns Self
		return Self{names: Names.create()}
	end 'create'
end 'Cache'

type World
	export var memo as Memo
	export var cache as Cache

	static function create() returns Self
		return Self{memo: Memo.create(), cache: Cache.create()}
	end 'create'
end 'World'

function sigsOf(mutates world World) returns Sigs
	let made = Sigs.create()
	world.memo.sigs = made.clone()
	return made
end 'sigsOf'

function fill(mutates world World)
	world.cache.names.upsert("k", value: 1)
end 'fill'

function main() returns ExitCode
	var world = World.create()
	let sigs = sigsOf(world)
	fill(world)
	print("{sigs.names.count()}\n")
	return 0
end 'main'
```
```stdout
0
```
```exitcode
0
```

<!-- test: let-escape.a-let-stored-into-a-var-field-and-returned-is-accepted-though-only-a-long-chain-is-written -->
The same store of `made` before it is returned, with the written set five records down a chain: the store is accepted.

```maxon
typealias Count = int(0 to 1000)

typealias Flags = Set with Count

type Sigs
	export var flags as Flags

	static function create() returns Self
		return Self{flags: Flags.create()}
	end 'create'
end 'Sigs'

type Memo
	export var sigs as Sigs

	static function create() returns Self
		return Self{sigs: Sigs.create()}
	end 'create'
end 'Memo'

type Leaf
	export var members as Flags

	static function create() returns Self
		return Self{members: Flags.create()}
	end 'create'
end 'Leaf'

type Level4
	export var leaf as Leaf

	static function create() returns Self
		return Self{leaf: Leaf.create()}
	end 'create'
end 'Level4'

type Level3
	export var next as Level4

	static function create() returns Self
		return Self{next: Level4.create()}
	end 'create'
end 'Level3'

type Level2
	export var next as Level3

	static function create() returns Self
		return Self{next: Level3.create()}
	end 'create'
end 'Level2'

type Level1
	export var next as Level2

	static function create() returns Self
		return Self{next: Level2.create()}
	end 'create'
end 'Level1'

type World
	export var memo as Memo
	export var deep as Level1

	static function create() returns Self
		return Self{memo: Memo.create(), deep: Level1.create()}
	end 'create'
end 'World'

function sigsOf(mutates world World) returns Sigs
	let made = Sigs.create()
	world.memo.sigs = made.clone()
	return made
end 'sigsOf'

function mark(mutates world World)
	world.deep.next.next.next.leaf.members.insert(3)
end 'mark'

function main() returns ExitCode
	var world = World.create()
	let sigs = sigsOf(world)
	mark(world)
	print("{sigs.flags.count()}\n")
	return 0
end 'main'
```
```stdout
0
```
```exitcode
0
```

<!-- test: let-escape.a-let-bound-to-a-record-the-callee-also-stored-in-the-world-is-accepted-though-it-holds-copies -->
`sigsOf` stores the `var` it returns into `world.memo`, and the `let` that binds the record it hands back is accepted, whatever the record holds.

```maxon
typealias Count = int(0 to 1000)

typealias Layouts = Array with Layout

typealias Decls = Array with Decl

type Detail
	export var size as Count

	static function create() returns Self
		return Self{size: 0}
	end 'create'
end 'Detail'

type Layout
	export var detail as Detail

	static function create() returns Self
		return Self{detail: Detail.create()}
	end 'create'
end 'Layout'

type Decl
	export var layout as Layout

	static function create(layout Layout) returns Self
		return Self{layout: layout.clone()}
	end 'create'
end 'Decl'

type Artifact
	export var layouts as Layouts

	static function create() returns Self
		var made = Layouts.create(0)
		made.push(Layout.create())
		return Self{layouts: made}
	end 'create'
end 'Artifact'

type Sigs
	export var decls as Decls

	static function create() returns Self
		return Self{decls: Decls.create(0)}
	end 'create'
end 'Sigs'

type Memo
	export var sigs as Sigs

	static function create() returns Self
		return Self{sigs: Sigs.create()}
	end 'create'
end 'Memo'

type World
	export var memo as Memo
	export var artifact as Artifact

	static function create() returns Self
		return Self{memo: Memo.create(), artifact: Artifact.create()}
	end 'create'
end 'World'

function sigsOf(mutates world World) returns Sigs
	var made = Sigs.create()
	for layout in world.artifact.layouts 'each'
		var copy = Layout.create()
		copy.detail.size = layout.detail.size
		made.decls.push(Decl.create(copy))
	end 'each'
	world.memo.sigs = made.clone()
	return made
end 'sigsOf'

function measure(world World)
	var layout = (try world.artifact.layouts.get(0) otherwise return).clone()
	layout.detail.size = 8
end 'measure'

function main() returns ExitCode
	var world = World.create()
	let sigs = sigsOf(world)
	measure(world)
	print("{sigs.decls.count()}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: let-escape.a-call-writing-two-lets-passed-directly-writes-both -->
`bump` writes the records of both of its parameters, and the call passes two `let` records: both are written.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function bump(mutates a Box, mutates b Box)
	a.n = 1
	b.n = 2
end 'bump'

function main() returns ExitCode
	var a = Box.create(0)
	var b = Box.create(0)
	bump(a, b: b)
	print("{a.n} {b.n}\n")
	return 0
end 'main'
```
```stdout
1 2
```
```exitcode
0
```

<!-- test: let-escape.a-let-held-by-a-local-holder-that-holds-copies-of-the-worlds-layouts-is-accepted -->
The same program with `made` holding copies of the layouts, so `measure` writes only records `made` does not hold.

```maxon
typealias Count = int(0 to 1000)

typealias Layouts = Array with Layout

typealias Decls = Array with Decl

type Detail
	export var size as Count

	static function create() returns Self
		return Self{size: 0}
	end 'create'
end 'Detail'

type Layout
	export var detail as Detail

	static function create() returns Self
		return Self{detail: Detail.create()}
	end 'create'
end 'Layout'

type Decl
	export var layout as Layout

	static function create(layout Layout) returns Self
		return Self{layout: layout.clone()}
	end 'create'
end 'Decl'

type Artifact
	export var layouts as Layouts

	static function create() returns Self
		var made = Layouts.create(0)
		made.push(Layout.create())
		return Self{layouts: made}
	end 'create'
end 'Artifact'

type Sigs
	export var decls as Decls

	static function create() returns Self
		return Self{decls: Decls.create(0)}
	end 'create'
end 'Sigs'

type Memo
	export var sigs as Sigs

	static function create() returns Self
		return Self{sigs: Sigs.create()}
	end 'create'
end 'Memo'

type World
	export var memo as Memo
	export var artifact as Artifact

	static function create() returns Self
		return Self{memo: Memo.create(), artifact: Artifact.create()}
	end 'create'
end 'World'

function measure(world World)
	var layout = (try world.artifact.layouts.get(0) otherwise return).clone()
	layout.detail.size = 8
end 'measure'

function main() returns ExitCode
	var world = World.create()
	var made = Sigs.create()
	for layout in world.artifact.layouts 'each'
		var copy = Layout.create()
		copy.detail.size = layout.detail.size
		made.decls.push(Decl.create(copy))
	end 'each'
	world.memo.sigs = made.clone()
	measure(world)
	print("{made.decls.count()}\n")
	return 0
end 'main'
```

```stdout
1
```
```exitcode
0
```

<!-- test: let-escape.error.a-plain-parameter-is-refused-by-a-push-into-a-container -->
`register` pushes its plain parameter `b`, which borrows what its caller passed, into the array, so the push is refused; take `b` `consumes`, or push `b.clone()`.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function register(b Box, mutates registry Boxes)
	registry.push(b)
end 'register'

function main() returns ExitCode
	var registry = Boxes.create(0)
	let a = Box.create(2)
	register(a, registry: registry)
	print("{registry.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:15:16: 'b' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'b.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-escape.error.a-function-value-writing-its-parameter-is-refused-until-the-parameter-mutates -->
The function value hands its parameter `r` to `noteIn`, which writes it, but a function parameter is a read-only borrow unless it is declared `mutates`, so the call is refused.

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

typealias Taker = function(Reg, Count) returns Count

function noteIn(mutates reg Reg, n Count) returns Count
	reg.items.push(Box.create(n))
	return 1
end 'noteIn'

function give(take Taker, mutates reg Reg, n Count) returns Count
	return take(reg, n)
end 'give'

function main() returns ExitCode
	var reg = Reg.create()
	let seen = give(function(r Reg, n Count) gives noteIn(r, n: n), reg: reg, n: 2)
	print("{seen}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:35:56: 'r' cannot be changed because 'r' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: let-escape.error.a-record-stored-through-a-witness-method-is-written -->
`ListSink.take` writes its receiver by pushing the record into the sink's container, but the requirement `Sink.take` does not declare `mutable self`, so the conformer is refused.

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

type Outer
	export var inner as Reg

	static function create() returns Self
		return Self{inner: Reg.create()}
	end 'create'
end 'Outer'

type Top
	export var outer as Outer

	static function create() returns Self
		return Self{outer: Outer.create()}
	end 'create'
end 'Top'

function zeroBox(mutates w Box)
	w.n = 0
end 'zeroBox'

interface Sink
	function take(b Box)
end 'Sink'

type ListSink implements Sink
	export var items as Boxes

	static function create() returns Self
		return Self{items: Boxes.create(0)}
	end 'create'

	function take(b Box)
		items.push(b.clone())
	end 'take'

	function zeroFirst()
		var w = (try items.get(0) otherwise return).clone()
		w.n = 0
	end 'zeroFirst'
end 'ListSink'

function feed(s Sink, b Box)
	s.take(b)
end 'feed'

function main() returns ExitCode
	var sink = ListSink.create()
	let a = Box.create(2)
	feed(sink, b: a)
	sink.zeroFirst()
	print("{a.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3210: specs/let-escape/let-escape.error.a-record-stored-through-a-witness-method-is-written.maxon:53:11: 'ListSink.take' writes its receiver, but 'Sink.take' does not declare `mutates self`
```

<!-- test: let-escape.error.a-plain-parameter-is-refused-by-an-assignment-to-a-field -->
`attach` assigns its plain parameter `b`, which borrows what its caller passed, to the cursor's `current` field, so the assignment is refused; take `b` `consumes`, or assign `b.clone()`.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Cursor
	export var current as Box

	static function create(consumes b Box) returns Self
		return Self{current: b}
	end 'create'

	function attach(mutates self, b Box)
		current = b
	end 'attach'
end 'Cursor'

function main() returns ExitCode
	var c = Cursor.create(Box.create(1))
	let a = Box.create(2)
	c.attach(a)
	print("{c.current.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:20:13: 'b' is borrowed, not owned, so it cannot be moved into field 'current'; use 'b.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-escape.error.a-record-pushed-into-a-container-is-not-returned-afterwards -->
`add` pushes `made` into the container, which takes it, and then returns it, so the return reads a value that has moved; push `made.clone()`, or return the one that stays in the container with `items.get`.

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

	function add(mutates self, n Count) returns Box
		let made = Box.create(n)
		items.push(made)
		return made
	end 'add'
end 'Reg'

function main() returns ExitCode
	var reg = Reg.create()
	let b = reg.add(7)
	print("{b.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:24:10: use of moved value 'made': its ownership moved to parameter 'value'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-escape.error.a-record-stored-in-a-field-is-not-returned-afterwards -->
`open` stores `made` in the cursor's `current` field, which takes it, and then returns it, so the return reads a value that has moved.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Cursor
	export var current as Box

	static function create(consumes seed Box) returns Self
		return Self{current: seed}
	end 'create'

	function open(mutates self, n Count) returns Box
		let made = Box.create(n)
		current = made
		return made
	end 'open'
end 'Cursor'

function main() returns ExitCode
	var c = Cursor.create(Box.create(0))
	let b = c.open(5)
	print("{b.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:22:10: use of moved value 'made': its ownership moved to field 'current'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-escape.error.a-record-stored-in-a-map-is-not-read-afterwards -->
`upsert` takes the value it stores, so `a` is not read after it; store `a.clone()` to keep both.

```maxon
typealias Count = int(0 to 1000)

typealias BoxMap = Map with (Count, Box)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var m = BoxMap.create()
	let a = Box.create(2)
	m.upsert(1, value: a)
	print("{a.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:18:10: use of moved value 'a': its ownership moved to parameter 'value'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-escape.error.a-record-pushed-into-a-container-is-not-captured-afterwards -->
`install` pushes `b` into the container, which takes it, and then captures `b` in a closure, so the capture reads a value that has moved; push `b.clone()`.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

typealias Show = function() returns Count

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Reg
	export var items as Boxes
	export var show as Show

	static function create() returns Self
		return Self{items: Boxes.create(0), show: function() gives 0}
	end 'create'
end 'Reg'

function install(mutates reg Reg)
	let b = Box.create(1)
	reg.items.push(b)
	reg.show = function() gives b.n
end 'install'

function main() returns ExitCode
	var reg = Reg.create()
	install(reg)
	print("{reg.items.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:30: use of moved value 'b': its ownership moved to parameter 'value'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-escape.a-string-let-stored-in-a-field-is-a-value-the-append-does-not-reach -->
A `String` is a value type, so storing the `let` in a `var` field stores a value: the append extends the field's copy and the `let` still reads `a7`.

```maxon
typealias Count = int(0 to 1000)

type H
	export var s as String

	static function create(s String) returns Self
		return Self{s: s.clone()}
	end 'create'
end 'H'

function grow(mutates h H)
	h.s = "{h.s}x"
end 'grow'

function runtimeText(n Count) returns String
	return "{n}"
end 'runtimeText'

function main() returns ExitCode
	let s = "a{runtimeText(7)}"
	var h = H.create("")
	h.s = s.clone()
	grow(h)
	print("{s}\n")
	return 0
end 'main'
```
```stdout
a7
```
```exitcode
0
```

<!-- test: let-escape.error.a-frozen-result-is-refused-by-a-plain-field -->
`pick` returns frozen data, a type of its own, so storing the call's result in a field that holds a plain `Box` is refused; `thaw` gives an owned copy.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create(consumes box Box) returns Self
		return Self{box: box}
	end 'create'
end 'Holder'

function pick() returns frozen with Box
	return freeze(Box.create(7))
end 'pick'

function adopt(mutates h Holder)
	h.box = pick()
end 'adopt'

function main() returns ExitCode
	var h = Holder.create(Box.create(0))
	adopt(h)
	print("{h.box.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:25:4: cannot assign a value of type 'frozen with Box' to field 'box' of 'Holder', which holds 'Box'
```

<!-- test: let-escape.error.a-record-pushed-into-a-container-is-not-read-afterwards -->
`push` takes the record it stores, so `layout` is not read after it; push `layout.clone()` to keep both.

```maxon
typealias Count = int(0 to 1000)

typealias Names = Set with Count

typealias Layouts = Array with Layout

type Layout
	export var names as Names

	static function create() returns Self
		return Self{names: Names.create()}
	end 'create'
end 'Layout'

type Holder
	export var items as Layouts

	static function create() returns Holder
		return Holder{items: Layouts.create(0)}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.create()
	let layout = Layout.create()
	holder.items.push(layout)
	print("{layout.names.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:10: use of moved value 'layout': its ownership moved to parameter 'value'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-escape.error.a-field-of-a-plain-parameter-is-refused-by-an-assignment-to-a-field -->
`share` assigns the set that its plain parameter `source` holds to a field of `target`, so the assignment is refused; assign `source.names.clone()`.

```maxon
typealias Count = int(0 to 1000)

typealias Names = Set with Count

type Layout
	export var names as Names

	static function create() returns Self
		return Self{names: Names.create()}
	end 'create'
end 'Layout'

function share(source Layout, mutates target Layout)
	target.names = source.names
end 'share'

function main() returns ExitCode
	let layout = Layout.create()
	var other = Layout.create()
	share(layout, target: other)
	print("{other.names.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:15:24: 'source.names' is borrowed, not owned, so it cannot be moved into field 'names'; use 'source.names.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-escape.a-record-stored-before-the-write-into-a-holder-an-earlier-call-escaped-is-written -->
`attach` keeps its `args` in an edge it pushes into the block, and `carried` is read afterwards: the call is accepted.

```maxon
typealias Count = int(0 to 1000)

typealias Args = Array with Count

typealias Edges = Array with Edge

typealias Blocks = Array with Block

type Edge
	export var args as Args

	static function create(args Args) returns Self
		return Self{args: args.clone()}
	end 'create'
end 'Edge'

type Block
	export var edges as Edges

	static function create() returns Self
		return Self{edges: Edges.create(0)}
	end 'create'
end 'Block'

type Book
	export var blocks as Blocks

	static function create() returns Self
		return Self{blocks: Blocks.create(0)}
	end 'create'
end 'Book'

type Routed
	export var args as Args

	static function create() returns Self
		return Self{args: Args.create(0)}
	end 'create'
end 'Routed'

type World
	export var book as Book
	export var routed as Routed

	static function create() returns Self
		return Self{book: Book.create(), routed: Routed.create()}
	end 'create'

	function open(mutates self) returns Block
		let block = Block.create()
		self.book.blocks.push(block.clone())
		return block
	end 'open'

	function scribble(mutates self)
		self.routed.args.push(1)
	end 'scribble'
end 'World'

function attach(mutates block Block, args Args)
	block.edges.push(Edge.create(args))
end 'attach'

function wire(world World, mutates block Block)
	attach(block, args: world.routed.args)
end 'wire'

function run(mutates world World) returns Count
	let carried = Args.create(0)
	var block = world.open()
	attach(block, args: carried)
	world.scribble()
	return try carried.count() as Count otherwise panic("out of range")
end 'run'

function main() returns ExitCode
	var world = World.create()
	var other = world.open()
	wire(world, block: other)
	print("{run(world)}\n")
	return 0
end 'main'
```
```stdout
0
```
```exitcode
0
```

<!-- test: let-escape.a-write-to-a-record-another-holder-shares-with-the-let-is-accepted -->
`sigsOf` builds a record around layouts something else may write and stores it into `world`: the `let` that binds the record it hands back is accepted.

```maxon
typealias Count = int(0 to 1000)

typealias Layouts = Array with Layout

typealias Decls = Array with Decl

type Detail
	export var size as Count

	static function create() returns Self
		return Self{size: 0}
	end 'create'
end 'Detail'

type Layout
	export var detail as Detail

	static function create() returns Self
		return Self{detail: Detail.create()}
	end 'create'
end 'Layout'

type Decl
	export var layout as Layout

	static function create() returns Self
		return Self{layout: Layout.create()}
	end 'create'
end 'Decl'

type Artifact
	export var layouts as Layouts

	static function create() returns Self
		var made = Layouts.create(0)
		made.push(Layout.create())
		return Self{layouts: made}
	end 'create'
end 'Artifact'

type Sigs
	export var decls as Decls

	static function create() returns Self
		return Self{decls: Decls.create(0)}
	end 'create'
end 'Sigs'

type Memo
	export var sigs as Sigs

	static function create() returns Self
		return Self{sigs: Sigs.create()}
	end 'create'
end 'Memo'

type World
	export var memo as Memo
	export var artifact as Artifact

	static function create() returns Self
		return Self{memo: Memo.create(), artifact: Artifact.create()}
	end 'create'
end 'World'

function sigsOf(mutates world World) returns Sigs
	var made = Sigs.create()
	for layout in world.artifact.layouts 'each'
		var decl = Decl.create()
		decl.layout = layout.clone()
		made.decls.push(decl)
	end 'each'
	world.memo.sigs = made.clone()
	return made
end 'sigsOf'

function measure(world World)
	var layout = (try world.artifact.layouts.get(0) otherwise return).clone()
	layout.detail.size = 8
end 'measure'

function main() returns ExitCode
	var world = World.create()
	let sigs = sigsOf(world)
	measure(world)
	print("{sigs.decls.count()}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: let-escape.a-write-to-a-record-a-callee-built-into-the-let-from-its-argument-is-accepted -->
`sigsOf` builds a record around layouts something else may write and stores it into `world`: the `let` that binds the record it hands back is accepted.

```maxon
typealias Count = int(0 to 1000)

typealias Layouts = Array with Layout

typealias Decls = Array with Decl

type Detail
	export var size as Count

	static function create() returns Self
		return Self{size: 0}
	end 'create'
end 'Detail'

type Layout
	export var detail as Detail

	static function create() returns Self
		return Self{detail: Detail.create()}
	end 'create'
end 'Layout'

type Decl
	export var layout as Layout

	static function create(layout Layout) returns Self
		return Self{layout: layout.clone()}
	end 'create'
end 'Decl'

type Artifact
	export var layouts as Layouts

	static function create() returns Self
		var made = Layouts.create(0)
		made.push(Layout.create())
		return Self{layouts: made}
	end 'create'
end 'Artifact'

type Sigs
	export var decls as Decls

	static function create() returns Self
		return Self{decls: Decls.create(0)}
	end 'create'
end 'Sigs'

type Memo
	export var sigs as Sigs

	static function create() returns Self
		return Self{sigs: Sigs.create()}
	end 'create'
end 'Memo'

type World
	export var memo as Memo
	export var artifact as Artifact

	static function create() returns Self
		return Self{memo: Memo.create(), artifact: Artifact.create()}
	end 'create'
end 'World'

function sigsOf(mutates world World) returns Sigs
	var made = Sigs.create()
	for layout in world.artifact.layouts 'each'
		made.decls.push(Decl.create(layout))
	end 'each'
	world.memo.sigs = made.clone()
	return made
end 'sigsOf'

function measure(world World)
	var layout = (try world.artifact.layouts.get(0) otherwise return).clone()
	layout.detail.size = 8
end 'measure'

function main() returns ExitCode
	var world = World.create()
	let sigs = sigsOf(world)
	measure(world)
	print("{sigs.decls.count()}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: let-escape.a-write-through-a-path-longer-than-the-recorded-hops-reaches-a-record-the-let-holds -->
`sigsOf` builds a record around layouts reached through a long path and stores it into `world`: the `let` that binds the record it hands back is accepted.

```maxon
typealias Count = int(0 to 1000)

typealias Layouts = Array with Layout

typealias Decls = Array with Decl

type Detail
	export var size as Count

	static function create() returns Self
		return Self{size: 0}
	end 'create'
end 'Detail'

type Layout
	export var detail as Detail

	static function create() returns Self
		return Self{detail: Detail.create()}
	end 'create'
end 'Layout'

type Decl
	export var layout as Layout

	static function create(layout Layout) returns Self
		return Self{layout: layout.clone()}
	end 'create'
end 'Decl'

type Artifact
	export var layouts as Layouts

	static function create() returns Self
		var made = Layouts.create(0)
		made.push(Layout.create())
		return Self{layouts: made}
	end 'create'
end 'Artifact'

type L1
	export var next as Artifact

	static function create() returns Self
		return Self{next: Artifact.create()}
	end 'create'
end 'L1'

type L2
	export var next as L1

	static function create() returns Self
		return Self{next: L1.create()}
	end 'create'
end 'L2'

type L3
	export var next as L2

	static function create() returns Self
		return Self{next: L2.create()}
	end 'create'
end 'L3'

type L4
	export var next as L3

	static function create() returns Self
		return Self{next: L3.create()}
	end 'create'
end 'L4'

type L5
	export var next as L4

	static function create() returns Self
		return Self{next: L4.create()}
	end 'create'
end 'L5'

type L6
	export var next as L5

	static function create() returns Self
		return Self{next: L5.create()}
	end 'create'
end 'L6'

type Sigs
	export var decls as Decls

	static function create() returns Self
		return Self{decls: Decls.create(0)}
	end 'create'
end 'Sigs'

type Memo
	export var sigs as Sigs

	static function create() returns Self
		return Self{sigs: Sigs.create()}
	end 'create'
end 'Memo'

type World
	export var memo as Memo
	export var deep as L6

	static function create() returns Self
		return Self{memo: Memo.create(), deep: L6.create()}
	end 'create'
end 'World'

function sigsOf(mutates world World) returns Sigs
	var made = Sigs.create()
	for layout in world.deep.next.next.next.next.next.next.layouts 'each'
		made.decls.push(Decl.create(layout))
	end 'each'
	world.memo.sigs = made.clone()
	return made
end 'sigsOf'

function measure(world World)
	var layout = (try world.deep.next.next.next.next.next.next.layouts.get(0) otherwise return).clone()
	layout.detail.size = 8
end 'measure'

function main() returns ExitCode
	var world = World.create()
	let sigs = sigsOf(world)
	measure(world)
	print("{sigs.decls.count()}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: let-escape.a-write-through-a-global-reaches-a-record-the-let-holds-though-the-let-is-stored-in-a-local -->
`sigsOf` builds a record around layouts something else may write and stores it into `memo`: the `let` that binds the record it hands back is accepted.

```maxon
typealias Count = int(0 to 1000)

typealias Layouts = Array with Layout

typealias Decls = Array with Decl

type Detail
	export var size as Count

	static function create() returns Self
		return Self{size: 0}
	end 'create'
end 'Detail'

type Layout
	export var detail as Detail

	static function create() returns Self
		return Self{detail: Detail.create()}
	end 'create'
end 'Layout'

type Decl
	export var layout as Layout

	static function create(layout Layout) returns Self
		return Self{layout: layout.clone()}
	end 'create'
end 'Decl'

type Sigs
	export var decls as Decls

	static function create() returns Self
		return Self{decls: Decls.create(0)}
	end 'create'
end 'Sigs'

type Memo
	export var sigs as Sigs

	static function create() returns Self
		return Self{sigs: Sigs.create()}
	end 'create'
end 'Memo'

function sigsOf(mutates memo Memo, layouts Layouts) returns Sigs
	var made = Sigs.create()
	for layout in layouts 'each'
		made.decls.push(Decl.create(layout))
	end 'each'
	memo.sigs = made.clone()
	return made
end 'sigsOf'

function measure(mutates layouts Layouts)
	var layout = (try layouts.get(0) otherwise return).clone()
	layout.detail.size = 8
end 'measure'

function main() returns ExitCode
	var layouts = Layouts.create(0)
	layouts.push(Layout.create())
	var memo = Memo.create()
	let sigs = sigsOf(memo, layouts: layouts)
	measure(layouts)
	print("{sigs.decls.count()}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: let-escape.a-field-assigned-a-global-record-in-the-let-is-written-through-the-global-is-accepted -->
`sigsOf` assigns a layout into a field of a record it builds and stores that record into `memo`: the `let` that binds the record it hands back is accepted.

```maxon
typealias Count = int(0 to 1000)

typealias Layouts = Array with Layout

typealias Decls = Array with Decl

type Detail
	export var size as Count

	static function create() returns Self
		return Self{size: 0}
	end 'create'
end 'Detail'

type Layout
	export var detail as Detail

	static function create() returns Self
		return Self{detail: Detail.create()}
	end 'create'
end 'Layout'

type Decl
	export var layout as Layout

	static function create(layout Layout) returns Self
		return Self{layout: layout.clone()}
	end 'create'
end 'Decl'

type Sigs
	export var decls as Decls

	static function create() returns Self
		return Self{decls: Decls.create(0)}
	end 'create'
end 'Sigs'

type Memo
	export var sigs as Sigs

	static function create() returns Self
		return Self{sigs: Sigs.create()}
	end 'create'
end 'Memo'

function sigsOf(mutates memo Memo, layouts Layouts) returns Sigs
	var made = Sigs.create()
	for layout in layouts 'each'
		var decl = Decl.create(Layout.create())
		decl.layout = layout.clone()
		made.decls.push(decl)
	end 'each'
	memo.sigs = made.clone()
	return made
end 'sigsOf'

function measure(mutates layouts Layouts)
	var layout = (try layouts.get(0) otherwise return).clone()
	layout.detail.size = 8
end 'measure'

function main() returns ExitCode
	var layouts = Layouts.create(0)
	layouts.push(Layout.create())
	var memo = Memo.create()
	let sigs = sigsOf(memo, layouts: layouts)
	measure(layouts)
	print("{sigs.decls.count()}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: let-escape.a-let-held-by-a-local-holder-that-a-local-world-also-holds-is-written-through-the-world-after-both-are-stored -->
`made` is a `let`: pushing into its declarations writes through it, and storing it into the world while it is read afterwards is accepted too.

```maxon
typealias Count = int(0 to 1000)

typealias Layouts = Array with Layout

typealias Decls = Array with Decl

type Detail
	export var size as Count

	static function create() returns Self
		return Self{size: 0}
	end 'create'
end 'Detail'

type Layout
	export var detail as Detail

	static function create() returns Self
		return Self{detail: Detail.create()}
	end 'create'
end 'Layout'

type Decl
	export var layout as Layout

	static function create(layout Layout) returns Self
		return Self{layout: layout.clone()}
	end 'create'
end 'Decl'

type Artifact
	export var layouts as Layouts

	static function create() returns Self
		var made = Layouts.create(0)
		made.push(Layout.create())
		return Self{layouts: made}
	end 'create'
end 'Artifact'

type Sigs
	export var decls as Decls

	static function create() returns Self
		return Self{decls: Decls.create(0)}
	end 'create'
end 'Sigs'

type Memo
	export var sigs as Sigs

	static function create() returns Self
		return Self{sigs: Sigs.create()}
	end 'create'
end 'Memo'

type World
	export var memo as Memo
	export var artifact as Artifact

	static function create() returns Self
		return Self{memo: Memo.create(), artifact: Artifact.create()}
	end 'create'
end 'World'

function measure(world World)
	var layout = (try world.artifact.layouts.get(0) otherwise return).clone()
	layout.detail.size = 8
end 'measure'

function main() returns ExitCode
	var world = World.create()
	var made = Sigs.create()
	for layout in world.artifact.layouts 'each'
		made.decls.push(Decl.create(layout))
	end 'each'
	world.memo.sigs = made.clone()
	measure(world)
	print("{made.decls.count()}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: let-escape.an-interface-typed-let-is-written-through-a-deep-path-to-a-record-it-holds -->
`sigsOf` builds a record around layouts something else may write and stores it into `world` at an interface type: the `let` that binds it is accepted.

```maxon
typealias Count = int(0 to 1000)

typealias Layouts = Array with Layout

typealias Decls = Array with Decl

type Detail
	export var size as Count

	static function create() returns Self
		return Self{size: 0}
	end 'create'
end 'Detail'

type Layout
	export var detail as Detail

	static function create() returns Self
		return Self{detail: Detail.create()}
	end 'create'
end 'Layout'

type Decl
	export var layout as Layout

	static function create(layout Layout) returns Self
		return Self{layout: layout.clone()}
	end 'create'
end 'Decl'

type Artifact
	export var layouts as Layouts

	static function create() returns Self
		var made = Layouts.create(0)
		made.push(Layout.create())
		return Self{layouts: made}
	end 'create'
end 'Artifact'

interface Counted
	function count() returns Count
end 'Counted'

type Sigs implements Counted
	export var decls as Decls

	function count() returns Count
		return try self.decls.count() as Count otherwise panic("out of range")
	end 'count'

	static function create() returns Self
		return Self{decls: Decls.create(0)}
	end 'create'
end 'Sigs'

type Memo
	export var sigs as Counted

	static function create() returns Self
		return Self{sigs: Sigs.create()}
	end 'create'
end 'Memo'

type World
	export var memo as Memo
	export var artifact as Artifact

	static function create() returns Self
		return Self{memo: Memo.create(), artifact: Artifact.create()}
	end 'create'
end 'World'

function sigsOf(mutates world World) returns Counted
	var made = Sigs.create()
	for layout in world.artifact.layouts 'each'
		made.decls.push(Decl.create(layout))
	end 'each'
	world.memo.sigs = made.clone()
	return made
end 'sigsOf'

function measure(world World)
	var layout = (try world.artifact.layouts.get(0) otherwise return).clone()
	layout.detail.size = 8
end 'measure'

function main() returns ExitCode
	var world = World.create()
	let sigs = sigsOf(world)
	measure(world)
	print("{sigs.count()}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: let-escape.a-let-bound-to-an-element-moved-out-of-a-field-of-a-generic-type-is-accepted-for-an-integer -->
`pop` moves the element out of `self.items`, so the `let` holds a value nothing else holds and the later `push` cannot reach it. The generic body is accepted and returns the element.

```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to 1000)

type Stack uses T
	typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function push(mutates self, v T) where T implements Copyable
		self.items.push(v.clone())
	end 'push'

	function pop(mutates self) returns T
		let v = try self.items.pop() otherwise panic("empty")
		return v
	end 'pop'

	function popThenPush(mutates self, extra T) returns T where T implements Copyable
		let v = try self.items.pop() otherwise panic("empty")
		self.items.push(extra.clone())
		return v
	end 'popThenPush'
end 'Stack'

typealias CountStack = Stack with Count

function main() returns ExitCode
	var s = CountStack.create()
	s.push(7)
	s.push(9)
	let a = s.popThenPush(3)
	let b = s.pop()
	print("{a} {b}\n")
	return 0
end 'main'
```
```stdout
9 3
```
```exitcode
0
```

<!-- test: let-escape.a-let-bound-to-an-element-moved-out-of-a-field-of-a-generic-type-is-accepted-for-a-string -->
The same generic body instantiated with a `String`: the moved-out string is owned by the `let`, handed to the caller by `return`, and released exactly once, so the run exits 0 rather than 101.

```maxon
typealias ExitCode = int(0 to 125)

type Stack uses T
	typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function push(mutates self, v T) where T implements Copyable
		self.items.push(v.clone())
	end 'push'

	function pop(mutates self) returns T
		let v = try self.items.pop() otherwise panic("empty")
		return v
	end 'pop'

	function popThenPush(mutates self, extra T) returns T where T implements Copyable
		let v = try self.items.pop() otherwise panic("empty")
		self.items.push(extra.clone())
		return v
	end 'popThenPush'
end 'Stack'

typealias StringStack = Stack with String

function main() returns ExitCode
	var s = StringStack.create()
	s.push("first string long enough to force a heap allocation")
	s.push("second string long enough to force a heap allocation")
	let a = s.popThenPush("third string long enough to force a heap allocation")
	let b = s.pop()
	print("{a}\n{b}\n")
	return 0
end 'main'
```
```stdout
second string long enough to force a heap allocation
third string long enough to force a heap allocation
```
```exitcode
0
```

<!-- test: let-escape.a-let-bound-to-an-element-moved-out-of-a-field-of-a-generic-type-is-accepted-for-a-record -->
The same generic body instantiated with a record type, whose element is a heap record rather than a scalar or a string.

```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Stack uses T
	typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function push(mutates self, v T) where T implements Copyable
		self.items.push(v.clone())
	end 'push'

	function popThenPush(mutates self, extra T) returns T where T implements Copyable
		let v = try self.items.pop() otherwise panic("empty")
		self.items.push(extra.clone())
		return v
	end 'popThenPush'
end 'Stack'

typealias BoxStack = Stack with Box

function main() returns ExitCode
	var s = BoxStack.create()
	s.push(Box.create(7))
	let a = s.popThenPush(Box.create(9))
	print("{a.n}\n")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: let-escape.a-let-bound-to-an-element-moved-out-of-a-field-of-a-plain-type-is-accepted -->
The control with no type parameter: `pop` and `remove` on a record field, bound to a `let`, leave nothing in the field that the `let` could still reach, so the body is accepted.

```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

typealias Boxes = Array with Box

type Stack
	var items as Boxes

	static function create() returns Self
		return Self{items: Boxes.create(0)}
	end 'create'

	function push(mutates self, v Box)
		self.items.push(v.clone())
	end 'push'

	function popThenPush(mutates self, extra Box) returns Box
		let v = try self.items.pop() otherwise panic("empty")
		self.items.push(extra.clone())
		return v
	end 'popThenPush'

	function removeFirstOne(mutates self) returns Box
		let v = try self.items.remove(0) otherwise panic("empty")
		return v
	end 'removeFirstOne'
end 'Stack'

function main() returns ExitCode
	var s = Stack.create()
	s.push(Box.create(7))
	s.push(Box.create(8))
	let a = s.popThenPush(Box.create(9))
	let b = s.removeFirstOne()
	print("{a.n} {b.n}\n")
	return 0
end 'main'
```
```stdout
8 7
```
```exitcode
0
```

<!-- test: let-escape.a-let-bound-to-a-borrowed-element-of-a-field-of-a-generic-type-is-accepted -->
`last` borrows the element and leaves it in `self.items`, and `push` writes that storage while the `let` is read: the `let` is accepted and names the borrowed element.

```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to 1000)

type Stack uses T
	typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function push(mutates self, v T) where T implements Copyable
		self.items.push(v.clone())
	end 'push'

	function peekThenPush(mutates self, extra T) returns T where T implements Copyable
		let v = (try self.items.last() otherwise panic("empty")).clone()
		self.items.push(extra.clone())
		return v.clone()
	end 'peekThenPush'
end 'Stack'

typealias CountStack = Stack with Count

function main() returns ExitCode
	var s = CountStack.create()
	s.push(7)
	let a = s.peekThenPush(9)
	print("{a}\n")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: let-escape.a-let-bound-to-a-borrowed-element-of-a-field-of-a-plain-type-is-accepted -->
The control with no type parameter: a record borrowed by `last` and read after a `push` is accepted.

```maxon
typealias ExitCode = int(0 to 125)

typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

typealias Boxes = Array with Box

type Stack
	var items as Boxes

	static function create() returns Self
		return Self{items: Boxes.create(0)}
	end 'create'

	function push(mutates self, v Box)
		self.items.push(v.clone())
	end 'push'

	function peekThenPush(mutates self, extra Box) returns Box
		let v = (try self.items.last() otherwise panic("empty")).clone()
		self.items.push(extra.clone())
		return v.clone()
	end 'peekThenPush'
end 'Stack'

function main() returns ExitCode
	var s = Stack.create()
	s.push(Box.create(7))
	let a = s.peekThenPush(Box.create(9))
	print("{a.n}\n")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: let-escape.a-record-a-callback-stores-is-written-through-its-holder -->
The function value passed to `give` stores the record it is handed in the holder's array, and the record is moved there with the call. The write through the holder afterwards zeroes it, and the output is the record's `n` and the one record `give` stored.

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

typealias Taker = function(mutates Reg, consumes Box) returns Count

function noteIn(mutates reg Reg, consumes x Box) returns Count
	reg.items.push(x)
	return 1
end 'noteIn'

function give(take Taker, mutates reg Reg, consumes b Box) returns Count
	return take(reg, b)
end 'give'

function zeroFirst(mutates reg Reg)
	for mutates w in reg.items 'zero'
		w.n = 0
	end 'zero'
end 'zeroFirst'

function main() returns ExitCode
	var reg = Reg.create()
	let seen = give(function(mutates r Reg, consumes x Box) gives noteIn(r, x: x), reg: reg, b: Box.create(2))
	zeroFirst(reg)
	for b in reg.items 'show'
		print("{b.n}{seen}\n")
	end 'show'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
01
```

<!-- test: let-escape.a-static-lets-record-in-a-map-value-is-written-without-changing-the-static-let -->
A `static let` record filed under a map key is a copy of it, so the write to the clone taken out of the map leaves the `static let` at 7.

```maxon
typealias Count = int(0 to 1000)

typealias BoxMap = Map with (Count, Box)

type Box
	export var n as Count
	static let shared = Self{n: 7}

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var m = BoxMap.create()
	m.upsert(1, value: Box.shared)
	let got = try m.get(1) otherwise return 2
	var mv = got.clone()
	mv.n = 22
	print("{Box.shared.n} {mv.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 22
```

<!-- test: let-escape.a-record-cast-to-an-alias-of-its-instance-moves-it -->
`k` is `b` cast to an alias of its instance, and the cast moves the record: pushing `k` into the holder leaves `b` unusable, so the read of `b` after it is refused.

```maxon
typealias Count = int(0 to 1000)

type S0
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'S0'

type Box uses T
	export var item as T

	static function create(consumes v T) returns Self
		return Self{item: v}
	end 'create'
end 'Box'

typealias N0 = Box with S0

typealias ViaAlias = Box with N0

typealias Holder = Array with ViaAlias

function clobber(mutates holder Holder)
	for mutates w in holder 'each'
		w.item.item.n = 5
	end 'each'
end 'clobber'

function main() returns ExitCode
	var holder = Holder.create(0)
	let b = Box.create(Box.create(S0.create(1)))
	let k = b as ViaAlias
	holder.push(k)
	clobber(holder)
	print("{b.item.item.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/let-escape/let-escape.a-record-cast-to-an-alias-of-its-instance-moves-it.maxon:38:10: use of moved value 'b': its ownership moved to a cast; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-escape.error.a-static-lets-record-is-refused-by-a-factory-that-keeps-its-plain-parameter -->
`Holder.create` stores its plain parameter `box`, which borrows what its caller passed, in a field of the record it builds. The store is refused in the factory, whatever the caller hands it, `static let` record included.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count
	static let shared = Self{n: 7}

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create(box Box) returns Self
		return Self{box: box}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create(Box.shared)
	h.box.n = 99
	print("{h.box.n} {Box.shared.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:17:20: 'box' is borrowed, not owned, so it cannot be moved into field 'box'; use 'box.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-escape.error.a-static-lets-record-pushed-into-a-local-array-is-not-written-through-a-lend -->
The pushed record is the array's own copy of the `static let`'s record. `try local.get(0)` lends it to read, so the `var` that binds it cannot be written through.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count
	static let shared = Self{n: 7}

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var local = Boxes.create(0)
	local.push(Box.shared)
	var w = try local.get(0) otherwise return 1
	w.n = 99
	print("{w.n} {Box.shared.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:19:2: 'w' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = w.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-escape.error.a-static-lets-record-filed-in-a-map-is-not-written-through-a-lend -->
The map holds its own copy of the `static let`'s record. `try m.get(1)` lends it to read, so the `var` that binds it cannot be written through.

```maxon
typealias Count = int(0 to 1000)

typealias BoxMap = Map with (Count, Box)

type Box
	export var n as Count
	static let shared = Self{n: 7}

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var m = BoxMap.create()
	m.upsert(1, value: Box.shared)
	var mv = try m.get(1) otherwise return 1
	mv.n = 22
	print("{mv.n} {Box.shared.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:19:2: 'mv' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = mv.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-escape.error.a-frozen-copy-of-a-static-lets-record-is-refused-by-a-plain-field -->
`pick` returns a frozen copy of the `static let`'s record, which is a type of its own, so storing the call's result in a field that holds a plain `Box` is refused; `thaw` gives an owned copy.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count
	static let shared = Self{n: 7}

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create(consumes box Box) returns Self
		return Self{box: box}
	end 'create'
end 'Holder'

function pick() returns frozen with Box
	return freeze(Box.shared)
end 'pick'

function adopt(mutates h Holder)
	h.box = pick()
end 'adopt'

function main() returns ExitCode
	var h = Holder.create(Box.create(0))
	adopt(h)
	print("{h.box.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:26:4: cannot assign a value of type 'frozen with Box' to field 'box' of 'Holder', which holds 'Box'
```
