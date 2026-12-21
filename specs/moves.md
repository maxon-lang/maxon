---
feature: moves
status: experimental
keywords: [ownership, move, use-after-move, single-owner, drop, reassign, string, struct]
category: memory
---

# Static Single-Owner Moves

## Documentation

A value of a record, union, `String` or type-parameter type has one owner (`docs/SUBSET.md`, "Ownership"). Binding a place
(`let u = t`, `var u = t`), assigning it (`s = t`), storing it in a field, a union payload or a collection, passing it to a
`consumes` parameter and returning it move it, whether the source was declared `let` or `var`. The old name is then a
moved-from name: reading it, writing a field of it, calling a method on it or capturing it in a closure is **E3102**, and
`clone()` is the way to keep both names. A scalar is copied and never moves, and a fresh value (a call's result, a
literal, `"{x}"`) is owned by no name yet, so binding it moves nothing.

A parameter that is not `consumes` only borrows its argument, so passing one name to several such parameters moves
nothing.

A moved-from name owns nothing, so the value ends exactly once, through its new owner. Assigning a whole moved-from `var`
gives it a value again, and it is usable; a field store through a moved-from name is a use, not an assignment that gives
it a value. A value moved on some paths of an `if`, a `match` or a loop is moved-from where the paths meet, and the loop
reports the move of an earlier iteration. A part of an owner moves like a whole one: `var i = o.inner` takes the field
out, leaving `o` partly moved, so reading `o.inner` or any part of it is **E3102** while `o`'s other fields stay readable.
Parentheses change nothing: `(t)` names what `t` names.

A `for` loop holds the collection it walks while its body runs, so the body cannot move the collection into another
name (**E3186**).

## Tests

### Legal Move From a Var, Source Unused

`t` (a `var`) is bound then moved into `u`; `t` is never read again. The value drops exactly once —
through `u` at scope exit, with `t`'s drop skipped — so no leak and no double-free.

<!-- test: legal-move -->
```maxon
typealias Integer = int(i64.min to i64.max)

function build(x Integer) returns String
	return "v{x}"
end 'build'

function main() returns ExitCode
	let t = build(1)
	let u = t
	print(u)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
v1
```

### An Immutable Rebind Is a Second Reference, Not a Move

`t` is a `let`, so `let u = t` ALIASES rather than moves: both names stay readable, and the box drops
exactly ONCE — at `t`'s scope exit, with `u` owning nothing. Two drops would be a double-free the leak
gate reports as exit 101; zero would be a leak it reports the same way. No refcount is involved: the
alias is simply not enrolled as an owner.

<!-- test: immutable-rebind-aliases -->
```maxon
typealias Integer = int(i64.min to i64.max)

function build(x Integer) returns String
	return "v{x}"
end 'build'

function main() returns ExitCode
	let t = build(1)
	let u = t.clone()
	print(u)
	print(t)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
v1v1
```

### A CONSUME Through Any Name Leaves Every Name Live

`let b = a` aliases; `Box.create(b)` then hands the value to a callee that stores it. A consuming
argument is a DURABLE SINK, so the callee takes its OWN reference instead of stealing this
frame's — the frame still owns the box through both names, and the later `print(a)` reads a live record.
The box carries two references and is released twice: once by `held`'s destructor, once by `a`'s
scope-exit drop.

⚠ **This is the ONE boundary of the move rule the rest of this file pins.** A move happens between
BINDINGS (`let u = t` from a `var`, `s = t`), where the new name owes the drop the old one owed; it does
not happen into a durable sink, where the sink owes a drop of its OWN. Every use-after-move case below is a
binding-to-binding move and is unaffected by that distinction; the two consuming-hand-off cases that are
NOT (this one and `call-arg-consumed-at-two-positions`) both show the co-owning side.

<!-- test: consume-through-an-alias-keeps-both-live -->
```maxon
typealias Integer = int(i64.min to i64.max)

function build(x Integer) returns String
	return "v{x}"
end 'build'

type Box
	export var text as String

	static function create(text String) returns Self
		return Self{text: text.clone()}
	end 'create'
end 'Box'

function main() returns ExitCode
	let a = build(1)
	let b = a.clone()
	let held = Box.create(b)
	print(held.text)
	print(a)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
v1v1
```

### Use After Move-On-Bind

`t` is a `var`, so `let u = t` MOVES it; the following `print(t)` reads the moved-from binding and is
rejected at the use. With `let t` the same two lines are an ALIAS and both names stay readable
(`immutable-rebind-aliases`, above).

<!-- test: use-after-move-on-bind -->
```maxon
typealias Integer = int(i64.min to i64.max)

function build(x Integer) returns String
	return "v{x}"
end 'build'

function main() returns ExitCode
	var t = build(1)
	let u = t
	print(t)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:11:8: use of moved value 't': its ownership moved to another binding at an earlier bind or assignment
```

### Owned Var Assigned From Owned Var

`s = t` overwrites `s`'s box (dropped at the assignment) and MOVES `t`'s box into `s`. `t` is
moved-from and skipped, so each box drops exactly once.

<!-- test: assign-owned-from-owned -->
```maxon
typealias Integer = int(i64.min to i64.max)

function build(x Integer) returns String
	return "v{x}"
end 'build'

function main() returns ExitCode
	var s = build(1)
	let t = build(2)
	s = t
	print(s)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
v2
```

### Use After Move-On-Assign

`s = t` moves `t`; the following `print(t)` reads the moved-from binding and is rejected at the use.

<!-- test: use-after-move-on-assign -->
```maxon
typealias Integer = int(i64.min to i64.max)

function build(x Integer) returns String
	return "v{x}"
end 'build'

function main() returns ExitCode
	var s = build(1)
	var t = build(2)
	s = t
	print(t)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:12:8: use of moved value 't': its ownership moved to another binding at an earlier bind or assignment
```

### A `let` Source Moves at the Assignment Door Too

`s = t` MOVES `t` when it is a `var` (above), and it moves a `let` `t` the same way: `let` forbids reassigning
`t`, not moving the record it holds, so the destination takes the record and `t` is a moved-from name. Reading
`t` afterwards is **E3102**, whichever keyword declared it. `clone()` is the way to keep both names.

<!-- test: a-let-assigned-to-a-var-is-moved-so-a-second-assignment-and-a-read-are-refused -->
```maxon
typealias Integer = int(i64.min to i64.max)

function build(x Integer) returns String
	return "v{x}"
end 'build'

function main() returns ExitCode
	var a = build(1)
	var b = build(2)
	let t = build(3)
	a = t
	b = t
	print(a)
	print(b)
	print(t)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:13:6: use of moved value 't': its ownership moved to another binding at an earlier bind or assignment
error E3102: <fragment>:16:8: use of moved value 't': its ownership moved to another binding at an earlier bind or assignment
```

### The Destination May Outlive the Source, and the Refusal Is What Makes That Sound

`kept` is declared OUTSIDE the block that declares `short`, so a record shared between them would have to
outlive `short`'s scope while `short` still reads it. `kept = short` moves the record into `kept` instead, so the
record outlives the block and the read of `short` after the move is **E3102**; `short.clone()` is the
independent value `kept` may own while `short` stays readable.

<!-- test: immutable-rebind-on-assign-outlives-its-source -->
```maxon
typealias Integer = int(i64.min to i64.max)

function build(x Integer) returns String
	return "v{x}"
end 'build'

function main() returns ExitCode
	var kept = build(1)
	if true 'inner'
		let short = build(2)
		kept = short
		print(short)
	end 'inner'
	print(kept)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:13:9: use of moved value 'short': its ownership moved to another binding at an earlier bind or assignment
```

### One Immutable Index, Two Outer Cursors

A per-iteration `let next` handed to two `var`s declared outside the loop: the first assignment moves it,
and the second reads the moved-from name (**E3102**).

<!-- test: immutable-rebind-on-assign-two-cursors-in-a-loop -->
```maxon
typealias Step = int(0 to 100)

function main() returns ExitCode
	let payload = "abcd"
	var segmentStart = payload.startIndex()
	var pos = payload.startIndex()
	var at = 0 as Step
	while at < 3 'eachCharacter'
		let next = try payload.indexAfter(pos) otherwise panic("indexAfter failed inside the guarded range")
		segmentStart = next
		pos = next
		at = at + 1
	end 'eachCharacter'
	print("{payload.slice(payload.startIndex(), endIndex: segmentStart)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:12:9: use of moved value 'next': its ownership moved to another binding at an earlier bind or assignment
```

### Assigning a `let` Declared Outside the Loop Moves It Once

A `let` assigned into a `var` moves at the assignment, so the second trip of a loop that repeats the assignment
reads a moved value: **E3102**, `it was moved in an earlier iteration of this loop`.

<!-- test: immutable-rebind-on-assign-from-outside-a-loop -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Step = int(0 to 100)

function build(x Integer) returns String
	return "v{x}"
end 'build'

function main() returns ExitCode
	let src = build(9)
	var dest = build(0)
	var i = 0 as Step
	while i < 2 'spin'
		dest = src
		i = i + 1
	end 'spin'
	print(dest)
	print(src)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:15:10: use of moved value 'src': it was moved in an earlier iteration of this loop
```

### A `for` Element Is Copied, Not Moved

A loop variable is declared immutable (`declareLoopVariable`) and holds its own reference to the
container's element, which the container still holds. It cannot move, and a `String` handed from it to a mutable name is COPIED at the
door, so the destination owns a record of its own and the element is untouched. An aggregate element is
not copied, so a mutable name shares the container's record.

<!-- test: immutable-rebind-on-assign-from-a-loop-element -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias StringSeq = Array with String

function build(x Integer) returns String
	return "v{x}"
end 'build'

function main() returns ExitCode
	var xs = StringSeq.create(0)
	xs.push(build(1))
	xs.push(build(2))
	var last = build(0)
	for s in xs 'each'
		last = s.clone()
	end 'each'
	print("{last}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
v2
```

### A Write Through the Moved Record Is the New Owner's, and the Old Name Is Gone

`q = p` hands `q` the record the `let` `p` held, so `q.x = 99` writes the record `q` now owns, and reading `p`
afterwards is **E3102**. The declaration spelling, `var q = p`, moves the same way
(`var-from-a-let-struct-moves-it`).

<!-- test: immutable-rebind-on-assign-is-a-second-name -->
```maxon
type Point
	export var x as Integer

	static function create(x Integer) returns Point
		return Self{x: x}
	end 'create'
end 'Point'

function main() returns ExitCode
	let p = Point.create(7)
	var q = Point.create(1)
	q = p
	q.x = 99
	print("{p.x}\n")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:15:10: use of moved value 'p': its ownership moved to another binding at an earlier bind or assignment
```

### A MUTABLE Source Assigned Away Moves, and a Write Through Its Old Name Is Refused

The assignment twin of `field-store-after-move`: `q = p` MOVES the `var` `p`, and `p.x = 99` writes a box
`p` no longer owns.

<!-- test: field-store-after-move-on-assign -->
```maxon
type Point
	export var x as Integer

	static function create(x Integer) returns Point
		return Self{x: x}
	end 'create'
end 'Point'

function main() returns ExitCode
	var p = Point.create(7)
	var q = Point.create(1)
	q = p
	p.x = 99
	return try q.x as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:14:2: use of moved value 'p': its ownership moved to another binding at an earlier bind or assignment
```

### Reassign Revives a Moved-From Var

`a` is moved into `b`, then `a` is reassigned a fresh value. The write REVIVES `a` — it owns the new
box and is usable again — while `b` owns the box moved out of `a`. Both print, and the old box is NOT
double-dropped by the reassignment (it belongs to `b` now, not `a`).

<!-- test: reassign-revives -->
```maxon
typealias Integer = int(i64.min to i64.max)

function build(x Integer) returns String
	return "v{x}"
end 'build'

function main() returns ExitCode
	var a = build(10)
	let b = a
	a = build(20)
	print(b)
	print(a)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
v10v20
```

### Second Alias Of a Moved Value Is Use-After-Move

`a` is a `var`, so `let b = a` MOVES it; `let c = a` then reads the moved-from `a` and is rejected at
the use. A second alias of a `let` is legal — that is `immutable-rebind-aliases`.

<!-- test: multiple-alias -->
```maxon
typealias Integer = int(i64.min to i64.max)

function build(x Integer) returns String
	return "v{x}"
end 'build'

function main() returns ExitCode
	var a = build(1)
	let b = a
	let c = a
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:11:10: use of moved value 'a': its ownership moved to another binding at an earlier bind or assignment
```

### Conditional Move Poisons Conservatively

`a` is moved inside the `if` body. `movedFrom` is a flag set unconditionally where the move is
written, so `a` is treated as moved on EVERY path past the merge — reading it after the `if` is a
use-after-move even though the non-taken branch never moved it. This over-rejection is the intended
sound minimum.

<!-- test: conditional-poisoning -->
```maxon
typealias Integer = int(i64.min to i64.max)

function build(x Integer) returns String
	return "v{x}"
end 'build'

function main() returns ExitCode
	var a = build(1)
	let flag = 1
	if flag > 0 'b'
		let u = a
		print(u)
	end 'b'
	print(a)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:15:8: use of moved value 'a': its ownership moved to another binding at an earlier bind or assignment
```

### Struct Move Drops Once (No Double-Free)

A struct box is owned by its type. `let q = p` moves `p`'s box into `q`; `p` is left moved-from and
its drop is skipped, so the box drops exactly once through `q`. Without the move both would decref it
and the leak gate would fire (exit 101).

<!-- test: struct-move-drop-skip -->
```maxon
type Point
	export var x as Integer

	static function create(x Integer) returns Point
		return Self{x: x}
	end 'create'
end 'Point'

function main() returns ExitCode
	let p = Point.create(7)
	let q = p
	return try q.x as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
7
```
```stdout
```

### Move Through Redundant Parentheses Drops Once (No Double-Free)

`let u = (t)` — the initializer is a bare local reference wrapped in redundant parentheses.
`parseParenthesizedExpression` returns its inner value UNCHANGED, so `(t)` aliases `t`'s owned box
exactly as a bare `t` would: it MOVES. A move gate that decided "bare local" by counting tokens would
see three tokens (`( t )`) and call this a consume, leave `t` unpoisoned, and both bindings would decref
the one box at scope exit — a double-free (exit 101). The gate strips redundant parentheses, so `t` is
moved-from and skipped and the box drops exactly once.

<!-- test: paren-move -->
```maxon
typealias Integer = int(i64.min to i64.max)

function build(x Integer) returns String
	return "v{x}"
end 'build'

function main() returns ExitCode
	let t = build(1)
	let u = (t)
	print(u)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
v1
```

### Use After Move Through Parentheses

`let u = (t)` moves the `var` `t` through redundant parentheses; the following `print(t)` reads the
moved-from binding and is rejected at the use. The parens do not exempt the source from poisoning — the
gate sees through them to the bare local reference underneath, and moves it there.

<!-- test: paren-use-after-move -->
```maxon
typealias Integer = int(i64.min to i64.max)

function build(x Integer) returns String
	return "v{x}"
end 'build'

function main() returns ExitCode
	var t = build(1)
	let u = (t)
	print(t)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:11:8: use of moved value 't': its ownership moved to another binding at an earlier bind or assignment
```

### Field Read After Move Is Use-After-Move

`let q = p` moves `p`'s box into `q`; `return p.x` then READS a field out of the moved-from `p`. The
use-after-move guard fires at every binding-use site, not only the bare read — reading a field through
a moved-from base is rejected at the base, before the field load is emitted. (Without the guard this
would return the moved struct's field: a latent use-after-free once the new owner drops first.)

<!-- test: field-read-after-move -->
```maxon
type Point
	export var x as Integer

	static function create(x Integer) returns Point
		return Self{x: x}
	end 'create'
end 'Point'

function main() returns ExitCode
	var p = Point.create(7)
	let q = p
	return try p.x as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: specs/moves/field-read-after-move.maxon:13:13: use of moved value 'p': its ownership moved to another binding at an earlier bind or assignment; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

### Field Store After Move Is Use-After-Move (Not a Revive)

`let q = p` moves `p`'s box into `q`; `p.x = 99` then WRITES a field through the moved-from `p`. A
field store on a moved-from binding is a USE, not a revive: `p.x = …` mutates the box `p` no longer
owns (the one `q` holds), so it is rejected at the base. Only a FULL reassignment `p = <expr>` revives
`p`. Without the guard this would silently mutate `q`'s aliased box and `return q.x` would return **99** — an
observable wrong answer for a program the compiler must reject.

<!-- test: field-store-after-move -->
```maxon
type Point
	export var x as Integer

	static function create(x Integer) returns Point
		return Self{x: x}
	end 'create'
end 'Point'

function main() returns ExitCode
	var p = Point.create(7)
	let q = p
	p.x = 99
	return try q.x as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: specs/moves/field-store-after-move.maxon:13:2: use of moved value 'p': its ownership moved to another binding at an earlier bind or assignment; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

### Method Call After Move Is Use-After-Move

`let q = p` moves `p`'s box into `q`; `p.getX()` then calls an instance method with the moved-from `p`
as receiver. The receiver is a use of `p`, so it is rejected at the base before the call is emitted.

<!-- test: method-call-after-move -->
```maxon
type Point
	export var x as Integer

	static function create(x Integer) returns Point
		return Self{x: x}
	end 'create'

	function getX() returns Integer
		return x
	end 'getX'
end 'Point'

function main() returns ExitCode
	var p = Point.create(5)
	let q = p
	return try p.getX() as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: specs/moves/method-call-after-move.maxon:17:13: use of moved value 'p': its ownership moved to another binding at an earlier bind or assignment; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

### A Closure Capture After a Move Is Use-After-Move

`var u = t` moves `t`'s box into `u`, so a closure that captures `t` afterwards reads a record another binding
owns — and would read it after that owner released it. The capture is a use of `t`, refused at the capture.

<!-- test: error.a-closure-may-not-capture-a-moved-value -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Box'

function main() returns ExitCode
	var t = Box.create(5)
	var u = t
	let peek = function() gives t.value
	u.value = 9
	return try peek() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3102: specs/moves/error.a-closure-may-not-capture-a-moved-value.maxon:15:30: use of moved value 't': its ownership moved to another binding at an earlier bind or assignment; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

### Full Reassignment Revives, Then a Field Store Is Legal

`let q = p` moves `p`'s box into `q`; `p = Point.create(3)` is a FULL reassignment that REVIVES `p` —
it owns a fresh box now — so the following `p.x = 5` writes that new box legally, and `return p.x`
reads it back as 5. `q` owns the box moved out of `p`, `p` owns the box from `create(3)`; each drops
exactly once (no leak). This pins that a field store reads the CURRENT moved-from state (post-revive),
not a stale one.

<!-- test: reassign-revives-then-field-store -->
```maxon
type Point
	export var x as Integer

	static function create(x Integer) returns Point
		return Self{x: x}
	end 'create'
end 'Point'

function main() returns ExitCode
	var p = Point.create(1)
	let q = p
	print("{q.x}")
	p = Point.create(3)
	p.x = 5
	return p.x
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
5
```
```stdout
1

```

### Field Access and Method Call on a Live Struct (Positive Control)

`p` is never moved, so both the field store `p.x = 0` and the method call `p.getX()` are legal — the
use-after-move guard fires ONLY when the base binding is moved-from. Reads back 0.

<!-- test: field-access-on-live-struct -->
```maxon
type Point
	export var x as Integer

	static function create(x Integer) returns Point
		return Self{x: x}
	end 'create'

	function getX() returns Integer
		return x
	end 'getX'
end 'Point'

function main() returns ExitCode
	var p = Point.create(4)
	p.x = 0
	return try p.getX() as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
```

### One Owned Value at TWO Consuming Argument Positions

`Pair.create(box, b: box)` hands the SAME owned `box` to TWO CONSUMING factory parameters. Each
consuming position is a durable sink and takes its OWN reference, so the box ends at
three — `a`, `b` and the caller's `box` — and is released three times: twice by `Pair`'s destructor
cascade, once by `box`'s scope-exit drop. Both fields print the same name, which is the observable half
of "one record, two owners".

⛔ **This is not E3102.** A single transferred `+1` cannot answer for two owners — true of a move, and
not of a reference taken per position. It is the CALL analog of the struct-literal double-owning-store
case (`struct-managed-field/managed-double-store-co-owns`); the repeat detection applies to the one sink
that MOVES, an opaque `T` slot in a shared generic body.

<!-- test: call-arg-consumed-at-two-positions -->
```maxon
type Box
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Box'

type Pair
	export var a as Box
	export var b as Box

	static function create(a Box, b Box) returns Self
		return Self{a: a.clone(), b: b.clone()}
	end 'create'
end 'Pair'

function main() returns ExitCode
	let box = Box.create("a long string that needs real heap allocation for the box")
	let p = Pair.create(box, b: box)
	print("{p.a.name}\n")
	print("{p.b.name}\n")
	print("{box.name}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a long string that needs real heap allocation for the box
a long string that needs real heap allocation for the box
a long string that needs real heap allocation for the box
```

### Same Owned Value at Two BORROW Parameters (Positive Control)

The double-consume guard fires ONLY when BOTH argument positions CONSUME. `firstOf(a, b)` only READS its
parameters (they borrow), so passing the same owned `box` to both is legal — nothing is moved, and `box`
drops exactly once at scope exit. Prints the label twice and returns 0.

<!-- test: same-owned-at-two-borrow-params -->
```maxon
type Box
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'

	function label() returns String
		return self.name.clone()
	end 'label'
end 'Box'

function firstOf(a Box, b Box) returns String
	print("{b.label()}\n")
	return a.label()
end 'firstOf'

function main() returns ExitCode
	let box = Box.create("owned managed box string long enough to require heap now")
	let s = firstOf(box, b: box)
	print("{s}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
owned managed box string long enough to require heap now
owned managed box string long enough to require heap now
```

### A Mutable Binding May Take a `let`'s Record

`let` forbids reassigning the name, not moving the record it holds, so `let t = …` then `var u = t` MOVES the record
into `u`: `u` owns it and writes it, and `t` is a moved-from name. A mutable binding made from a field of a `let`
(below) or a tuple element takes that part out of the `let` the same way. `clone()` takes an independent value.

⚠ A **value**-typed source is unaffected — `int`/`float`/`bool`/`byte` copy, and so does a function
value, so nothing moves.

<!-- test: var-from-a-let-struct-moves-it -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Box'

function main() returns ExitCode
	let t = Box.create(5)
	var u = t
	u.value = 9
	return u.value
end 'main'
```
```exitcode
9
```

<!-- test: a-clone-of-a-let-bound-to-a-var-is-independent -->
`clone()` is the way back to a mutable value: the clone is an independent record, so the write lands in it and the
`let` still reads what it always read.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Box'

function main() returns ExitCode
	let t = Box.create(5)
	var u = t.clone()
	u.value = 9
	return try u.value + t.value otherwise panic("out of range")
end 'main'
```
```exitcode
14
```

### A Part Moves Out Through the Chain, Parentheses and Tuple Positions Included

A FIELD of a `let` moves out like the `let` does: `var u = t.field` takes the field's record and leaves `t` partly
moved, and the spellings that reach the same storage get the same answer. Redundant parentheses change nothing about what
`(t).field` names, and a tuple's positional member `t.0` is its field `_0` under another spelling.

<!-- test: var-from-a-let-field-through-parens-moves-the-field -->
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

	static function create(consumes inner Inner) returns Self
		return Self{inner: inner}
	end 'create'
end 'Outer'

function main() returns ExitCode
	let o = Outer.create(Inner.create(5))
	var i = (o).inner
	i.value = 9
	print("{o.inner.value}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:24:18: 'o.inner.value' overlaps 'o.inner', which was moved into variable 'i' at line 22; assign 'o.inner' again before using it
```

<!-- test: var-from-a-let-tuple-element-shares-the-element -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Box'

function main() returns ExitCode
	let t = (Box.create(5), 7)
	var b = t.0
	b.value = 9
	return b.value
end 'main'
```
```exitcode
9
```

### A Destructuring Is Its Element Bindings

`var (a, b) = t` means `var a = t.0` and `var b = t.1`, so the rule above is asked of each ELEMENT. Scalars copy,
so a tuple of numbers destructures out of a `let` source without moving anything, and a managed element moves out
of the source tuple, as `var b = t.0` takes it.

<!-- test: var-destructure-scalars-from-immutable -->
```maxon
typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	let t = (10 as Integer, 20 as Integer)
	var (a, b) = t
	a = try a + b otherwise panic("out of range")
	b = try b + 1 otherwise panic("out of range")
	print("{a} {b}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
30 21
```

<!-- test: var-destructure-managed-element-from-a-let-shares-it -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Box'

function main() returns ExitCode
	let t = (Box.create(5), 7 as Integer)
	var (b, n) = t
	b.value = 9
	n = try n + 1 otherwise panic("out of range")
	b = Box.create(b.value)
	return try b.value + n otherwise panic("out of range")
end 'main'
```
```exitcode
17
```

<!-- test: a-var-moves-where-a-field-read-before-the-loop-cannot-hold-it -->
```maxon
typealias Count = int(0 to 1000)

typealias Counts = Array with Count

type Holder
	var list as Counts

	static function create() returns Self
		return Self{list: Counts.create(0)}
	end 'create'

	function refresh(mutates self, n Count)
		let before = self.list.clone()
		var sink = Counts.create(0)
		for i in 0 upto n 'each'
			let fresh = Counts.create(0)
			sink = fresh
			print("{before.count()} {i}\n")
		end 'each'
		self.list = sink
	end 'refresh'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.refresh(2)
	return 0
end 'main'
```
```stdout
0 0
0 1
```
```exitcode
0
```

<!-- test: moves.error.a-var-taking-the-array-a-for-walks-is-refused -->
The loop holds `items` and lends its elements while the body runs, so the body cannot move the array into another variable to clear it, which would leave `x` reading an element of an emptied array. Loop over `items.clone()`, or move the array after the loop.
```maxon
typealias Words = Array with String

function main() returns ExitCode
	var items = Words.create(0)
	items.push("first padded out long enough to heap allocate {1}")
	items.push("second padded out long enough to heap allocate {2}")
	for x in items 'each'
		var taken = items
		taken.clear()
		print("{x} {taken.count()}\n")
		break
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:9:15: 'items' is borrowed by the enclosing loop over 'items', which lends its elements while the body runs; loop over a copy: 'for x in items.clone()', or change it after the loop
```

<!-- test: moves.error.a-var-handed-in-parentheses-to-a-consumes-parameter-is-moved -->
Parentheses around the argument change nothing: `sink((b))` consumes `b` exactly as `sink(b)` does, so reading `b` afterwards is a use of a moved value.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

typealias Sink = function(consumes Box)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function stash(consumes b Box)
	var kept = Boxes.create(0)
	kept.push(b)
end 'stash'

function feed(sink Sink) returns Count
	var b = Box.create(1) as Box
	sink((b))
	return b.n
end 'feed'

function main() returns ExitCode
	let n = feed(stash)
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:24:9: use of moved value 'b': its ownership moved to parameter '1'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: moves.error.a-read-on-one-branch-after-a-move-is-reported-at-that-read-once -->
A `var` handed to a `consumes` parameter is read first inside one branch only. The report points at that read, the read after the join is a second use of the same moved name and adds no report of its own, and the arm that never read the name does not hide the move from the join.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

typealias Sink = function(consumes Box)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function stash(consumes b Box)
	var kept = Boxes.create(0)
	kept.push(b)
end 'stash'

function feed(sink Sink, branch Count) returns Count
	var b = Box.create(1) as Box
	sink((b))
	if branch == 0 'readHere'
		print("{b.n}\n")
	end 'readHere'
	return b.n
end 'feed'

function main() returns ExitCode
	let n = feed(stash, branch: 1)
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:25:11: use of moved value 'b': its ownership moved to parameter '1'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: moves.error.a-move-on-one-branch-is-seen-by-the-read-after-the-join -->
The door sits in one arm of an `if` and the other arm never touches the name, so the join carries the move from one edge and nothing from the other; the first read after the join is where the move is observed.

```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

typealias Sink = function(consumes Box)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function stash(consumes b Box)
	var kept = Boxes.create(0)
	kept.push(b)
end 'stash'

function feed(sink Sink, branch Count) returns Count
	var b = Box.create(1) as Box
	if branch == 0 'handOver'
		sink((b))
	end 'handOver'
	return b.n
end 'feed'

function main() returns ExitCode
	let n = feed(stash, branch: 1)
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:26:9: use of moved value 'b': its ownership moved to parameter '1'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```
