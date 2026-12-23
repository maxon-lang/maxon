---
title: Ownership & Borrowing
description: "Owners, moves, copies with clone(), borrowed and mutates parameters, destructors, freeze and share, constant data, and the ownership errors."
sidebar:
  order: 15
---

Every value of a record, a union with a payload, a `String`, a collection or a type parameter has exactly **one owner**:
a local, a parameter that took it, a field or element of another value, or a service's state. Any other access is a
**borrow**, which cannot outlive the call, the match or the loop that made it. The compiler checks this once per
function, at compile time; a correct program pays nothing at run time, and ordinary values carry no reference count.

Scalars (integers, floats, `bool`, payload-free enums) own nothing: they are copied wherever they go and never move.

## Moves

Binding a place to another name (`let b = a`), assigning it, returning it, storing it in a field, an element or a
union payload, passing it to a `consumes` parameter and putting it in an interface value **move** it. Using the old
name afterwards is **E3102**; assigning the variable again gives it a value again. A fresh value (a call, a literal)
needs no move.

Two names never reach one record, so a write through one is never seen through another. In the sample below, a
read of `a.x` after `var b = a` is **E3102** (`use of moved value 'a'`).

## Copies: `clone()`

`x.clone()` is a deep copy that every `Copyable` type has: a new box for each record inside `x`, and each union
held in a box ([Representation](/docs/language/enums-unions/#representation)), and a new buffer for each string, so the copy has an owner of its own and changes alone. No type declares a method named
`clone`. A value whose type is not `Copyable` has no `clone()` (**E3918**).

```maxon
typealias Coord = int(i64.min to i64.max)

type Point
	export var x as Coord
	export var y as Coord

	static function create(x Coord, y Coord) returns Point
		return Point{x: x, y: y}
	end 'create'
end 'Point'

function main() returns ExitCode
	let a = Point.create(1, y: 2)
	var b = a // a moves into b
	b.x = 99
	var c = b.clone() // an independent copy
	c.x = 5
	print("{b.x} {c.x}\n") // 99 5
	return 0
end 'main'
```

A call that stores its argument takes it: `Array.append(other)` moves `other`'s elements in, and `Map.insert`,
`Map.upsert` and `Set.insert` consume the key and the value. A caller that still needs the argument passes
`x.clone()`.

## Parameter Conventions

A parameter states how it takes its argument; the marker comes before the name. The caller writes no marker.

| Convention | The callee | The argument |
|------------|------------|--------------|
| none (`let`) | borrows it read-only | any value or place; it stays the caller's |
| `mutates` | borrows it to change it; the caller sees the change | a mutable place: a `var`, a `mutates` or `sets` parameter, or a field of `mutates self` through `var` fields |
| `consumes` | owns it, read-only like a `let` local (move it into a `var` to change it) | moves in |
| `sets` | must give it a value on every path that returns (**E3903**) | a variable declared with no value (**E3904** if it has one) |

A method's receiver is `self` (read-only), `mutates self`, `consumes self` or `destructs self` (see
[Destructors](#destructors)), written as the first parameter. `var x as T` declares a variable with no value; reading it
before every path has assigned it is **E3902**.

```maxon
typealias Total = int(0 to 1000000)

typealias TotalArray = Array with Total

function sum(values TotalArray) returns Total
	var total = 0 as Total
	for v in values 'v'
		total = try total + v otherwise total
	end 'v'
	return total
end 'sum'

function addOne(mutates values TotalArray)
	values.push(1)
end 'addOne'

function keep(consumes values TotalArray) returns TotalArray
	return values
end 'keep'

function start(sets values TotalArray)
	values = TotalArray.create(0)
end 'start'

function main() returns ExitCode
	var xs as TotalArray
	start(xs)
	addOne(xs)
	addOne(xs)
	print("{sum(xs)}\n") // 2
	let kept = keep(xs) // xs moves into keep
	print("{kept.count()}\n") // 2
	return 0
end 'main'
```

A parameter's convention is part of a function type: `function(mutates T)` and `function(T)` are different types.

## `let` Is a Read-Only Place

A `let` local, a `let` field, a `let` parameter and a match binding with no `mutates` are never changed through: a
store into a field of one, a `mutates self` method on it or passing it to a `mutates` parameter is **E2013**. Declare the
local `var` to change it, and mark the binding `mutates` ([Changing a Payload in Place](/docs/language/enums-unions/#changing-a-payload-in-place)). A
temporary is not changed either: `make().grow()` with a `mutates self` `grow` is **E2013**; bind the temporary to a `var`
first. `self` is never replaced, but a field of a mutable `self` may be. A `let` field, and every place inside it, is
read-only in a place that a method lends as well ([Returning a Borrowed Place](#returning-a-borrowed-place)).

## Borrows Are Second-Class

A borrow is a parameter, a match binding, a call argument, a borrowed result and a `let` bound to one. It is never
stored or returned as an owner: moving a borrow into a binding, a field, a `consumes` argument or the result is
**E3900**. A part of a collection's element, of a frozen value or of a temporary is not moved out either (**E3901**).
`clone()` is the fix for both: `let owned = first`, where `first` is a `let` bound to `try points.get(0) otherwise
panic("empty")`, is **E3900** (`'first' is borrowed, not owned … use 'first.clone()'`). There are no projection bindings such as `mutates r = a.f`.

**A read of an element lends it.** `get`, `first` and `last` of an array, a `Map`'s `get` and a cursor's `peek` lend
the element where it is; the collection still owns it, so the read neither copies nor moves it. A value that owns
nothing (a number, a `bool`, a payload-free enum) is read as a value. The lend has the caller's access to the
collection: through a `var` or a `mutates` collection the element may be changed in place, through a `let`, a `let`
field included, it is only read. An element leaves a collection only through a door that removes it: `pop`,
`remove(at)`, `swapRemove(at)` or `drain()`.

## A Lend Ends at Its Last Use

A `let` or `var` bound to a borrowed result (an element read, a `trim()` view, a method that `returns borrowed`) holds
what it was lent from until its last use on every path. The lender may change after that. A change before a later read
is **E3186** at the change, naming the line of the read:

```maxon
typealias Counts = Array with Count

function report(mutates counts Counts)
	let first = try counts.get(0) otherwise panic("empty")
	print("{first}\n")
	counts.push(2) // first is no longer used, so counts may change
	print("{counts.count()}\n")
end 'report'
```

Moving the `push` above the `print` of `first` is **E3186** (`'counts' is lent to 'first', which is still used at
line …`); copy what `first` is bound to with `.clone()`, or change `counts` after the last use. A `for` over a
collection, a match binding, a closure and a value that holds a borrow hold what they borrow for their whole scope.
A lend made from a temporary, such as `name().trim()`, cannot outlive its statement (**E3927**); a string literal is
no temporary.

A loop changes what it walks where the calls it makes would, and what was lent before the change is not read after it
(**E3186**), in the first statement of the body as in the next pass, after the loop and in the handler of a failure:

- a `for` over a type with the iteration protocol calls `createIterator()` once before the loop, `current()` ahead of
  each body, and `advance()` past each body and at each `continue`. Each that `mutates self` is a change there, so what
  the cursor lent may be read in the first pass where only `advance` changes it, and in any pass that lends it anew;
- a `for` over `drain()` takes an element out of the array ahead of each body;
- `for mutates` and `parallel` change an element where the body changes the variable. The iterations of a parallel loop
  run beside one another, so a change that one makes counts for every other.

A value moved out of a place takes effect the same way: the arms of a `match consumes` do not read what its subject
lent. What a value moved into an argument lent is read until the call takes the value, or until a way out of a failure
drops it (see [Values in Flight](#values-in-flight)). A literal, a record, a tuple, a union case, a list or a map, takes its
parts as a call takes its arguments: what a value moved into one part lent is read by the later parts, and not once the
literal is made.

## Returning a Borrowed Place

`returns borrowed T` gives the caller a place inside what it lent the function, rather than a value the caller owns.
Every `return` names a place rooted in a `let` or `mutates` parameter or in `self`: a field or an element at any
depth, or the result of another such call. A place in a value that the function owns, one made in it or a `consumes`
parameter, is **E3926**, and so is a place in a local but where the local stands for a place the caller lent (below).
A place in a `lazy` parameter is **E3986**. A method with a read-only receiver lends a place the caller may change only
if the caller may change the receiver and no `return` of the method reaches its place through a `let` field; a
`mutates self` method lends a place to be changed. A string literal, a cast and a `try` that gives a value on a failure
give what is only read, so a `mutates self` method returns none of them (**E3926**).

Where the function lends no place to be changed, it may also return two kinds of value that lie in no place the caller
lent:

- an `ArrayView` that borrows only what the caller lent: a view that the function makes of a parameter, and one that a
  local holds. The caller holds what the view borrows while it uses the result. A view that borrows through a `consumes`
  parameter, the view itself or one that a `consumes` record or tuple holds, is refused (**E3926**, and **E3927** as an
  item of a returned tuple): take the parameter by `let`;
- a scalar (a number, a `bool` or an enum case), which borrows nothing, so it may be made in the function or held in any
  local, and is given as its value.

A method whose every `return` names a place in `self` lends that place itself, a view or a scalar among them.

A value that such a function returns as an interface is put in a box, which leaves with the result, and is judged as the
value put in it: a scalar may always be, and any other where a `return` of it would be accepted.

A conditional or a `match` that a `return` gives is a `return` of each of its branches, nested ones too, and each
branch is held to these rules by itself: it is converted to the result type by itself, so the branches need no common
type, what a `return` would refuse is refused at that branch, and a branch that panics or throws gives nothing.
Anywhere else, such as a `let`'s initializer or an argument, a conditional or a `match` moves the value of the branch it
takes. A `try` that gives a value on a failure makes a conditional or a `match` inside it one value, which is
**E3926**: write the conditional or the `match` outside the `try`, and give each branch that can fail a `try` of its
own.

```maxon
typealias Names = Array with String

function either(names Names, first bool) returns borrowed String
	return (try names.get(0) otherwise panic("empty")) if first else (try names.get(1) otherwise panic("short"))
end 'either'

function main() returns ExitCode
	let names = ["alpha", "beta"] as Names
	print("{either(names, first: false)}\n") // beta
	return 0
end 'main'
```

A local stands for a place the caller lent, and is returned where that place could be:

- a `let` bound to a borrowed result, for what lends it;
- a name that a `let` destructuring declares, for its item of what is taken apart, and a name that a `var` one
  declares for an item that is a view;
- the variable of a `for`, for an element of what the loop walks, where the element lies there;
- a `var` bound to a borrowed result, for its initializer and every value stored in it.

A cursor, a view, or a record that only borrows, such as one that holds a view, stands for what it borrows: a place it
gives may be returned though the cursor is a local, but not inside a result that holds the cursor itself.

```maxon
typealias Names = Array with String

function longest(names Names) returns borrowed String
	var best = try names.get(0) otherwise panic("empty")
	for i in 1 upto names.count() 'each'
		if names.get(i).byteLength() > best.byteLength() then best = names.get(i)
	end 'each'
	return best
end 'longest'

function main() returns ExitCode
	let names = ["a", "three", "bc"] as Names
	print("{longest(names)}\n") // three
	return 0
end 'main'
```

Any other local is the function's own, and returning a place in it is **E3926**, whose message says what to write. So
is one in the variable of a `for mutates`, and one in any local of a method that lends a place to be changed, where a
copy would lose the change: return the call itself, or the element where it lies, by its index.

A function returns a tuple that a call lends, or an item of it (`return pair(b).0`), a view or an interface value among
them, where what it borrows was lent by the caller. Each item of a tuple written in a `return` is held to these rules. A
view among them that borrows from a local that owns what it holds, from a `consumes` parameter or from a value made
here is **E3927**, and one that borrows from a `lazy` parameter is **E3986**.

A binding of a `match` that does not consume its subject owns nothing, it stands for a part of the subject. So it, a
field of it or an element of it is returned where a place of the subject could be, however deep the matches nest. A
binding of `match consumes` is the arm's own, and returning a place in it as borrowed is **E3926**. A `mutates self` method lends
through a binding only where the binding is written `mutates`, and lends what lies behind the payload, a field or an
element of it; the payload itself only where its type names no type parameter and is
[held in place](/docs/language/memory-model/#values-and-records) (**E3926**).

```maxon
typealias Tags = Array with String

type Config
	export var host as String
	export var tags as Tags

	static function create(consumes host String) returns Config
		return Config{host: host, tags: Tags.create(0)}
	end 'create'
end 'Config'

union Slot
	filled(config Config)
	empty
end 'Slot'

type Server
	var slot as Slot

	static function create() returns Server
		return Server{slot: Slot.filled(Config.create("localhost"))}
	end 'create'

	function host() returns borrowed String
		match self.slot 'slot'
			filled(config) then return config.host
			empty then panic("no config")
		end 'slot'
	end 'host'

	function tags(mutates self) returns borrowed Tags
		match self.slot 'slot'
			filled(mutates config) then return config.tags
			empty then panic("no config")
		end 'slot'
	end 'tags'
end 'Server'

function main() returns ExitCode
	var server = Server.create()
	server.tags().push("eu") // changed where it lies in the union
	let count = server.tags().count()
	print("{server.host()} {count}\n") // localhost 1
	return 0
end 'main'
```

A `let` field is read-only wherever it is reached, and so is every place inside it: a field of it at any depth, an
element of an array it holds, a member of a tuple it holds, a union's or an `Option`'s payload. That holds for a path
the program writes and for a place a method lends. A lend gives its caller the access it would have to the place if it
named the place itself:

- A `mutates self` method lends a place to be changed, so it returns no place reached through a `let` field: **E3926**
  at the returned value. Declare the field `var`, or lend the place from a method with a read-only receiver, which
  lends it to be read.
- A `let` field selected from a place that a call lends is read-only, as the same selection from a variable is:
  **E2013** at the change (`h.first().letField = v`, `bump(h.first().letField)`), and **E3926** where a `mutates self`
  method returns it.
- A method with a read-only receiver that returns a place reached through a `let` field on any `return` lends what it
  returns only to be read, on whatever receiver it is called: a change through it is **E2013**.

The contents of a [frozen value](#frozen-values) selected from a lent place are frozen as well: a change of them is
**E3197**, and a `mutates self` method that returns them is **E3926**.

The caller's place borrows only what the function may return a place of, which the compiler reads from the function's
body: `s.trim(chars)` borrows `s` and not `chars`, so `chars` may be a temporary, or change while the result is used.
Where branches or the values stored in a `var` lie in different parameters, the result borrows each of those. Through an
interface or a type parameter, and where a `return` cannot be followed (a place in a view that a destructuring declares,
say), the result borrows every argument that could hold it. A function whose body starts to return a place in
another of its parameters can so make a caller of it fail to compile. A result that holds a borrow, such as an iterator,
is judged by the signature, and borrows every argument that could hold it, whatever the body does.

A tuple is lent only to be read, so a `mutates self` method or requirement does not return `borrowed` a tuple
(**E9000**). That holds too where a generic type's result is a type parameter that an instance binds to a tuple, which
the build reports for that instance. Lend each place of the tuple from a method of its own, or drop `mutates` to lend
the tuple to be read.

A place is changed through a lend only as the declared result's type, the exactness a `mutates` argument has. A method
with a read-only receiver that returns a place of another type (an `int` field as a `float`, a range as another
typealias, a subtype as its parent) gives the converted value, to be read only (**E2013** to change it), and a
`mutates self` method that does is **E3926**; declare the result with the place's type.

A method that returns what another such method lends is changed through where that one is, whatever order the two, their
types and their modules are declared in. A method that lends through itself, directly or through others, is only read.


```maxon
typealias Coord = int(i64.min to i64.max)

type Point
	export var x as Coord

	static function create(x Coord) returns Point
		return Point{x: x}
	end 'create'
end 'Point'

type Line
	export var start as Point
	export var finish as Point

	static function create(consumes start Point, consumes finish Point) returns Line
		return Line{start: start, finish: finish}
	end 'create'

	function first(mutates self) returns borrowed Point
		return self.start
	end 'first'

	function last() returns borrowed Point
		return self.finish
	end 'last'
end 'Line'

function main() returns ExitCode
	var line = Line.create(Point.create(1), finish: Point.create(2))
	line.first().x = 10 // assigned through the lent place
	let e = line.last() // a borrow: no copy
	print("{line.start.x} {e.x}\n") // 10 2
	return 0
end 'main'
```

A function value cannot have a borrowed result, so such a function is not passed as one: pass a closure that clones
the place.

## Changing Elements in a Loop: `for mutates`

`for x in xs` lends each element read-only, its fields included: changing `x` or a field of it in place is **E2013**,
whose message says the variable is a plain `for`'s and to write `for mutates`; assigning `x` itself is `'x' is a let and
cannot be reassigned`. `for mutates x in xs` lends each element to be changed in place, with no copy. A value assigned to
`x` is held to the element's type and converted to it as for a `var` of that type, here and in a `parallel` loop, so one that
does not fit is **E3005**. The array must be a
place the function may change (a `var`, a `mutates` parameter or a field of a mutable `self`); the marker on a range,
a view, a `String` or a temporary is **E3990**. The loop holds the array while its body runs, so a body that changes the
array itself is **E3186**.

```maxon
typealias Total = int(0 to 1000)

typealias Totals = Array with Total

function main() returns ExitCode
	var totals = Totals.create(0)
	totals.push(1)
	totals.push(2)
	for mutates t in totals 't'
		t = try t * 10 otherwise 0
	end 't'
	for t in totals 'u'
		print("{t}\n") // 10, then 20
	end 'u'
	return 0
end 'main'
```

## Exclusivity: No Two Names Reach One Place

A place is a local or parameter followed by fields and elements; two places overlap when one is a prefix of the other
(`a` and `a.f` overlap, `a.f` and `a.g` do not, two elements of one collection always do). The payloads of one case that
a `match` arm [binds `mutates`](/docs/language/enums-unions/#changing-a-payload-in-place) are places apart from each other. An argument passed
`mutates`, `consumes` or `sets` must not overlap any other argument of the call, the receiver included (**E3186**).
A place that an argument, an operand or the target of an assignment still borrows is not changed while the rest of the
statement is evaluated (**E3186**), and the same holds for a part of a tuple, of a record literal or of a case's payload
while the parts after it are evaluated: `(first(items), grow(items))` is refused.

```maxon error
typealias Counts = Array with Count

function main() returns ExitCode
	var xs = Counts.create(0)
	xs.append(xs) // E3186: 'xs' and 'xs' overlap, and 'xs' is passed mutates
	return 0
end 'main'
```

The fix is `xs.append(xs.clone())`. Operands are evaluated left to right, and an operand that only reads the place is
a value of its own before a later operand changes it, so `sum(s.byteLength(), b: put(s))` is accepted. A scalar read for
a `let` or `consumes` parameter is copied into the call first: `a.push(try a.get(0) otherwise 0)` is accepted for an
array of integers.

## Moving Fields Out and `match consumes`

A field of an owned value (a local, a `consumes` parameter, `consumes self`) can be moved out, at any depth. The local
is then partly moved: using it whole, or a field that overlaps the moved one, is **E3102**, while its other fields stay
usable. Assigning the field again makes the local whole again: after `let s = line.start`, `line.finish` is still
read, and `line.start = Point.create(3)` makes `line` whole. A part of a borrowed value is not moved out (**E3900**).

A plain `match` borrows its subject, so its payload bindings are borrows. An arm that moves a payload out (into a
`consumes` parameter or a destructor) needs `match consumes`, which takes the subject apart:

```maxon
typealias Size = int(0 to i64.max)

union Slot
	empty
	held(name String)
end 'Slot'

function keep(consumes name String) returns Size
	return name.byteLength()
end 'keep'

function take(consumes s Slot) returns Size
	match consumes s 's'
		empty then return 0
		held(name) then return keep(name)
	end 's'
end 'take'
```

With a plain `match s`, `keep(name)` is **E3900** (`'name' is borrowed, not owned`). While an arm runs, its subject is not
assigned, moved or passed `mutates` (**E3186**), and an arm that binds a payload `mutates` does not read it either
([Changing a Payload in Place](/docs/language/enums-unions/#changing-a-payload-in-place)).

## Closures and Coroutines

A closure moves a local it captures that owns its value (using the local afterwards is **E3102**) and borrows a
parameter, `self`, a match binding or a loop variable; a scalar is copied. A closure that borrows does not escape:
storing, returning or capturing it where it could outlive what it borrows is **E3925**. See [Closures](/docs/language/functions/#closures).
An `async` call lends its coroutine what it passes until the promise is awaited, rather than sharing it (see
[Concurrency](/docs/language/async/)).

## Destructors

A type that declares a destructor, a method whose receiver is `destructs self`, cannot be dropped: each value of it is
ended by calling one of its destructors, which moves the receiver in and ends it when the body returns, or is moved on.
Ending a scope, overwriting it or discarding it without either is **E3919**. A type with destructors is taken apart
(a field moved out) only inside its own destructors (**E3922**), and is not put in an interface value, which would drop
it (**E3919**). A destructor is how a type makes sure that something is done, such as a commit or a close. A value with
one that waits for a call is not dropped by a way out of a failure either (see [Values in Flight](#values-in-flight)).

```maxon
typealias Code = int(0 to 999)

type Txn
	var code as Code

	static function begin(code Code) returns Txn
		return Txn{code: code}
	end 'begin'

	function peek() returns Code
		return code
	end 'peek'

	function commit(destructs self)
		print("commit {code}\n")
	end 'commit'

	function rollback(destructs self)
		print("rollback {code}\n")
	end 'rollback'
end 'Txn'

function finish(consumes t Txn, ok bool)
	if ok 'ok'
		t.commit()
	end 'ok' else 'failed'
		t.rollback()
	end 'failed'
end 'finish'

function main() returns ExitCode
	let first = Txn.begin(1)
	print("peek {first.peek()}\n")
	first.commit()
	finish(Txn.begin(2), ok: false)
	return 0
end 'main'
```

Output: `peek 1`, `commit 1`, `rollback 2`. Leaving out `first.commit()` is **E3919** (`'first' still holds its
value at this 'return', which drops it, but 'Txn' cannot be dropped`). The library's open files, sockets and HTTP
exchanges are such types: a file is ended by its `close()`, which throws.

## Values in Flight

A value made for something that takes it, an argument or a part of a literal, is **in flight** until the taker runs. A
failure drops only what was computed inside its own `try`. In `take(Token.make(), n: try count() otherwise 0)` the token
is computed before the `try`, so it is still taken; in `try take(Token.make(), n: count()) otherwise ignore` it is
computed inside, so the failure drops it. What was computed before the `try` stays in flight while its handler runs, and
each way out of the handler drops what it leaves:

| Way out | What it drops |
| --- | --- |
| `throw`, or a failure that a `try` without `otherwise` passes on | what came into flight inside the `try` that catches it; everything in flight where it leaves the function |
| `return` | everything in flight but its own operand |
| `break`, `continue` | what came into flight since the loop or `match` they leave |
| `panic` | nothing: the process ends |

A handler block and its one-line form get one verdict.

- A way out that drops a value that cannot be dropped is **E3919**, so compute what can fail first, into a variable.
  `otherwise return 0` in place of the `0` above is refused.
- What a value moved into an argument or a part of a literal lent may be read by the later ones and in their handlers. Past
  the way out that drops the value, or the call or the literal that takes it, reading it is **E3186**, and an error thrown may
  not borrow from a value that is dropped before the error is handled (**E3927**). A literal that is itself an argument or a
  part waits for what takes it, with everything that moved into it.
- No other argument and no other part may hold what the value lent (**E3186**), since the two may part again: in
  `let (rows, at) = (table.rows, walk(first))`, where `first` is lent from `table.rows` and `walk` gives a cursor that borrows
  it, dropping `rows` would leave `at` reading freed memory.
- A value moved into a temporary that nothing takes, as in `(words, 5).1`, ends with the temporary, where the branch of a
  conditional, the arm of a `match`, the right operand of an `and` or an `or`, the condition or the statement that made it
  ends. What it lent is not read past that inside an argument or a part, and anywhere else not once the value has moved.
- A way out that drops a value while a coroutine still reads what it lent is **E3186**.

**A value in flight is alive while the handler waits or loops.** A program sees that where the value holds a promise or a
[`Reply`](/docs/language/async/#deferred-replies--reply). The coroutine goes on running, and is cancelled only when a way out drops the value,
as [any drop cancels it](/docs/language/async/#cancellation-and-dropped-promises): one that has started still runs to its end, and the way out
waits for it. The `Reply` fails its sender's `await` only then. A promise on its own cannot be dropped, so a way out that
leaves one in flight is **E3919**.

```maxon
typealias Count = int(0 to 1000)

enum Full implements Error
	full
end 'Full'

type Job
	export var steps as Promise with Count

	static function start() returns Self
		return Self{steps: async work()}
	end 'start'
end 'Job'

function work() returns Count
	print("working\n")
	return 1
end 'work'

function freeSlot() returns Count throws Full
	throw Full.full
end 'freeSlot'

function run(consumes job Job, slot Count)
	print("running in slot {slot}: {await job.steps}\n")
end 'run'

function main() returns ExitCode
	run(Job.start(), slot: try freeSlot() otherwise 'none'
		sleep(10) // the coroutine runs while the handler waits
		print("no slot\n")
		return 1 // drops the job, which cancels its promise
	end 'none')
	return 0
end 'main'
```

It prints `working`, then `no slot`, and exits with 1.

## `Copyable` and `Droppable`

`Copyable` and `Droppable` are built-in interfaces with no methods. They are structural: a type has them unless
something takes them away, and no declaration implements them.

- A type loses `Copyable` by `is noncopyable` after its name (`type Ticket is noncopyable`), or by a field or payload
  that lacks it. A promise, the owner of a service and the state of one are not `Copyable`.
- A type loses `Droppable` by declaring a destructor, or by a field or payload that lacks it.

A generic body is checked once, so it copies a value of its type parameter only under `where T implements Copyable`
(**E3918** otherwise) and lets one die only under `where T implements Droppable` (**E3919** otherwise). A method may
add the bound for itself, so one container serves both kinds of element:

```maxon
type Holder uses T
	var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'

	function copyItem() returns T where T implements Copyable
		return item.clone()
	end 'copyItem'
end 'Holder'

function pick(consumes a T, consumes b T, first bool) uses T returns T where T implements Droppable
	return a if first else b
end 'pick'

function main() returns ExitCode
	let h = Holder.create("kept")
	let copy = h.copyItem()
	let q = pick("one", b: "two", first: false)
	print("{copy} {q}\n") // kept two
	return 0
end 'main'
```

`pick` drops the argument it does not return, so without its bound both arms are **E3919**.

## Values That Hold a Borrow

A cursor, an iterator, a view of an array (`ArrayView with T`, an array's `slice`) and a view of a `String` (a slice,
`trim()`) borrow what they were made from and own nothing. So does every record, union, tuple or collection that holds
one. Such a value is bound to a local, which holds what it borrows for its scope, and passed to any parameter; it is
returned only where everything it borrows was lent by the caller. It does not borrow a temporary, is not captured by a
closure that escapes, put in an interface value or used as a type argument (**E3927**). A cursor is the buffer and an
index; nothing is counted. A union case with no payload holds no borrow, though another case of its union does.

A record, a tuple or a union that holds a borrow and owns storage as well, such as a view beside an array of its own, lends
itself too, since what is made from it may lie in either: the result does not outlive it (**E3927**), and it is not changed
while the result lives (**E3186**).

A variable, a field of it or `self` is not given a value that borrows that same variable, `self.shown = self.items.slice(..)`
among them (**E3927**): a later change of `items` would free what `shown` points into. A view may be given a part of itself,
`p.rest = p.rest.slice(..)`, which borrows what `rest` borrows and nothing of `p`.

An error that holds a borrow borrows what a result of the failing call that holds one would, whatever the function does
with its arguments, and a thrown one what its value borrows: the name a handler gives it holds those borrows while the
handler runs (**E3186** for a change of them there), an error that the handler names, whether it uses the name or not,
does not borrow a value declared inside the `try`, which has ended by then, nor the fallback of a `try` in a block
inside it, such as a handler's block or an arm of a `match consumes`, and an
error is passed on to the caller only where the caller lent everything it borrows (**E3927**). A handler that
names no error cannot read it, so there the error may borrow what the `try` declares, and the handler may change it.
A binding of a match, the variable of a `for` and a `let` bound to a borrowed result borrow what they stand for. Where
the loop makes a cursor that owns storage of its own, the element may lie in the cursor, so the variable ends with the loop.

Calling a function value lends it, as calling a method lends the receiver: what the call gives, or writes into a
`mutates` argument, borrows the function value, whose closure may hold what it gives. So the result does not outlive the
function value (**E3927**), and the function value is not changed while the result lives (**E3186**). A function value
made in the statement, as in `make()()`, is a temporary. A named function, a constant function value, a closure that
captured nothing but copies of scalars and a `let` bound to one of these own nothing to point into, and lend nothing; one
in a field, an element or a `var` lends whatever it holds. A closure gives a variable it captured only what that variable
already borrows (**E3927**).

A value that no variable names still holds what it borrows while it is used. A `for` over a cursor that a call gives,
`for x in walkOf(items)`, holds `items` for the whole walk, so changing it in the body is **E3186**. A branch of a
conditional, an arm of a match, either side of a `try` that gives a value and the argument of a lazy parameter drop what
they make, so what they give borrows none of it (**E3927**). The same holds for the fallback of a `try` that lends a
place, while the place it lends on a success may lie in a temporary, which lasts the statement. A view of a constant of the executable's data borrows
nothing.

## Frozen Values

A frozen value is immutable and may have any number of owners on any number of threads. Its type is `frozen with T`,
a different type from `T`:

| Written | Means |
|---------|-------|
| `freeze(x)` | consumes `x` and gives a `frozen with T`; `T` must be `Droppable`, and must not be a plain value (**E3910**) |
| `share(f)` | another owner of the frozen value `f`; its count goes up by one |
| `thaw(f)` | an owned, mutable deep copy of the contents (`T` must be `Copyable`) |

The contents are lent, never given: reading a field, calling a method with a read-only receiver, reading an element,
matching, interpolating and passing the value to a `let` parameter of type `T` all see the contents. Assigning
through it, passing it `mutates` or `consumes`, or calling a `mutates self` or `consumes self` method is **E3197**,
whose message says to change a copy made by `thaw`. That holds where the frozen value is selected from a place that a
call lends, and a `mutates self` method lends nothing out of its contents (**E3926**). The same holds for its elements,
however they are reached: a `for mutates` over it, a change through a loop's variable, and a change of what `get`
lends from it are **E3197**. A `T` where a `frozen with T` is wanted, or the reverse, is
**E3005**, as is a conditional or match that joins frozen and fresh data. `clone()` of a frozen value is a `share`, not
a new value.

```maxon
typealias Coord = int(i64.min to i64.max)

type Point
	export var x as Coord

	static function create(x Coord) returns Point
		return Point{x: x}
	end 'create'
end 'Point'

type Shelf
	export let origin as frozen with Point

	static function create(consumes origin frozen with Point) returns Shelf
		return Shelf{origin: origin}
	end 'create'
end 'Shelf'

function show(p Point)
	print("{p.x}\n")
end 'show'

function main() returns ExitCode
	let origin = freeze(Point.create(2))
	show(origin) // a let parameter reads the contents
	let shelf = Shelf.create(share(origin))
	var copy = thaw(origin)
	copy.x = 5
	print("{origin.x} {shelf.origin.x} {copy.x}\n") // 2 2 5
	return 0
end 'main'
```

A frozen value has one atomic count however many objects it holds, and nothing can be added to it after the `freeze`,
so no cycle of frozen values can be made. What it holds must be able to cross between threads (**E3171**). It keeps the
conformances of `T` for requirements that only read their receiver, so a `Map` takes frozen keys.

## Constant Data

A top-level `let` and a `static let` are constants: their initializer calls nothing but a literal factory (a static
`create`-style function whose body is one `return Self{...}`, where neither it nor its type is generic and it throws
nothing, `create` of an `Array` or a `FixedArray`, or a union
case), and anything else is **E3220**. The type such a call is made on is judged as the type, however it is written:
by its name, by a typealias or as `Owner.member` (`Catalog.Items.create(0)`). A constant that is a box known before
the program runs lies in the executable's read-only data; `let x = CONST` lends it, so the local owns nothing, and a `var`, a `consumes` argument or `.clone()`
takes a copy. String literals with nothing interpolated are likewise bytes of the executable and borrow nothing.

```maxon
let Greeting = "hello"

let Magic = b"MXN1"

function main() returns ExitCode
	let m = Magic
	var own = Magic.clone()
	own.push(0)
	print("{Greeting} {m.count()} {own.count()}\n") // hello 4 5
	return 0
end 'main'
```

An array or map literal bound by a local `let` is a fresh value like any other, not a shared image.

A constant of one number that a branch gives, `let x = 1 if limit > 5 else panic("x")`, is built where it is
read, as is every constant that names it: a branch that panics does so there.

## Shared Mutable State Lives in a Service

There is no module-level mutable state: a top-level `var` is a syntax error. State that more than one thread changes
is the state of a [service](/docs/language/async/#services--spawn), which owns it, lends it to no other code
([A Service's State](/docs/language/async/#a-services-state)) and changes it one message at a time; states that share
an invariant belong to one service, whose message changes them together. A message's argument moves to the service
and its reply moves back; a frozen value is shared. A reader that needs a setting on a hot path keeps its own copy and
takes changes by message. A `parallel` loop's iterations each change their own element (see
[Concurrency](/docs/language/async/)).

Maxon's old shared-state forms are not in this compiler and will not return: there is no `acquire` and no cown, no
`SharedValue`, no program-wide `default` registry, and no `isolated`, `immutable`, `modify`, `swap`/`merge` or
`unique` (a type opts out of copying with `is noncopyable` and out of dropping with a destructor).

## Ownership Errors

| Code | Meaning |
|------|---------|
| **E2013** | a change through a `let`, a read-only borrow, a temporary or a plain `for` variable |
| **E3005** | a frozen value where its contents are wanted, or the reverse |
| **E3102** | use of a moved value |
| **E3171** | a frozen value holds what cannot cross between threads |
| **E3186** | two arguments reach one place, a place is changed while it is lent, or a `match` subject is used in an arm that binds a payload `mutates` |
| **E3197** | a change or a consuming call through a frozen value |
| **E3900** | a borrowed value moved to where it would be owned |
| **E3901** | a part moved out of a value that stays in use (an element, a frozen value's contents, a temporary) |
| **E3902** | a variable read before it has a value |
| **E3903**, **E3904** | a `sets` parameter not given a value on every path, or an argument for one that already has a value |
| **E3910** | `freeze` of a plain value |
| **E3918** | a copy of a value that is not `Copyable` |
| **E3919** | a value that is not `Droppable` dropped instead of ended or moved on |
| **E3922** | a value with destructors taken apart outside them |
| **E3925** | a closure that holds a borrow escapes it |
| **E3926** | a `returns borrowed` function returns something that is not a place it was lent |
| **E3927** | a value that holds a borrow outlives what it borrows |
| **E3990** | `for mutates` over something it cannot lend to be changed |
