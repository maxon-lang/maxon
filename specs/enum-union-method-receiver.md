---
feature: enum-union-method-receiver
status: experimental
keywords: [enum, union, method, receiver, self, ownership, borrow, static]
category: type-system
---

# An `enum`/`union` method's receiver

## Documentation

`specs/enum-full.md` defines what a method on an `enum` or a `union` computes. This file pins what its **receiver** is: `self`
of a method is the value the method is called on, and it arrives **borrowed**, exactly as an `enum`-typed parameter does. A
method never consumes it, so the caller keeps its value and drops it once.

The receiver cases carry a payload long enough to force a heap allocation, so the leak check has something to catch:
`managed-payload-receiver-never-bound` is the shape in which the payload is managed and the method never binds it;
`two-calls-on-one-managed-receiver` borrows twice and drops once; `self-passed-to-a-free-function` hands `self` on as an
ordinary borrowed argument.

## Binding the receiver's managed payload

A method may bind its receiver's payload with a pattern. The receiver is the caller's value, so the payload is not moved out
of it: the binding holds its own reference and drops it at the end of the arm, and the receiver keeps its own. The match
does not consume the receiver, and asking the same receiver again (`receiver-still-owns-its-payload-after-a-bind`) or
binding it 300 times (`managed-payload-receiver-bind-leak-free`) leaves nothing allocated. See `union-managed-payload.md` for
the rule in full.

`return self` hands the caller a second reference to the receiver's value: each owner drops its own, and the value is freed
once (`return-self-from-a-boxed-union`).

A static method on an `enum` or a `union` is called through the type, as on any other type (`a-static-method-on-a-union-is-called-through-the-type`).

## An enum body has two kinds of member

An `enum` or `union` body holds cases and methods, in any order: a case declared after a method is a case
(`a-case-declared-after-a-method`), a method's closing `end` carries its own label, and the second method's return type is
its own (`two-methods-and-the-second-ones-return-type`). A case may be spelled with a keyword (`end`, `while`, `function`,
`export`), and a method of the enum calls a sibling declared after such a case
(`sibling-call-past-a-case-named-end`, `keyword-named-cases-interleaved-with-methods`, `a-free-call-beside-a-case-named-while`).
An `enum` or `union` has no fields, so `self.x` is refused, for a read and for a write alike.

## Tests

<!-- test: managed-payload-receiver-never-bound -->
```maxon
union Outcome
	pass
	fail(reason String)

	function isPass() returns bool
		return match self 'p'
			pass gives true
			fail gives false
		end 'p'
	end 'isPass'
end 'Outcome'

function main() returns ExitCode
	let o = Outcome.fail("a rather long failure reason to force a heap allocation")
	if o.isPass() 'y'
		return 1
	end 'y'
	return 7
end 'main'
```
```exitcode
7
```

<!-- test: managed-payload-receiver-is-bound -->
The method binds the managed payload out of its borrowed receiver and reads it. The receiver is the caller's value, so the payload is not moved out of it: the binding holds its own reference and drops it at the end of the arm, and the receiver keeps its own. The count balances at exactly one free.
```maxon
union PathError
	missing
	unreadable(path String)

	function displayReason() returns String
		return match self 'k'
			missing gives "no path was given at all, and this literal is heap-long"
			unreadable(path) gives "cannot open {path}"
		end 'k'
	end 'displayReason'
end 'PathError'

function main() returns ExitCode
	let e = PathError.unreadable("/a/rather/long/path/that/forces/a/real/heap/allocation")
	print(e.displayReason())
	return 42
end 'main'
```
```exitcode
42
```
```stdout
cannot open /a/rather/long/path/that/forces/a/real/heap/allocation
```

<!-- test: managed-payload-escapes-through-the-receiver -->
The bound payload is not merely read inside the method, it is returned, so the reference outlives the receiver's borrow and the caller adopts it. The other two payloads are `_`-discarded and stay in the receiver, freed when its owner is.
```maxon
union Record
	pass(specName String, testName String)
	fail(specName String, testName String, reason String)

	function spec() returns String
		return match self 's'
			pass(s, _) gives s.clone()
			fail(s, _, _) gives s.clone()
		end 's'
	end 'spec'
end 'Record'

function main() returns ExitCode
	let r = Record.fail("the spec name, long enough to force a real heap allocation", testName: "the test name, also long enough to be heap allocated", reason: "the failure reason, likewise long enough for the heap")
	print(r.spec())
	return 42
end 'main'
```
```exitcode
42
```
```stdout
the spec name, long enough to force a real heap allocation
```

<!-- test: receiver-still-owns-its-payload-after-a-bind -->
Binding a payload leaves the receiver's own reference intact, so the same receiver is asked twice and the second call still sees the payload's bytes.
```maxon
union PathError
	missing
	unreadable(path String)

	function displayReason() returns String
		return match self 'k'
			missing gives "no path was given at all, and this literal is heap-long"
			unreadable(path) gives "cannot open {path}"
		end 'k'
	end 'displayReason'
end 'PathError'

function main() returns ExitCode
	let e = PathError.unreadable("the path string, itself long enough to be a real heap allocation")
	let first = e.displayReason()
	let second = e.displayReason()
	print(first)
	print(second)
	return 42
end 'main'
```
```exitcode
42
```
```stdout
cannot open the path string, itself long enough to be a real heap allocationcannot open the path string, itself long enough to be a real heap allocation
```

<!-- test: managed-payload-receiver-bind-leak-free -->
⭐ **THE LEAK GATE.** 300 rounds of binding a managed payload out of a borrowed receiver. One
unbalanced `incref` per round leaves the payload's refcount at 300 when the container dies, so the
box is never freed and the run exits 101; one unbalanced `decref` frees it under the container. The
loop is what turns a single off-by-one into a certainty rather than a coin flip.
```maxon
typealias Round = int(0 to 1000)

union PathError
	missing
	unreadable(path String)

	function displayReason() returns String
		return match self 'k'
			missing gives "no path was given at all, and this literal is heap-long"
			unreadable(path) gives "cannot open {path}"
		end 'k'
	end 'displayReason'
end 'PathError'

function main() returns ExitCode
	let e = PathError.unreadable("a heap allocated path string, long enough to be a real one")
	var i = 0 as Round
	while i < 300 'spin'
		let shown = e.displayReason()
		print("{shown}")
		i = i + 1
	end 'spin'
	print(e.displayReason())
	return 42
end 'main'
```
```exitcode
42
```
```stdout
cannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real onecannot open a heap allocated path string, long enough to be a real one

```

<!-- test: managed-payload-bound-out-of-an-RVALUE-receiver -->
The receiver is a TEMPORARY the caller owns for the length of the statement, not a named
binding — so the retain, the arm-exit drop and the temporary's own drop all land in one
statement. The payload must still print intact and the box must still be freed exactly once.
```maxon
union PathError
	missing
	unreadable(path String)

	function displayReason() returns String
		return match self 'k'
			missing gives "no path was given at all, and this literal is heap-long"
			unreadable(path) gives "cannot open {path}"
		end 'k'
	end 'displayReason'
end 'PathError'

function main() returns ExitCode
	print(PathError.unreadable("an rvalue receiver's payload, long enough for the heap").displayReason())
	return 0
end 'main'
```
```exitcode
0
```
```stdout
cannot open an rvalue receiver's payload, long enough for the heap
```

<!-- test: a-method-that-binds-its-payload-and-recurses -->
The method binds its managed payload out of `self` and then calls itself on the same receiver,
four frames deep — four simultaneously live retains of one payload, released as the frames
unwind. A retain that leaked would leave the count at four when the caller's binding dies.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Depth = int(0 to 10)

union M
	silent
	text(body String)

	function spin(d Depth) returns Integer
		return match self 'k'
			silent gives 0
			text(s) gives (try 1 + self.spin((d - 1) if d > 0 else 0) otherwise panic("out of range")) if d > 0 and s.byteLength() > 0 else 1
		end 'k'
	end 'spin'
end 'M'

function main() returns ExitCode
	let m = M.text("a recursively bound payload string, long enough for the heap")
	return try m.spin(4) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: two-calls-on-one-managed-receiver -->
```maxon
union Outcome
	pass
	fail(reason String)

	function isPass() returns bool
		return match self 'p'
			pass gives true
			fail gives false
		end 'p'
	end 'isPass'
end 'Outcome'

function main() returns ExitCode
	let o = Outcome.fail("another long heap allocated failure reason string here")
	let a = o.isPass()
	let b = o.isPass()
	if a or b 'y'
		return 1
	end 'y'
	return 7
end 'main'
```
```exitcode
7
```

<!-- test: self-passed-to-a-free-function -->
```maxon
union Outcome
	pass
	fail(reason String)

	function viaHelper() returns bool
		return helper(self)
	end 'viaHelper'
end 'Outcome'

function helper(o Outcome) returns bool
	return match o 'p'
		pass gives true
		fail gives false
	end 'p'
end 'helper'

function main() returns ExitCode
	let o = Outcome.fail("yet another long heap allocated reason string for the probe")
	if o.viaHelper() 'y'
		return 1
	end 'y'
	return 7
end 'main'
```
```exitcode
7
```

<!-- test: return-self-from-a-boxed-union -->
A boxed union's `self` is borrowed, and it escapes through the same door a struct's does: returning it gives the caller a second reference, so the caller's `c` and the receiver's own `b` each drop it once and the value is freed exactly once.
```maxon
union Boxed
	one(v Integer)
	two(s String)

	function giveBack() returns Boxed
		return self.clone()
	end 'giveBack'
end 'Boxed'

function main() returns ExitCode
	let b = Boxed.one(3)
	let c = b.giveBack()
	match c 'k'
		one(v) then return try v as ExitCode otherwise panic("out of range")
		two then return 1
	end 'k'
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
3
```

<!-- test: a-static-method-on-a-union-is-called-through-the-type -->
A static function of a union is called through the type, with no receiver: the program returns what it returns.
```maxon
typealias Integer = int(i64.min to i64.max)

union Shape
	circle(r Integer)

	static function unit() returns Integer
		return 1
	end 'unit'
end 'Shape'

function main() returns ExitCode
	return try Shape.unit() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: a-static-method-on-an-enum-is-called-through-the-type -->
A static function of an enum is called through the type, with no receiver: the program returns what it returns.
```maxon
typealias Integer = int(i64.min to i64.max)

enum Color
	red

	static function best() returns Integer
		return 1
	end 'best'
end 'Color'

function main() returns ExitCode
	return try Color.best() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: two-methods-and-the-second-ones-return-type -->
```maxon
union Outcome
	pass
	fail(reason String)

	function isPass() returns bool
		return match self 'p'
			pass gives true
			fail gives false
		end 'p'
	end 'isPass'

	function weight() returns Real
		return 2.5
	end 'weight'
end 'Outcome'

function main() returns ExitCode
	let o = Outcome.fail("a rather long failure reason to force a heap allocation")
	if o.isPass() 'y'
		return 1
	end 'y'
	if o.weight() > 2.0 'w'
		return 7
	end 'w'
	return 2
end 'main'

typealias Real = float(f64.min to f64.max)
```
```exitcode
7
```

<!-- test: a-case-declared-after-a-method -->
```maxon
enum Order
	alpha

	function bump() returns Integer
		return 1
	end 'bump'
	omega
end 'Order'

function tagOf(k Order) returns Integer
	return match k 'w'
		alpha gives 1
		omega gives 5
	end 'w'
end 'tagOf'

function main() returns ExitCode
	let e = Order.omega
	return try tagOf(e) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
5
```

<!-- test: keyword-named-cases-interleaved-with-methods -->
Cases named `function`, `end` and `export` interleave with methods, and each case is matched by its own arm: the tags add up to the value the program checks, and the program returns 7.
```maxon
enum Weird
	alpha
	function

	function mid() returns Integer
		var total = 0 as Integer
		while total < 2 'spin'
			total = total + 1
		end 'spin'
		return total
	end 'mid'
	end
	export

	function two() returns Integer
		return 20
	end 'two'

	function three() returns Integer
		return 30
	end 'three'
	omega

	function tag() returns Integer
		return match self 'w'
			alpha gives 1
			function gives 2
			end gives 3
			export gives 4
			omega gives 5
		end 'w'
	end 'tag'
end 'Weird'

function main() returns ExitCode
	let a = Weird.alpha
	let f = Weird.function
	let e = Weird.end
	let x = Weird.export
	let o = Weird.omega
	let acc = try a.tag() + f.tag() * 10 + e.tag() * 100 + x.tag() * 1000 + o.tag() * 10000 otherwise panic("out of range")
	if acc != 54321 'bad'
		return 1
	end 'bad'
	if a.mid() != 2 'badMid'
		return 2
	end 'badMid'
	let both = try a.two() + a.three() otherwise panic("out of range")
	if both != 50 'badTwo'
		return 3
	end 'badTwo'
	return 7
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
7
```

<!-- test: sibling-call-past-a-case-named-end -->
A case named `end` does not close the enum's body: the method declared after it calls a sibling method, and the program returns 7.
```maxon
enum Sib
	alpha
	end
	omega

	function outer() returns Integer
		return try inner() + 1 otherwise panic("out of range")
	end 'outer'

	function inner() returns Integer
		return 6
	end 'inner'
end 'Sib'

function main() returns ExitCode
	let a = Sib.alpha
	return try a.outer() as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
7
```

<!-- test: a-free-call-beside-a-case-named-while -->
```maxon
enum Sib
	alpha
	while

	function outer() returns Integer
		return try helper() + 1 otherwise panic("out of range")
	end 'outer'
end 'Sib'

type Later
	export var n as Integer

	static function make() returns Later
		return Later{n: 0}
	end 'make'

	function helper() returns Integer
		return 99
	end 'helper'
end 'Later'

function helper() returns Integer
	return 6
end 'helper'

function main() returns ExitCode
	let a = Sib.alpha
	return try (a.outer() + Later.make().n) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
7
```

<!-- test: error.field-read-through-an-enum-receiver -->
```maxon
union Outcome
	pass
	fail(reason String)

	function why() returns bool
		return self.reason.byteLength() > 0
	end 'why'
end 'Outcome'

function main() returns ExitCode
	let o = Outcome.fail("a rather long failure reason to force a heap allocation")
	if o.why() 'y'
		return 1
	end 'y'
	return 7
end 'main'
```
```maxoncstderr
error E2015: <fragment>:7:10: Unsupported: a field access through `self` in a method of `enum`/`union` `Outcome` — an enum/union declares no fields; a case's PAYLOAD is bound by a pattern (`match self 'k' … fail(reason) then …`), never read through the receiver
```

<!-- test: error.field-write-through-an-enum-receiver -->
```maxon
union Outcome
	pass
	fail(reason String)

	function clobber() returns bool
		self.reason = "nope"
		return true
	end 'clobber'
end 'Outcome'

function main() returns ExitCode
	let o = Outcome.fail("a rather long failure reason to force a heap allocation")
	if o.clobber() 'y'
		return 1
	end 'y'
	return 7
end 'main'
```
```maxoncstderr
error E2015: <fragment>:7:3: Unsupported: a field access through `self` in a method of `enum`/`union` `Outcome` — an enum/union declares no fields; a case's PAYLOAD is bound by a pattern (`match self 'k' … fail(reason) then …`), never read through the receiver
```

<!-- test: a-directive-selecting-between-two-methods -->
```maxon
enum Plat
	alpha

	#if testing(true)
		function tag() returns Integer
			return 3
		end 'tag'
	#else
		function tag() returns Integer
			return 7
		end 'tag'
	#endif
	omega
end 'Plat'

function main() returns ExitCode
	let p = Plat.omega
	match p 'k'
		alpha then return 1
		omega then return try p.tag() as ExitCode otherwise panic("out of range")
	end 'k'
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
7
```

<!-- test: a-directive-inside-a-method-body -->
```maxon
enum Plat
	alpha

	function tag() returns Integer
		#if testing(true)
			return 3
		#else
			return 7
		#endif
	end 'tag'
	omega
end 'Plat'

function main() returns ExitCode
	let p = Plat.omega
	match p 'k'
		alpha then return 1
		omega then return try p.tag() as ExitCode otherwise panic("out of range")
	end 'k'
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
7
```
