---
feature: var-should-be-let
status: stable
keywords: [variables, var, let, diagnostics, errors, mutability]
category: diagnostics
---

# `var` and `let` over one record

## Documentation

A `var` that nothing reassigns is accepted. A `var` or a `let` that nothing reads is an unused local, **E3219**.

### A `let` is a read-only place, and a record has one owner

A `let` is a place nothing writes through: a field write, a `mutates` call and a `mutates` argument on it are
refused (**E2013**), and so is a loop that writes the elements of a `let` collection. A record has one owner, so
no two names stand for it: `var b = a`, `b = a`, a store into a field, a push into a container and a hand-over to a
`consumes` parameter MOVE the record local `a` into the new place, and a later use of `a` is **E3102**. A callee that
holds a plain parameter borrowed cannot keep it, push it into a container or return it (**E3900**), and the element
a `get` lends is no value of its own to return (**E3901**) or to write through a binding (**E2013**). `clone()` gives
the writer its own record, which a later write leaves apart from the original, and `for mutates` over a `var`
collection lends each element to change where it stands. The data a module-level `let` holds is `immutable`:
writing through it is **E3197**.

## Tests

<!-- test: a-var-that-is-never-reassigned-is-accepted -->
A `var` that nothing reassigns is accepted: the program compiles and runs, and `x` holds 10 to the end.
```maxon
function main() returns ExitCode
	var x = 10 as FullRangeInt
	return x
end 'main'
```
```exitcode
10
```

<!-- test: var-reassigned -->
```maxon

function main() returns ExitCode
	var x = 10 as FullRangeInt
	x = 20
	return x
end 'main'
```
```exitcode
20
```

<!-- test: let-no-error -->
```maxon

function main() returns ExitCode
	let x = 10
	return x
end 'main'
```
```exitcode
10
```

<!-- test: var-reassigned-in-if -->
```maxon

function main() returns ExitCode
	var x = 0 as FullRangeInt
	if x == 0 'check'
		x = 42
	end 'check'
	return x
end 'main'
```
```exitcode
42
```

<!-- test: var-from-immutable-integer-ok -->
```maxon

function main() returns ExitCode
	let x = 10 as FullRangeInt
	var y = x
	y = 20
	return y
end 'main'
```
```exitcode
20
```

<!-- test: var-from-a-let-struct-moves-the-record -->
`var b = a` moves the record `a` names into `b`, which writes it.

```maxon

typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function main() returns ExitCode
	let a = Point.create(1, y: 2)
	var b = a
	b.x = 99
	return b.x
end 'main'
```
```exitcode
99
```

<!-- test: a-clone-of-an-immutable-struct-bound-to-a-var-is-writable -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function main() returns ExitCode
	let a = Point.create(1, y: 2)
	var b = a.clone()
	b.x = 99
	return try b.x + a.x otherwise panic("out of range")
end 'main'
```
```exitcode
100
```

<!-- test: var-from-immutable-function -->
```maxon

typealias Integer = int(i64.min to i64.max)

function double(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
end 'double'

function triple(x Integer) returns Integer
	return try x * 3 otherwise panic("out of range")
end 'triple'

function main() returns ExitCode
	let f = double
	var g = f
	g = triple
	return try g(10) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
30
```

<!-- test: var-from-a-let-struct-field-writes-the-record-the-field-holds -->
`var i = o.inner` names the record the `let` `o` holds in its field, and the write through `i` is accepted.

```maxon

typealias Integer = int(i64.min to i64.max)

type Inner
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Inner'

type Outer
	export var inner as Inner

	static function create(inner Inner) returns Self
		return Self{inner: inner.clone()}
	end 'create'
end 'Outer'

function main() returns ExitCode
	let o = Outer.create(Inner.create(42))
	var i = o.inner
	i.value = 99
	return i.value
end 'main'
```
```exitcode
99
```

<!-- test: var-from-immutable-value-field-ok -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function main() returns ExitCode
	let p = Point.create(1, y: 2)
	var x = p.x
	x = 99
	return x
end 'main'
```
```exitcode
99
```

<!-- test: var-from-mutable-ok -->
```maxon

function main() returns ExitCode
	var x = 10 as FullRangeInt
	x = 20
	var y = x
	y = 30
	return y
end 'main'
```
```exitcode
30
```

<!-- test: an-unused-var-is-reported-as-an-unused-local -->
A `var` that nothing reads is an unused local (E3219), whether or not anything reassigns it.
```maxon

function main() returns ExitCode
	var x = 10 as FullRangeInt
	return 0
end 'main'
```
```maxoncstderr
error E3219: <fragment>:4:6: unused local: 'x' is bound and nothing reads it; delete it, or use it
```

<!-- test: an-unused-let-is-reported-and-a-var-that-is-read-is-not -->
`unused` is read by nothing and is the only name reported: `x` is a `var` that is read and never reassigned, and is accepted.
```maxon

function main() returns ExitCode
	let unused = 1
	var x = 10 as FullRangeInt
	return x
end 'main'
```
```maxoncstderr
error E3219: <fragment>:4:6: unused local: 'unused' is bound and nothing reads it; delete it, or use it
```

<!-- test: two-unused-vars-are-each-reported-as-unused-locals -->
Each `var` nothing reads is reported at its own name.
```maxon

function main() returns ExitCode
	var x = 10 as FullRangeInt
	var y = 20 as FullRangeInt
	return 0
end 'main'
```
```maxoncstderr
error E3219: <fragment>:4:6: unused local: 'x' is bound and nothing reads it; delete it, or use it
error E3219: <fragment>:5:6: unused local: 'y' is bound and nothing reads it; delete it, or use it
```

<!-- test: returned-alias-of-a-let-string-field -->
A call's result may be a second reference to an argument's storage. `pass` hands back its borrowed argument,
and a `String` a name does not own is copied when it is bound to a `var`, so `x` holds a record of its own: the
append rewrites that copy and `h.path` is unchanged.
```maxon

type Holder
	export let path as String

	static function create(path String) returns Self
		return Self{path: path.clone()}
	end 'create'
end 'Holder'

function pass(s String) returns String
	return s.clone()
end 'pass'

function main() returns ExitCode
	let h = Holder.create("base")
	var x = pass(h.path)
	x = "{x} more"
	print("{x} {h.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
base more base
```

<!-- test: returned-alias-of-a-let-receiver-field -->
An interpolation of one part reads that part's storage: `"{fp.path}"` reads the `path` field of a `let`, and the `var`
made from it holds a copy of its own.
```maxon

function main() returns ExitCode
	let fp = try FilePath.from("somedir") otherwise panic("a relative path is valid")
	var s = "{fp.path}"
	s = "{s} more"
	print("{s} {fp.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
somedir more somedir
```

<!-- test: returned-alias-through-two-calls -->
What a callee may return includes what ITS callees may return, whichever order they are declared in; the `var`
holds a copy of the `String` either way.
```maxon

function main() returns ExitCode
	let n = 7
	let a = "lit{n}"
	var b = relay(a)
	b = "{b}x"
	print("{a} {b}\n")
	return 0
end 'main'

function relay(s String) returns String
	return pass(s)
end 'relay'

function pass(s String) returns String
	return s.clone()
end 'pass'
```
```exitcode
0
```
```stdout
lit7 lit7x
```

<!-- test: returned-alias-through-recursion -->
A recursive callee may hand back the `String` it was given from any depth, and the `var` holds a copy of it.
```maxon

typealias Integer = int(i64.min to i64.max)

function pick(s String, depth Integer) returns String
	if depth == 0 'bottom'
		return s.clone()
	end 'bottom'
	return pick(s, depth: try depth - 1 otherwise panic("out of range"))
end 'pick'

function main() returns ExitCode
	let n = 7
	let a = "lit{n}"
	var b = pick(a, depth: 3)
	b = "{b}x"
	print("{a} {b}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
lit7 lit7x
```

<!-- test: returned-alias-through-an-interface-call -->
A call through an interface reaches whichever witness the value carries, `Tag.name()` returns its receiver's
field, and the `var` holds a copy of that `String`.
```maxon

interface Named
	function name() returns String
end 'Named'

type Tag implements Named
	export let label as String

	static function create(label String) returns Self
		return Self{label: label.clone()}
	end 'create'

	function name() returns String
		return self.label.clone()
	end 'name'
end 'Tag'

function nameOf(n Named) returns String
	return n.name()
end 'nameOf'

function main() returns ExitCode
	let t = Tag.create("tag")
	var y = nameOf(t)
	y = "{y} more"
	print("{y} {t.label}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
tag more tag
```

<!-- test: returned-alias-through-a-closure -->
A closure may return what it captured, and the `var` holds a copy of it: calling the closure again answers the
original.
```maxon

function main() returns ExitCode
	let n = 7
	let s = "cap{n}"
	let f = function() gives s.clone()
	var x = f()
	x = "{x} more"
	print("{x} {f()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
cap7 more cap7
```

<!-- test: returned-alias-in-an-unreached-function -->
The binding is compiled in every function, whether or not anything calls it: the append writes the copy `s`
holds, and `fp` is read after it.
```maxon

public function helper() returns ExitCode
	let fp = try FilePath.from("some/dir") otherwise panic("a relative path is valid")
	var s = "{fp.path}"
	s = "{s} more"
	print("{s} {fp.path}\n")
	return 0
end 'helper'

function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: returned-alias-in-an-unreached-function-read-only-is-accepted -->
The accepted twin of the case above: the same unreached function, reading the string and never writing it.
```maxon

public function helper() returns ExitCode
	let fp = try FilePath.from("some/dir") otherwise panic("a relative path is valid")
	let s = "{fp.path}"
	print("{s} {fp.path}\n")
	return 0
end 'helper'

function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-string-relayed-by-a-call-is-copied-when-it-is-bound-to-a-var -->
A `String` a call hands back may be the very record `a` names. Binding it to a `var` copies it, so the append
reaches the copy and `a` is unchanged.
```maxon
function relay(s String) returns String
	return s.clone()
end 'relay'

function main() returns ExitCode
	let n = 7
	let a = "lit{n} long enough to be a real heap string value"
	var b = relay(a)
	b = "{b}x"
	print("{a} {b}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
lit7 long enough to be a real heap string value lit7 long enough to be a real heap string valuex
```

<!-- test: a-clone-of-a-relayed-string-is-written-freely -->
The accepted twin: the clone is the caller's own record, so the append reaches nothing `a` holds.
```maxon
function relay(s String) returns String
	return s.clone()
end 'relay'

function main() returns ExitCode
	let n = 7
	let a = "lit{n} long enough to be a real heap string value"
	var b = relay(a).clone()
	b = "{b}x"
	print("{a} {b}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
lit7 long enough to be a real heap string value lit7 long enough to be a real heap string valuex
```

<!-- test: error.a-parameter-pushed-into-a-container-is-not-handed-back-as-an-element -->
A callee that keeps its parameter in a container has to own it: `launder` holds `p` borrowed, so the push is refused,
and the element `get` lends is no value of its own to hand back.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

typealias PointArray = Array with Point

function launder(p Point) returns Point
	var arr = PointArray.create(0)
	arr.push(p)
	return try arr.get(0) otherwise panic("an element was pushed")
end 'launder'

function main() returns ExitCode
	let a = Point.create(1)
	var b = launder(a)
	b.x = 99
	return try a.x as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:16:11: 'p' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'p.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3901: <fragment>:17:17: 'get' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-parameter-in-an-array-literal-is-not-handed-back-as-an-element -->
An array literal keeps its elements, so a borrowed parameter is not one of them, and the element `get` lends is no
value of its own to hand back.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

function launder(p Point) returns Point
	let arr = [p]
	return try arr.get(0) otherwise panic("the literal has one element")
end 'launder'

function main() returns ExitCode
	let a = Point.create(1)
	var b = launder(a)
	b.x = 99
	return try a.x as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:13:13: 'p' is borrowed, not owned, so it cannot be moved into an element of a literal; use 'p.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3901: <fragment>:14:17: 'get' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-copy-of-a-static-lets-record-handed-back-by-a-call-is-written-and-the-constant-is-unchanged -->
A `static let` record is data laid out in the image and never moves. `relay` hands back a copy of it, so the `var` made
from the call writes a record of its own and `Point.origin` still holds 1.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer

	static let origin = Point{x: 1}
end 'Point'

function relay(p Point) returns Point
	return p.clone()
end 'relay'

function main() returns ExitCode
	var b = relay(Point.origin)
	b.x = 99
	print("{b.x} {Point.origin.x}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
99 1
```

<!-- test: let-record-alias-of-a-parameter-bound-through-a-call -->
A `let` that aliases a parameter is still an immutable name, through a call as much as by name. `x` holds a
copy of the `String` `pass` hands back, so the append reaches the copy and `q` is read unchanged after it.
```maxon

function pass(s String) returns String
	return s.clone()
end 'pass'

function tagIt(p String)
	let q = p.clone()
	var x = pass(q)
	x = "{x}!"
	print("{q}\n")
end 'tagIt'

function main() returns ExitCode
	let n = 7
	var a = "lit{n}"
	tagIt(a)
	a = "{a}?"
	print("{a}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
lit7
lit7?
```

<!-- test: error.let-record-assigned-to-a-var-moves-it -->
Assignment into a `var` from a `let` moves the record, as a `var` binding does, so the later read of `a` is refused.

```maxon

typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

function main() returns ExitCode
	let a = Point.create(1)
	var b = Point.create(0)
	b = a
	b.x = 99
	return try a.x as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3102: specs/var-should-be-let/error.let-record-assigned-to-a-var-moves-it.maxon:18:13: use of moved value 'a': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: error.a-record-stored-into-a-field-is-not-read-through-its-old-name -->
A store into a field moves the record `a` names into it, so a read of `a` after the store is refused.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

type Box
	export var item as Point

	static function create(consumes item Point) returns Self
		return Self{item: item}
	end 'create'
end 'Box'

function main() returns ExitCode
	let a = Point.create(1)
	var box = Box.create(Point.create(0))
	box.item = a
	box.item.x = 99
	return try a.x as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3102: <fragment>:25:13: use of moved value 'a': its ownership moved to field 'item'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.let-record-bound-to-a-var-moves-it -->
Binding a `var` from a `let` moves the record, so a later read of the `let` is refused.

```maxon

typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

function main() returns ExitCode
	let p = Point.create(1)
	var q = p
	q.x = 99
	return try p.x as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3102: specs/var-should-be-let/error.let-record-bound-to-a-var-moves-it.maxon:17:13: use of moved value 'p': its ownership moved to another binding at an earlier bind or assignment; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-record-pushed-into-a-container-is-not-read-through-its-old-name -->
A push moves the record `a` names into the array, so a read of `a` after the push is refused, whatever is popped
back out.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

typealias PointArray = Array with Point

function main() returns ExitCode
	let a = Point.create(1)
	var arr = PointArray.create(0)
	arr.push(a)
	var e = try arr.pop() otherwise panic("one element was pushed")
	e.x = 99
	return try a.x as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3102: <fragment>:20:13: use of moved value 'a': its ownership moved to parameter 'value'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.an-element-get-lends-is-not-written-through-a-binding -->
`e` names an element `get` lends, so a write through it is refused: the element changes through the array, or
through a copy of its own.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

typealias PointArray = Array with Point

function main() returns ExitCode
	var arr = PointArray.create(0)
	arr.push(Point.create(1))
	let s = try arr.get(0) otherwise panic("an element was pushed")
	var e = try arr.get(0) otherwise panic("an element was pushed")
	e.x = 9
	return try s.x as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2013: <fragment>:19:2: 'e' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = e.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-field-moved-into-a-let-is-not-written-through-its-record -->
`let p = box.item` moves the record out of `box.item`, so a write through `box.item.x` is refused until `box.item`
is assigned again.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

type Box
	export var item as Point

	static function create(consumes item Point) returns Self
		return Self{item: item}
	end 'create'
end 'Box'

function main() returns ExitCode
	var box = Box.create(Point.create(1))
	let p = box.item
	box.item.x = 99
	return try p.x as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3102: <fragment>:23:2: 'box.item.x' lies inside 'box.item', which was moved into variable 'p' at line 22; assign 'box.item' again first
```

<!-- test: sibling-fields-do-not-alias -->
Two fields of one record are two places: an element read out of `pair.left` is no element of `pair.right`, so
writing through `dst` changes nothing the `view` `src` reads, and it still reads 3.
```maxon

typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

typealias PointArray = Array with Point

type Pair
	export var left as PointArray
	export var right as PointArray

	static function create() returns Self
		return Self{left: PointArray.create(0), right: PointArray.create(0)}
	end 'create'
end 'Pair'

function main() returns ExitCode
	var pair = Pair.create()
	pair.left.push(Point.create(3))
	pair.right.push(Point.create(4))
	let src = pair.left.get(0)
	var dst = (pair.right.get(0)).clone()
	dst.x = 9
	return try src.x as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: a-read-on-the-other-arm-is-not-after -->
A `let` read only on the other arm of an `if` is not read after a store on this one: no path runs both, so
the push is the `let`'s last use on its path and moves the record into the container.
```maxon

typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

typealias PointArray = Array with Point

function main() returns ExitCode
	let s = Point.create(1)
	var arr = PointArray.create(0)
	if arr.count() == 0 'writes'
		arr.push(s)
		var e = (arr.get(0)).clone()
		e.x = 9
		print("wrote {e.x}\n")
	end 'writes' else 'reads'
		print("read {s.x}\n")
	end 'reads'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
wrote 9
```

<!-- test: error.one-record-is-not-handed-to-two-fields -->
A record handed to a consuming parameter moves into it: handing `p` to the second field's parameter of the same call
is a use of a moved value.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

type Pair
	export var left as Point
	export var right as Point

	static function create(consumes left Point, consumes right Point) returns Self
		return Self{left: left, right: right}
	end 'create'
end 'Pair'

function main() returns ExitCode
	let p = Point.create(1)
	var pair = Pair.create(p, right: p)
	let l = pair.left
	pair.right.x = 9
	return try l.x as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3102: <fragment>:23:35: use of moved value 'p': its ownership moved to parameter 'left'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.one-record-is-not-stored-into-two-fields -->
The same when the program stores the record into the first field itself and then into the second.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

type Pair
	export var left as Point
	export var right as Point

	static function create(consumes left Point, consumes right Point) returns Self
		return Self{left: left, right: right}
	end 'create'
end 'Pair'

function main() returns ExitCode
	let p = Point.create(1)
	var pair = Pair.create(Point.create(0), right: Point.create(0))
	pair.left = p
	pair.right = p
	let l = pair.left
	pair.right.x = 9
	return try l.x as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3102: <fragment>:25:15: use of moved value 'p': its ownership moved to field 'left'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-let-a-closure-captured-is-read-when-the-closure-is-called -->
A closure that captures `s` takes ownership of it, so pushing `s` afterwards uses a moved value.
```maxon

typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

typealias PointArray = Array with Point

function main() returns ExitCode
	let s = Point.create(1)
	let f = function() gives s.x
	var arr = PointArray.create(0)
	arr.push(s)
	var e = (try arr.get(0) otherwise panic("an element was pushed")).clone()
	e.x = 9
	return try f() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3102: specs/var-should-be-let/a-let-a-closure-captured-is-read-when-the-closure-is-called.maxon:19:11: use of moved value 's': its ownership moved to the closure that captures it; copy what the closure reads of 's' into a 'let' before it and capture that, or make the closure in a function that is lent 's' by a parameter, which the closure borrows
```

<!-- test: a-var-written-only-through-a-callee-argument-is-needed -->
A `var` whose record is written only by a callee it hands a field of to a `mutates` parameter is written through:
`holder.bag` holds the pushed item.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Bag
	export var items as IntArray

	static function create() returns Bag
		return Bag{items: IntArray.create(0)}
	end 'create'
end 'Bag'

type Holder
	export var bag as Bag

	static function create() returns Holder
		return Holder{bag: Bag.create()}
	end 'create'
end 'Holder'

function fill(mutates bag Bag)
	bag.items.push(1)
end 'fill'

function main() returns ExitCode
	var holder = Holder.create()
	fill(holder.bag)
	return try holder.bag.items.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: a-let-written-only-through-a-callee-argument-is-written -->
A `mutates` parameter writes the record the `var` names where it stands, so the count read back through `holder` is 1.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Bag
	export var items as IntArray

	static function create() returns Bag
		return Bag{items: IntArray.create(0)}
	end 'create'
end 'Bag'

type Holder
	export var bag as Bag

	static function create() returns Holder
		return Holder{bag: Bag.create()}
	end 'create'
end 'Holder'

function fill(mutates bag Bag)
	bag.items.push(1)
end 'fill'

function main() returns ExitCode
	var holder = Holder.create()
	fill(holder.bag)
	return try holder.bag.items.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: a-loop-over-a-var-collection-writes-each-element-through-a-writing-parameter -->
A `for mutates` loop over a `var` collection lends each element to change, so `fill` writes every element where it
stands: both bags hold one item and the total is 2.
```maxon
typealias Integer = int(i64.min to i64.max)
typealias IntArray = Array with Integer

type Bag
	export var items as IntArray

	static function create() returns Bag
		return Bag{items: IntArray.create(0)}
	end 'create'
end 'Bag'

typealias BagArray = Array with Bag

function makeBags() returns BagArray
	var bags = BagArray.create(0)
	bags.push(Bag.create())
	bags.push(Bag.create())
	return bags
end 'makeBags'

function fill(mutates bag Bag)
	bag.items.push(1)
end 'fill'

function main() returns ExitCode
	var bags = makeBags()
	var total = 0 as Count
	for mutates bag in bags 'eachBag'
		fill(bag)
		total = try total + bag.items.count() otherwise panic("out of range")
	end 'eachBag'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: error.a-loop-over-a-let-collection-does-not-write-its-elements -->
A `let` collection is no place a loop may write: the element handed to the writing parameter is refused, and the
message asks for a `var`.
```maxon
typealias Integer = int(i64.min to i64.max)
typealias IntArray = Array with Integer

type Bag
	export var items as IntArray

	static function create() returns Bag
		return Bag{items: IntArray.create(0)}
	end 'create'
end 'Bag'

typealias BagArray = Array with Bag

function makeBags() returns BagArray
	var bags = BagArray.create(0)
	bags.push(Bag.create())
	bags.push(Bag.create())
	return bags
end 'makeBags'

function fill(mutates bag Bag)
	bag.items.push(1)
end 'fill'

function main() returns ExitCode
	let bags = makeBags()
	var total = 0 as Count
	for bag in bags 'eachBag'
		fill(bag)
		total = try total + bag.items.count() otherwise panic("out of range")
	end 'eachBag'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2013: <fragment>:30:8: 'bags.get(..)' cannot be changed because 'bags' is a let; declare it with 'var'
```
