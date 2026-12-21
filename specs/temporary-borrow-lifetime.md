---
feature: temporary-borrow-lifetime
status: stable
keywords: [ownership, borrow, temporary, lifetime, array, element, field, use-after-free]
category: type-system
---

# A borrow out of a temporary is read while the temporary lives

## Documentation

An expression whose result is bound to no name is a **temporary**: the statement that built it owns it, and the
statement's end is where it is freed. `get`, `first` and `last` lend the element the container KEEPS, and a managed
field read lends the field the box KEEPS, so a borrow out of a temporary points into heap the temporary owns:

```text
typealias Bytes = Array with ByteArray
let n = (try make().get(0) otherwise ByteArray.create(0)).clone()   // `make()` is a temporary
print("{n.count()}")                                                // reads the clone, never the freed array
```

A program reads such a borrow inside its statement, copying it out with `clone()` or reducing it to a scalar with
`count()` or `byteLength()`, and the answer is the element's: `make().get(0)` over an array holding five bytes is
**5**. The same holds wherever the statement sits (a loop body, a ternary arm, a `match` arm, the right-hand side of
an `or`, a `while` condition), where the temporary is built and released on the path that reached it, on every trip.

A binding of the borrow ITSELF, for a value that cannot be copied, would outlive the temporary and is refused: a
promise read out of a temporary array through `get` or `first` is E3927, and the fix the message names is to bind
the container to a variable first.

| written | what it reads |
|---|---|
| `make().pop()` / `make().remove(i)` | the element is MOVED out, so it is owned and outlives the container |
| `make().get(0)` on `Array with Integer` | a plain word is COPIED out |
| `let held = make()` then `held.get(0)` | the binding owns the container and drops it at its own scope exit |
| `makeHolder().name` | a managed field is lent, and read inside the statement |

## Tests

<!-- test: element-borrowed-out-of-a-temporary-array -->
`make()` builds an array of `ByteArray`, `get(0)` borrows the element, and the array is bound to no name. The element is cloned inside the statement and its five bytes are counted afterwards.
```maxon
typealias Bytes = Array with ByteArray

function make() returns Bytes
	var outer = Bytes.create(0)
	var inner = ByteArray.create(0)
	inner.push(1)
	inner.push(2)
	inner.push(3)
	inner.push(4)
	inner.push(5)
	outer.push(inner)
	return outer
end 'make'

function main() returns ExitCode
	let n = (try make().get(0) otherwise ByteArray.create(0)).clone()
	return try n.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: first-borrowed-out-of-a-temporary-array -->
`first()` is the same borrow through a different accessor.
```maxon
typealias Bytes = Array with ByteArray

function make() returns Bytes
	var outer = Bytes.create(0)
	var inner = ByteArray.create(0)
	inner.push(1)
	inner.push(2)
	inner.push(3)
	inner.push(4)
	inner.push(5)
	outer.push(inner)
	return outer
end 'make'

function main() returns ExitCode
	let n = (try make().first() otherwise ByteArray.create(0)).clone()
	return try n.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: last-borrowed-out-of-a-temporary-array -->
`last()`, the third borrowing accessor.
```maxon
typealias Bytes = Array with ByteArray

function make() returns Bytes
	var outer = Bytes.create(0)
	var inner = ByteArray.create(0)
	inner.push(1)
	inner.push(2)
	inner.push(3)
	outer.push(inner)
	return outer
end 'make'

function main() returns ExitCode
	let n = (try make().last() otherwise ByteArray.create(0)).clone()
	return try n.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: a-var-binding-of-a-borrow-out-of-a-temporary -->
The element is borrowed out of the temporary, cloned inside the statement, and the clone is bound and counted afterwards: five bytes.
```maxon
typealias Bytes = Array with ByteArray

function make() returns Bytes
	var outer = Bytes.create(0)
	var inner = ByteArray.create(0)
	inner.push(1)
	inner.push(2)
	inner.push(3)
	inner.push(4)
	inner.push(5)
	outer.push(inner)
	return outer
end 'make'

function main() returns ExitCode
	let n = (try make().get(0) otherwise ByteArray.create(0)).clone()
	return try n.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: a-diverging-otherwise-keeps-the-temporary-alive -->
The diverging `otherwise return 0` leaves the function from the error edge only. On the success edge the element is borrowed out of the temporary, cloned inside the statement and counted: five bytes.
```maxon
typealias Wide = int(i64.min to i64.max)

typealias Bytes = Array with ByteArray

function make() returns Bytes
	var outer = Bytes.create(0)
	var inner = ByteArray.create(0)
	inner.push(1)
	inner.push(2)
	inner.push(3)
	inner.push(4)
	inner.push(5)
	outer.push(inner)
	return outer
end 'make'

function count() returns Wide
	let n = (try make().get(0) otherwise return 0).clone()
	return n.count()
end 'count'

function main() returns ExitCode
	return try count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: a-borrow-out-of-a-temporary-inside-a-ternary-arm -->
A ternary ARM builds its temporary on one path only, and the clone of the borrowed element leaves the arm as the ternary's result, which is counted after it.
```maxon
typealias Bytes = Array with ByteArray

function make() returns Bytes
	var outer = Bytes.create(0)
	var inner = ByteArray.create(0)
	inner.push(1)
	inner.push(2)
	inner.push(3)
	inner.push(4)
	inner.push(5)
	outer.push(inner)
	return outer
end 'make'

function main() returns ExitCode
	let t = true
	let d = ByteArray.create(0)
	let n = ((try make().get(0) otherwise d).clone()) if t else d
	return try n.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: a-borrow-out-of-a-temporary-inside-a-loop-body -->
The temporary is built once per iteration of a loop body, and the clone of its element is counted on each of the four trips (3 + 3 + 3 + 3). A loop that kept every trip's array alive would leak under the leak check.
```maxon
typealias Wide = int(i64.min to i64.max)

typealias Bytes = Array with ByteArray

function make() returns Bytes
	var outer = Bytes.create(0)
	var inner = ByteArray.create(0)
	inner.push(1)
	inner.push(2)
	inner.push(3)
	outer.push(inner)
	return outer
end 'make'

function main() returns ExitCode
	var total = 0 as Wide
	for _ in 0 upto 4 'each'
		let n = (try make().get(0) otherwise ByteArray.create(0)).clone()
		total = try total + (n.count() as Wide) otherwise panic("out of range")
	end 'each'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
12
```

<!-- test: a-borrow-out-of-a-temporary-returned-out-of-the-frame -->
A function returns a clone of an element it borrowed out of a temporary array, and the caller counts the five bytes it received.
```maxon
typealias Bytes = Array with ByteArray

function make() returns Bytes
	var outer = Bytes.create(0)
	var inner = ByteArray.create(0)
	inner.push(1)
	inner.push(2)
	inner.push(3)
	inner.push(4)
	inner.push(5)
	outer.push(inner)
	return outer
end 'make'

function borrowOut() returns ByteArray
	return (try make().get(0) otherwise ByteArray.create(0)).clone()
end 'borrowOut'

function main() returns ExitCode
	let n = borrowOut()
	return try n.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: two-borrows-out-of-two-temporaries-in-one-statement -->
Two temporaries, each yielding its own borrow, in two consecutive statements: both elements are cloned and counted, and both arrays are released exactly once (2 + 3).
```maxon
typealias Wide = int(i64.min to i64.max)

typealias Bytes = Array with ByteArray

function make(n Wide) returns Bytes
	var outer = Bytes.create(0)
	var inner = ByteArray.create(0)
	for _ in 0 upto n 'fill'
		inner.push(1)
	end 'fill'
	outer.push(inner)
	return outer
end 'make'

function main() returns ExitCode
	let a = (try make(2).get(0) otherwise ByteArray.create(0)).clone()
	let b = (try make(3).get(0) otherwise ByteArray.create(0)).clone()
	return try a.count() + b.count() otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: the-same-temporary-yields-a-borrow-and-an-owned-value -->
`n` is a clone of the element borrowed out of one temporary, and `make().count()` reads the count of another: 5 + 1.
```maxon
typealias Bytes = Array with ByteArray

function make() returns Bytes
	var outer = Bytes.create(0)
	var inner = ByteArray.create(0)
	inner.push(1)
	inner.push(2)
	inner.push(3)
	inner.push(4)
	inner.push(5)
	outer.push(inner)
	return outer
end 'make'

function main() returns ExitCode
	let n = (try make().get(0) otherwise ByteArray.create(0)).clone()
	return try n.count() + make().count() otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: a-managed-field-borrowed-out-of-a-temporary-box -->
A managed FIELD read is the other borrow: `makeHolder().name` lends the field of a temporary box, and its clone is read after the statement.
```maxon
type Holder
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Holder'

function makeHolder() returns Holder
	return Holder.create("hello")
end 'makeHolder'

function main() returns ExitCode
	let s = makeHolder().name.clone()
	return try s.byteLength() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: every-match-arm-gives-a-borrow-out-of-its-own-temporary -->
Each arm builds its own box and gives a clone of the field it lends; each box is released at ITS arm's exit, on the edge that built it, and the text given out is read afterwards (5 and 2).
```maxon
typealias Wide = int(i64.min to i64.max)

type Holder
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Holder'

enum Pick
	first
	second
end 'Pick'

function makeA() returns Holder
	return Holder.create("aaaaa")
end 'makeA'

function makeB() returns Holder
	return Holder.create("bb")
end 'makeB'

function pickLength(p Pick) returns Wide
	let s = match p 'pick'
		first gives makeA().name.clone()
		second gives makeB().name.clone()
	end 'pick'
	return s.byteLength()
end 'pickLength'

function main() returns ExitCode
	return try pickLength(Pick.first) * 10 + pickLength(Pick.second) otherwise panic("out of range")
end 'main'
```
```exitcode
52
```

<!-- test: both-ternary-arms-give-a-borrow-out-of-their-own-temporary -->
The ternary twin of the case above: each arm builds its own box and gives a clone of its field, and the length of the text given out is read afterwards.
```maxon
typealias Wide = int(i64.min to i64.max)

type Holder
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Holder'

function makeA() returns Holder
	return Holder.create("aaaaa")
end 'makeA'

function makeB() returns Holder
	return Holder.create("bb")
end 'makeB'

function pickLength(t bool) returns Wide
	let s = makeA().name.clone() if t else makeB().name.clone()
	return s.byteLength()
end 'pickLength'

function main() returns ExitCode
	return try pickLength(true) * 10 + pickLength(false) otherwise panic("out of range")
end 'main'
```
```exitcode
52
```

<!-- test: a-borrow-out-of-a-temporary-inside-a-while-condition -->
A `while` condition is re-evaluated on every trip, so it builds a FRESH array each time, and each trip's array must be released on that trip: a condition that released only the last one would leak the others and exit 99 under the leak check. The loop runs 300 trips, so a per-trip leak is unmissable.
```maxon
typealias Wide = int(i64.min to i64.max)

typealias Bytes = Array with ByteArray

function make() returns Bytes
	var outer = Bytes.create(0)
	var inner = ByteArray.create(0)
	inner.push(1)
	inner.push(2)
	inner.push(3)
	outer.push(inner)
	return outer
end 'make'

function main() returns ExitCode
	var n = 0 as Wide
	while n < (try ((try make().get(0) otherwise ByteArray.create(0)).count() as Wide) * 100 otherwise panic("out of range")) 'loop'
		n = n + 1
	end 'loop'
	return try n / 100 otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: a-borrow-out-of-a-temporary-inside-a-short-circuit-right-hand-side -->
The right-hand side of an `or` runs only when the left side is false, which it is here, so the temporary it builds is borrowed from, counted and released on that path.
```maxon
typealias Bytes = Array with ByteArray

function make() returns Bytes
	var outer = Bytes.create(0)
	var inner = ByteArray.create(0)
	inner.push(1)
	inner.push(2)
	inner.push(3)
	outer.push(inner)
	return outer
end 'make'

function main() returns ExitCode
	let d = ByteArray.create(0)
	let ok = false or (try make().get(0) otherwise d).count() == 3
	return 7 if ok else 0
end 'main'
```
```exitcode
7
```

<!-- test: control-a-borrow-out-of-a-match-arms-payload-binding -->
**CONTROL.** A borrow out of an arm's PAYLOAD BINDING rather than out of a temporary: the scrutinee `w` owns the box and outlives the `let`, and the arm gives a clone of `h.name`.
```maxon
type Holder
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Holder'

union Wrap
	held(h Holder)
	nothing
end 'Wrap'

function makeWrap() returns Wrap
	return Wrap.held(Holder.create("hello"))
end 'makeWrap'

function main() returns ExitCode
	let w = makeWrap()
	let s = match w 'k'
		held(h) gives h.name.clone()
		nothing gives "zz"
	end 'k'
	return try s.byteLength() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: control-an-arm-giving-a-read-of-an-immutable-global -->
**CONTROL.** The arm holds a managed payload binding (`h`) and gives `A`, a `let`-declared top-level array that outlives every scope, so the arm's exit releases nothing the give points into. The program compiles and answers 1.
```maxon
typealias Wide = int(i64.min to i64.max)

let A = [1, 2, 3]

let B = [4, 5]

type Holder
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Holder'

union Wrap
	held(h Holder)
	nothing
end 'Wrap'

function makeWrap() returns Wrap
	return Wrap.held(Holder.create("hello"))
end 'makeWrap'

function pick() returns Wide
	let w = makeWrap()
	let xs = match w 'k'
		held(h) gives A if h.name.byteLength() > 0 else B
		nothing gives B
	end 'k'
	return try xs.get(0) otherwise 0
end 'pick'

function main() returns ExitCode
	return try pick() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: control-pop-out-of-a-temporary-is-an-owned-move-out -->
**CONTROL.** `pop()` MOVES the element out, so the result is owned and the array it left is dropped once: the count is 5.
```maxon
typealias Bytes = Array with ByteArray

function make() returns Bytes
	var outer = Bytes.create(0)
	var inner = ByteArray.create(0)
	inner.push(1)
	inner.push(2)
	inner.push(3)
	inner.push(4)
	inner.push(5)
	outer.push(inner)
	return outer
end 'make'

function main() returns ExitCode
	var array = make()
	let n = try array.pop() otherwise ByteArray.create(0)
	return try n.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: control-a-trivial-element-out-of-a-temporary-is-copied -->
**CONTROL.** A plain `Integer` element is a bare word COPIED out of the slot, so nothing lent can dangle.
```maxon
typealias Wide = int(i64.min to i64.max)

typealias Ints = Array with Wide

function make() returns Ints
	var outer = Ints.create(0)
	outer.push(41)
	return outer
end 'make'

function main() returns ExitCode
	let n = try make().get(0) otherwise 0
	return try n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
41
```

<!-- test: control-an-element-borrowed-out-of-a-bound-container -->
**CONTROL.** The identical read through a NAME: the binding owns the array and drops it at its own scope exit, once.
```maxon
typealias Bytes = Array with ByteArray

function make() returns Bytes
	var outer = Bytes.create(0)
	var inner = ByteArray.create(0)
	inner.push(1)
	inner.push(2)
	inner.push(3)
	inner.push(4)
	inner.push(5)
	outer.push(inner)
	return outer
end 'make'

function main() returns ExitCode
	let held = make()
	let n = try held.get(0) otherwise ByteArray.create(0)
	return try n.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: error.a-promise-read-out-of-a-temporary-array-is-refused -->
A promise element is owned by the array that holds it, and the array here is a temporary that ends with the statement. `get(0)` only lends the promise, so a binding of it would outlive the array that reclaims it, and a promise cannot be copied: the binding is refused, and the fix the message names is to bind the array to a variable first.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

function make() returns IntPromiseArray
	var s = IntPromiseArray.create(0)
	s.push(async plain())
	return s
end 'make'

function main() returns ExitCode
	let p = try make().get(0) otherwise panic("has one")
	return try (await p) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3927: <fragment>:20:14: 'p' is bound to what 'get' lends from this value, which ends with the statement, so 'p' would outlive it; 'Promise with Integer' cannot be copied ('Promise with Integer' owns a coroutine, which exactly one owner awaits), so bind the value to a variable first
```

<!-- test: error.a-promise-first-out-of-a-temporary-array-is-refused -->
`first()` lends the first element the same way `get` does, so a promise read out of a temporary array through it is refused for the same reason.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

function make() returns IntPromiseArray
	var s = IntPromiseArray.create(0)
	s.push(async plain())
	return s
end 'make'

function main() returns ExitCode
	let p = try make().first() otherwise panic("has one")
	return try (await p) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3927: <fragment>:20:14: 'p' is bound to what 'first' lends from this value, which ends with the statement, so 'p' would outlive it; 'Promise with Integer' cannot be copied ('Promise with Integer' owns a coroutine, which exactly one owner awaits), so bind the value to a variable first
```
