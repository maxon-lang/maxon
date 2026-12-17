---
feature: try-otherwise-value-flow
status: stable
keywords: [try, otherwise, regalloc, codegen, ssa, block-args]
category: error-handling
---

# Try-Otherwise Value Flow

## Documentation

`try CALL otherwise FALLBACK` lowers to a conditional branch on the call's
error flag: the success path uses the call's result, the fallback path
substitutes `FALLBACK`. The parser emits `cmp ne, errorFlag, 0` followed by
`condBr cond, then=fallbackBlock, else=successBlock` — i.e. the success
path is on the **else** edge of the conditional branch.

These tests pin down value flow through that lowering shape end-to-end.
A regression here typically points at the SSA-destruction / edge-copy
machinery in the register allocator: the call result must reach the merge
block via a parallel copy on the success edge, even when that edge ends up
emitted as a conditional jump's target after layout fall-through elimination.

## Tests

<!-- test: try-otherwise-value-flow.success-path-returns-call-result -->
The call returns `10` and does not throw. `try` evaluates to the call's
result, not the fallback. Stresses the success edge of `condBr` (which is
the `else` edge) — the call result must flow through to the merge block.
```maxon
enum E
	bad
end 'E'

function double(x ExitCode) returns ExitCode throws E
	if x > 100 'big'
		throw E.bad
	end 'big'
	return x * 2
end 'double'

function main() returns ExitCode
	let v = try double(5) otherwise 99
	return v
end 'main'
```
```exitcode
10
```

<!-- test: try-otherwise-value-flow.fallback-path-returns-otherwise-value -->
The call throws, so `try` evaluates to the fallback `99` instead of the
call's (default) primary value. Stresses the error edge of `condBr`.
```maxon
enum E
	bad
end 'E'

function alwaysThrows(x ExitCode) returns ExitCode throws E
	if x >= 0 'always'
		throw E.bad
	end 'always'
	return x
end 'alwaysThrows'

function main() returns ExitCode
	let v = try alwaysThrows(5) otherwise 99
	return v
end 'main'
```
```exitcode
99
```

<!-- test: try-otherwise-value-flow.identity-call-success -->
Identity call result reaches the merge block — confirms the value flow is
not specific to a multiplication or any particular arithmetic expression.
```maxon
enum E
	bad
end 'E'

function ident(x ExitCode) returns ExitCode throws E
	if x > 100 'big'
		throw E.bad
	end 'big'
	return x
end 'ident'

function main() returns ExitCode
	let v = try ident(7) otherwise 99
	return v
end 'main'
```
```exitcode
7
```

<!-- test: try-otherwise-value-flow.propagation-success -->
Propagation form: a throwing helper wraps `try CALL` without an `otherwise`.
A successful inner call returns its value; the wrapper then appears in the
outer `try ... otherwise` site. Exercises the propagation lowering shape
(error path re-publishes the flag and returns a default) on the success
branch.
```maxon
enum E
	bad
end 'E'

function double(x ExitCode) returns ExitCode throws E
	if x > 100 'big'
		throw E.bad
	end 'big'
	return x * 2
end 'double'

function wrap() returns ExitCode throws E
	let v = try double(5)
	return v
end 'wrap'

function main() returns ExitCode
	let v = try wrap() otherwise 99
	return v
end 'main'
```
```exitcode
10
```

<!-- test: try-otherwise-value-flow.nested-try-in-arg -->
Nested `try ... otherwise X` in an argument position: the inner try's
result must be visible to the outer call's argument list; a parser binding that
lost it would report `unresolved value name '$tN'`.
```maxon
enum E
	bad
end 'E'

function getString(i ExitCode) returns ExitCode throws E
	if i == 0 'zero'
		throw E.bad
	end 'zero'
	return 42
end 'getString'

function consume(x ExitCode) returns ExitCode throws E
	if x == 0 'empty'
		throw E.bad
	end 'empty'
	return x
end 'consume'

function main() returns ExitCode
	let n = try consume(try getString(1) otherwise 0) otherwise 0
	return n
end 'main'
```
```exitcode
42
```

<!-- test: try-otherwise-value-flow.chained-method-on-try-receiver -->
Regression guard: a method call chained onto a `(try CALL otherwise diverge)`
receiver, followed by another statement in the same block. The receiver's try
moves control flow onto its merge block; the chained method call (and its arg
parse) must emit there, not back on the pre-try block. An argument parse that
re-seeded the emit block to the statement's entry block would leave the
receiver's try-merge block unterminated (assertAllBlocksTerminated panic).
Two such statements in one block expose it — the second try would overwrite the
entry block's terminator, orphaning the first try's merge.
```maxon
function swapFirstTwo(mutates rows StringArray, doSwap bool)
	if doSwap 'swap'
		let tmp = (try rows.get(0) otherwise panic("oob")).clone()
		try rows.set(0, value: try rows.get(1).clone() otherwise panic("oob")) otherwise panic("oob")
		try rows.set(1, value: tmp) otherwise panic("oob")
	end 'swap'
end 'swapFirstTwo'

function main() returns ExitCode
	var rows = StringArray.create(0)
	rows.push("a")
	rows.push("b")
	swapFirstTwo(rows, doSwap: true)
	let first = try rows.get(0) otherwise panic("oob")
	return try first.byteLength() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```


<!-- test: try-otherwise-value-flow.parenthesized-try-in-if-condition -->
A parenthesized `(try CALL otherwise VALUE)` used as an `if` condition. The
bare-`try`-as-if-condition form (`if try f() otherwise … 'l'`) lets the
if-parser own the success/error split and never consumes an `otherwise`, but
that special-case applies only to the condition's DIRECT, unparenthesized try.
Once wrapped in parens, the try is a self-contained boolean value expression
that must consume its own `otherwise` — so this must parse without an
"otherwise requires try" (E3058) error.
```maxon
typealias Tally = int(0 to 125)

typealias BoolArray = Array with bool

function countSet(bits BoolArray) returns Tally
	var n = 0 as Tally
	for i in 0 upto bits.count() 'each'
		if (bits.get(i)) 'set'
			n = try n + 1 otherwise panic("out of range")
		end 'set'
	end 'each'
	return n
end 'countSet'

function main() returns ExitCode
	var b = BoolArray.create(0)
	b.push(true)
	b.push(false)
	b.push(true)
	b.push(true)
	return countSet(b)
end 'main'
```
```exitcode
3
```


<!-- test: try-otherwise-value-flow.try-in-call-arg-in-if-condition -->
A `try CALL otherwise VALUE` used as a CALL ARGUMENT inside an `if` condition.
The bare-`try`-as-if-condition special-case (parseTryExpression's `asIfCond`
early return, which leaves `otherwise` unconsumed) applies only to the
condition's DIRECT top-level try. A try nested inside a call argument is a
self-contained value that must consume its own `otherwise` — so this must parse
without an "otherwise requires try" (E3058) error. Mirrors the compiler's own
`validateEscapes` (`if ... not isHexDigitByte(try bytes.get(i + 2) otherwise 0)`).
```maxon
typealias Octet = int(0 to 255)

typealias OctetArray = Array with Octet

function isBig(b Octet) returns bool
	return b > 100
end 'isBig'

function check(bytes OctetArray, i Octet) returns ExitCode
	if isBig(try bytes.get(i as ElementIndex) otherwise 0) 'big'
		return 1
	end 'big'
	return 0
end 'check'

function main() returns ExitCode
	var a = OctetArray.create(0)
	a.push(200)
	return check(a, i: 0)
end 'main'
```
```exitcode
1
```


<!-- test: try-otherwise-value-flow.field-then-method-on-try-with-break-receiver -->
Regression guard: a FIELD access (not a method call) chained onto a
`(try CALL otherwise break)` receiver, followed by a further method call —
`(try pairs.get(j) otherwise break).label.count()` inside a loop. The receiver's
`otherwise break` moves control flow onto the try's merge block, where the
receiver value is defined; the chained `.label` fieldLoad must emit on THAT
merge block, not the pre-try block. A postfix field-load arm that emitted into a
stale `block` parameter, where the method-call arm uses `currentBlock`, would
reference the receiver value before its defining op, leaving the producer type
unresolved and crashing the cmp operand typing (`pickOperandType` panic). Mirrors the compiler's own
`sortSanitizedPairsByLengthDesc`.
```maxon
type Row
	export var label as String

	static function create(label String) returns Row
		return Self{label: label.clone()}
	end 'create'
end 'Row'

typealias RowArray = Array with Row

function longestLen(rows RowArray) returns ExitCode
	var best = 0 as GraphemeIndex
	var i = 0 as Count
	while i < rows.count() 'scan'
		let len = (rows.get(i)).label.count()
		if len > best 'bigger'
			best = len as GraphemeIndex
		end 'bigger'
		i = i + 1
	end 'scan'
	return try best as ExitCode otherwise panic("out of range")
end 'longestLen'

function main() returns ExitCode
	var rows = RowArray.create(0)
	rows.push(Row.create("ab"))
	rows.push(Row.create("abcd"))
	rows.push(Row.create("a"))
	return longestLen(rows)
end 'main'
```
```exitcode
4
```

<!-- test: try-otherwise-value-flow.borrowed-aggregate-fallback -->
A BORROWED struct fallback merges with the try's owned result through the same door a borrowed `return`
and a borrowed `gives` arm take: the phi owns one reference on both edges, so the fallback is
increfed on the error edge while the caller's `f` keeps its own. Both paths are exercised in one program
— the error path takes the fallback (5) and the ok path takes the fresh result (7) — and exit `12` is the
sum, which distinguishes a working merge from either arm silently winning. Merging a borrowed aggregate needs an incref, not a cross-call consume.
```maxon
typealias Integer = int(i64.min to i64.max)

enum Fail
	nope
end 'Fail'

type Item
	export var n as Integer
	export var label as String

	static function create(n Integer) returns Self
		return Self{n: n, label: "a heap allocated label for the probe"}
	end 'create'
end 'Item'

function risky(ok bool) returns Item throws Fail
	if ok 'good'
		return Item.create(7)
	end 'good'
	throw Fail.nope
end 'risky'

function choose(fallback Item, ok bool) returns Integer
	let got = try risky(ok) otherwise fallback.clone()
	return got.n
end 'choose'

function main() returns ExitCode
	let f = Item.create(5)
	return try (choose(f, ok: false) + choose(f, ok: true)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
12
```

<!-- test: try-otherwise-value-flow.borrowed-string-fallback-still-copies -->
The CONTROL for the case above: the very same door, with a `String` result instead of a struct, must
still COPY rather than incref — value semantics for text, reference semantics for an aggregate, decided
in the one place. The fallback here is a borrowed String PARAMETER, so a share would leave the caller's
`base` and the merged `got` on one record and free it twice.
```maxon
typealias Len = int(0 to 1000)

enum Fail
	nope
end 'Fail'

function risky(ok bool) returns String throws Fail
	if ok 'good'
		return "a freshly built heap string for the ok path"
	end 'good'
	throw Fail.nope
end 'risky'

function choose(base String, ok bool) returns Len
	let got = try risky(ok) otherwise base.clone()
	return try got.count() as Len otherwise panic("out of range")
end 'choose'

function main() returns ExitCode
	let base = "twelve chars"
	return try (choose(base, ok: false) + choose(base, ok: true)) as ExitCode otherwise panic("the value is not an exit code")
end 'main'
```
```exitcode
55
```

<!-- test: a-borrowed-fallback-cannot-be-moved-into-the-result-of-a-try -->
A `try` gives its fallback on a failure, so the fallback moves into the result of the `try`; a borrowed parameter is not
owned, so it cannot move there, and the message names the `try` it would move into.
```maxon
enum Fail
	nope
end 'Fail'

function risky(ok bool) returns String throws Fail
	if ok then return "fresh"
	throw Fail.nope
end 'risky'

function choose(base String, ok bool) returns String
	return try risky(ok) otherwise base
end 'choose'

function main() returns ExitCode
	print("{choose("kept", ok: false)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/try-otherwise-value-flow/a-borrowed-fallback-cannot-be-moved-into-the-result-of-a-try.maxon:12:33: 'base' is borrowed, not owned, so it cannot be moved into the result of a 'try'; use 'base.clone()' to give it its own copy
```

<!-- test: a-range-checked-division-under-a-try-keeps-its-otherwise -->
A checked division narrowed to a ranged alias inside a parenthesized `try` target, in an ordinary function.
The cast emits no op and records a range site, so the division is the value the `try` claims: dividing by a
zero count takes the `otherwise`, and the answer is 5.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias Wide = int(-1000000000000 to 1000000000000)

function pick() returns Wide
	let d = IntArray.create(0).count()
	return try ((8 / d) as Wide) otherwise 5
end 'pick'

function main() returns ExitCode
	return try pick() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```
