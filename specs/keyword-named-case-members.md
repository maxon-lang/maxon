---
feature: keyword-named-case-members
status: experimental
keywords: [enum, union, keyword-case, block-structure, token-scan]
category: type-system
---

# A KEYWORD-named case READ AS A MEMBER (`Kw.end`, `Kw.while`, `Kw.match`, `Kw.for`)

## Documentation

`enums-simple.md`'s `keyword-as-case-name` pins that an enum case may be **spelled with a keyword**
(`enum TokenType { function return end if … }`) and that a `match` may write `end gives …` as an arm.
This file pins the OTHER half of the same fact, which that spec never exercises: **reading such a case
as a MEMBER** — `Kw.end`, `Kw.while` — in an ordinary expression.

The two halves are one rule stated from two sides. `Parser.maxon`'s block-extent token scans
(`opensBlockAt` / `closesBlockAt`, and every scan that counts depth through them) re-derive Maxon's
block structure from the raw token array, and a keyword that is a NAME here is not block structure.
Both shapes are ONE predicate (`keywordIsAName`), because they are one fact:

- **A match-arm case name is a NAME** — the LOOKAHEAD (the next token is a match-arm separator
  `gives`/`then`/`to`/`upto`/`or`).
- **A match-arm case name CARRYING A PAYLOAD BINDING LIST is a NAME** — the SAME lookahead, taken PAST
  the list (`end(m) then …`, `while(a, b) gives …`). A one-token lookahead cannot see the separator at
  all, because the list sits between them, and without this half both directions refuse a legal program
  that runs to 42:
  - `end(m) then …` would end the arm loop, so the match reports `E2026 … not exhaustive, missing: end,
    omega` — a **false rejection**;
  - `while(m) then …` would open a block nothing closes, and `assertScanAligned` takes the compiler down.
- **A member name after a `.` is a NAME too** — the LOOKBEHIND. Without it the misreading is a
  **reachable compiler PANIC**, in both directions:
  - `Kw.end` read as a **CLOSER** makes the scan predict a construct's `end` too EARLY;
  - `Kw.while` / `Kw.match` / `Kw.for` read as **OPENERS** make it predict one too LATE.

  Either way `assertScanAligned` fires — `parseIfStatement: the token scan predicted the closing 'end'
  at token 60 but the parser closed the last body at token 69`. Every block statement that runs a token
  scan is exposed: `if`, `while`, `for`, and a `match`'s scrutinee and arm bodies.

⚠ **`Kw.if` and `Kw.else` cannot panic even without the lookbehind, and pinning them is the point.**
Neither is an unconditional block marker — an `if` opens a block only at STATEMENT START
(`ifBeginsStatementIn`), an `else` only after a then-branch's `end` (`elseFollowsBlockEnd`) — and a member
name satisfies neither. So they are excluded twice, once **by a position test that has nothing to do with
being a name.** They are pinned here because a case that passes for an unrelated reason is exactly the case
a later edit deletes as redundant, and because the lookbehind covers all seven uniformly.

⚠⚠ **`Kw.otherwise` IS NOT EXCLUDED BY POSITION — only the lookbehind stands between it and a compiler
PANIC.** An `otherwise` opens a block only in its two handler shapes (`otherwiseOpensBlockIn`), and one of
those shapes is `otherwise 'label'`: a member read that ENDS A BLOCK HEADER is followed by that header's
own block label — so `while k == Kw.otherwise 'loop'` satisfies it exactly, in the same way
`match Kw.end 'm'` satisfies the labelled-closer shape below. A keyword-named METHOD reaches `.otherwise`
a second way: `while Ops.otherwise(i) 'loop'`, whose `( <ident> ) <label>` tail is the caught-error
binding form. `handler-case-member-spelling-a-labelled-otherwise-in-a-header` pins it. **"Excluded by an
unrelated position test" is not an exclusion.**

⚠ **Two shapes are worse than the rest and each gets its own case, because in both a keyword member
spells a real piece of block syntax character for character:**

- `match Kw.end 'm'` — the scrutinee plus the match's own block label spell `end 'm'`, a labelled
  closing `end`;
- `… or Kw.end == Kw.end else 2` — a TERNARY whose condition ends in the member puts `end` immediately
  before the `else`, which is how a block `else` is told from a ternary one (`elseFollowsBlockEnd`). So
  the ternary reads as opening a block, and the enclosing loop's scan runs past its `end`.

Nothing but the preceding `.` tells any of these apart, which is why the lookbehind belongs to the one
shared predicate and every scan that counts depth asks it rather than testing `TokenKind.end` itself.

⚠⚠ **THE PAYLOAD SHAPE'S SEPARATOR SET IS NARROWER THAN THE BARE SHAPE'S — `then`/`gives` ONLY — AND
WIDENING IT BREAKS THE STDLIB.** A **parenthesized condition** is legal Maxon, so a real `if`/`while`
header can be followed by `(`…`)` too, and what comes after that group is whatever the surrounding
expression needs: `if (driveByte >= 65 and driveByte <= 90) or (driveByte >= 97 and driveByte <= 122)
'isDrive'` (`stdlib/FilePath.maxon`) puts **`or`** immediately past it. `then` and `gives` are the only
two separators a payload-carrying arm can take AND the only two no real header can be followed by;
`to`/`upto` belong to scalar RANGE patterns, which carry no payload. `or` is the one accepted gap —
`end(m) or omega then …` still reads as a closer, and the compiler refuses a payload binding on an `or`-pattern
outright, so the program stays refused either way; lifting THAT restriction must also widen this
set. `a-parenthesized-condition-with-or-past-the-group` below is the case that turns a
premature widening red.

⚠ **AND THE PAYLOAD SHAPE MAY ONLY EVER ANSWER *YES*.** `Kw.end(20, b: 22)` — CONSTRUCTING a
keyword-named case that carries a payload — has the `.` before the keyword AND the `(` after it, so a
payload test that returned its verdict outright would answer for the lookbehind and hide it, and take
`assertScanAligned` down on `if tagOf(Kw.end(20, b: 22)) == 42 'ok'`.
`constructing-a-payload-carrying-keyword-case` pins it.

⚠ **One case here is a combination of two others:**
`closer-case-member-spelling-a-labelled-end-in-a-header` puts `Kw.end == Kw.end 'label'` in a `while`
AND an `if` header, so the header itself ends in the labelled-`end` shape. The two cases above it (a
`while` condition and an `if` condition) each panic on their own without the lookbehind; this one keeps
the combined shape running.

⚠ **THE SIBLING-RECEIVER WALK COUNTS THE SAME DEPTH, AND ITS MISCOUNT IS A FALSE REJECTION.**
`ensureSiblingReceivers` (which resolves a bare `inner()` inside a method to `self.inner()`) walks a
type body through the same two predicates, so a `Kw.end` / `Kw.while` in a METHOD BODY read as block
structure would move its delimiter. Both directions refuse a legal program, and each has a case below:

- `Kw.end` would **end the walk early** — the type's remaining methods go unregistered, so a bare call
  to one reports `E3004 call to undefined function 'bonus'`;
- `Kw.while` would **run the walk past the type's own `end`** — a FREE function declared after the type
  is adopted as an instance sibling, so a bare call to it reports `E3004 … 'Holder.helper'`.

This is the same family as an enum's CASE LIST, reached from the other side: a member list is not block
structure, and a member READ is not either.

⚠ **The DECLARATION SWEEP counts the same depth, and its miscount is silent rather than loud.**
`foldDeclaredSignaturesInto`'s walk gates its `let`/`var` arm on depth 0, so a `Kw.end` inside a
function body read as a closer would drop the sweep's depth to 0 and record every following LOCAL
binding as a TOP-LEVEL one. The answers happen to stay right (the real parse is authoritative for what a
binding IS, and an unreferenced global is eliminated), so this half has no observable symptom at all —
which is precisely why it goes through the same shared predicate as the loud half.

## Tests

<!-- test: closer-case-member-in-if-condition -->
<!-- skip: 'end' is a keyword in minimaxon and cannot be used as a name; rename it -->
```maxon
enum Kw
	alpha
	// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
	end
	omega
end 'Kw'

function tagOf(k Kw) returns Integer
	match k 'm'
		alpha then return 1
		// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
		end then return 2
		omega then return 3
	end 'm'
end 'tagOf'

function main() returns ExitCode
	if tagOf(Kw.end) == 2 'ok'
		return 20
	end 'ok'
	return 1
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
20
```

<!-- test: closer-case-member-in-while-condition -->
<!-- skip: 'end' is a keyword in minimaxon and cannot be used as a name; rename it -->
```maxon
enum Kw
	alpha
	// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
	end
	omega
end 'Kw'

function tagOf(k Kw) returns Integer
	match k 'm'
		alpha then return 1
		// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
		end then return 2
		omega then return 3
	end 'm'
end 'tagOf'

function main() returns ExitCode
	var n = 0 as Integer
	var acc = 0 as Integer
	while n < tagOf(Kw.end) 'spin'
		acc = acc + 10
		n = n + 1
	end 'spin'
	return acc as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
20
```

<!-- test: closer-case-member-in-for-iterable -->
<!-- skip: 'end' is a keyword in minimaxon and cannot be used as a name; rename it -->
```maxon
enum Kw
	alpha
	// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
	end
	omega
end 'Kw'

function tagOf(k Kw) returns Integer
	match k 'm'
		alpha then return 1
		// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
		end then return 2
		omega then return 3
	end 'm'
end 'tagOf'

function main() returns ExitCode
	var acc = 0 as Integer
	for i in 0 upto tagOf(Kw.end) 'each'
		acc = acc + 10 + i
	end 'each'
	return acc as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
21
```

<!-- test: closer-case-member-as-match-scrutinee -->
<!-- skip: 'end' is a keyword in minimaxon and cannot be used as a name; rename it -->
```maxon
enum Kw
	alpha
	// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
	end
	omega
end 'Kw'

function main() returns ExitCode
	match Kw.end 'm'
		alpha then return 11
		// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
		end then return 22
		omega then return 33
	end 'm'
end 'main'
```
```exitcode
22
```

<!-- test: closer-case-member-in-match-arm-body -->
<!-- skip: 'end' is a keyword in minimaxon and cannot be used as a name; rename it -->
```maxon
enum Kw
	alpha
	// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
	end
	omega
end 'Kw'

function tagOf(k Kw) returns Integer
	match k 'm'
		alpha then return 1
		// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
		end then return 2
		omega then return 3
	end 'm'
end 'tagOf'

function pick(n Integer) returns Integer
	match n 'p'
		0 then return tagOf(Kw.end) * 21
		default then return 9
	end 'p'
end 'pick'

function main() returns ExitCode
	return pick(0) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
42
```

<!-- test: closer-case-member-in-else-if-chain -->
<!-- skip: 'end' is a keyword in minimaxon and cannot be used as a name; rename it -->
```maxon
enum Kw
	alpha
	// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
	end
	omega
end 'Kw'

function tagOf(k Kw) returns Integer
	match k 'm'
		alpha then return 1
		// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
		end then return 2
		omega then return 3
	end 'm'
end 'tagOf'

function main() returns ExitCode
	if tagOf(Kw.end) == 1 'first'
		return 1
	end 'first' else if tagOf(Kw.end) == 2 'second'
		return 42
	end 'second' else 'rest'
		return 3
	end 'rest'
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
42
```

<!-- test: closer-case-member-spelling-a-labelled-end-in-a-header -->
<!-- skip: 'end' is a keyword in minimaxon and cannot be used as a name; rename it -->
```maxon
enum Kw
	alpha
	// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
	end
	omega
end 'Kw'

function main() returns ExitCode
	var acc = 0 as Count
	var i = 0 as Count
	while Kw.end == Kw.end 'spin'
		if Kw.end == Kw.end 'inner'
			acc = acc + 21
		end 'inner'
		i = i + 1
		if i == 2 'done'
			break
		end 'done'
	end 'spin'
	return acc as ExitCode
end 'main'
```
```exitcode
42
```

<!-- test: handler-case-member-spelling-a-labelled-otherwise-in-a-header -->
⚠⚠ **THE THIRD SHAPE** — the exact twin of the `end 'm'` case above, for the OTHER keyword that has a
labelled block form. A member read `Kw.otherwise` at the end of a block header puts `otherwise`
immediately before the construct's own block label, which is `otherwiseOpensBlockIn`'s `otherwise 'label'`
form character for character — so read as a keyword, the header would open a second block nothing closes
and `assertScanAligned` would take the compiler down. A member name satisfies the label form whenever it
is the header's last token, so no position test excludes it. `opensBlockAt` asks the keyword-as-a-name
exclusion ONCE, ahead of every arm, rather than per arm, so no arm can lack it.
```maxon
enum Kw
	otherwise
	alpha
end 'Kw'

function main() returns ExitCode
	let k = Kw.alpha
	var i = 0 as Count
	while k == Kw.otherwise 'loop'
		i = try i + 1 otherwise panic("out of range")
	end 'loop'
	if k == Kw.otherwise 'chk'
		i = 9
	end 'chk'
	return try (42 + i) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: closer-case-member-before-a-ternary-else -->
<!-- skip: 'end' is a keyword in minimaxon and cannot be used as a name; rename it -->
```maxon
enum Kw
	alpha
	// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
	end
	omega
end 'Kw'

function main() returns ExitCode
	var acc = 0 as Count
	var i = 0 as Count
	while i < 2 'spin'
		let x = 1 if i == 0 or Kw.end == Kw.end else 2
		acc = acc + x
		i = i + 1
	end 'spin'
	return acc as ExitCode
end 'main'
```
```exitcode
2
```

<!-- test: opener-case-member-in-if-condition -->
```maxon
enum Kw
	alpha
	while
	omega
end 'Kw'

function tagOf(k Kw) returns Integer
	match k 'm'
		alpha then return 1
		while then return 2
		omega then return 3
	end 'm'
end 'tagOf'

function main() returns ExitCode
	if tagOf(Kw.while) == 2 'ok'
		return 25
	end 'ok'
	return 1
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
25
```

<!-- test: opener-case-member-as-match-scrutinee -->
```maxon
enum Kw
	alpha
	match
	omega
end 'Kw'

function main() returns ExitCode
	match Kw.match 'm'
		alpha then return 11
		match then return 22
		omega then return 33
	end 'm'
end 'main'
```
```exitcode
22
```

<!-- test: opener-case-member-in-for-iterable -->
```maxon
enum Kw
	alpha
	for
	omega
end 'Kw'

function tagOf(k Kw) returns Integer
	match k 'm'
		alpha then return 1
		for then return 2
		omega then return 3
	end 'm'
end 'tagOf'

function main() returns ExitCode
	var acc = 0 as Integer
	for i in 0 upto tagOf(Kw.for) 'each'
		acc = try acc + 10 + i otherwise panic("out of range")
	end 'each'
	return try acc as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
21
```

<!-- test: every-block-keyword-as-a-case-member -->
<!-- skip: 'end' is a keyword in minimaxon and cannot be used as a name; rename it -->
```maxon
enum Kw
	if
	else
	// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
	end
	while
	match
	for
	otherwise
end 'Kw'

function tagOf(k Kw) returns Integer
	match k 'm'
		if then return 1
		else then return 2
		// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
		end then return 4
		while then return 8
		match then return 16
		for then return 32
		otherwise then return 64
	end 'm'
end 'tagOf'

function main() returns ExitCode
	var sum = 0 as Integer
	if tagOf(Kw.if) == 1 'guard'
		sum = tagOf(Kw.if) + tagOf(Kw.else) + tagOf(Kw.end) + tagOf(Kw.while) + tagOf(Kw.match) + tagOf(Kw.for) + tagOf(Kw.otherwise)
	end 'guard'
	return sum as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
127
```

<!-- test: closer-case-member-nested-two-deep -->
<!-- skip: 'end' is a keyword in minimaxon and cannot be used as a name; rename it -->
```maxon
enum Kw
	alpha
	// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
	end
	omega
end 'Kw'

function tagOf(k Kw) returns Integer
	match k 'm'
		alpha then return 1
		// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
		end then return 2
		omega then return 3
	end 'm'
end 'tagOf'

function main() returns ExitCode
	var total = 0 as Integer
	var i = 0 as Integer
	while i < tagOf(Kw.end) 'outer'
		if tagOf(Kw.end) == 2 'inner'
			total = total + 21
		end 'inner'
		i = i + 1
	end 'outer'
	return total as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
42
```

<!-- test: closer-case-member-in-a-method-body-keeps-later-siblings -->
<!-- skip: 'end' is a keyword in minimaxon and cannot be used as a name; rename it -->
```maxon
enum Kw
	alpha
	// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
	end
	omega
end 'Kw'

function tagOf(k Kw) returns Integer
	match k 'm'
		alpha then return 1
		// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
		end then return 2
		omega then return 3
	end 'm'
end 'tagOf'

type Holder
	export var base as Integer

	static function create() returns Holder
		return Self{base: tagOf(Kw.end)}
	end 'create'

	function total() returns Integer
		return self.base + bonus()
	end 'total'

	function bonus() returns Integer
		return 40
	end 'bonus'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create()
	return h.total() as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
42
```

<!-- test: opener-case-member-in-a-method-body-adopts-no-free-function -->
```maxon
enum Kw
	alpha
	while
	omega
end 'Kw'

function tagOf(k Kw) returns Integer
	match k 'm'
		alpha then return 1
		while then return 2
		omega then return 3
	end 'm'
end 'tagOf'

type Holder
	export var base as Integer

	static function create() returns Holder
		return Self{base: tagOf(Kw.while)}
	end 'create'

	function total() returns Integer
		return try self.base + helper() otherwise panic("out of range")
	end 'total'
end 'Holder'

function helper() returns Integer
	return 40
end 'helper'

function main() returns ExitCode
	let h = Holder.create()
	return try h.total() as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
42
```

<!-- test: closer-case-member-with-a-payload-binding-list -->
<!-- skip: 'end' is a keyword in minimaxon and cannot be used as a name; rename it -->
```maxon
typealias Num = int(0 to 1000)

union Kw
	alpha(n Num)
	// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
	end(m Num)
	omega
end 'Kw'

function tagOf(k Kw) returns Num
	match k 'm'
		alpha(n) then return n
		// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
		end(m) then return m + 40
		omega then return 3
	end 'm'
end 'tagOf'

function main() returns ExitCode
	let v = tagOf(Kw.end(2))
	if v == 42 'ok'
		return 42
	end 'ok'
	return 1
end 'main'
```
```exitcode
42
```

<!-- test: opener-case-member-with-a-payload-binding-list -->
```maxon
typealias Num = int(0 to 1000)

union Kw
	alpha(n Num)
	while(m Num)
	omega
end 'Kw'

function tagOf(k Kw) returns Num
	match k 'm'
		alpha(n) then return n
		while(m) then return try m + 40 otherwise panic("out of range")
		omega then return 3
	end 'm'
end 'tagOf'

function main() returns ExitCode
	let v = tagOf(Kw.while(2))
	if v == 42 'ok'
		return 42
	end 'ok'
	return 1
end 'main'
```
```exitcode
42
```

<!-- test: payload-case-member-with-two-slots-in-a-gives-arm -->
<!-- skip: 'end' is a keyword in minimaxon and cannot be used as a name; rename it -->
```maxon
typealias Num = int(0 to 1000)

union Kw
	alpha(n Num)
	// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
	end(a Num, b Num)
end 'Kw'

function tagOf(k Kw) returns Num
	return match k 'm'
		alpha(n) gives n
		// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
		end(a, b) gives a + b
	end 'm'
end 'tagOf'

function main() returns ExitCode
	if tagOf(Kw.end(20, b: 22)) == 42 'ok'
		return 42
	end 'ok'
	return 1
end 'main'
```
```exitcode
42
```

<!-- test: every-block-keyword-as-a-payload-carrying-case -->
<!-- skip: 'end' is a keyword in minimaxon and cannot be used as a name; rename it -->
```maxon
typealias Num = int(0 to 1000)

union Kw
	if(a Num)
	else(b Num)
	// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
	end(c Num)
	while(d Num)
	match(e Num)
	for(f Num)
	otherwise(g Num)
end 'Kw'

function tagOf(k Kw) returns Num
	match k 'm'
		if(a) then return a
		else(b) then return b
		// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
		end(c) then return c
		while(d) then return d
		match(e) then return e
		for(f) then return f
		otherwise(g) then return g
	end 'm'
end 'tagOf'

function main() returns ExitCode
	var sum = 0 as Num
	var i = 0 as Count
	while i < 2 'spin'
		sum = sum + tagOf(Kw.if(1)) + tagOf(Kw.else(2)) + tagOf(Kw.end(4)) + tagOf(Kw.while(8))
		i = i + 1
	end 'spin'
	if sum == 30 'ok'
		return 42
	end 'ok'
	return 1
end 'main'
```
```exitcode
42
```

<!-- test: constructing-a-payload-carrying-keyword-case -->
<!-- skip: 'end' is a keyword in minimaxon and cannot be used as a name; rename it -->
```maxon
typealias Num = int(0 to 1000)

union Kw
	alpha(n Num)
	// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
	end(a Num, b Num)
end 'Kw'

function tagOf(k Kw) returns Num
	match k 'm'
		alpha(n) then return n
		// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
		end(a, b) then return a + b
	end 'm'
end 'tagOf'

function main() returns ExitCode
	var acc = 0 as Num
	var i = 0 as Count
	while i < 2 'spin'
		if tagOf(Kw.end(20, b: 1)) == 21 'ok'
			acc = acc + 21
		end 'ok'
		i = i + 1
	end 'spin'
	return acc as ExitCode
end 'main'
```
```exitcode
42
```

<!-- test: a-parenthesized-condition-with-or-past-the-group -->
```maxon
function main() returns ExitCode
	var i = 0 as Count
	var acc = 0 as Count
	while ((i < 2) or (i < 0)) or false 'spin'
		if ((i == 0) or (i == 1)) and true 'inner'
			acc = try acc + 21 otherwise panic("out of range")
		end 'inner'
		i = try i + 1 otherwise panic("out of range")
	end 'spin'
	if acc == 42 'ok'
		return 42
	end 'ok'
	return 1
end 'main'
```
```exitcode
42
```

<!-- test: closer-case-member-and-the-declaration-sweep -->
<!-- skip: 'end' is a keyword in minimaxon and cannot be used as a name; rename it -->
```maxon
enum Kw
	alpha
	// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
	end
	omega
end 'Kw'

function tagOf(k Kw) returns Integer
	match k 'm'
		alpha then return 1
		// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
		end then return 2
		omega then return 3
	end 'm'
end 'tagOf'

function shadowing() returns Integer
	let a = tagOf(Kw.end)
	var counter = 100 as Integer
	counter = counter + 1
	return a + counter
end 'shadowing'

function main() returns ExitCode
	let counter = 10
	return (shadowing() + counter) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
113
```

<!-- test: a-keyword-named-condition-after-a-case-list-spelling-block-keywords -->
⚠ **A CASE LIST IS NOT BLOCK STRUCTURE, AND THE EXTENT WALK HAS TO KNOW WHERE ONE IS.** `while`, `match`
and `for` on their own lines in an enum body are case names; read as openers they leak past the enum's
`end`, so for the rest of the file the walk believes it stands inside a `match` body — and a keyword-named
binding at the head of a condition (`if to >= from`, the shape `keyword-as-a-declared-name.md` pins at
declaration level) is then read as an arm: the `if` opens nothing and the extent scan panics. The walk
treats an `enum`/`union` body's own level as a case list, where every token that is not a method
declaration is case material and the terminator is `enumBodyEndsAt`'s.
```maxon
typealias Idx = int(0 to 100)

enum Kw
	while
	match
	for
	omega
end 'Kw'

function span(to Idx, from Idx) returns Idx
	if to >= from 'forward'
		return to - from
	end 'forward'
	return from - to
end 'span'

function tagOf(k Kw) returns Idx
	match k 'm'
		while then return 1
		match then return 2
		for then return 3
		omega then return 0
	end 'm'
end 'tagOf'

function main() returns ExitCode
	return (span(50, from: 8) + tagOf(Kw.omega)) as ExitCode
end 'main'
```
```exitcode
42
```

<!-- test: a-keyword-named-function-after-a-case-list-spelling-match -->
The other thing a leaked `match` opener would cost: a function NAMED with an arm separator, declared
after such an enum, is a declaration — not a case-name arm — because the case list closed at its `end`.
```maxon
typealias Idx = int(0 to 100)

enum Kw
	while
	match
	for
	omega
end 'Kw'

function gives(x Idx) returns Idx
	return try x * 10 otherwise panic("out of range")
end 'gives'

union Victim
	found(index Idx)
	absent
end 'Victim'

function pick(v Victim) returns Idx
	match v 'v'
		found(index) then return index
		absent then return 0
	end 'v'
end 'pick'

function tagOf(k Kw) returns Idx
	match k 'm'
		while then return 1
		match then return 2
		for then return 3
		omega then return 4
	end 'm'
end 'tagOf'

function main() returns ExitCode
	return (gives(tagOf(Kw.omega)) + pick(Victim.found(2))) as ExitCode
end 'main'
```
```exitcode
42
```

<!-- test: a-case-named-enum-sharing-a-line-with-the-next-case -->
<!-- skip: language difference: a word the grammar uses is reserved, so it names no function, case or type, where maxon reads it as a name there (README, Where it differs from Maxon: The reserved words are exactly the keywords the grammar uses) -->
Two cases may share a line, so a case named `enum` (or `union`) followed by the next case spells a
DECLARATION's lookaround — the keyword, then an identifier — and only the case-list context says it is a
name. Read as a declaration it leaks an opener past the enum's `end`; the rest of the file then reads as a
case list, where a bare `end` is a case name rather than a closer, so the sibling walk runs past `Box`'s
`end` and adopts the free `helper` declared after it as a method: `E3004 call to undefined function 'Box.helper'`.
```maxon
typealias Idx = int(0 to 100)

enum Kw
	enum omega
end 'Kw'

type Box
	export var base as Idx

	static function create() returns Box
		return Self{base: 0}
	end 'create'

	function total() returns Idx
		return self.base + helper()
	end 'total'
end

function helper() returns Idx
	return 12
end 'helper'

function main() returns ExitCode
	match Kw.omega 'm'
		enum then return 1
		omega then return Box.create().total()
	end 'm'
end 'main'
```
```exitcode
12
```
