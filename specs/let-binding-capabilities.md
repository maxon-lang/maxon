---
feature: let-binding-capabilities
keywords: [let, immutable, capability, sole, lent, val, ref, store, keep, E3102]
category: semantics
---

# What a `let` May Bind, and Where Its Record May Be Stored

## Documentation

A `let` forbids reassigning its name and writing the value it holds. It binds a value of its own, which is:

- a fresh record no other name reaches (`let x = Box.create(1)`);
- a read-only value, such as a module `let`'s record;
- a part of a parameter, read (`let z = p.child`);
- a copy of state something else owns (`let b = self.box.clone()`).

State that another name owns, such as a field of `self`, an element of a container or a field of a lent record, is
not bound, stored or returned without the copy: moving it out of its place is `E3900`, and the fix is `.clone()`.

A `let` of a record local moves the local (`let x = b`), and reading `b` afterwards is `E3102`. A record stored where
something may write it, in a holder, a container or a `let` field, is taken by `consumes`, so the name that held it is
moved too and is not read again.

## Tests

<!-- test: let-binding-capabilities.error.a-let-of-a-field-of-self-is-a-move-and-is-refused -->
`bump` writes `self`, so `self.box` is state of the receiver, and a `let` of it would move it out of `self`: it is refused, E3900.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	var box as Box

	static function create() returns Self
		return Self{box: Box.create(1)}
	end 'create'

	function bump(mutates self) returns Count
		let b = self.box
		self.box.n = try self.box.n + 1 otherwise panic("out of range")
		return b.n
	end 'bump'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.create()
	print("{holder.bump()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:20:16: 'self.box' is borrowed, not owned, so it cannot be moved into variable 'b'; use 'self.box.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-binding-capabilities.error.a-let-of-an-element-of-a-var-array-borrows-it-and-cannot-write-it -->
`w` and `again` bind the element `boxes` holds, which each only borrows: a write through `again` is refused, E2013, and the fix is to change the array itself or copy the element into a var.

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
	var boxes = Boxes.create(0)
	boxes.push(Box.create(1))
	let w = try boxes.get(0) otherwise return 1
	let again = try boxes.get(0) otherwise return 2
	again.n = 5
	print("{w.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:19:2: 'again' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = again.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-binding-capabilities.error.a-getter-cannot-return-the-record-a-var-holder-stores -->
`grab` would hand back the record `holder` stores, which `self` only borrows: returning it is refused, E3900, and the fix is the copy, `self.box.clone()`.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	var box as Box

	static function create() returns Self
		return Self{box: Box.create(1)}
	end 'create'

	function grab() returns Box
		return self.box
	end 'grab'

	function grow(mutates self)
		self.box.n = 5
	end 'grow'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.create()
	let b = holder.grab()
	holder.grow()
	print("{b.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:20:15: 'self.box' is borrowed, not owned, so it cannot be moved into the return value; use 'self.box.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-binding-capabilities.a-let-of-a-fresh-record-is-accepted -->
A record the factory has just made is reached by no other name, so the `let` freezes it at birth.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let x = Box.create(1)
	print("{x.n}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: let-binding-capabilities.a-let-of-a-static-let-is-accepted -->
A `static let`'s record is read-only everywhere, so a local `let` may name it.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count
	static let shared = Self{n: 7}

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let y = Box.shared
	print("{y.n}\n")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: let-binding-capabilities.a-let-of-a-part-of-a-parameter-is-accepted -->
`p` is lent for the call, so a `let` of its field names the argument's record, and `peek` only reads it.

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
		return Self{box: box.clone()}
	end 'create'
end 'Holder'

function peek(p Holder) returns Count
	let z = p.box.clone()
	return z.n
end 'peek'

function main() returns ExitCode
	var h = Holder.create(Box.create(4))
	h.box.n = 6
	print("{peek(h)}\n")
	return 0
end 'main'
```
```stdout
6
```
```exitcode
0
```

<!-- test: let-binding-capabilities.error.a-fresh-let-kept-by-a-callee-is-moved-and-cannot-be-read-again -->
`register` takes `b` and keeps it in a holder, so the call moves `a`, and the later read of `a` is refused, E3102: the holder and the `let` do not name one record.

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

function register(mutates holder Holder, consumes b Box)
	holder.box = b
end 'register'

function clobber(mutates holder Holder)
	holder.box.n = 99
end 'clobber'

function main() returns ExitCode
	var holder = Holder.create(Box.create(0))
	let a = Box.create(1)
	register(holder, b: a)
	clobber(holder)
	print("{a.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:33:10: use of moved value 'a': its ownership moved to parameter 'b'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-binding-capabilities.a-fresh-let-kept-by-a-callee-at-its-last-use-is-consumed -->
The same program with `register(a)` as `a`'s last use: the store consumes the fresh record, so no `let` sees the write.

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
		return Self{box: box.clone()}
	end 'create'
end 'Holder'

function register(mutates holder Holder, b Box)
	holder.box = b.clone()
end 'register'

function clobber(mutates holder Holder)
	holder.box.n = 99
end 'clobber'

function main() returns ExitCode
	var holder = Holder.create(Box.create(0))
	let a = Box.create(1)
	register(holder, b: a)
	clobber(holder)
	print("{holder.box.n}\n")
	return 0
end 'main'
```
```stdout
99
```
```exitcode
0
```

<!-- test: let-binding-capabilities.error.a-fresh-let-pushed-by-a-callee-is-moved-and-its-element-is-not-writable -->
`stash` takes `b` and pushes it into an array, so the call moves `a` and the later read of `a` is refused, E3102; `bump` binds the element the array holds, which it only borrows, so its write is refused too, E2013.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function stash(mutates kept Boxes, consumes b Box)
	kept.push(b)
end 'stash'

function bump(mutates kept Boxes)
	let w = try kept.get(0) otherwise return
	w.n = 99
end 'bump'

function main() returns ExitCode
	var kept = Boxes.create(0)
	let a = Box.create(1)
	stash(kept, b: a)
	bump(kept)
	print("{a.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:20:2: 'w' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = w.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3102: <fragment>:28:10: use of moved value 'a': its ownership moved to parameter 'b'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-binding-capabilities.error.a-var-pushed-into-a-container-is-moved-and-its-element-is-not-writable -->
`boxes.push(a)` moves `a` into the array, so the later `let b = a` is refused, E3102, and the element `w` binds is borrowed, so the write through it is refused, E2013.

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
	var boxes = Boxes.create(0)
	var a = Box.create(1)
	a.n = 2
	boxes.push(a)
	let b = a
	let w = try boxes.get(0) otherwise return 1
	w.n = 9
	print("{b.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:19:10: use of moved value 'a': its ownership moved to parameter 'value'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: <fragment>:21:2: 'w' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = w.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-binding-capabilities.error.a-callee-that-writes-and-returns-its-parameter-moves-the-argument -->
`touch` takes its parameter, writes it and returns it, so the call moves `a` into the result `x` names, and the later write to `a` is refused, E3102.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function touch(consumes b Box) returns Box
	var c = b
	c.n = 1
	return c
end 'touch'

function main() returns ExitCode
	var a = Box.create(3)
	let x = touch(a)
	a.n = 5
	print("{x.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:21:2: use of moved value 'a': its ownership moved to parameter 'b'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-binding-capabilities.error.a-parameter-handed-to-a-consuming-callee-is-refused -->
`id` takes `p` and hands it back, but `p` is only lent to `f`, so passing it on to be taken is refused, E3900, and the fix is `p.clone()`.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function id(consumes b Box) returns Box
	return b
end 'id'

function bump(mutates b Box)
	b.n = 9
end 'bump'

function f(mutates p Box) returns Count
	let x = id(p)
	bump(p)
	return x.n
end 'f'

function main() returns ExitCode
	var a = Box.create(1)
	print("{f(a)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:21:13: 'p' is borrowed, not owned, so it cannot be moved into parameter 'b'; use 'p.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-binding-capabilities.error.a-let-of-a-var-a-later-closure-captures-is-refused -->
`let x = b` moves `b`, so the closure that captures `b` afterwards uses a moved value.

```maxon
typealias Count = int(0 to 1000)

typealias Mutator = function() returns Count mutates captures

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

function register(mutates holder Holder, consumes b Box) returns Count
	holder.box = b
	return 0
end 'register'

function run(mutates action Mutator) returns Count
	return action()
end 'run'

function main() returns ExitCode
	var holder = Holder.create(Box.create(0))
	var b = Box.create(1)
	b.n = 2
	let x = b
	_ = run(function() gives register(holder, b: b))
	print("{x.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:36:47: use of moved value 'b': its ownership moved to another binding at an earlier bind or assignment; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-binding-capabilities.error.an-element-of-a-lent-parameter-is-not-kept-in-a-let-field -->
`ms` is lent for the call, so its elements are the caller's, and a loop element is borrowed: handing one to a `let` field that keeps it is refused, E3900, and so is the write through the element `w` binds, E2013.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

typealias Hs = Array with H

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type H
	export let m as Box

	static function create(consumes m Box) returns Self
		return Self{m: m}
	end 'create'
end 'H'

function wrap(ms Boxes) returns Hs
	var hs = Hs.create(0)
	for m in ms 'each'
		hs.push(H.create(m))
	end 'each'
	return hs
end 'wrap'

function main() returns ExitCode
	var ms = Boxes.create(0)
	ms.push(Box.create(1))
	let hs = wrap(ms)
	let w = try ms.get(0) otherwise return 1
	w.n = 7
	let h = try hs.get(0) otherwise return 2
	print("{h.m.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:27:20: 'm' is borrowed, not owned, so it cannot be moved into parameter 'm'; use 'm.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: <fragment>:37:2: 'w' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = w.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-binding-capabilities.a-fresh-let-kept-on-one-arm-of-a-ternary-is-consumed-on-that-path -->
Each arm of the ternary is a different path, and `s` is used once on each, so handing it to `keepAndReturn` on one arm is its last use there.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function keepAndReturn(mutates kept Boxes, b Box) returns Box
	kept.push(b.clone())
	return b.clone()
end 'keepAndReturn'

function printOne(b Box)
	print("{b.n}\n")
end 'printOne'

function main() returns ExitCode
	var kept = Boxes.create(0)
	let s = Box.create(3)
	let flag = kept.count() == 0
	printOne(keepAndReturn(kept, b: s) if flag else s)
	print("{kept.count()}\n")
	return 0
end 'main'
```
```stdout
3
1
```
```exitcode
0
```

<!-- test: let-binding-capabilities.a-fresh-let-kept-on-a-returning-branch-is-read-on-the-other-path -->
The branch that hands `doc` to `take` returns at once, so the keep is `doc`'s last use on that path; the read after the `if` is on the path where nothing kept it.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function matches(b Box) returns bool
	return b.n > 1
end 'matches'

function take(mutates kept Boxes, b Box) returns Count
	kept.push(b.clone())
	return b.n
end 'take'

function scan() returns Count
	var kept = Boxes.create(0)
	var i = 0 as Count
	while i < 3 'trips'
		let doc = Box.create(i)
		if matches(doc) 'ours'
			return take(kept, b: doc)
		end 'ours'
		print("{doc.n}\n")
		i = i + 1
	end 'trips'
	return 0
end 'scan'

function main() returns ExitCode
	print("{scan()}\n")
	return 0
end 'main'
```
```stdout
0
1
2
```
```exitcode
0
```

<!-- test: let-binding-capabilities.a-string-field-of-a-let-pushed-into-a-local-array-keeps-nothing-of-the-record -->
A `String` is a value, so pushing `p.name` into a local array keeps nothing of `p`'s record, and the `let` is read after the call.

```maxon
typealias Count = int(0 to 1000)

typealias Names = Array with String

type Person
	export var name as String
	export var age as Count

	static function create(name String) returns Self
		return Self{name: name.clone(), age: 1}
	end 'create'
end 'Person'

function countName(p Person) returns Count
	var names = Names.create(0)
	names.push(p.name.clone())
	return try names.count() as Count otherwise panic("out of range")
end 'countName'

function main() returns ExitCode
	let p = Person.create("ada")
	let n = countName(p)
	print("{n} {p.name} {p.age}\n")
	return 0
end 'main'
```
```stdout
1 ada 1
```
```exitcode
0
```

<!-- test: let-binding-capabilities.let-fields-of-a-let-returned-and-bound-with-let-are-accepted -->
`ends` returns two `let` fields of its parameter; binding them with `let` names the argument's records, and the argument is read afterwards.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Pair
	export let left as Box
	export let right as Box

	static function create(left Box, right Box) returns Self
		return Self{left: left.clone(), right: right.clone()}
	end 'create'
end 'Pair'

function ends(p Pair) returns (Box, Box)
	return (p.left.clone(), p.right.clone())
end 'ends'

function main() returns ExitCode
	let p = Pair.create(Box.create(1), right: Box.create(2))
	let (a, b) = ends(p)
	print("{a.n} {b.n} {p.left.n}\n")
	return 0
end 'main'
```
```stdout
1 2 1
```
```exitcode
0
```

<!-- test: let-binding-capabilities.error.a-fresh-let-pushed-on-an-else-arm-that-falls-through-is-moved-for-the-read-after-it -->
The `then` arm returns, but the `else` arm falls through to the read after the `if`, so `stash(a)` moves `a` on that path, and the read is refused, E3102.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function stash(mutates kept Boxes, consumes b Box)
	kept.push(b)
end 'stash'

function bump(mutates kept Boxes)
	let w = try kept.get(0) otherwise return
	w.n = 99
end 'bump'

function main() returns ExitCode
	var kept = Boxes.create(0)
	let a = Box.create(1)
	if kept.count() > 5 'never'
		return 1
	end 'never' else 'always'
		stash(kept, b: a)
	end 'always'
	bump(kept)
	print("{a.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:20:2: 'w' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = w.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3102: <fragment>:32:10: use of moved value 'a': its ownership moved to parameter 'b'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-binding-capabilities.a-let-destructure-that-names-only-a-scalar-of-a-writable-result-is-accepted -->
The only element the `let` names is a `Count`; the record element is discarded, so no `let` is bound to the record `a` goes on to write.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function touchPair(mutates b Box) returns (Box, Count)
	b.n = 1
	return (b.clone(), 0)
end 'touchPair'

function main() returns ExitCode
	var a = Box.create(3)
	let (_, k) = touchPair(a)
	a.n = 5
	print("{k}\n")
	return 0
end 'main'
```
```stdout
0
```
```exitcode
0
```

<!-- test: let-binding-capabilities.error.a-callee-that-returns-its-parameter-in-a-tuple-moves-the-argument -->
`touchPair` takes its parameter and returns it inside a tuple, so the call moves `a` into the record `x` names, and the later write to `a` is refused, E3102.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function touchPair(consumes b Box) returns (Box, Count)
	var c = b
	c.n = 1
	return (c, 0)
end 'touchPair'

function main() returns ExitCode
	var a = Box.create(3)
	let (x, k) = touchPair(a)
	a.n = 5
	print("{x.n} {k}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:21:2: use of moved value 'a': its ownership moved to parameter 'b'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-binding-capabilities.a-tuple-of-let-fields-is-read-after-it-is-bound-with-let-and-returned-on -->
The tuple a call returns holds copies of the `let` fields: `let (a, b)` and a `let` tuple read it, and a function may hand it on.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Pair
	export let left as Box
	export let right as Box

	static function create(consumes left Box, consumes right Box) returns Self
		return Self{left: left, right: right}
	end 'create'
end 'Pair'

function ends(p Pair) returns (Box, Box)
	return (p.left.clone(), p.right.clone())
end 'ends'

function relay(p Pair) returns (Box, Box)
	return ends(p)
end 'relay'

function main() returns ExitCode
	let p = Pair.create(Box.create(1), right: Box.create(2))
	let (a, b) = relay(p)
	let t = (p.left.clone(), p.right.clone())
	let u = ends(p)
	print("{a.n} {b.n} {t.0.n} {t.1.n} {u.0.n} {p.left.n}\n")
	return 0
end 'main'
```
```stdout
1 2 1 2 1 1
```
```exitcode
0
```

<!-- test: let-binding-capabilities.error.a-tuple-of-the-fields-of-a-lent-record-is-not-returned -->
`ends` would return a tuple holding two fields of a record it only borrows, which a tuple literal would move out of it: each is refused, E3900, and the fix is the copy, `p.left.clone()`.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Pair
	export let left as Box
	export let right as Box

	static function create(consumes left Box, consumes right Box) returns Self
		return Self{left: left, right: right}
	end 'create'
end 'Pair'

function ends(p Pair) returns (Box, Box)
	return (p.left, p.right)
end 'ends'

function main() returns ExitCode
	let p = Pair.create(Box.create(1), right: Box.create(2))
	var (a, _) = ends(p)
	a.n = 9
	print("{a.n} {p.left.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:22:12: 'p.left' is borrowed, not owned, so it cannot be moved into field '0'; use 'p.left.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:22:20: 'p.right' is borrowed, not owned, so it cannot be moved into field '1'; use 'p.right.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-binding-capabilities.error.a-tuple-literal-of-fields-moves-them-out-of-the-record -->
A tuple literal of two fields of `p` moves them out of `p`, so the later read of `p.left` is refused, E3102.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Pair
	export let left as Box
	export let right as Box

	static function create(consumes left Box, consumes right Box) returns Self
		return Self{left: left, right: right}
	end 'create'
end 'Pair'

function main() returns ExitCode
	let p = Pair.create(Box.create(1), right: Box.create(2))
	var t = (p.left, p.right)
	t.0.n = 9
	print("{t.0.n} {p.left.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:25:25: 'p.left.n' overlaps 'p.left', which was moved into field '0' at line 23; assign 'p.left' again before using it
```

<!-- test: let-binding-capabilities.a-tuple-of-let-fields-stored-into-a-var-field-is-accepted -->
Storing the tuple into a `var` field.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Pair
	export let left as Box
	export let right as Box

	static function create(left Box, right Box) returns Self
		return Self{left: left.clone(), right: right.clone()}
	end 'create'
end 'Pair'

type Holder
	export var held as (Box, Box)

	static function create(h (Box, Box)) returns Self
		return Self{held: h.clone()}
	end 'create'
end 'Holder'

function ends(p Pair) returns (Box, Box)
	return (p.left.clone(), p.right.clone())
end 'ends'

function main() returns ExitCode
	let p = Pair.create(Box.create(1), right: Box.create(2))
	var h = Holder.create((Box.create(3), Box.create(4)))
	h.held = ends(p)
	print("{h.held.0.n} {p.left.n}\n")
	return 0
end 'main'
```
```stdout
1 1
```
```exitcode
0
```

<!-- test: let-binding-capabilities.error.a-tuple-of-fields-is-no-place-for-a-function-that-writes-it -->
`bump` writes through its tuple parameter, which is no place a call result can fill: passing `ends(p)` is refused, E2013, and `ends` itself is refused for moving `p`'s fields into the tuple, E3900.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Pair
	export let left as Box
	export let right as Box

	static function create(consumes left Box, consumes right Box) returns Self
		return Self{left: left, right: right}
	end 'create'
end 'Pair'

function ends(p Pair) returns (Box, Box)
	return (p.left, p.right)
end 'ends'

function bump(mutates t (Box, Box))
	t.0.n = 9
end 'bump'

function main() returns ExitCode
	let p = Pair.create(Box.create(1), right: Box.create(2))
	bump(ends(p))
	print("{p.left.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:22:12: 'p.left' is borrowed, not owned, so it cannot be moved into field '0'; use 'p.left.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:22:20: 'p.right' is borrowed, not owned, so it cannot be moved into field '1'; use 'p.right.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: <fragment>:31:7: the 'mutates' parameter 't' changes its argument, so pass a variable, or a field or an element of one
```

<!-- test: let-binding-capabilities.a-tuple-of-let-fields-pushed-into-an-array-is-accepted -->
The tuple may be pushed into an array.

```maxon
typealias Count = int(0 to 1000)

typealias BoxPair = (Box, Box)

typealias Ends = Array with BoxPair

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Pair
	export let left as Box
	export let right as Box

	static function create(left Box, right Box) returns Self
		return Self{left: left.clone(), right: right.clone()}
	end 'create'
end 'Pair'

function ends(p Pair) returns (Box, Box)
	return (p.left.clone(), p.right.clone())
end 'ends'

function main() returns ExitCode
	let p = Pair.create(Box.create(1), right: Box.create(2))
	var all = Ends.create(0)
	all.push(ends(p))
	print("{all.count()} {p.left.n}\n")
	return 0
end 'main'
```
```stdout
1 1
```
```exitcode
0
```

<!-- test: let-binding-capabilities.error.a-tuple-column-that-moves-a-field-and-a-var-is-not-read-back -->
The first column of the tuple moves a `let` field's record out of `q`, the second moves `p`, which `bump` goes on to write: the read of `p` after the move is refused, E3102, and so is the read of `q.left`.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Pair
	export let left as Box
	export let right as Box

	static function create(consumes left Box, consumes right Box) returns Self
		return Self{left: left, right: right}
	end 'create'
end 'Pair'

function id(consumes b Box) returns Box
	return b
end 'id'

function bump(mutates b Box)
	b.n = try b.n + 1 otherwise panic("out of range")
end 'bump'

function main() returns ExitCode
	let q = Pair.create(Box.create(1), right: Box.create(2))
	var p = Box.create(5)
	let t = (q.left, id(p))
	bump(p)
	print("{t.1.n} {q.left.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:33:7: use of moved value 'p': its ownership moved to parameter 'b'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3102: <fragment>:34:25: 'q.left.n' overlaps 'q.left', which was moved into field '0' at line 32; assign 'q.left' again before using it
```

<!-- test: let-binding-capabilities.a-tuple-of-let-fields-stored-into-a-let-field-is-accepted -->
Both columns of the tuple are copies of `let` fields' records, and a `let` field holds the tuple.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Pair
	export let left as Box
	export let right as Box

	static function create(consumes left Box, consumes right Box) returns Self
		return Self{left: left, right: right}
	end 'create'
end 'Pair'

type Frozen
	export let held as (Box, Box)

	static function create(consumes h (Box, Box)) returns Self
		return Self{held: h}
	end 'create'
end 'Frozen'

function main() returns ExitCode
	let q = Pair.create(Box.create(1), right: Box.create(2))
	let fr = Frozen.create((q.left.clone(), q.right.clone()))
	print("{fr.held.0.n} {fr.held.1.n} {q.left.n}\n")
	return 0
end 'main'
```
```stdout
1 2 1
```
```exitcode
0
```

<!-- test: let-binding-capabilities.a-tuple-built-from-let-field-arguments-is-bound-with-let -->
`pairUp` returns a tuple of its two parameters. Passing it two `let` fields gives a tuple of their records, which `let (x, y)` binds and reads.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Pair
	export let left as Box
	export let right as Box

	static function create(left Box, right Box) returns Self
		return Self{left: left.clone(), right: right.clone()}
	end 'create'
end 'Pair'

function pairUp(a Box, b Box) returns (Box, Box)
	return (a.clone(), b.clone())
end 'pairUp'

function main() returns ExitCode
	let p = Pair.create(Box.create(1), right: Box.create(2))
	let (x, y) = pairUp(p.left, b: p.right)
	print("{x.n} {y.n} {p.left.n}\n")
	return 0
end 'main'
```
```stdout
1 2 1
```
```exitcode
0
```

<!-- test: let-binding-capabilities.a-writable-column-of-a-local-tuple-with-a-read-only-column-is-destructured-into-a-var -->
Only the first column of the tuple literal is a copy of a `let` field's record. The second column is a fresh box, so `var (_, c)` takes a writable record.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Pair
	export let left as Box
	export let right as Box

	static function create(consumes left Box, consumes right Box) returns Self
		return Self{left: left, right: right}
	end 'create'
end 'Pair'

function fresh(p Pair) returns Count
	var (_, c) = (p.left.clone(), Box.create(3))
	c.n = 4
	return c.n
end 'fresh'

function main() returns ExitCode
	let p = Pair.create(Box.create(1), right: Box.create(2))
	print("{fresh(p)} {p.left.n}\n")
	return 0
end 'main'
```
```stdout
4 1
```
```exitcode
0
```

<!-- test: let-binding-capabilities.a-writable-column-of-a-tuple-a-call-returns-is-destructured-into-a-var -->
`mixed` returns a copy of a `let` field in its first column and a fresh box in its second. Destructuring only the second column with `var` takes a writable record.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Pair
	export let left as Box
	export let right as Box

	static function create(consumes left Box, consumes right Box) returns Self
		return Self{left: left, right: right}
	end 'create'
end 'Pair'

function mixed(p Pair) returns (Box, Box)
	return (p.left.clone(), Box.create(3))
end 'mixed'

function main() returns ExitCode
	let p = Pair.create(Box.create(1), right: Box.create(2))
	var (_, b) = mixed(p)
	b.n = 4
	print("{b.n} {p.left.n}\n")
	return 0
end 'main'
```
```stdout
4 1
```
```exitcode
0
```

<!-- test: let-binding-capabilities.a-writable-column-a-function-returns-out-of-a-local-tuple-is-bound-to-a-var -->
`second` builds a tuple with a `let` field's record as its first column and returns its fresh second column, which the caller binds to a `var` and writes.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Pair
	export let left as Box
	export let right as Box

	static function create(left Box, right Box) returns Self
		return Self{left: left.clone(), right: right.clone()}
	end 'create'
end 'Pair'

function second(p Pair) returns Box
	let t = (p.left.clone(), Box.create(3))
	return t.1
end 'second'

function main() returns ExitCode
	let p = Pair.create(Box.create(1), right: Box.create(2))
	var b = second(p)
	b.n = 4
	print("{b.n} {p.left.n}\n")
	return 0
end 'main'
```
```stdout
4 1
```
```exitcode
0
```

<!-- test: let-binding-capabilities.error.a-record-below-a-lent-field-is-not-moved-into-a-tuple-column -->
`m.x.y` lies within the `let` field `x` of a record `run` only borrows, so a tuple literal that would move it out is refused, E3900.

```maxon
typealias Count = int(0 to 1000)

type Leaf
	export var z as Count

	static function create(z Count) returns Self
		return Self{z: z}
	end 'create'
end 'Leaf'

type Inner
	export var y as Leaf

	static function create(consumes y Leaf) returns Self
		return Self{y: y}
	end 'create'
end 'Inner'

type Outer
	export let x as Inner

	static function create(consumes x Inner) returns Self
		return Self{x: x}
	end 'create'
end 'Outer'

function run(m Outer) returns Count
	var (r, _) = (m.x.y, 1)
	r.z = 5
	return r.z
end 'run'

function main() returns ExitCode
	let m = Outer.create(Inner.create(Leaf.create(1)))
	print("{run(m)} {m.x.y.z}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:29:20: 'm.x.y' is borrowed, not owned, so it cannot be moved into field '0'; use 'm.x.y.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-binding-capabilities.error.a-lent-field-is-not-moved-into-a-tuple-argument -->
`first` takes a tuple and returns its first column, but the tuple built in the call would move the `let` field `h.r` out of a record `run` only borrows: it is refused, E3900.

```maxon
typealias Count = int(0 to 1000)

type Rec
	export var v as Count

	static function create(v Count) returns Self
		return Self{v: v}
	end 'create'
end 'Rec'

type Holder
	export let r as Rec

	static function create(consumes r Rec) returns Self
		return Self{r: r}
	end 'create'
end 'Holder'

function first(consumes t (Rec, Count)) returns Rec
	return t.0
end 'first'

function run(h Holder) returns Count
	var r = first((h.r, 1))
	r.v = 5
	return r.v
end 'run'

function main() returns ExitCode
	let h = Holder.create(Rec.create(1))
	print("{run(h)} {h.r.v}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:25:19: 'h.r' is borrowed, not owned, so it cannot be moved into field '0'; use 'h.r.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-binding-capabilities.error.a-var-moved-into-a-record-kept-by-a-let-field-is-not-written-after -->
The record is fresh, and its second field is the record `id(p)` hands back, which is `p`'s: the call moves `p`, so the `bump(p)` after the `let` field has been given the record is refused, E3102.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Wrap
	export var a as Box
	export var b as Box

	static function create(consumes a Box, consumes b Box) returns Self
		return Self{a: a, b: b}
	end 'create'
end 'Wrap'

type Frozen
	export let held as Wrap

	static function create(consumes h Wrap) returns Self
		return Self{held: h}
	end 'create'
end 'Frozen'

function id(consumes b Box) returns Box
	return b
end 'id'

function bump(mutates b Box)
	b.n = try b.n + 1 otherwise panic("out of range")
end 'bump'

function main() returns ExitCode
	var p = Box.create(5)
	let fr = Frozen.create(Wrap.create(Box.create(1), b: id(p)))
	bump(p)
	print("{fr.held.b.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:40:7: use of moved value 'p': its ownership moved to parameter 'b'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-binding-capabilities.a-fresh-tuple-of-fresh-records-is-accepted-by-a-let-field -->
Both columns are records the tuple alone holds, so the `let` field keeps nothing another name can write.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Frozen
	export let held as (Box, Box)

	static function create(h (Box, Box)) returns Self
		return Self{held: h.clone()}
	end 'create'
end 'Frozen'

function main() returns ExitCode
	let fr = Frozen.create((Box.create(1), Box.create(2)))
	print("{fr.held.0.n} {fr.held.1.n}\n")
	return 0
end 'main'
```
```stdout
1 2
```
```exitcode
0
```

<!-- test: let-binding-capabilities.error.a-var-moved-into-a-let-field-literal-is-not-written-after -->
The tuple is written in the literal of the `let` field, and its second column is the record `id(p)` hands back, which is `p`'s: the call moves `p`, so `bump(p)` is refused, E3102.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Frozen
	export let held as (Box, Box)

	static function build() returns Self
		var p = Box.create(5)
		let f = Self{held: (Box.create(1), id(p))}
		bump(p)
		return f
	end 'build'
end 'Frozen'

function id(consumes b Box) returns Box
	return b
end 'id'

function bump(mutates b Box)
	b.n = try b.n + 1 otherwise panic("out of range")
end 'bump'

function main() returns ExitCode
	let fr = Frozen.build()
	print("{fr.held.1.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:18:8: use of moved value 'p': its ownership moved to parameter 'b'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: let-binding-capabilities.a-fresh-generic-container-kept-by-a-let-field-is-accepted-for-a-writable-item -->
The `let` field holds an empty array of its own, so a `Bag` of a type with a `var` field keeps nothing anything else can write.

```maxon
typealias Count = int(0 to 1000)

typealias CounterBag = Bag with Counter

type Counter
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

type Bag uses Item
	typealias ItemArray = Array with Item
	let kept as ItemArray

	static function create() returns Self
		return Self{kept: ItemArray.create(0)}
	end 'create'

	function size() returns Count
		return try self.kept.count() as Count otherwise panic("out of range")
	end 'size'
end 'Bag'

function main() returns ExitCode
	let bag = CounterBag.create()
	print("{bag.size()}\n")
	return 0
end 'main'
```
```stdout
0
```
```exitcode
0
```

<!-- test: let-binding-capabilities.a-var-never-used-again-is-moved-into-a-fresh-record-kept-by-a-let-field -->
`q` is written before it is handed over and never named again, so nothing can write the record the `let` field ends up holding.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Wrap
	export var a as Box
	export var b as Box

	static function create(a Box, b Box) returns Self
		return Self{a: a.clone(), b: b.clone()}
	end 'create'
end 'Wrap'

type Frozen
	export let held as Wrap

	static function create(h Wrap) returns Self
		return Self{held: h.clone()}
	end 'create'
end 'Frozen'

function bump(mutates b Box)
	b.n = try b.n + 1 otherwise panic("out of range")
end 'bump'

function main() returns ExitCode
	var q = Box.create(2)
	bump(q)
	let fr = Frozen.create(Wrap.create(Box.create(1), b: q))
	print("{fr.held.b.n}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: let-binding-capabilities.a-var-never-used-again-is-moved-into-a-fresh-record-bound-by-a-let -->
The same hand-over into a `let` binding: `q` is dead after the `Wrap` takes it.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Wrap
	export var a as Box
	export var b as Box

	static function create(a Box, b Box) returns Self
		return Self{a: a.clone(), b: b.clone()}
	end 'create'
end 'Wrap'

function bump(mutates b Box)
	b.n = try b.n + 1 otherwise panic("out of range")
end 'bump'

function main() returns ExitCode
	var q = Box.create(2)
	bump(q)
	let w = Wrap.create(Box.create(1), b: q)
	print("{w.b.n}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: let-binding-capabilities.a-let-bound-to-the-awaited-result-of-a-promise-removed-from-a-var-array-is-accepted -->
`remove` moves the promise out of `replies`, so the record `await` hands back no longer lies inside the array that `dispatch` keeps pushing to.

```maxon
typealias Count = int(0 to 1000)

type Reply
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Reply'

typealias ReplyPromise = Promise with Reply

typealias ReplyPromises = Array with ReplyPromise

function answer(n Count) returns Reply
	return Reply.create(n)
end 'answer'

function dispatch(n Count, mutates replies ReplyPromises)
	replies.push(async answer(n))
end 'dispatch'

function drain() returns Count
	var replies = ReplyPromises.create(0)
	var total = 0 as Count
	for n in 1 to 3 'each'
		dispatch(n as Count, replies: replies)
	end 'each'
	while replies.count() > 0 'serveWhoeverFinishedFirst'
		let ready = replies.awaitAny()
		let reply = try replies.remove(ready) otherwise panic("awaitAny answered a slot of this very array")
		let result = await reply
		total = try total + result.n otherwise panic("out of range")
	end 'serveWhoeverFinishedFirst'
	return total
end 'drain'

function main() returns ExitCode
	print("{drain()}\n")
	return 0
end 'main'
```
```stdout
6
```
```exitcode
0
```

<!-- test: let-binding-capabilities.a-var-moved-into-a-fresh-record-bound-by-a-let-is-accepted-beside-an-unrelated-local -->
`shelf` is a local of the same type as `box`, and `holder` holds `box`, a local `var` that is dead after `wrap` takes it: nothing `holder` holds is `shelf`'s record.

```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	function read() returns Count
		return self.n
	end 'read'

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	var box as Box

	static function wrap(box Box) returns Self
		return Self{box: box.clone()}
	end 'wrap'
end 'Holder'

function keep() returns Count
	let box = Box.create(1)
	let holder = Holder.wrap(box)
	return holder.box.read()
end 'keep'

function main() returns ExitCode
	let shelf = Box.create(7)
	let kept = keep()
	return try (shelf.read() + kept) as ExitCode otherwise panic("shelf.read() + kept is not an exit code")
end 'main'
```
```exitcode
8
```

<!-- test: let-binding-capabilities.a-let-of-a-fresh-record-literal-holding-a-parameter-is-accepted-beside-an-unrelated-local -->
The literal `built` holds the parameter `box`, which is the caller's record and no other local's; `shelf` is only another `Box`.

```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	function read() returns Count
		return self.n
	end 'read'

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	var box as Box

	static function wrap(box Box) returns Self
		let built = Self{box: box.clone()}
		return built
	end 'wrap'
end 'Holder'

function main() returns ExitCode
	let shelf = Box.create(7)
	let holder = Holder.wrap(Box.create(1))
	if holder.box.read() != 1 then return 1
	return try shelf.read() as ExitCode otherwise panic("shelf.read() is not an exit code")
end 'main'
```
```exitcode
7
```

<!-- test: let-binding-capabilities.a-let-of-a-string-field-of-a-var-keeps-its-value-when-the-field-is-reassigned -->
A `String` is a value: a `let` bound to a copy of a `String` field of a `var` holds that string as it was, so assigning the field afterwards changes the field and not the `let`.

```maxon
type Holder
	export var name as String

	static function create(consumes name String) returns Self
		return Self{name: name}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let k = 3
	var v = Holder.create("ab{k}")
	let n = v.name.clone()
	v.name = "{v.name}XY"
	print("{n} {v.name}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ab3 ab3XY
```

<!-- test: let-binding-capabilities.a-let-string-stored-into-a-var-holder-is-unchanged-when-a-callee-appends-to-the-field -->
A `let` string stored into a `var` holder's field is a value the field holds: a callee appending to the field writes the holder, and the `let` reads the string it was bound to.

```maxon
type Holder
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Holder'

function nudge(mutates t Holder)
	t.name = "{t.name}XY"
end 'nudge'

function main() returns ExitCode
	let k = 3
	let s = "ab{k}"
	var v = Holder.create(s)
	nudge(v)
	print("{s} {v.name}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ab3 ab3XY
```

<!-- test: let-binding-capabilities.a-module-let-string-stored-into-a-var-holder-is-unchanged-when-the-field-is-appended-to -->
A module-level `let` string stored into a `var` holder's field is a value the field holds: appending to the field leaves the `let` as it was.

```maxon
type Holder
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Holder'

let Greeting = "hi"

function main() returns ExitCode
	var v = Holder.create(Greeting)
	v.name = "{v.name}!"
	print("{Greeting} {v.name}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hi hi!
```

<!-- test: let-binding-capabilities.a-let-of-a-fresh-record-holding-an-all-let-record-a-mutable-parameter-also-holds-is-accepted -->
`register` stores `box` in the array `shelf` it is lent, but `Box` has only `let` fields, so no write through `shelf` changes the `Box` the `holder` takes: a write reaches `shelf`'s array, never a `Box`.

```maxon
typealias Count = int(0 to 1000)

typealias BoxArray = Array with Box

type Box
	let n as Count

	function read() returns Count
		return self.n
	end 'read'

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function register(mutates shelf BoxArray, b Box)
	shelf.push(b.clone())
end 'register'

type Holder
	var box as Box

	function peek() returns Count
		return self.box.read()
	end 'peek'

	static function wrap(box Box) returns Self
		return Self{box: box.clone()}
	end 'wrap'
end 'Holder'

function keep() returns Count
	var shelf = BoxArray.create(0)
	let box = Box.create(1)
	register(shelf, b: box)
	let holder = Holder.wrap(box)
	return holder.peek()
end 'keep'

function main() returns ExitCode
	return try keep() as ExitCode otherwise panic("keep() is not an exit code")
end 'main'
```
```exitcode
1
```

<!-- test: let-binding-capabilities.a-consumed-parameter-kept-by-a-let-field-is-accepted -->
`attrs` is a consumed parameter, so the store takes it like a moved parameter and the `let` field owns it alone.

```maxon
typealias Count = int(0 to 1000)

type Attrs
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Attrs'

type Holder
	let attrs as Attrs

	function read() returns Count
		return self.attrs.n
	end 'read'

	static function create(consumes attrs Attrs) returns Self
		return Self{attrs: attrs}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let fresh = Attrs.create(5) as Attrs
	let holder = Holder.create(fresh)
	return try holder.read() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```
