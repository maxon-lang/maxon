---
feature: union-managed-payload
status: experimental
keywords: [union, enum, payload, String, struct, ownership, move, drop, borrow]
category: ownership
---

# Union Managed Payloads

## Documentation

A `union`/`enum` case may carry a **managed** associated value, a `String` or a `struct`, and the union owns it.
Ownership is single-owner, exactly as for a `String` or a struct binding:

- **Construct gives the payload slot its OWN value.** `U.case(s)` over a literal or an owned temporary moves it in; over a
  value the caller still holds, it takes a copy (`s.clone()`) or the value itself (`consumes`), and the compiler
  names the fix (`E3900`) when a lent value would be stored. The caller's `s` stays readable when a copy was stored.
- **A `match` LENDS the union.** It never consumes it, so a second `match` of the same union, in a sibling arm, in a
  nested arm or after the first, reads it again. A payload binding is a borrow of the payload for the arm, and it is
  released with the arm however the arm ends: falling out, `return`, `break`, `continue`, `throw`, or a `break` out of the
  match. A discard `_`, an unbound tag-only arm and a payload-free arm bind nothing and leave the union whole.
- **A payload that leaves its arm is a value of its own.** A `gives` or `return` of a lent payload, or a store of it
  into a struct field or another union's payload, takes the payload's `clone()`, and the union keeps its own payload,
  so a write through what escaped never reaches the union.
- **Drop releases each present payload exactly once.** An owned union dropped at scope exit releases its live
  case's managed fields, whether a binding took them, a discard skipped them or nothing matched. Under
  `--count-allocations` a payload released twice or never is a failed run, and a leak is exit 99.
- **A call may not change what a payload is lent from.** The arm of a `match` on a field binds a payload lent from the
  union the field holds; a call in that arm that replaces the field, the record that holds it, or the field passed
  `mutates`, is refused with `E3186`, and the message names the fix: match on a copy of the subject.
- **A fallthrough target may not bind a payload.** An arm that falls through into a payload-binding arm is refused,
  because the preceding arm matched a different case and the binding would name a payload the value does not have.

A union's payload arguments follow the call-argument rule (the first positional, the rest named, every field given
once), a payload may be another union but never the type being declared, and a nested union payload admits its own
union and no other.

Passing a managed-payload union across a call boundary as a *return value* is outside this spec's ownership rules;
passing one as a **parameter** and binding its managed payload out is the lending match above.

## Tests

<!-- test: struct-payload-drop-leak-free -->
An owned union with a struct payload, dropped at scope exit without being matched, releases its struct payload with it: nothing is left live (a leak is exit 99).
```maxon
typealias Integer = int(i64.min to i64.max)

type Body
	export var mass as Integer

	static function create(mass Integer) returns Self
		return Self{mass: mass}
	end 'create'
end 'Body'

union Shape
	empty
	solid(body Body)
end 'Shape'

function main() returns ExitCode
	let s = Shape.solid(Body.create(5))
	print("{s}")
	return 7
end 'main'
```
```exitcode
7
```
```stdout
solid

```

<!-- test: struct-payload-match-consume -->
Matching an owned struct-payload union binds the struct and reads its field. The struct is freed once.
```maxon
typealias Integer = int(i64.min to i64.max)

type Body
	export var mass as Integer

	static function create(mass Integer) returns Self
		return Self{mass: mass}
	end 'create'
end 'Body'

union Shape
	empty
	solid(body Body)
end 'Shape'

function main() returns ExitCode
	let s = Shape.solid(Body.create(5))
	match s 'check'
		empty then return 0
		solid(b) then return try b.mass as ExitCode otherwise panic("out of range")
	end 'check'
end 'main'
```
```exitcode
5
```

<!-- test: string-payload-drop-leak-free -->
An owned union with a String payload, dropped at scope exit without being matched, releases its String with it: nothing is left live.
```maxon

union Message
	silent
	text(body String)
end 'Message'

function main() returns ExitCode
	let m = Message.text("hello world this is a long enough string to be heap")
	print("{m}")
	return 9
end 'main'
```
```exitcode
9
```
```stdout
text

```

<!-- test: string-payload-match-consume -->
Matching an owned String-payload union binds the String and prints it. The String is freed once.
```maxon

union Message
	silent
	text(body String)
end 'Message'

function main() returns ExitCode
	let m = Message.text("hi")
	match m 'check'
		silent then return 0
		text(s) then print(s)
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hi
```

<!-- test: string-payload-interpolated -->
An interpolated String moved into a union payload, then matched back out and
printed. The interpolation temporary is owned; the move transfers it into the union.
```maxon

union Message
	silent
	text(body String)
end 'Message'

function main() returns ExitCode
	let m = Message.text("v{41}")
	match m 'check'
		silent then return 0
		text(s) then print(s)
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
v41
```

<!-- test: match-borrow-no-managed-binding -->
A match that binds no managed payload (a tag-only arm) borrows: the union is not
consumed and is dropped at scope exit, freeing its struct payload once.
```maxon
typealias Integer = int(i64.min to i64.max)

type Body
	export var mass as Integer

	static function create(mass Integer) returns Self
		return Self{mass: mass}
	end 'create'
end 'Body'

union Shape
	empty
	solid(body Body)
end 'Shape'

function main() returns ExitCode
	let s = Shape.solid(Body.create(3))
	let code = match s 'check'
		empty gives 1
		solid gives 2
	end 'check'
	return code
end 'main'
```
```exitcode
2
```

<!-- test: match-borrow-binds-managed-payload -->
The "IS bound" twin of the case directly above: a match on a union a function was LENT (a parameter) that DOES bind its managed payload. The binding is a borrow for the arm, so the caller's union is intact after the call and is dropped once at the caller's scope exit.
```maxon
typealias Integer = int(i64.min to i64.max)

type Body
	export var mass as Integer

	static function create(mass Integer) returns Self
		return Self{mass: mass}
	end 'create'
end 'Body'

union Shape
	empty
	solid(body Body)
end 'Shape'

function massOf(s Shape) returns Integer
	return match s 'check'
		empty gives 1
		solid(b) gives b.mass
	end 'check'
end 'massOf'

function main() returns ExitCode
	let s = Shape.solid(Body.create(3))
	return try massOf(s) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: borrowed-bind-then-the-owner-moves-it-out -->
`massOf(s)` binds the struct payload out of a lent parameter and reads it; then the owner, in `main`, matches `s` itself and reads `b.mass`. The callee's binding must leave the union whole for the owner's own match, and the payload is freed once, with no leak.
```maxon
typealias Integer = int(i64.min to i64.max)

type Body
	export var mass as Integer

	static function create(mass Integer) returns Self
		return Self{mass: mass}
	end 'create'
end 'Body'

union Shape
	empty
	solid(body Body)
end 'Shape'

function massOf(s Shape) returns Integer
	return match s 'check'
		empty gives 1
		solid(b) gives b.mass
	end 'check'
end 'massOf'

function main() returns ExitCode
	let s = Shape.solid(Body.create(3))
	let borrowed = massOf(s)
	let owned = match s 'own'
		empty gives 1
		solid(b) gives b.mass
	end 'own'
	return try (borrowed + owned) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: borrowed-bind-in-an-arm-that-returns -->
A payload binding leaves its arm through a TERMINATED exit (`then return`) rather than the live fall-through every case above uses, and the payload is still released exactly once.
```maxon
typealias Integer = int(i64.min to i64.max)

union M
	silent
	text(body String)
end 'M'

function show(m M) returns Integer
	match m 'k'
		silent then return 0
		text(s) then print(s)
	end 'k'
	return 3
end 'show'

function main() returns ExitCode
	let m = M.text("a returned-arm payload string, long enough to be a real heap allocation")
	return try show(m) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```
```stdout
a returned-arm payload string, long enough to be a real heap allocation
```

<!-- test: borrowed-bind-in-an-arm-that-breaks -->
The third arm exit: a `break` out of an enclosing loop. An arm is ONE statement, so a `break` cannot also read its binding: the arm reads it and falls through to the arm that breaks, which is the same exit edge. Nothing but the leak check can tell the payload was released.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Round = int(0 to 100)

union M
	silent
	text(body String)
end 'M'

function show(m M) returns Integer
	var i = 0 as Round
	var seen = 0 as Integer
	while i < 10 'spin'
		match m 'k'
			text(s) then seen = (s.byteLength() as Integer) and fallthrough
			silent then break 'spin'
		end 'k'
		i = i + 1
	end 'spin'
	return 5 if seen > 0 else 0
end 'show'

function main() returns ExitCode
	let m = M.text("a broken-arm payload string, long enough to be a real heap allocation")
	return try show(m) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: borrowed-bind-then-moved-into-another-union -->
The payload bound out of one union is stored into a second union's payload. The second union takes its own copy, the source union keeps its slot, and each is dropped once at `main`'s exit.
```maxon
union M
	silent
	text(body String)
end 'M'

union Held
	nothing
	holds(v String)
end 'Held'

function rewrap(m M) returns Held
	return match m 'k'
		silent gives Held.nothing
		text(s) gives Held.holds(s.clone())
	end 'k'
end 'rewrap'

function main() returns ExitCode
	let m = M.text("a rewrapped payload string, long enough to be a real heap allocation")
	let h = rewrap(m)
	match h 'j'
		nothing then return 0
		holds(v) then print(v)
	end 'j'
	return 8
end 'main'
```
```exitcode
8
```
```stdout
a rewrapped payload string, long enough to be a real heap allocation
```

<!-- test: three-managed-payloads-out-of-one-borrowed-union -->
Three String payloads bound out of ONE lent union in a single arm, one of them escaping as the arm's `gives` value: each binding is released with the arm and the escaping one lives on in the result.
```maxon
union R
	one(a String)
	three(a String, b String, c String)
end 'R'

function first(r R) returns String
	return match r 's'
		one(a) gives a.clone()
		three(a, b, c) gives a.clone() if b.byteLength() > 0 and c.byteLength() > 0 else ""
	end 's'
end 'first'

function main() returns ExitCode
	let r = R.three("a first payload string long enough to heap", b: "a second payload string long enough to heap", c: "a third payload string long enough to heap")
	print(first(r))
	return 6
end 'main'
```
```exitcode
6
```
```stdout
a first payload string long enough to heap
```

<!-- test: returned-alias-of-a-let-union-payload -->
A payload that escapes the match is returned as a `clone()`, so the `var` bound to it owns a String of its own: the write reaches that copy and the payload of `m` is unchanged.
```maxon
union M
	silent
	text(body String)
end 'M'

function grab(m M) returns String
	return match m 'k'
		silent gives "a fallback literal long enough to be a real heap string"
		text(s) gives s.clone()
	end 'k'
end 'grab'

function main() returns ExitCode
	let m = M.text("original payload, long enough to be a real heap allocation")
	var escaped = grab(m)
	escaped = "{escaped} MUTATED"
	print("{grab(m)}|{escaped}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
original payload, long enough to be a real heap allocation|original payload, long enough to be a real heap allocation MUTATED
```

<!-- test: a-clone-of-a-let-union-payload-may-be-written -->
The twin of the case above: a `clone()` of the returned payload is the caller's own record, so the `var` made from it may be written and the payload of `m` is untouched.
```maxon
union M
	silent
	text(body String)
end 'M'

function grab(m M) returns String
	return match m 'k'
		silent gives "a fallback literal long enough to be a real heap string"
		text(s) gives s.clone()
	end 'k'
end 'grab'

function main() returns ExitCode
	let m = M.text("original payload, long enough to be a real heap allocation")
	var own = grab(m).clone()
	own = "{own} MUTATED"
	print("{grab(m)}\n{own}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
original payload, long enough to be a real heap allocation
original payload, long enough to be a real heap allocation MUTATED
```

<!-- test: a-clone-of-a-let-struct-union-payload-may-be-written -->
The struct twin: the clone is a private `Body`, written without reaching the payload of `slot`.

```maxon
typealias Integer = int(i64.min to i64.max)

type Body
	export var mass as Integer

	static function create(mass Integer) returns Self
		return Self{mass: mass}
	end 'create'
end 'Body'

union Slot
	empty
	filled(body Body)
end 'Slot'

function grab(slot Slot) returns Body
	return match slot 'k'
		empty gives Body.create(0)
		filled(b) gives b.clone()
	end 'k'
end 'grab'

function main() returns ExitCode
	let slot = Slot.filled(Body.create(5))
	var own = grab(slot).clone()
	own.mass = 99
	print("{grab(slot).mass} {own.mass}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 99
```

<!-- test: borrowed-struct-payload-bind-leak-free -->
**THE LEAK CHECK, struct half.** 300 rounds of binding a STRUCT payload out of a lent parameter. A payload released twice, or never, fails the run: a leak is exit 99.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Round = int(0 to 1000)

type Body
	export var mass as Integer

	static function create(mass Integer) returns Self
		return Self{mass: mass}
	end 'create'
end 'Body'

union Shape
	empty
	solid(body Body)
end 'Shape'

function massOf(s Shape) returns Integer
	return match s 'check'
		empty gives 1
		solid(b) gives b.mass
	end 'check'
end 'massOf'

function main() returns ExitCode
	let s = Shape.solid(Body.create(3))
	var i = 0 as Round
	var total = 0 as Integer
	while i < 300 'spin'
		total = try total + massOf(s) otherwise panic("out of range")
		i = i + 1
	end 'spin'
	if total != 900 'wrong'
		return 1
	end 'wrong'
	return 7
end 'main'
```
```exitcode
7
```

<!-- test: discard-managed-field -->
A `_` discard of a managed field binds nothing and does not consume: the union is dropped at scope exit and the discarded String is freed with it.

The discard is partial (`text(_, tag)`): the arm binds one payload beside it. The bare case name, which binds none, is the case directly above.
```maxon
typealias Integer = int(i64.min to i64.max)

union Message
	silent
	text(body String, code Integer)
end 'Message'

function main() returns ExitCode
	let m = Message.text("discard me, i am long enough to be a heap string", code: 4)
	let code = match m 'check'
		silent gives 0
		text(_, tag) gives tag
	end 'check'
	return try code as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: retained-payload-outlives-its-container -->
**THE LIFETIME CASE.** `grab(m)` returns a copy of the payload, then `m` dies at `makeAndExtract`'s scope exit and releases its own payload. The returned copy must survive on its own: the program prints it after the union is gone.
```maxon
union M
	silent
	text(body String)
end 'M'

function grab(m M) returns String
	return match m 'k'
		silent gives "a fallback literal long enough to be a real heap string"
		text(s) gives s.clone()
	end 'k'
end 'grab'

function makeAndExtract() returns String
	let m = M.text("the payload that must outlive its own container, heap-long")
	return grab(m)
end 'makeAndExtract'

function main() returns ExitCode
	print(makeAndExtract())
	return 0
end 'main'
```
```exitcode
0
```
```stdout
the payload that must outlive its own container, heap-long
```

<!-- test: retained-struct-payload-outlives-its-container -->
The struct half of the case above, and a sharper detector: the container is gone and then a FIELD of the escaped payload is read. A dangling record does not have to crash, it can simply answer with whatever the freed memory holds, which is the wrong-answer shape a `print` would hide and an exit code will not.
```maxon
typealias Integer = int(i64.min to i64.max)

type Body
	export var mass as Integer

	static function create(mass Integer) returns Self
		return Self{mass: mass}
	end 'create'
end 'Body'

union Shape
	empty
	solid(body Body)
end 'Shape'

function bodyOf(s Shape) returns Body
	return match s 'k'
		empty gives Body.create(0)
		solid(b) gives b.clone()
	end 'k'
end 'bodyOf'

function makeAndExtract(mass Integer) returns Body
	let s = Shape.solid(Body.create(mass))
	return bodyOf(s)
end 'makeAndExtract'

function main() returns ExitCode
	let b = makeAndExtract(37)
	return try b.mass as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
37
```

<!-- test: var-container-reassigned-while-a-retained-payload-is-live -->
The container is a `var` and is REASSIGNED while a copy of a payload taken out of it is still live. The reassignment drops the OLD value's payload, so the escaped copy must still read intact afterwards, and the second value's payload must be independent of it.
```maxon
union M
	silent
	text(body String)
end 'M'

function grab(m M) returns String
	return match m 'k'
		silent gives "a fallback literal long enough to be a real heap string"
		text(s) gives s.clone()
	end 'k'
end 'grab'

function main() returns ExitCode
	var m = M.text("the FIRST payload string, long enough to be a real heap allocation")
	let escaped = grab(m)
	m = M.text("the SECOND payload string, long enough to be a real heap allocation")
	print(escaped)
	print(grab(m))
	return 0
end 'main'
```
```exitcode
0
```
```stdout
the FIRST payload string, long enough to be a real heap allocationthe SECOND payload string, long enough to be a real heap allocation
```

<!-- test: owned-move-out-and-borrowed-retain-in-one-function -->
Both bind paths in ONE function: a locally built union is matched and bound out of, and a lent parameter is matched and bound out of, with the two arms' bindings released through the same arm exits. A binding released twice or not at all would show in the leak check.
```maxon
typealias Integer = int(i64.min to i64.max)

union M
	silent
	text(body String)
end 'M'

function mixed(borrowed M) returns Integer
	let owned = M.text("a locally built payload string long enough for the heap")
	let a = match owned 'o'
		silent gives 0
		text(s) gives 1 if s.byteLength() > 0 else 0
	end 'o'
	let b = match borrowed 'b'
		silent gives 0
		text(t) gives 2 if t.byteLength() > 0 else 0
	end 'b'
	return a + b
end 'mixed'

function main() returns ExitCode
	let m = M.text("the caller's payload string, long enough to be a real heap allocation")
	return try mixed(m) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: discard-on-a-borrowed-union-increfs-nothing -->
The `_` discard path on a lent union: a discard binds nothing and leaves its payload in the box for the owner. Called twice on the same union, so a payload released under the discard would fail the second call, and a payload kept past the owner's drop would leak (exit 99).
```maxon
typealias Integer = int(i64.min to i64.max)

union Message
	silent
	text(body String, code Integer)
end 'Message'

function codeOf(m Message) returns Integer
	return match m 'k'
		silent gives 0
		text(_, tag) gives tag
	end 'k'
end 'codeOf'

function main() returns ExitCode
	let m = Message.text("a discarded payload string long enough to be a heap one", code: 4)
	let a = codeOf(m)
	let b = codeOf(m)
	return try (a + b) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

<!-- test: repeated-borrowed-binds-in-a-loop-with-an-early-return -->
Five binds of the same lent payload inside a loop, with an early `return` reachable from inside the loop body. Each iteration's binding is released on the iteration's own exit rather than accumulating to the function's end.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Round = int(0 to 100)

union M
	silent
	text(body String)
end 'M'

function scan(m M) returns Integer
	var i = 0 as Round
	var seen = 0 as Integer
	while i < 5 'spin'
		let n = match m 'k'
			silent gives 0
			text(s) gives 1 if s.byteLength() > 0 else 0
		end 'k'
		if n == 0 'stop'
			return 0
		end 'stop'
		seen = try seen + n otherwise panic("out of range")
		i = i + 1
	end 'spin'
	return seen
end 'scan'

function main() returns ExitCode
	let m = M.text("a repeatedly scanned payload string, long enough for the heap")
	let a = scan(m)
	print("{a}")
	return try a as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```
```stdout
5
```

<!-- test: borrowed-bind-two-levels-deep-then-the-owner-moves-it-out -->
The container is lent to `outer`, bound there, and then handed on to `inner`, which binds it again: two live bindings of one payload at different frames. Only afterwards does the owner in `main` match it for itself.
```maxon
typealias Integer = int(i64.min to i64.max)

union M
	silent
	text(body String)
end 'M'

function inner(m M) returns Integer
	return match m 'k'
		silent gives 0
		text(s) gives 3 if s.byteLength() > 0 else 0
	end 'k'
end 'inner'

function outer(m M) returns Integer
	let first = match m 'k'
		silent gives 0
		text(s) gives 4 if s.byteLength() > 0 else 0
	end 'k'
	return try first + inner(m) otherwise panic("out of range")
end 'outer'

function main() returns ExitCode
	let m = M.text("a payload string handed down two borrow levels, heap-long")
	let a = outer(m)
	match m 'own'
		silent then return 0
		text(s) then print(s)
	end 'own'
	return try a as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```
```stdout
a payload string handed down two borrow levels, heap-long
```

<!-- test: retained-give-merged-with-literal-gives -->
A result joining a bound payload given by one arm (`one(a) gives a`) with two freshly built literal gives. Every edge must arrive owning its value, or the merged result is freed once too often on one path and never on another.
```maxon
union M
	one(a String)
	two(b String)
	none
end 'M'

function pick(m M) returns String
	return match m 'k'
		one(a) gives a.clone()
		two gives "a rebuilt literal give long enough to be a heap string"
		none gives "a third literal give also long enough to be a heap string"
	end 'k'
end 'pick'

function main() returns ExitCode
	let x = M.one("the retained give, long enough to be a real heap allocation")
	let y = M.two("the discarded payload, long enough to be a real heap allocation")
	print(pick(x))
	print(pick(y))
	return 0
end 'main'
```
```exitcode
0
```
```stdout
the retained give, long enough to be a real heap allocationa rebuilt literal give long enough to be a heap string
```

<!-- test: nested-matches-of-two-borrowed-unions -->
A lent union matched INSIDE an arm of another lent union's match: two bindings live at once, in nested arm scopes, released in the right order. Called twice, so a consumed scrutinee would fail the second call.
```maxon
typealias Integer = int(i64.min to i64.max)

union Inner
	quiet
	loud(word String)
end 'Inner'

union Outer
	blank
	holds(label String)
end 'Outer'

function both(o Outer, i Inner) returns Integer
	return match o 'x'
		blank gives 0
		holds(label) gives match i 'y'
			quiet gives 1
			loud(word) gives 2 if word.byteLength() > 0 and label.byteLength() > 0 else 0
		end 'y'
	end 'x'
end 'both'

function main() returns ExitCode
	let o = Outer.holds("the outer label string, long enough to be a heap allocation")
	let i = Inner.loud("the inner word string, long enough to be a heap allocation")
	let a = both(o, i: i)
	let b = both(o, i: i)
	return try (a + b) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: the-same-borrowed-container-matched-again-inside-its-own-arm -->
Re-entrancy: the arm body matches the SAME lent container a second time while its own binding is still live. Legal because a match lends and never consumes: the inner match sees the tag and the payload unchanged.
```maxon
typealias Integer = int(i64.min to i64.max)

union M
	silent
	text(body String)
end 'M'

function depth(m M) returns Integer
	return match m 'k'
		silent gives 0
		text(s) gives match m 'again'
			silent gives 1
			text(t) gives 6 if t.byteLength() > 0 and s.byteLength() > 0 else 0
		end 'again'
	end 'k'
end 'depth'

function main() returns ExitCode
	let m = M.text("a re-entrantly matched payload string, long enough for the heap")
	return try depth(m) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: borrowed-bind-out-of-a-temporary-container -->
The caller's container is a TEMPORARY (`peek(M.text(...))`), so no binding owns it and it dies at the statement's end. The callee binds a payload out of it, and the temporary's own drop must still happen exactly once afterwards.
```maxon
typealias Integer = int(i64.min to i64.max)

union M
	silent
	text(body String)
end 'M'

function peek(m M) returns Integer
	return match m 'k'
		silent gives 0
		text(s) gives 11 if s.byteLength() > 0 else 0
	end 'k'
end 'peek'

function main() returns ExitCode
	return try peek(M.text("a temporary container's payload, long enough for the heap")) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
11
```

<!-- test: retained-give-routed-through-a-try-channel -->
The bound payload leaves its function through a `throws` signature and is joined with an `otherwise` fallback at the call site: the success edge and the error edge arrive at one value, over a payload that came out of a match rather than from a fresh allocation.
```maxon
union Fail implements Error
	because(why String)
end 'Fail'

union M
	silent
	text(body String)
end 'M'

function grab(m M, strict bool) returns String throws Fail
	if strict 'strict'
		throw Fail.because("strict")
	end 'strict'
	return match m 'k'
		silent gives "a fallback literal long enough to be a real heap string"
		text(s) gives s.clone()
	end 'k'
end 'grab'

function main() returns ExitCode
	let m = M.text("a payload string routed through a try channel, heap-long")
	let out = try grab(m, strict: false) otherwise "an otherwise literal long enough to be a heap string"
	print(out)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a payload string routed through a try channel, heap-long
```

<!-- test: retained-payload-moved-into-a-durable-struct-field -->
**The hardest lifetime shape in the set:** the bound payload is stored into a STRUCT FIELD, and the struct outlives both the arm and the union it was bound out of (`m` dies at `makeAndWrap`'s exit). The field holds its own copy, the binding's own drop is skipped, and the union releases its own payload.
```maxon
union M
	silent
	text(body String)
end 'M'

type Holder
	export var label as String

	static function create(label String) returns Self
		return Self{label: label.clone()}
	end 'create'
end 'Holder'

function wrap(m M) returns Holder
	return match m 'k'
		silent gives Holder.create("a fallback literal long enough to be a heap string")
		text(s) gives Holder.create(s)
	end 'k'
end 'wrap'

function makeAndWrap() returns Holder
	let m = M.text("a payload moved into a durable struct field, long enough for the heap")
	return wrap(m)
end 'makeAndWrap'

function main() returns ExitCode
	let h = makeAndWrap()
	print(h.label)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a payload moved into a durable struct field, long enough for the heap
```

<!-- test: two-borrowed-unions-a-string-one-and-a-struct-one -->
Both managed payload classes bound out of lent parameters in one call, twice over: a `String` payload and a `struct` payload. Each is released with its own arm, by its own type's drop.
```maxon
typealias Integer = int(i64.min to i64.max)

type Body
	export var mass as Integer

	static function create(mass Integer) returns Self
		return Self{mass: mass}
	end 'create'
end 'Body'

union A
	none
	one(s String)
end 'A'

union B
	none
	two(b Body)
end 'B'

function both(a A, b B) returns Integer
	let x = match a 'x'
		none gives 0
		one(s) gives 5 if s.byteLength() > 0 else 0
	end 'x'
	let y = match b 'y'
		none gives 0
		two(body) gives body.mass
	end 'y'
	return try x + y otherwise panic("out of range")
end 'both'

function main() returns ExitCode
	let a = A.one("the first union's payload, long enough to be a heap string")
	let b = B.two(Body.create(9))
	let r1 = both(a, b: b)
	let r2 = both(a, b: b)
	return try (r1 + r2) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
28
```

<!-- test: two-managed-fields-drop -->
A case with two String fields, dropped at scope exit, frees both.
```maxon

union Pair
	none
	both(a String, b String)
end 'Pair'

function main() returns ExitCode
	let p = Pair.both("the first heap string is long", b: "the second heap string is long too")
	print("{p}")
	return 6
end 'main'
```
```exitcode
6
```
```stdout
both

```

<!-- test: two-managed-fields-bind-one-discard-one -->
A two-String case binds one field and discards the other. The bound one is freed
via its binding; the discarded one is freed by the cascade at scope exit.
```maxon

union Pair
	none
	both(a String, b String)
end 'Pair'

function main() returns ExitCode
	let p = Pair.both("bound first string long enough to heap", b: "discarded second string also heap")
	match p 'check'
		none then return 0
		both(a, _) then print(a)
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
bound first string long enough to heap
```

<!-- test: fallthrough-out-of-a-binding-arm-into-a-payload-free-one -->
The POSITIVE control for the three refusals below, and the reason they are narrow: falling OUT of a payload-binding arm is fine. The arm's own bindings were established by the case it actually matched, and they are released on the fallthrough exit like any other live exit. Only the arm being fallen INTO may not bind.
```maxon
typealias Code = int(0 to 255)

union U
	a(x String)
	b
end 'U'

function main() returns ExitCode
	let u = U.a("the falling-through payload, long enough to be a heap string")
	var t = 0 as Code
	match u 'k'
		a(s) then print(s) and fallthrough
		b then t = 7
	end 'k'
	return t as ExitCode
end 'main'
```
```exitcode
7
```
```stdout
the falling-through payload, long enough to be a heap string
```

<!-- test: a-var-moved-in-a-fallthrough-arm-is-dropped-on-the-dispatch-edge -->
A value moved in an arm that ends `and fallthrough` is still released when the match enters the fallen-into arm directly. Here `a`'s body is skipped, so `s` is never moved and is still live when `b` is entered: the program must release it once, and the leak check finds nothing live.
```maxon
typealias Code = int(0 to 255)

union U
	a
	b
end 'U'

function main() returns ExitCode
	let s = "a heap string long enough to be a real allocation".clone()
	var t = "a second heap string long enough to be a real allocation".clone()
	var n = 0 as Code
	match U.b 'k'
		a then t = s and fallthrough
		b then n = n + 7
	end 'k'
	return n as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: a-var-moved-in-a-fallthrough-arm-is-not-dropped-twice -->
The control for the case above, entered at `a`: the move does run, `t` owns the string, and the fallthrough into `b` must not release it a second time.
```maxon
typealias Code = int(0 to 255)

union U
	a
	b
end 'U'

function main() returns ExitCode
	let s = "a heap string long enough to be a real allocation".clone()
	var t = "a second heap string long enough to be a real allocation".clone()
	var n = 0 as Code
	match U.a 'k'
		a then t = s and fallthrough
		b then n = n + 7
	end 'k'
	return n as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: a-var-moved-in-a-fallthrough-arm-is-dropped-on-the-dispatch-edge-beside-a-fresh-arm -->
A third arm that is entered FRESH sits beside the fallen-into one, so after the match `s` is moved on one path and live on the other: it is released once on every path.
```maxon
typealias Code = int(0 to 255)

union U
	a
	b
	c
end 'U'

function main() returns ExitCode
	let s = "a heap string long enough to be a real allocation".clone()
	var t = "a second heap string long enough to be a real allocation".clone()
	var n = 0 as Code
	match U.b 'k'
		a then t = s and fallthrough
		b then n = n + 7
		c then n = n + 1
	end 'k'
	return n as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: a-var-moved-in-a-fallthrough-arm-is-dropped-on-the-dispatch-edge-of-a-chain-default -->
A `String` scrutinee is compared arm by arm, and the default's body is reached by falling through from the last arm. The value `s` that the skipped arm would have moved is still released exactly once.
```maxon
typealias Code = int(0 to 255)

function main() returns ExitCode
	let s = "a heap string long enough to be a real allocation".clone()
	var t = "a second heap string long enough to be a real allocation".clone()
	var n = 0 as Code
	match "b" 'k'
		"a" then t = s and fallthrough
		default then n = n + 7
	end 'k'
	return n as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: a-var-moved-in-a-fallthrough-arm-into-a-chain-default-is-not-dropped-twice -->
Its control, entered at `"a"`: the move runs and the fallthrough enters the default body, which must not release the moved value again.
```maxon
typealias Code = int(0 to 255)

function main() returns ExitCode
	let s = "a heap string long enough to be a real allocation".clone()
	var t = "a second heap string long enough to be a real allocation".clone()
	var n = 0 as Code
	match "a" 'k'
		"a" then t = s and fallthrough
		default then n = n + 7
	end 'k'
	return n as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: a-var-moved-in-a-fallthrough-arm-is-dropped-on-the-dispatch-edge-of-a-planned-default -->
The other default shape: an integer scrutinee, whose misses go to the default. The value that the skipped arm would have moved is released exactly once.
```maxon
typealias Code = int(0 to 255)

function main() returns ExitCode
	let s = "a heap string long enough to be a real allocation".clone()
	var t = "a second heap string long enough to be a real allocation".clone()
	var n = 0 as Code
	match 2 'k'
		1 then t = s and fallthrough
		default then n = n + 7
	end 'k'
	return n as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: a-var-moved-in-a-fallthrough-arm-into-a-planned-default-is-not-dropped-twice -->
Its control, entered at `1`, so the move runs and the fallthrough carries it into the default, which must not release it again.
```maxon
typealias Code = int(0 to 255)

function main() returns ExitCode
	let s = "a heap string long enough to be a real allocation".clone()
	var t = "a second heap string long enough to be a real allocation".clone()
	var n = 0 as Code
	match 1 'k'
		1 then t = s and fallthrough
		default then n = n + 7
	end 'k'
	return n as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: a-var-moved-in-a-fallthrough-arm-is-dropped-on-the-dispatch-edge-of-a-chain-pattern-arm -->
The fallen-into arm of a `String` match is a PATTERN arm here rather than the default: when the match enters it directly, the value the skipped arm would have moved is released exactly once.
```maxon
typealias Code = int(0 to 255)

function main() returns ExitCode
	let s = "a heap string long enough to be a real allocation".clone()
	var t = "a second heap string long enough to be a real allocation".clone()
	var n = 0 as Code
	match "b" 'k'
		"a" then t = s and fallthrough
		"b" then n = n + 7
		default then n = n + 1
	end 'k'
	return n as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: a-var-moved-in-a-fallthrough-arm-into-a-chain-pattern-arm-is-not-dropped-twice -->
Its control, entered at `"a"`: the fallthrough is taken, and the moved value is not released a second time.
```maxon
typealias Code = int(0 to 255)

function main() returns ExitCode
	let s = "a heap string long enough to be a real allocation".clone()
	var t = "a second heap string long enough to be a real allocation".clone()
	var n = 0 as Code
	match "a" 'k'
		"a" then t = s and fallthrough
		"b" then n = n + 7
		default then n = n + 1
	end 'k'
	return n as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: a-var-moved-in-a-fallthrough-arm-beside-a-fresh-arm-taken-fresh-drops-once -->
The third path of the three-arm match: the fresh arm runs alone, `s` was never moved on it, and it is released once after the match.
```maxon
typealias Code = int(0 to 255)

union U
	a
	b
	c
end 'U'

function main() returns ExitCode
	let s = "a heap string long enough to be a real allocation".clone()
	var t = "a second heap string long enough to be a real allocation".clone()
	var n = 0 as Code
	match U.c 'k'
		a then t = s and fallthrough
		b then n = n + 7
		c then n = n + 7
	end 'k'
	return n as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: two-vars-moved-along-a-fallthrough-chain-are-both-dropped-on-the-last-dispatch-edge -->
Two arms in a row end `and fallthrough`, and the match enters the last of them directly. Neither earlier move ran, so both values are still live there and each is released once.
```maxon
typealias Code = int(0 to 255)

union U
	a
	b
	c
end 'U'

function main() returns ExitCode
	let s = "a heap string long enough to be a real allocation".clone()
	var t = "a second heap string long enough to be a real allocation".clone()
	let u = "a third heap string long enough to be a real allocation".clone()
	var w = "a fourth heap string long enough to be a real allocation".clone()
	var n = 0 as Code
	match U.c 'k'
		a then t = s and fallthrough
		b then w = u and fallthrough
		c then n = n + 7
	end 'k'
	return n as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: two-vars-moved-along-a-fallthrough-chain-entered-at-the-middle-drop-once-each -->
The same chain entered in the middle: the value the first arm would have moved is released, and the middle arm's own move travels into the last arm.
```maxon
typealias Code = int(0 to 255)

union U
	a
	b
	c
end 'U'

function main() returns ExitCode
	let s = "a heap string long enough to be a real allocation".clone()
	var t = "a second heap string long enough to be a real allocation".clone()
	let u = "a third heap string long enough to be a real allocation".clone()
	var w = "a fourth heap string long enough to be a real allocation".clone()
	var n = 0 as Code
	match U.b 'k'
		a then t = s and fallthrough
		b then w = u and fallthrough
		c then n = n + 7
	end 'k'
	return n as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: two-vars-moved-along-a-fallthrough-chain-taken-whole-are-not-dropped-twice -->
The chain's control: entered at the first arm, every move runs and nothing is released twice.
```maxon
typealias Code = int(0 to 255)

union U
	a
	b
	c
end 'U'

function main() returns ExitCode
	let s = "a heap string long enough to be a real allocation".clone()
	var t = "a second heap string long enough to be a real allocation".clone()
	let u = "a third heap string long enough to be a real allocation".clone()
	var w = "a fourth heap string long enough to be a real allocation".clone()
	var n = 0 as Code
	match U.a 'k'
		a then t = s and fallthrough
		b then w = u and fallthrough
		c then n = n + 7
	end 'k'
	return n as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: error.fallthrough-into-a-managed-binding-arm -->
**A FALLTHROUGH TARGET MAY NOT BIND A PAYLOAD**, and this is the case that makes it a refusal rather than a rule on paper: `a(s) ... and fallthrough` reaches `b(t)`'s body while the union holds an `a`, so `t` would name a payload of a case the value does not have.

A payload binding is meaningful only where exactly one case matched, as an `or`-pattern's bindings are, and a fallthrough edge is precisely an arrival from a DIFFERENT case. The refusal takes away no program that works.
```maxon
union U
	a(x String)
	b(y String)
end 'U'

function main() returns ExitCode
	let u = U.a("the fallthrough source payload, long enough to be a heap string")
	match u 'k'
		a(s) then print(s) and fallthrough
		b(t) then print(t)
	end 'k'
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:11:3: Unsupported: `and fallthrough` into the payload-binding arm 'b' of `union U` — the preceding arm matched a DIFFERENT case, so on that edge these bindings would destructure a case the value does not hold (reading another case's slots, or a slot that arm already moved out and nulled). Fall through into a payload-free arm, or give this arm its own body
```

<!-- test: error.fallthrough-into-a-borrowed-binding-arm -->
The same refusal on a LENT scrutinee: `b(n)`'s `Code` binding would otherwise read the `String` that arm `a` matched, a type confusion rather than a crash.
```maxon
typealias Code = int(0 to 255)

union U
	a(x String)
	b(y Code)
end 'U'

function show(u U) returns Code
	match u 'k'
		a(s) then print(s) and fallthrough
		b(n) then return n
	end 'k'
	return 0
end 'show'

function main() returns ExitCode
	let u = U.a("a heap string long enough to be a real allocation")
	return show(u) as ExitCode
end 'main'
```
```maxoncstderr
error E2015: <fragment>:12:3: Unsupported: `and fallthrough` into the payload-binding arm 'b' of `union U` — the preceding arm matched a DIFFERENT case, so on that edge these bindings would destructure a case the value does not hold (reading another case's slots, or a slot that arm already moved out and nulled). Fall through into a payload-free arm, or give this arm its own body
```

<!-- test: error.fallthrough-into-a-scalar-binding-arm -->
The refusal is about the BINDING, not about ownership: a SCALAR payload has no drop and no pointer, and is therefore the worst of the three, a silently wrong number. Unrefused, the program would answer 18 (`m` reads `a`'s `9`, so `t = 9 + 9`) where `b`'s payload does not exist at all.
```maxon
typealias Code = int(0 to 255)

union U
	a(x Code)
	b(y Code)
end 'U'

function main() returns ExitCode
	let u = U.a(9)
	var t = 0 as Code
	match u 'k'
		a(n) then t = n and fallthrough
		b(m) then t = t + m
	end 'k'
	return t as ExitCode
end 'main'
```
```maxoncstderr
error E2015: <fragment>:14:3: Unsupported: `and fallthrough` into the payload-binding arm 'b' of `union U` — the preceding arm matched a DIFFERENT case, so on that edge these bindings would destructure a case the value does not hold (reading another case's slots, or a slot that arm already moved out and nulled). Fall through into a payload-free arm, or give this arm its own body
```

<!-- test: a-fallthrough-out-of-a-binding-arm-reads-the-scrutinee -->
The binding arm falls through into one that reads `m`; the match lent the union, so `grab` finds it whole.
```maxon
typealias Integer = int(i64.min to i64.max)

union M
	silent
	text(body String)
end 'M'

function grab(m M) returns Integer
	return match m 'g'
		silent gives 0 as Integer
		text(s) gives s.byteLength() as Integer
	end 'g'
end 'grab'

function main() returns ExitCode
	let m = M.text("an owned payload string, long enough to be a real heap allocation")
	var n = 0 as Integer
	match m 'k'
		text(s) then n = (s.byteLength() as Integer) and fallthrough
		silent then n = try n + grab(m) otherwise panic("out of range")
	end 'k'
	print("n={n}")
	return 0
end 'main'
```
```stdout
n=130
```
```exitcode
0
```

<!-- test: fallthrough-into-a-bare-payload-carrying-arm -->
The blast-radius guard for `error.fallthrough-into-a-*-binding-arm`: the refusal is about the BINDINGS, not about the case. A payload-carrying case named BARE binds nothing and is a legal fallthrough target: `b` reads no payload at all, so the edge from `a` carries no misinterpretation. Answers 10 (`a`'s 9, plus the 1 the fallen-into arm adds).
```maxon
typealias Code = int(0 to 255)

union U
	a(x Code)
	b(y Code)
end 'U'

function main() returns ExitCode
	let u = U.a(9)
	var t = 0 as Code
	match u 'k'
		a(n) then t = n and fallthrough
		b then t = try t + 1 otherwise panic("out of range")
	end 'k'
	return t as ExitCode
end 'main'
```
```exitcode
10
```

<!-- test: fallthrough-into-an-or-pattern-arm -->
The other half of that guard: an `or`-pattern arm can never bind, so it reaches the fallthrough check with no bindings and passes it. A check keyed on "does this arm's case carry a payload?" rather than on the bindings in hand would have rejected this one too.
```maxon
typealias Code = int(0 to 255)

union U
	a(x Code)
	b
	c
end 'U'

function main() returns ExitCode
	let u = U.a(9)
	var t = 0 as Code
	match u 'k'
		a(n) then t = n and fallthrough
		b or
		c then t = try t + 1 otherwise panic("out of range")
	end 'k'
	return t as ExitCode
end 'main'
```
```exitcode
10
```

<!-- test: two-binding-arms-fall-through -->
Two arms that each bind a managed payload AND fall through: each arm's binding is released on ITS OWN exit, not accumulated for the continuation. Both paths are leak-free.
```maxon

union U
	a(x String)
	b(y String)
end 'U'

function main() returns ExitCode
	let u = U.b("the taken arm b string, long enough to be a real heap allocation")
	match u 'check'
		a(s) then print(s)
		b(t) then print(t)
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
the taken arm b string, long enough to be a real heap allocation
```

<!-- test: var-reassign-after-partial-move -->
A `var` union survives a binding match, and a REASSIGNMENT between the two matches is the shape this case pins: the old value is dropped at the reassignment, payload and all, and the new one at scope exit, both leak-free.
```maxon

union Message
	silent
	text(body String)
end 'Message'

function main() returns ExitCode
	var m = Message.text("reassign first payload string long enough to be a real heap allocation")
	match m 'check'
		silent then return 0
		text(s) then print(s)
	end 'check'
	m = Message.text("reassign second payload string long enough to be a real heap allocation")
	match m 'again'
		silent then return 0
		text(t) then print(t)
	end 'again'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
reassign first payload string long enough to be a real heap allocationreassign second payload string long enough to be a real heap allocation
```

<!-- test: construct-co-owns-string-source -->
Storing a String binding into a union payload copies it: the payload slot holds its own String, `msg` stays live and readable, and each is released once at its own owner's exit.
```maxon
typealias Integer = int(i64.min to i64.max)

function build(x Integer) returns String
	return "v{x}"
end 'build'

union Message
	silent
	text(body String)
end 'Message'

function main() returns ExitCode
	let msg = build(1)
	let m = Message.text(msg.clone())
	print("{m}")
	print(msg)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
textv1

```

<!-- test: construct-co-owns-struct-source -->
The struct spelling of the case above. `Shape.solid(b)` gives the payload its own `Body`; `b` stays readable, and each `Body` is released once: the union's by its drop and `b`'s by `b`'s.
```maxon
typealias Integer = int(i64.min to i64.max)

type Body
	export var mass as Integer

	static function create(mass Integer) returns Self
		return Self{mass: mass}
	end 'create'
end 'Body'

union Shape
	empty
	solid(body Body)
end 'Shape'

function main() returns ExitCode
	let b = Body.create(5)
	let s = Shape.solid(b.clone())
	print("{s}")
	return try b.mass as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```
```stdout
solid

```

<!-- test: a-lending-match-leaves-the-union-for-a-second-match -->
A `match` on a plain union lends it and never consumes it, so a second `match` reads it again.
```maxon
typealias Integer = int(i64.min to i64.max)

type Body
	export var mass as Integer

	static function create(mass Integer) returns Self
		return Self{mass: mass}
	end 'create'
end 'Body'

union Shape
	empty
	solid(body Body)
end 'Shape'

function main() returns ExitCode
	let s = Shape.solid(Body.create(5))
	let first = match s 'check'
		empty gives 0
		solid(b) gives b.mass
	end 'check'
	let second = match s 'again'
		empty gives 0
		solid(b) gives b.mass
	end 'again'
	return try first + second otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: a-binding-arm-reads-the-matched-union-again -->
The arm binds `s` and reads `m` again: the match lends the union, so `grab` finds it whole.
```maxon
typealias Integer = int(i64.min to i64.max)

union M
	silent
	text(body String)
end 'M'

function grab(m M) returns Integer
	return match m 'g'
		silent gives 0 as Integer
		text(s) gives s.byteLength() as Integer
	end 'g'
end 'grab'

function main() returns ExitCode
	let m = M.text("an owned payload string, long enough to be a real heap allocation")
	let r = match m 'k'
		silent gives 0 as Integer
		text(s) gives try grab(m) + (s.byteLength() as Integer) otherwise panic("out of range")
	end 'k'
	print("r={r}")
	return 0
end 'main'
```
```stdout
r=130
```
```exitcode
0
```

<!-- test: a-nested-match-reads-the-union-its-arm-matched -->
The nested `match m` reads the union the outer arm matched; a lending `match` never empties it.
```maxon
typealias Integer = int(i64.min to i64.max)

union M
	silent
	text(body String)
end 'M'

function main() returns ExitCode
	let m = M.text("an owned payload string, long enough to be a real heap allocation")
	let r = match m 'k'
		silent gives 0 as Integer
		text gives match m 'again'
			silent gives 1 as Integer
			text(t) gives t.byteLength() as Integer
		end 'again'
	end 'k'
	print("r={r}")
	return 0
end 'main'
```
```stdout
r=65
```
```exitcode
0
```

<!-- test: the-consumed-scrutinee-stays-live-in-a-sibling-arm -->
**THE OVER-REJECTION GUARD for the two refusals above.** The arms of a match are MUTUALLY EXCLUSIVE, so an arm that moved the payload out says nothing about the arm that did not run: reading `m` in a SIBLING arm is legal and must stay legal. A check that left the scrutinee marked as moved for the rest of the match would reject this, and would do it ORDER-DEPENDENTLY, since swapping the two arms makes the same program compile again.
```maxon
typealias Integer = int(i64.min to i64.max)

union M
	silent
	text(body String)
end 'M'

function grab(m M) returns Integer
	return match m 'g'
		silent gives 0 as Integer
		text(s) gives s.byteLength() as Integer
	end 'g'
end 'grab'

function main() returns ExitCode
	let m = M.text("an owned payload string, long enough to be a real heap allocation")
	let r = match m 'k'
		text(s) gives s.byteLength() as Integer
		silent gives grab(m)
	end 'k'
	print("r={r}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
r=65
```

<!-- test: a-union-matched-in-a-nested-arm-is-read-after-the-match -->
Neither the outer nor the nested `match` consumes `m`, so `grab` reads it after both.
```maxon
typealias Integer = int(i64.min to i64.max)

union M
	silent
	text(body String)
end 'M'

function grab(m M) returns Integer
	return match m 'g'
		silent gives 0 as Integer
		text(s) gives s.byteLength() as Integer
	end 'g'
end 'grab'

function main() returns ExitCode
	let m = M.text("an owned payload string, long enough to be a real heap allocation")
	let r = match m 'outer'
		text gives match m 'inner'
			silent gives 0 as Integer
			text(t) gives t.byteLength() as Integer
		end 'inner'
		silent gives 0 as Integer
	end 'outer'
	print("r={r} after={grab(m)}")
	return 0
end 'main'
```
```stdout
r=65 after=65
```
```exitcode
0
```

<!-- test: borrowed-bind-in-an-arm-that-continues -->
The fourth arm exit, beside the fall-through, the `return` and the `break` already pinned: a `continue` releases the binding. 200 rounds, so a payload not released on that exit fails the leak check (exit 99) rather than passing by luck.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Round = int(0 to 1000)

union M
	silent
	text(body String)
end 'M'

function show(m M) returns Integer
	var i = 0 as Round
	var n = 0 as Integer
	var seen = 0 as Integer
	while i < 200 'spin'
		i = i + 1
		match m 'k'
			text(s) then seen = (s.byteLength() as Integer) and fallthrough
			silent then continue
		end 'k'
		n = n + 2
	end 'spin'
	return n if seen > 0 else 99
end 'show'

function main() returns ExitCode
	let m = M.text("a continued-arm payload string, long enough to be a real heap allocation")
	print("n={show(m)}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
n=0
```

<!-- test: borrowed-bind-in-an-arm-that-throws -->
The ERROR channel exit: the arm binds a payload out of the lent parameter and then THROWS, so the binding is released on the propagate path rather than through any of the four normal exits. 200 rounds through a `try ... otherwise`, so a payload leaked on the throw exit fails the leak check (exit 99).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Round = int(0 to 1000)

enum Boom implements Error
	bad
end 'Boom'

union M
	silent
	text(body String)
end 'M'

function show(m M) returns Integer throws Boom
	var seen = 0 as Integer
	match m 'k'
		text(s) then seen = (s.byteLength() as Integer) and fallthrough
		silent then throw Boom.bad
	end 'k'
	return 3 if seen > 0 else 0
end 'show'

function main() returns ExitCode
	let m = M.text("a thrown-arm payload string, long enough to be a real heap allocation")
	var i = 0 as Round
	var n = 0 as Integer
	while i < 200 'spin'
		n = try show(m) otherwise 4
		i = i + 1
	end 'spin'
	return try n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: borrowed-bind-in-an-arm-that-breaks-the-match -->
A `break` out of the MATCH (not out of a loop) leaves the arm with the binding live, and the binding must be released on that exit too. 200 rounds.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Round = int(0 to 1000)

union M
	silent
	text(body String)
end 'M'

function show(m M) returns Integer
	var i = 0 as Round
	var n = 0 as Integer
	var seen = 0 as Integer
	while i < 200 'spin'
		match m 'k'
			text(s) then seen = (s.byteLength() as Integer) and fallthrough
			silent then break
		end 'k'
		n = try n + 7 otherwise panic("out of range")
		i = i + 1
	end 'spin'
	return n if seen > 0 else 0
end 'show'

function main() returns ExitCode
	let m = M.text("a match-break payload string, long enough to be a real heap allocation")
	print("n={show(m)}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
n=1400
```

<!-- test: borrowed-bind-out-of-a-union-held-in-a-struct-field -->
The scrutinee is neither a local nor a parameter but a struct FIELD read (`h.m`), which is lent as a parameter is, and the field keeps its payload. 200 rounds over the same field: a payload released by a round would be gone for the next, and one kept would leak when the struct is dropped (exit 99).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Round = int(0 to 1000)

union M
	silent
	text(body String)
end 'M'

type Holder
	export var m as M

	static function create(m M) returns Self
		return Self{m: m.clone()}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(M.text("a field-held payload string, long enough to be a real heap allocation"))
	var i = 0 as Round
	var n = 0 as Integer
	while i < 200 'spin'
		match h.m 'k'
			silent then n = try n + 1 otherwise panic("out of range")
			text(s) then n = try n + (s.byteLength() as Integer) otherwise panic("out of range")
		end 'k'
		i = i + 1
	end 'spin'
	print("n={n}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
n=13800
```

<!-- test: union-struct-payload-ranged-alias -->
The `create` parameter is a ranged-int alias, which adds a name to the program alongside the union's `BoxA` payload type. The construct must still read `BoxA` as a struct payload: the alias must not make it a scalar, which would reject the construct with a wrong `E3005` or leak the payload at scope exit.
```maxon
typealias Integer = int(i64.min to i64.max)

type BoxA
	export var label as String

	static function create(x Integer) returns Self
		return Self{label: "v{x}"}
	end 'create'
end 'BoxA'

union UHold
	holds(inner BoxA)
end 'UHold'

function main() returns ExitCode
	let u = UHold.holds(BoxA.create(1))
	print("{u}")
	return 4
end 'main'
```
```exitcode
4
```
```stdout
holds
```

<!-- test: union-struct-payload-ranged-alias-match -->
The match path shares the construct path's hazard: with the ranged-int alias present, the bound payload's `BoxA` type must still be read as a struct, or it would never be released and would leak.
```maxon
typealias Integer = int(i64.min to i64.max)

type BoxA
	export var label as String

	static function create(x Integer) returns Self
		return Self{label: "v{x}"}
	end 'create'
end 'BoxA'

union UHold
	holds(inner BoxA)
end 'UHold'

function main() returns ExitCode
	let u = UHold.holds(BoxA.create(1))
	match u 'm'
		holds(inner) then return 6 if inner.label.byteLength() > 0 else 0
	end 'm'
end 'main'
```
```exitcode
6
```

<!-- test: labeled-payload-args-two-scalar-fields -->
A two-field case constructed with a labelled second argument (`pair(7, column: 13)`) follows the call-argument rule: the first argument is positional, the second is named, and each value goes to the payload field its label names. So `line` carries 7 and `column` carries 13, and the match sums them to 20.
```maxon
typealias Code = int(0 to 100)

union LexErr
	none
	pair(line Code, column Code)
end 'LexErr'

function main() returns ExitCode
	let e = LexErr.pair(7, column: 13)
	match e 'k'
		none then return 0
		pair(line, column) then return (line + column)
	end 'k'
end 'main'
```
```exitcode
20
```

<!-- test: error.payload-second-arg-positional -->
The payload argument list follows the call-argument rule: the second and later arguments must be named. A bare second argument (`pair(7, 13)`) is rejected, as it is in a call.
```maxon
typealias Code = int(0 to 100)

union LexErr
	none
	pair(line Code, column Code)
end 'LexErr'

function main() returns ExitCode
	let e = LexErr.pair(7, 13)
	return 0
end 'main'
```
```maxoncstderr
error E2053: <fragment>:10:25: the second and later arguments must be named ('name: value')
```

<!-- test: error.payload-first-arg-named -->
The FIRST payload argument must be positional. A labelled first argument (`pair(line: 7, column: 13)`) is rejected: a case's payload is ordered by its declaration, so the first slot needs no name to find its place.
```maxon
typealias Code = int(0 to 100)

union LexErr
	none
	pair(line Code, column Code)
end 'LexErr'

function main() returns ExitCode
	let e = LexErr.pair(line: 7, column: 13)
	return 0
end 'main'
```
```maxoncstderr
error E2052: <fragment>:10:22: the first argument cannot be named because its parameter has no default
```

<!-- test: error.payload-unknown-label -->
A named payload argument whose label names no payload field of the case (`pair(7, bogus: 9)`) is rejected as an unknown field.
```maxon
typealias Code = int(0 to 100)

union LexErr
	none
	pair(line Code, column Code)
end 'LexErr'

function main() returns ExitCode
	let e = LexErr.pair(7, bogus: 9)
	return 0
end 'main'
```
```maxoncstderr
error E3144: <fragment>:10:25: case 'pair' of `union LexErr` has no payload named 'bogus'
```

<!-- test: error.payload-duplicate-label -->
Filling the same payload slot twice, a genuine repeat (`pair(7, column: 13, column: 14)`), is rejected as a duplicate.
```maxon
typealias Code = int(0 to 100)

union LexErr
	none
	pair(line Code, column Code)
end 'LexErr'

function main() returns ExitCode
	let e = LexErr.pair(7, column: 13, column: 14)
	return 0
end 'main'
```
```maxoncstderr
error E3018: <fragment>:10:37: field 'column' of 'LexErr' is initialized twice by this literal
```

<!-- test: error.payload-missing-arg -->
Every declared payload slot must be given a value; a union payload has no defaults. Omitting `column` (`pair(7)`) is rejected as an uninitialized field.
```maxon
typealias Code = int(0 to 100)

union LexErr
	none
	pair(line Code, column Code)
end 'LexErr'

function main() returns ExitCode
	let e = LexErr.pair(7)
	return 0
end 'main'
```
```maxoncstderr
error E3086: <fragment>:10:17: field 'column' of 'LexErr' is not initialized by this literal, and it has no default value
```

<!-- test: a-recursive-union-payload-with-a-case-that-ends-it-is-built -->
A union payload may be another payload-bearing union, to any depth, and the union being declared, where a case holds none of
it: `leaf` ends every `Tree`.
```maxon
union Tree
	node(left Tree)
	leaf
end 'Tree'

function depth(t Tree) returns ExitCode
	return match t 't'
		leaf gives 0 as ExitCode
		node(left) gives try depth(left) + 1 otherwise panic("too deep")
	end 't'
end 'depth'

function main() returns ExitCode
	return depth(Tree.node(Tree.node(Tree.leaf)))
end 'main'
```
```exitcode
2
```

<!-- test: error.wrong-union-in-a-nested-union-payload -->
A nested union payload slot admits its OWN union and no other: an `Other` value in an `Inner` slot is a type mismatch, even though both are unions with payloads. The error is anchored at the ARGUMENT, not at the case name.
```maxon
typealias Integer = int(i64.min to i64.max)

union Inner
	empty
	a(x Integer)
end 'Inner'

union Other
	none
	b(y Integer)
end 'Other'

union Wrap
	bare
	wrap(inner Inner)
end 'Wrap'

function main() returns ExitCode
	let w = Wrap.wrap(Other.b(5))
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:20:30: type mismatch: 'expected Inner, got Other'
```

<!-- test: a-copied-container-field-bind-then-the-field-is-read-again -->
A union read out of a field is bound as a copy, `let borrowed = h.ty.clone()`, and the field is read again after the match on the copy. The copy owns its own payload, so matching it takes nothing from the field, and both reads answer 67.
```maxon
typealias Integer = int(i64.min to i64.max)

union Ty
	concrete(name String)
	stringy
end 'Ty'

type Holder
	export var ty as Ty

	static function create(consumes ty Ty) returns Self
		return Self{ty: ty}
	end 'create'
end 'Holder'

function tyLen(ty Ty) returns Integer
	return match ty 'l'
		concrete(name) gives name.byteLength() as Integer
		stringy gives 0
	end 'l'
end 'tyLen'

function main() returns ExitCode
	let h = Holder.create(Ty.concrete("a co-owned payload string, long enough to be a real heap allocation"))
	let borrowed = h.ty.clone()
	let first = match borrowed 'b'
		concrete(name) gives try name.byteLength() as ExitCode otherwise panic("out of range")
		stringy gives 0
	end 'b'
	let second = tyLen(h.ty)
	print("first={first} second={second}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
first=67 second=67
```

<!-- test: co-owned-nested-payload-bound-inside-a-borrowed-union-s-arm -->
**THE SAME RULE ONE LEVEL DOWN.** `steal(e Expr)` binds `ty` out of a LENT parameter, and an INLINE nested `match ty` reads it. The nested match must leave the `Ty` the caller still reaches through `e` whole, so the caller's own re-match reads its payload again, and the payload is freed once (a second free or a leak is exit 99, not a wrong number).
```maxon
typealias Integer = int(i64.min to i64.max)

union Ty
	concrete(name String)
	stringy
end 'Ty'

union Expr
	direct(ty Ty)
	unresolved
end 'Expr'

function steal(e Expr) returns Integer
	return match e 'i'
		direct(ty) gives match ty 't'
			concrete(name) gives name.byteLength() as Integer
			stringy gives 0
		end 't'
		unresolved gives 99
	end 'i'
end 'steal'

function main() returns ExitCode
	let e = Expr.direct(Ty.concrete("a nested payload string, long enough to be a real heap allocation"))
	let stolen = steal(e)
	let again = match e 'k'
		direct(ty) gives match ty 'u'
			concrete(name) gives try name.byteLength() as ExitCode otherwise panic("out of range")
			stringy gives 0
		end 'u'
		unresolved gives 99
	end 'k'
	print("stolen={stolen} again={again}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
stolen=65 again=65
```

<!-- test: the-same-nested-payload-handed-to-a-helper-instead -->
**THE CONTROL FOR THE CASE ABOVE.** The identical program with the inline nested match replaced by a HELPER CALL: `tyLen(ty)` hands the `Ty` to a callee whose own parameter is lent, so the callee only reads it. The two spellings answer the same way, so a change cannot fix one and leave the other.
```maxon
typealias Integer = int(i64.min to i64.max)

union Ty
	concrete(name String)
	stringy
end 'Ty'

union Expr
	direct(ty Ty)
	unresolved
end 'Expr'

function tyLen(ty Ty) returns Integer
	return match ty 'l'
		concrete(name) gives name.byteLength() as Integer
		stringy gives 0
	end 'l'
end 'tyLen'

function steal(e Expr) returns Integer
	return match e 'i'
		direct(ty) gives tyLen(ty)
		unresolved gives 99
	end 'i'
end 'steal'

function main() returns ExitCode
	let e = Expr.direct(Ty.concrete("a nested payload string, long enough to be a real heap allocation"))
	let stolen = steal(e)
	let again = match e 'k'
		direct(ty) gives try tyLen(ty) as ExitCode otherwise panic("out of range")
		unresolved gives 99
	end 'k'
	print("stolen={stolen} again={again}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
stolen=65 again=65
```

<!-- test: co-owned-array-element-bind-then-the-element-is-read-again -->
**THE CONTAINER ROUTE.** An array element read is a lend the array keeps, and the `let` bound to it is matched, then the element is read again: the match must leave the element's payload in the array, so the later `arr.get(0)` reads it whole.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias TyArray = Array with Ty

union Ty
	concrete(name String)
	stringy
end 'Ty'

function tyLen(ty Ty) returns Integer
	return match ty 'l'
		concrete(name) gives name.byteLength() as Integer
		stringy gives 0
	end 'l'
end 'tyLen'

function main() returns ExitCode
	var arr = TyArray.create(0)
	arr.push(Ty.concrete("an array element payload, long enough to be a real heap allocation"))
	let borrowed = arr.get(0)
	let first = match borrowed 'b'
		concrete(name) gives try name.byteLength() as ExitCode otherwise panic("out of range")
		stringy gives 0
	end 'b'
	let second = tyLen(arr.get(0))
	print("first={first} second={second}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
first=66 second=66
```

<!-- test: a-thrown-field-of-a-co-owned-container-is-retained-not-moved-out -->
**THE SAME QUESTION IN THE THROW CHANNEL.** A `throw c.e` out of a container the frame only holds a copy of (`let c = g.inner`, a read out of a mutable field) must not take the payload out of the field: the caller's `whyLen(g.inner.e)` reads it after the catch, and the payload is freed once (a second free or a leak is exit 99, not a wrong number).
```maxon
typealias Integer = int(i64.min to i64.max)

union Err
	bad(why String)
end 'Err'

type Inner
	export var e as Err

	static function create(e Err) returns Self
		return Self{e: e.clone()}
	end 'create'
end 'Inner'

type Outer
	export var inner as Inner

	static function create(inner Inner) returns Self
		return Self{inner: inner.clone()}
	end 'create'
end 'Outer'

function boom(g Outer) returns Integer throws Err
	let c = g.inner.clone()
	throw c.e
end 'boom'

function whyLen(e Err) returns Integer
	return match e 'l'
		bad(why) gives why.byteLength() as Integer
	end 'l'
end 'whyLen'

function main() returns ExitCode
	let g = Outer.create(Inner.create(Err.bad("a thrown field payload, long enough to be a real heap allocation")))
	let first = try boom(g) otherwise 7
	let second = whyLen(g.inner.e)
	print("first={first} second={second}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
first=7 second=64
```

<!-- test: a-returned-co-owned-union-is-not-moved-out-of -->
**A CALL'S RESULT IS ITS OWN VALUE.** `getTy`'s body is `return h.ty`, so the caller's `t` and the receiver's field must not share one value that matching `t` would empty: matching `t` and reading its payload leaves `h.ty` whole, and both reads answer the same.
```maxon
typealias Integer = int(i64.min to i64.max)

union Ty
	concrete(name String)
	stringy
end 'Ty'

type Holder
	export var ty as Ty

	static function create(ty Ty) returns Self
		return Self{ty: ty.clone()}
	end 'create'
end 'Holder'

function getTy(h Holder) returns Ty
	return h.ty.clone()
end 'getTy'

function tyLen(ty Ty) returns Integer
	return match ty 'l'
		concrete(name) gives name.byteLength() as Integer
		stringy gives 0
	end 'l'
end 'tyLen'

function main() returns ExitCode
	let h = Holder.create(Ty.concrete("a returned co-owned payload, long enough for the heap"))
	let t = getTy(h)
	let first = match t 'b'
		concrete(name) gives try name.byteLength() as ExitCode otherwise panic("out of range")
		stringy gives 0
	end 'b'
	let second = tyLen(h.ty)
	print("first={first} second={second}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
first=53 second=53
```

<!-- test: a-caught-retained-error-box-is-not-moved-out-of -->
**AND ACROSS THE ERROR CHANNEL.** `throw h.e` out of a lent container hands the handler a value that `match e` reads, and the handler's match must not empty a slot that `whyLen(h.e)` reads one line later.
```maxon
typealias Integer = int(i64.min to i64.max)

union Err
	bad(why String)
end 'Err'

type Holder
	export var e as Err

	static function create(e Err) returns Self
		return Self{e: e.clone()}
	end 'create'
end 'Holder'

function boom(h Holder) returns Integer throws Err
	throw h.e.clone()
end 'boom'

function whyLen(e Err) returns Integer
	return match e 'l'
		bad(why) gives why.byteLength() as Integer
	end 'l'
end 'whyLen'

function main() returns ExitCode
	let h = Holder.create(Err.bad("a caught retained payload, long enough for the heap"))
	var first = 0 as Integer
	try boom(h) otherwise (e) 'caught'
		first = match e 'm'
			bad(why) gives why.byteLength() as Integer
		end 'm'
	end 'caught'
	let second = whyLen(h.e)
	print("first={first} second={second}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
first=51 second=51
```

<!-- test: a-co-owned-payload-moved-out-of-a-sole-box-is-still-co-owned -->
**A PAYLOAD STORED INTO A BOX IS NOT THE BOX'S ALONE.** `Wrap.held(inner)` over a lent `inner` gives the box its own payload without emptying the caller's `Inner`, so the INLINE nested `match i` over the payload read out of `w` must not null the caller's `Inner` slot: the caller's own re-match reads it whole afterwards.
```maxon
typealias Integer = int(i64.min to i64.max)

union Inner
	text(body String)
end 'Inner'

union Wrap
	held(i Inner)
end 'Wrap'

function probe(inner Inner) returns Integer
	let w = Wrap.held(inner.clone())
	return match w 'o'
		held(i) gives match i 'n'
			text(body) gives body.byteLength() as Integer
		end 'n'
	end 'o'
end 'probe'

function main() returns ExitCode
	let inner = Inner.text("a co-owned payload inside a sole box, long enough for the heap")
	let n = probe(inner)
	let again = match inner 'k'
		text(body) gives try body.byteLength() as ExitCode otherwise panic("out of range")
	end 'k'
	print("n={n} again={again}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
n=62 again=62
```

<!-- test: a-co-owned-payload-out-of-a-sole-box-through-a-helper -->
**CONTROL ONE FOR THE CASE ABOVE.** The identical program with the inline nested match replaced by a HELPER CALL: the callee's parameter is lent, so it only reads. The same pairing `the-same-nested-payload-handed-to-a-helper-instead` makes for the outer level.
```maxon
typealias Integer = int(i64.min to i64.max)

union Inner
	text(body String)
end 'Inner'

union Wrap
	held(i Inner)
end 'Wrap'

function innerLen(i Inner) returns Integer
	return match i 'n'
		text(body) gives body.byteLength() as Integer
	end 'n'
end 'innerLen'

function probe(inner Inner) returns Integer
	let w = Wrap.held(inner.clone())
	return match w 'o'
		held(i) gives innerLen(i)
	end 'o'
end 'probe'

function main() returns ExitCode
	let inner = Inner.text("a co-owned payload inside a sole box, long enough for the heap")
	let n = probe(inner)
	let again = match inner 'k'
		text(body) gives try body.byteLength() as ExitCode otherwise panic("out of range")
	end 'k'
	print("n={n} again={again}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
n=62 again=62
```

<!-- test: a-freshly-built-payload-in-a-sole-box-is-genuinely-sole -->
**CONTROL TWO.** The same box and the same inline nested match, but the payload is CONSTRUCTED at the construct site, so the frame really is the payload's only owner and the program is correct either way. Its answer attributes the fault above to storing a value the caller still holds, and to nothing about nesting, depth, or the inline spelling.
```maxon
typealias Integer = int(i64.min to i64.max)

union Inner
	text(body String)
end 'Inner'

union Wrap
	held(i Inner)
end 'Wrap'

function probe() returns Integer
	let w = Wrap.held(Inner.text("a freshly built payload inside a sole box, heap-long"))
	return match w 'o'
		held(i) gives match i 'n'
			text(body) gives body.byteLength() as Integer
		end 'n'
	end 'o'
end 'probe'

function main() returns ExitCode
	print("n={probe()}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
n=52
```

<!-- test: a-list-element-removed-from-its-container-may-still-be-co-owned -->
**REMOVING AN ELEMENT PROVES THE CONTAINER NO LONGER HOLDS IT, NOT THAT NOBODY DOES.** `list.append(ty)` over a lent `ty` stores its own copy, so `removeFirst()` hands back a value the caller's `ty` does not share, and matching the result must leave the caller's `Ty` whole.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias TyList = List with Ty

union Ty
	concrete(name String)
end 'Ty'

function steal(ty Ty) returns Integer
	var list = TyList.create()
	list.append(ty.clone())
	let got = try list.removeFirst() otherwise panic("removeFirst failed")
	return match got 'm'
		concrete(name) gives name.byteLength() as Integer
	end 'm'
end 'steal'

function main() returns ExitCode
	let ty = Ty.concrete("a list element payload co-owned by its caller, heap-long")
	let n = steal(ty)
	let again = match ty 'k'
		concrete(name) gives try name.byteLength() as ExitCode otherwise panic("out of range")
	end 'k'
	print("n={n} again={again}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
n=56 again=56
```

<!-- test: the-array-spelling-of-a-removed-element-was-never-wrong -->
**THE CONTROL THAT NAMES THE DOOR.** `Array.remove` and `List.removeFirst` are two spellings of one operation: both hand back an element that matching must not use to empty a slot the caller reads, and both answer the same way.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias TyArray = Array with Ty

union Ty
	concrete(name String)
end 'Ty'

function steal(ty Ty) returns Integer
	var arr = TyArray.create(0)
	arr.push(ty.clone())
	let got = arr.remove(0)
	return match got 'm'
		concrete(name) gives name.byteLength() as Integer
	end 'm'
end 'steal'

function main() returns ExitCode
	let ty = Ty.concrete("a list element payload co-owned by its caller, heap-long")
	let n = steal(ty)
	let again = match ty 'k'
		concrete(name) gives try name.byteLength() as ExitCode otherwise panic("out of range")
	end 'k'
	print("n={n} again={again}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
n=56 again=56
```

<!-- test: error.a-call-that-replaces-the-owner-of-a-borrowed-payload-is-refused -->
The arm of a `match` on `cell.slot` binds `s`, a payload lent out of the box the field holds, and makes one call with it: `replaceThenMeasure` is a `mutates self` method that reassigns the field, which would free the box `s` was lent from before the callee reads it. The call is refused where the arm changes `cell` (E3186); the fix the message names is to match on a copy, `cell.slot.clone()`.
```maxon
typealias Integer = int(i64.min to i64.max)

union Slot
	filled(s String)
	empty(n Integer)
end 'Slot'

type Cell
	export var slot as Slot

	static function create(consumes slot Slot) returns Self
		return Self{slot: slot}
	end 'create'

	// Frees the box its argument was borrowed out of, BEFORE reading the argument. The
	// `refill` allocation is what makes the freed record's reuse observable rather than benign.
	function replaceThenMeasure(mutates self, borrowed String) returns Integer
		self.slot = Slot.empty(7)
		let refill = "a fresh allocation of its own, reusing the freed record"
		return try (borrowed.byteLength() * 1000 + refill.byteLength()) as Integer otherwise panic("out of range")
	end 'replaceThenMeasure'
end 'Cell'

function main() returns ExitCode
	var cell = Cell.create(Slot.filled("the borrowed payload, long enough to be a real heap allocation"))
	let measured = match cell.slot 'm'
		filled(s) gives cell.replaceThenMeasure(s)
		empty(n) gives n
	end 'm'
	print("measured={measured}")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/union-managed-payload/error.a-call-that-replaces-the-owner-of-a-borrowed-payload-is-refused.maxon:28:19: 'cell' is borrowed by a binding of an enclosing match on 'cell.slot'; match on a copy: 'cell.slot.clone()', or change it after the match
```

<!-- test: the-same-arm-with-a-callee-that-frees-nothing -->
**THE CONTROL FOR THE CASE ABOVE.** The identical program with the field reassignment taken out of the callee compiles and prints the same number the refused program would have: the discriminator is the callee's change to the box the payload is lent from, not the arm's shape, not the payload's kind, and not the fact that a call is what receives it.
```maxon
typealias Integer = int(i64.min to i64.max)

union Slot
	filled(s String)
	empty(n Integer)
end 'Slot'

type Cell
	export var slot as Slot

	static function create(slot Slot) returns Self
		return Self{slot: slot.clone()}
	end 'create'

	function measureOnly(borrowed String) returns Integer
		let refill = "a fresh allocation of its own, reusing the freed record"
		return try (borrowed.byteLength() * 1000 + refill.byteLength()) as Integer otherwise panic("out of range")
	end 'measureOnly'
end 'Cell'

function main() returns ExitCode
	let cell = Cell.create(Slot.filled("the borrowed payload, long enough to be a real heap allocation"))
	let measured = match cell.slot 'm'
		filled(s) gives cell.measureOnly(s)
		empty(n) gives n
	end 'm'
	print("measured={measured}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
measured=62055
```

<!-- test: a-float-payload-is-constructed-and-matched -->
A `float` payload is built, carried in the union's box and bound back out by a match, like any other scalar.
```maxon
union Reading
	celsius(value FullRangeFloat)
	missing
end 'Reading'

function describe(r Reading) returns String
	return match r 'which'
		celsius(value) gives "celsius {value}"
		missing gives "missing"
	end 'which'
end 'describe'

function main() returns ExitCode
	print("{describe(Reading.celsius(21.5))}\n")
	print("{describe(Reading.missing)}\n")
	print("{describe(Reading.celsius(-3.25))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
celsius 21.5
missing
celsius -3.25
```

<!-- test: a-float-payload-crosses-a-mailbox -->
A union with a `float` payload is a message argument like any other; one service prints in FIFO order.
```maxon
union Reading
	celsius(value FullRangeFloat)
	missing
end 'Reading'

service Thermometer has stopPolicy Drain
	var shown as Integer

	static function create() returns Self
		return Self{shown: 0}
	end 'create'

	export function show(mutates self, consumes r Reading)
		self.shown = try self.shown + 1 otherwise panic("out of range")
		match r 'which'
			celsius(value) then print("{self.shown}: celsius {value}\n")
			missing then print("{self.shown}: missing\n")
		end 'which'
	end 'show'
end 'Thermometer'

function main() returns ExitCode
	let t = spawn Thermometer.create()
	try t.show(Reading.celsius(21.5)) otherwise panic("send show")
	try t.show(Reading.missing) otherwise panic("send show")
	try t.show(Reading.celsius(-3.25)) otherwise panic("send show")
	t.stop()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
1: celsius 21.5
2: missing
3: celsius -3.25
```

<!-- test: a-float-payload-beside-other-payloads -->
A case carrying a `String` and a `float` binds both fields; the managed field is released with the box.
```maxon
union Sample
	labelled(label String, value FullRangeFloat)
	count(n Integer)
end 'Sample'

function describe(s Sample) returns String
	return match s 'which'
		labelled(label, value) gives "{label}={value}"
		count(n) gives "count={n}"
	end 'which'
end 'describe'

function main() returns ExitCode
	print("{describe(Sample.labelled("pressure, a label long enough to be a heap string", value: 101.325))}\n")
	print("{describe(Sample.count(4))}\n")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
pressure, a label long enough to be a heap string=101.325
count=4
```

<!-- test: an-int-argument-widens-into-a-float-payload -->
An integer literal at a `float` payload widens to the float, in a function body and in a top-level `let`'s
initializer alike.
```maxon
union Reading
	celsius(value FullRangeFloat)
	missing
end 'Reading'

let atStart = Reading.celsius(3)

function describe(r Reading) returns String
	return match r 'which'
		celsius(value) gives "celsius {value}"
		missing gives "missing"
	end 'which'
end 'describe'

function main() returns ExitCode
	print("{describe(Reading.celsius(21))}\n")
	print("{describe(atStart)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
celsius 21.0
celsius 3.0
```

<!-- test: a-float-payload-union-is-read-back-through-from-name -->
`fromName` with a literal case name takes the payload as its extra argument, a `float` one included.
```maxon
union Reading
	celsius(value FullRangeFloat)
	missing
end 'Reading'

function main() returns ExitCode
	let r = Reading.fromName("celsius", 21.5)
	match r 'which'
		celsius(value) then print("celsius {value}\n")
		missing then print("missing\n")
	end 'which'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
celsius 21.5
```

<!-- test: error.a-call-that-replaces-the-holder-of-a-borrowed-payload-is-refused -->
A payload bound out of a union held by a `let` field is still lent from the box that holds it, and the box from the record that holds that. `measure` binds `s` in a `match` on `shelf.holder.slot` and makes one call that hands `mutates shelf` to a function that replaces `shelf.holder`: the call is refused (E3186), because it would free what `s` was lent from.
```maxon
typealias Integer = int(i64.min to i64.max)

union Slot
	filled(s String)
	empty(n Integer)
end 'Slot'

type Holder
	export let slot as Slot

	static function create(consumes slot Slot) returns Self
		return Self{slot: slot}
	end 'create'
end 'Holder'

type Shelf
	export var holder as Holder

	static function create(consumes holder Holder) returns Self
		return Self{holder: holder}
	end 'create'
end 'Shelf'

function measure(mutates shelf Shelf) returns Integer
	return match shelf.holder.slot 'm'
		filled(s) gives replaceThenMeasure(s, shelf: shelf)
		empty(n) gives n
	end 'm'
end 'measure'

function text(n Integer) returns String
	return "payload {n} built at runtime, long enough to be a real heap allocation"
end 'text'

function reuse(borrowed String) returns Integer
	let refill = "r{borrowed.byteLength()} a fresh allocation of its own, reusing the freed record, yes"
	let again = "q{refill.byteLength()} another allocation of its own, reusing the freed record, ok"
	return try (borrowed.byteLength() * 1000 + again.byteLength()) as Integer otherwise panic("out of range")
end 'reuse'

function replaceThenMeasure(borrowed String, mutates shelf Shelf) returns Integer
	shelf.holder = Holder.create(Slot.empty(7))
	return reuse(borrowed)
end 'replaceThenMeasure'

function main() returns ExitCode
	var shelf = Shelf.create(Holder.create(Slot.filled(text(5))))
	let measured = measure(shelf)
	print("measured={measured}")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/union-managed-payload/error.a-call-that-replaces-the-holder-of-a-borrowed-payload-is-refused.maxon:27:48: 'shelf' is borrowed by a binding of an enclosing match on 'shelf.holder.slot'; match on a copy: 'shelf.holder.slot.clone()', or change it after the match
```

<!-- test: error.a-call-that-overwrites-the-union-field-that-holds-a-borrowed-payload-is-refused -->
A `match` on a `var` union field binds a payload lent from the box the field holds. `measure` binds `s` and makes one call, to a `mutates self` method that assigns the field, which would free the box the payload is lent from: the call is refused (E3186), and the message names the fix, to match on a copy of the subject.
```maxon
typealias Integer = int(i64.min to i64.max)

union LSlot
	lfilled(s String)
	lempty(n Integer)
end 'LSlot'

type VarHolder
	export var slot as LSlot

	static function create(consumes slot LSlot) returns Self
		return Self{slot: slot}
	end 'create'

	function resetThenLen(mutates self, s String) returns Integer
		self.slot = LSlot.lempty(1)
		return reuse(s)
	end 'resetThenLen'

	function measure(mutates self) returns Integer
		return match slot 'm'
			lfilled(s) gives self.resetThenLen(s)
			lempty(n) gives n
		end 'm'
	end 'measure'
end 'VarHolder'

function text(n Integer) returns String
	return "payload {n} built at runtime, long enough to be a real heap allocation"
end 'text'

function reuse(borrowed String) returns Integer
	let refill = "r{borrowed.byteLength()} a fresh allocation of its own, reusing the freed record, yes"
	let again = "q{refill.byteLength()} another allocation of its own, reusing the freed record, ok"
	return try (borrowed.byteLength() * 1000 + again.byteLength()) as Integer otherwise panic("out of range")
end 'reuse'

function main() returns ExitCode
	var vh = VarHolder.create(LSlot.lfilled(text(5)))
	let d = vh.measure()
	print("d={d}")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/union-managed-payload/error.a-call-that-overwrites-the-union-field-that-holds-a-borrowed-payload-is-refused.maxon:23:21: 'self' is borrowed by a binding of an enclosing match on 'self.slot'; match on a copy: 'self.slot.clone()', or change it after the match
```

<!-- test: error.a-call-that-reassigns-the-field-passed-by-reference-while-a-payload-is-borrowed-is-refused -->
A `mutates` parameter is handed the caller's storage, not a value, so the callee's store replaces whatever slot the argument names. `wipeThenLen` is handed `self.slot` and passes it to `wipe`, which assigns it, while the arm of the `match` on that same field still holds `s`: the call is refused (E3186).
```maxon
typealias Integer = int(i64.min to i64.max)

union LSlot
	lfilled(s String)
	lempty(n Integer)
end 'LSlot'

type VarHolder
	export var slot as LSlot

	static function create(consumes slot LSlot) returns Self
		return Self{slot: slot}
	end 'create'

	function measure(mutates self) returns Integer
		return match slot 'm'
			lfilled(s) gives wipeThenLen(self.slot, s: s)
			lempty(n) gives n
		end 'm'
	end 'measure'
end 'VarHolder'

function text(n Integer) returns String
	return "payload {n} built at runtime, long enough to be a real heap allocation"
end 'text'

function reuse(borrowed String) returns Integer
	let refill = "r{borrowed.byteLength()} a fresh allocation of its own, reusing the freed record, yes"
	let again = "q{refill.byteLength()} another allocation of its own, reusing the freed record, ok"
	return try (borrowed.byteLength() * 1000 + again.byteLength()) as Integer otherwise panic("out of range")
end 'reuse'

function wipe(mutates u LSlot)
	u = LSlot.lempty(1)
end 'wipe'

function wipeThenLen(mutates slot LSlot, s String) returns Integer
	wipe(slot)
	return reuse(s)
end 'wipeThenLen'

function main() returns ExitCode
	var vh = VarHolder.create(LSlot.lfilled(text(5)))
	let d = vh.measure()
	print("d={d}")
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/union-managed-payload/error.a-call-that-reassigns-the-field-passed-by-reference-while-a-payload-is-borrowed-is-refused.maxon:18:38: 'self.slot' is borrowed by a binding of an enclosing match on 'self.slot'; match on a copy: 'self.slot.clone()', or change it after the match
```
