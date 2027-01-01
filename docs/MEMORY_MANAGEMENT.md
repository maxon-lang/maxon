# Memory Management

This document describes how Maxon's compiler manages memory. A value has **one owner**, and the owner's scope ends it: the compiler decides at compile time where every value is dropped and emits the drop there. There is no garbage collector, no scope frames, no tracing and no reference count on ordinary values; the counts that remain are the one count of a frozen value, the count of a function value that captures something and the services' own bookkeeping. Memory safety is checked by the compiler (regions, ownership and exclusivity), not by run-time checks of the owner's access.

## Overview

```maxon
typealias Coord = int(-1000 to 1000)

type Point
	export var x as Coord
	export var y as Coord

	static function create(x Coord, y Coord) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function show(p Point)
	print("{p.x},{p.y}\n")
end 'show'

function bump(mutates p Point)
	p.x = 5
end 'bump'

function keep(consumes p Point) returns Point
	return p
end 'keep'

function main() returns ExitCode
	var a = Point.create(1, y: 2)
	let b = a.clone()
	bump(a)
	show(a)
	show(b)
	let c = keep(a)
	show(c)
	return 0
end 'main'
```

Output:

```stdout
5,2
1,2
5,2
```

`a` owns its point. `a.clone()` is a second, independent point that `b` owns. `bump` borrows `a` to change it, `show` borrows to read, and `keep(a)` gives the point to the callee, which returns it to a new owner, `c`. At the end of `main` the owners `b` and `c` drop their points. `a` has moved and drops nothing.

A value of a record, union, `String` or type-parameter type has one owner. Every other access is a borrow that cannot outlive the call or match that made it. The rules are in [LANGUAGE_REFERENCE.md](LANGUAGE_REFERENCE.md); this document is about what they mean for memory.

## What Lives Where

| Type | Where it lives |
|------|----------------|
| Primitives (`int`, `bool`, `float`, `Byte`), enums without payloads | In registers, stack slots and fields; never dropped |
| A record of words that has no destructor | Held in place by a function (no allocation): a literal, a `.clone()`, a local, a parameter, a result, an array element and a field of a record allocate nothing |
| A union whose cases carry nothing or one heap value | Often one word, with no box of its own ([Representation](LANGUAGE_REFERENCE.md#representation)) |
| A union of one `bool`, enum or number and empty cases that its bytes have spare patterns for, of an empty case and one of these, or of numbers of which one is wider than 4 bytes | In place, in one word or two, with no box ([Representation](LANGUAGE_REFERENCE.md#representation)) |
| Other records and unions | A box on the heap, freed by its owner's drop |
| `String` | Two words in place (see [Strings](#strings)) |
| `Array with T` | A header and a buffer of elements; an array that a function only reads and writes, and lends no further than calls that leave it where it is, lives in the function's frame |
| Closures | Own what they capture, or borrow what they read without escaping |
| Frozen values | One heap value with one count, however many threads hold it |
| Services | A record owned by the runtime, reached through handles |

The heap is a page heap with per-thread size classes, in the manner of Go's. `HeapStats` (module `heap`) reports the allocations made, freed and live and their bytes, for the calling green thread and for the process.

## Ownership Rules

### Moves

Binding a place (`let b = a`), assigning it, passing it to a `consumes` parameter, returning it, and storing it in a field or a union payload move it. Using the old name afterwards is `E3102`:

<!-- within:
typealias Coord = int(-1000 to 1000)

type Point
	export var x as Coord

	static function create(x Coord) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

function main() returns ExitCode
	...
	return 0
end 'main'
-->
```maxon error
let a = Point.create(1)
let b = a
print("{a.x}\n") // E3102: use of moved value 'a'
```

A scalar is copied and never moves, and a fresh value (a call, a literal) needs no move. Assigning a variable again gives it a value again. A field of an owned value moves out like a whole one, and the rest of the value is dropped at its end. Where two paths meet, a value is gone if either path lost it.

### Conventions

A parameter takes its argument in one of four ways, written before the name:

| Convention | Meaning |
|------------|---------|
| none (`p Point`) | An immutable borrow: the callee reads, the caller keeps ownership |
| `mutates p Point` | A mutable borrow: the caller sees the change and passes no marker |
| `consumes p Point` | The callee owns the argument and drops it or moves it on |

A method's receiver is `self`, `mutates self`, `consumes self` or `destructs self`. A `consumes` parameter is owned but not mutable; move it into a `var` to change it.

### Borrows are second-class

A borrowed value (a `let` or `mutates` parameter, a `match` binding of a payload, anything reached through one) cannot be moved anywhere: a binding, a field or a `consumes` argument is `E3900`. An element of a collection, which the collection owns, and a part of a frozen value or of a temporary are not moved out either (`E3901`). `clone()` is the fix for all of them.

A borrow lasts until the borrowed value is read for the last time on every path. Changing the lender before a later read of the borrow is `E3186`, which names the line of the read. No two names reach one place in a call: a place passed `mutates` or `consumes` overlaps no other argument, and a place a call or an assignment holds while the rest of it is evaluated is not changed meanwhile (`E3186`). Every value has one owner, so what two names would share is a copy: `s.append(s)` is written `s.append(s.clone())`.

### Reads lend, copies are explicit

`get`, `first` and `last` of an array and a `Map`'s `get` lend the element where it is, which the collection still owns. Through a `var` or a `mutates` collection the lend can be changed in place (`try boxes.get(i).n = v`); through a `let` it is read only (`E2013`). The collection is not changed while a lend of it lives (`E3186`). A copy is written `.clone()`; a value that owns nothing (an integer, a `Byte`, a `Bool`, a payload-free enum, a float) is read as a value. A function can return a borrowed place with `returns borrowed T`, whose every `return` names a place in what the caller lent it.

A `for` lends each element read-only. A loop that changes its elements says so, `for mutates x in xs`, and then each change reaches the element where it stands, with no copy.

A `match` arm that changes a payload says so too, `port(mutates p) then p.wait()`: the change reaches the payload where it stands, and the arm does not use the subject (`E3186`).

### Clone

```maxon
type Tag
	export var label as String

	static function create(label String) returns Self
		return Self{label: label.clone()}
	end 'create'
end 'Tag'

function main() returns ExitCode
	let a = Tag.create("first")
	var b = a.clone()
	b.label = "second"
	print("{a.label} {b.label}\n")
	return 0
end 'main'
```

`clone()` is a deep copy that every type has, so no type declares a method `clone`: it allocates a new box for each record inside the value, and each union held in a box, and a new string for each string that is not a literal, so every value has an owner of its own to free it. A value whose type is not `Copyable` has no `clone()` (`E3918`). A call that stores its argument moves it in: `Array.append(other)` consumes `other`, and a `Map` or `Set` insert consumes the key, the value and the element; a caller that goes on using them writes `.clone()`. `maxon fix --choices` writes the missing copies.

### Containers

| Operation | Effect |
|-----------|--------|
| `arr.push(item)` | `item` moves into the array, which owns it |
| `arr.get(index)` | lends the element; the array still owns it |
| `arr.pop()`, `arr.remove(at)`, `arr.swapRemove(at)` | the element moves out to the caller |
| `arr.set(index, value)` | the old element is dropped, the new one moves in |
| `arr.clear()` | every element is dropped |
| `arr.append(other)` | `other` is consumed and its elements move in |
| `arr.drain()` | every element moves out, in order |
| Array dropped | each element is dropped, then the buffer is freed |

An array's `slice` is a view of the buffer, not a copy, and keeping one past the array's change is refused by the exclusivity rule above.

## Strings

A `String` is two words in place. A String of 1 to 15 bytes holds its bytes in those words and needs no buffer. A longer one holds the address of its bytes, and a word that holds its length, an ASCII bit, an owned bit and a view bit. A longer literal points into the executable's read-only data; it owns nothing and its drop does nothing. A longer interpolation owns a heap buffer, freed by the String that owns it.

`sliceBytes`, `slice`, `sliceLength`, `trim`, `trimStart` and `trimEnd` give a **view** of the bytes of the String they are called on, made with no allocation and no copy. A view is read, compared, interpolated, sliced again and bound to a `let` or a `var`, which holds the String it views until its last use. Storing it in a field or an element, returning it or passing it `consumes` is refused (`E3900`, or `E3901` for a view expression stored straight into a field), and changing or moving the String while a view of it lives is `E3186`. The fix of each is `.clone()`, which copies the viewed bytes into a String of its own.

## Drops

Lowering emits a drop wherever the ownership rules free a value:

- the end of a block, on every way out of it (fallthrough, `return`, `break`, `continue`, `throw`), drops the locals the block owns, newest first, with the temporaries of each statement dropped when the statement ends;
- an assignment drops the value the variable held, a field or an element that is assigned drops its old value, and a value that is discarded or removed without a new owner is dropped at once;
- a value that moved is gone from its place, and a drop of an empty place does nothing, so one drop at the end of a scope serves every path to it.

A drop routine is generated for each concrete type: it drops the fields of a record, the payload of the case a union holds and each element of an array, then frees the box, where the value has one of its own. The routine of a type that contains itself (a list, a tree) calls itself down the value. A record's fields are dropped in the order they are declared in, with one exception: in a type that leads back to itself through records, tuples, unions and `frozen` values alone, the last part that does is dropped last, after the box is freed. The routine loops on that part, so a chain of any length is freed without using more stack, and `clone()` copies one the same way. Such a type takes a stack frame for each level along its other parts, and so does a chain held through arrays, interface values or closures, so a value millions of levels deep that way ends in `panic: stack overflow` when it is dropped or cloned. A record that owns nothing needs no routine; a scalar and an enum are never dropped.

A drop routine never waits. The drop of a promise cancels its coroutine and queues it, and the code that dropped the value waits for every coroutine queued, and drops what each gave, once the whole value has been dropped ([Cancellation and Dropped Promises](LANGUAGE_REFERENCE.md#cancellation-and-dropped-promises)).

### Destructors

A type that declares a destructor, a method whose receiver is `destructs self`, opts out of being dropped: it cannot be forgotten, so a value of it is ended by calling a destructor or moved on, and ending a scope, overwriting it or discarding it without either is `E3919`. A destructor ends its receiver where its body ends. A type that cannot be copied says `is noncopyable`. `Copyable` and `Droppable` are structural bounds, so a generic body that copies a value of its type parameter needs `where T implements Copyable`, and one that lets one die needs `where T implements Droppable`. An open file, a socket and the owner of a service are such values, and their `close` or end is what ends them.

```maxon
type Ticket is noncopyable
	var number as Count

	static function issue(n Count) returns Self
		return Self{number: n}
	end 'issue'

	function redeem(destructs self)
		print("redeemed {self.number}\n")
	end 'redeem'
end 'Ticket'

function main() returns ExitCode
	let t = Ticket.issue(7)
	t.redeem()
	return 0
end 'main'
```

## Cycles

A value has one owner, so a reference cycle cannot be made, and none needs a weak reference or a tracing collector. The types do not ensure this, since a type may contain itself. The ways a value is made and changed do:

- A value is built from values that already exist, each moved or copied into it, so no part of a new value is the value.
- A value moved into a place leaves where it was, so it cannot be moved into itself. `a.next = Next.node(a)` uses `a` after it moved (`E3102`), `root.children.push(root)` reaches one place through two names (`E3186`), and after `a.next = Next.node(b)` the name `b` is gone, so `b.next = Next.node(a)` is `E3102`.
- A borrowed value is not stored (`E3900`), so `self` or a part of a value cannot be put back inside it.
- A closure owns what it moves in, which leaves where it was (`E3102`), and one that borrows what it captured cannot be kept past the borrow (`E3925`).

What a value holds is therefore always a tree beneath its one owner.

```maxon error
union Next
	last
	node(value Node)
end 'Next'

type Node
	export var next as Next

	static function create() returns Self
		return Self{next: Next.last}
	end 'create'
end 'Node'

function main() returns ExitCode
	var a = Node.create()
	// E3102: use of moved value 'a'
	// E3186: 'a.next' is the target of an assignment whose value is still being computed
	a.next = Next.node(a)
	return 0
end 'main'
```

A type may contain itself whenever a value of it can exist ([Recursive Types](LANGUAGE_REFERENCE.md#recursive-types)): in a union with a case that holds none of it, in an array or another collection, or in an interface or function value. The drop routine frees the whole tree of values.

```maxon
typealias Folders = Array with Folder

union FolderLink
	unlinked
	target(folder Folder)
end 'FolderLink'

type Folder
	export var name as String
	export var children as Folders
	export var link as FolderLink

	static function create(consumes name String) returns Self
		return Self{name: name, children: Folders.create(0), link: FolderLink.unlinked}
	end 'create'
end 'Folder'

function main() returns ExitCode
	var root = Folder.create("root")
	root.children.push(Folder.create("sub"))
	root.link = FolderLink.target(Folder.create("other"))
	print("{root.children.count()}\n")
	return 0
end 'main'
```

A type no value of which can exist, since making one needs another first, is `E4014`:

```maxon error
// E4014: no value of 'Node' can exist: making one needs another first (via Node → next: Node)
type Node
	export var next as Node
end 'Node'

// E4014: no value of 'A' can exist: making one needs another first (via A → b: B → a: A)
type A
	export var b as B
end 'A'

type B
	export var a as A // on the cycle of 'A', which is refused once, at 'A'
end 'B'
```

A service's state may hold its own handle anywhere, because a handle owns nothing.

## Frozen Values

A value that threads share is frozen. `freeze(x)` takes `x` and gives a `frozen with T`, an immutable value that any number of threads hold at once; `share(f)` is another owner of the same frozen value; `thaw(f)` is an owned, mutable deep copy of what it holds.

```maxon
type Doc
	export var title as String

	static function create(consumes title String) returns Self
		return Self{title: title}
	end 'create'
end 'Doc'

function show(d Doc)
	print("{d.title}\n")
end 'show'

function main() returns ExitCode
	let shared = freeze(Doc.create("report"))
	let other = share(shared)
	show(shared)
	var mine = thaw(other)
	mine.title = "copy"
	show(mine)
	return 0
end 'main'
```

There is **one count per frozen value**, however many objects it holds: the last owner drops it. A frozen value is built from an owned value that was given up by `freeze`, so nothing can be added to it afterwards, the counts form a DAG and no cycle of frozen values can be made. Its contents are lent and never given: reading a field, calling a method whose receiver is `let` and passing it to a `let` parameter see the contents; assigning through it, a `mutates` argument or a `consumes` parameter is `E3197`, and taking a part out is `E3901`. `frozen with T` and `T` are different types (`E3005`), so a conditional that joins frozen and fresh data is refused. `clone()` of a frozen value is a `share`.

## Services

State that threads share lives in a service. A service has **one owner**, `spawn` gives a `T.owner`, a linear value that is never copied (`clone()` is `E3918`), never crosses to another thread and never silently dropped: the scope that holds it ends it with `o.stop()`, or moves it on, else `E3919`. `o.handle` gives handles, a word each, that keep nothing alive: a send through one to an ended service fails with `serviceStopped`.

A service says on its declaration what a stop does with the messages still queued, and so with what they hold: `service Log has stopPolicy Drain` runs them, `service Cache has stopPolicy Discard` drops them, [a policy of the program's own](LANGUAGE_REFERENCE.md#a-stop-policy-of-your-own) decides for each, and every service names one. `o.stop()` returns once the service has ended; in a service's code it returns at once, and that service ends only after the child. A queued message owns its arguments. Where the stop policy may drop a message and one takes a value that cannot be dropped, the message has a second body, `end 'take' unrun 'dropped'` ... `end 'dropped'`, which runs in place of the first where a stop drops it and ends the value, so no stop loses one (see [The Unrun Body](LANGUAGE_REFERENCE.md#the-unrun-body)).

```maxon
service Counter has stopPolicy Drain
	var total as Count

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, n Count)
		self.total = try self.total + n otherwise return
	end 'add'

	export function report()
		print("{self.total}\n")
	end 'report'
end 'Counter'

function main() returns ExitCode
	let counter = spawn Counter.create()
	try counter.add(5) otherwise panic("a running service takes the send")
	try counter.report() otherwise panic("a running service takes the send")
	counter.stop()
	return 0
end 'main'
```

As in Go, the process exits as soon as `main` returns; `stop()` waits, so the services `main` stops have ended before it returns. A message takes and gives only what crosses between threads: a value that moved in, a frozen value or a scalar. States that share an invariant are one service whose message changes them together, and an answer comes back as a message or a `Reply`. A program creates its services and passes their handles to whatever needs them.

## Debugging Memory

### Counting allocations

`--count-allocations` builds an executable whose entry stub passes `main`'s exit code to the runtime's leak check. The runtime counts the heap boxes that are allocated and not freed (each heap counts the slots it carves and the large boxes it holds, less those it frees). When the count is not 0 after `main` returns, the executable writes `leaked allocations: N` to standard error, then a line for each heap with the figures its count is made of (`out`, `stacked`, `live`) and a line of the threads (`others`, `parked`) and the sum read as signed, and exits with **99**, in place of `main`'s own exit code; an executable that left behaviours or green threads live says how many and exits with 99 as well, once each green thread that ran or was in a blocking call as `main` returned has finished or parked; while a blocking call lasts, events and timers still wake the others. A message still queued as `main` returns never starts, and the program exits with 99. A literal is not a box. A panic and a trap exit at once and skip the check. `maxon-dev corpus` and the gate's test runs always count.

`HeapStats` reads the counts at run time. The runtime's own records, which the program never allocated (a message's record, a timer, a socket), are left out.

### The sanitizer

`--sanitize` (on `build`, `execute` and `run`) builds an executable that checks what the compiler proved and what the heap holds while the program runs: each access at an index that the compiler left untested, each read that takes its slot to be filled, each read of a freed box, and each free and change of a count of owners against a record the heap keeps of every box. A box still live when `main` returns is reported too. The first check that fails writes a `sanitizer:` report on standard error and ends the program with exit code **66** (the reports are listed in [CLI_REFERENCE.md](CLI_REFERENCE.md#commands), its `MAXON_SANITIZE` options under [Environment Variables](CLI_REFERENCE.md#environment-variables)). Such a fault is a defect of the compiler or of its library, not one a safe program can write.

### Profiling the heap

`--heap-profile` builds an executable that samples the boxes it allocates, as Go's memory profile does, and writes the profile to `<executable>.mxheap` beside it at every end of the program: a return from `main` or `Process.exit` writes it completed, and a panic or a fault writes it aborted, with its figures as they were when the program died. A sampled box is charged to its bucket, the stack of calls that allocated it and the size it asked for, and each bucket holds the boxes and bytes it allocated, those in use at the peak (the moment the sampled bytes in use were highest) and those in use at the end. The profile keeps its own memory, never the program's, so `HeapStats` reads what a build without it reads; a build without `--heap-profile` carries no code of it.

`MAXON_HEAP_PROFILE_RATE` sets the mean of the bytes allocated between two samples, read once before `main`: a decimal from 1 to 1073741824, 524288 (512 KiB, Go's `MemProfileRate`) where it is unset or empty. At 1 every box is sampled and the figures are exact. Any other value ends the program before `main` with a message naming it and exit code 1.

### What is not provided

There is no per-allocation trace: the debug stream carries the log family, and the scheduler's in a build given `--async-trace`. `--poison-freed` fills every box a program frees with `0x3F`, so that a read after a free shows in what it reads (CLI_REFERENCE.md), and `maxon-dev spec-test` builds every case with it. Ownership makes the faults these catch compile-time errors: a use after a move is `E3102`, and a borrow that outlives its lender is `E3186`.

## Summary of Invariants

1. A value of a record, union, `String` or type-parameter type has one owner; every other access is a borrow.
2. The compiler emits the drop of every owned value at the end of its scope, on every path out of it.
3. A moved value leaves its place empty, and a drop of an empty place does nothing.
4. A borrow ends at its last use, and the lender is not changed while it lives (`E3186`).
5. A copy is always written, `clone()`; a frozen value's `clone()` is a `share` of its one count.
6. A value with a destructor is ended by calling it, never dropped (`E3919`).
7. A service has one owner that stops it, and the stop returns, outside a service's code, once the service has ended; its handles own nothing.
8. A `--count-allocations` executable exits with 99 when a box is still live after `main`.
