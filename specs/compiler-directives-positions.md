---
feature: compiler-directives-positions
status: stable
keywords: directive, if, elseif, else, endif, conditional, preprocessor, position
category: language
---
# Compiler directive positions

## Documentation

`specs/compiler-directives.md` declares that `#if` / `#elseif` / `#else` / `#endif` are valid at top level,
inside a `type`, `enum`, `union`, `interface` or `extension` body, and inside a function body — but
its five cases are **all statement-position**. This file covers every other position, plus the condition grammar's precedence and the two failure modes the compiler refuses.

### Three positions the compiler settles deliberately

1. **`enum` and `union` bodies.** The compiler accepts a directive there, because
   `specs/compiler-directives.md:31-34` lists both as legal positions. In the compiler the two share one
   parse loop, so it is a single arm. No spec anywhere asserts a refusal.
2. **Parentheses in a condition.** `specs/compiler-directives.md:27` documents
   "`and`, `or`, `not`, plus parentheses for grouping", and the compiler follows the documentation.
3. **Structural imbalance is REFUSED (E2063).** Silently swallowing the rest of a file after an
   unterminated `#if`, or ignoring a stray `#endif`, is a wrong-answer generator, so the compiler reports.

## Tests

<!-- test: directives.top-level-branches -->
Top level, between declarations — the position the `pathSeparator` declarations at the top of `stdlib/FilePath.maxon` need. Both arms declare
`pick`; only the live one exists, so this is not a duplicate definition.
```maxon
#if testing(false)
	function pick() returns ExitCode
		return 21
	end 'pick'
#else
	function pick() returns ExitCode
		return 99
	end 'pick'
#endif

function main() returns ExitCode
	return pick()
end 'main'
```
```exitcode
21
```

<!-- test: directives.top-level-nested -->
Nesting at TOP LEVEL. The corpus nests only inside a function body, where the enclosing construct
already brackets the region; here the inner `#if` has nothing but the outer one to balance against.
```maxon
#if testing(false)
	#if testing(true)
		function pick() returns ExitCode
			return 98
		end 'pick'
	#else
		function pick() returns ExitCode
			return 22
		end 'pick'
	#endif
#else
	function pick() returns ExitCode
		return 97
	end 'pick'
#endif

function main() returns ExitCode
	return pick()
end 'main'
```
```exitcode
22
```

<!-- test: directives.type-body-static-function -->
A `type` body, around a `static function` with no `#else`.
```maxon
type Holder
	#if testing(false)
		static function value() returns ExitCode
			return 23
		end 'value'
	#endif
end 'Holder'

function main() returns ExitCode
	return Holder.value()
end 'main'
```
```exitcode
23
```

<!-- test: directives.type-body-field-pair -->
⭐ **A `#if`-gated FIELD PAIR — the case that pins where conditional compilation lives in the compiler.**

A struct's fields are recorded by the whole-program declaration SWEEP
(`Parser.recordScannedType`), which is a raw token walk and not the parser's. If directives were
honoured by the parse loops alone, the sweep would record BOTH `first` and `unwanted`, laying
`second` at the wrong offset — with no diagnostic anywhere. `32` is only reachable if exactly one
arm became a field.
```maxon
type Box
	#if testing(false)
		export let first as ExitCode
	#else
		export let unwanted as ExitCode
	#endif
	export let second as ExitCode

	static function create(second ExitCode) returns Box
		return Box{first: 2, second: second}
	end 'create'
end 'Box'

function main() returns ExitCode
	let b = Box.create(32)
	return b.second
end 'main'
```
```exitcode
32
```

<!-- test: directives.same-name-in-both-branches -->
⭐ **The shape of the `pathSeparator` declarations at the top of `stdlib/FilePath.maxon`: one NAME declared in both arms, then used.**

The sweep records top-level bindings FIRST-WINS and the parse reports `E3006` when the winner's
position is not the one it dispatched. With the sweep reading both arms, the live declaration on any
target whose branch is not first would be reported as a duplicate of itself — a correct program
rejected. Reaching `31` at all is the assertion.
```maxon
#if testing(false)
	let marker = 31
#else
	let marker = 91
#endif

function main() returns ExitCode
	return marker
end 'main'
```
```exitcode
31
```

<!-- test: directives.interface-body-requirement -->
An `interface` body, around a method requirement. The conforming type supplies it either way, so the
observable is that the interface declaration parses and conformance still checks.
```maxon
interface Shape
	function area() returns ExitCode
	#if testing(false)
		function perimeter() returns ExitCode
	#endif
end 'Shape'

type Square implements Shape
	export let side as ExitCode

	static function create(side ExitCode) returns Square
		return Square{side: side}
	end 'create'

	function area() returns ExitCode
		return side
	end 'area'

	function perimeter() returns ExitCode
		return 29
	end 'perimeter'
end 'Square'

function main() returns ExitCode
	let s = Square.create(4)
	return s.perimeter()
end 'main'
```
```exitcode
29
```

<!-- test: directives.enum-body-cases -->
An `enum` body. The compiler follows `specs/compiler-directives.md:31-34`. See position 1 above.

The `match` is what makes it an assertion rather than a smoke test: The compiler requires an exhaustive
match, so if the dead arm's `rejected` had also been recorded this would not compile.
```maxon
enum Mode
	#if testing(false)
		chosen
	#else
		rejected
	#endif
	steady
end 'Mode'

function main() returns ExitCode
	return match Mode.chosen 'm'
		chosen gives 34
		steady gives 90
	end 'm'
end 'main'
```
```exitcode
34
```

<!-- test: directives.union-body-cases -->
A `union` body — its own case because it is its own keyword, even though the compiler parses both through
one loop.
```maxon
union Reading
	#if testing(false)
		settled
	#else
		discarded
	#endif
	pending
end 'Reading'

function main() returns ExitCode
	return match Reading.settled 'r'
		settled gives 35
		pending gives 90
	end 'r'
end 'main'
```
```exitcode
35
```

<!-- test: directives.match-arms -->
A directive BETWEEN `match` arms, with an arm before it and one after — the shape `stdlib/AesGcm.maxon`
uses to take a backing's arm off a target. The union gates the same case, so the exhaustive `match`
compiles only if the dead arms are skipped and the live `cached` arm is the one taken.
```maxon
union Backing
	software
	cached
	closed
	#if testing(true)
		hardware
	#endif
end 'Backing'

function describe(backing Backing)
	match backing 'backing'
		software then print("software\n")
		#if testing(true)
			hardware then print("dead hardware\n")
			cached then print("dead cached\n")
		#else
			cached then print("live cached\n")
		#endif
		closed then print("closed\n")
	end 'backing'
end 'describe'

function main() returns ExitCode
	describe(Backing.software)
	describe(Backing.cached)
	describe(Backing.closed)
	return 0
end 'main'
```
```stdout
software
live cached
closed
```

<!-- test: directives.dead-branch-unparsed-at-top-level -->
A dead branch at TOP LEVEL holding a call to a function that does not exist. The corpus proves
token-level skipping inside a function body; this proves it where declarations live, which is a
different walk.
```maxon
#if testing(true)
	function ghost() returns ExitCode
		return no_such_function_anywhere()
	end 'ghost'
#endif

function main() returns ExitCode
	return 30
end 'main'
```
```exitcode
30
```

<!-- test: directives.dead-branch-unparsed-in-type-body -->
The same, inside a `type` body — the third walk, and the one the declaration sweep descends into
(`recordScannedType`).
```maxon
type Holder
	#if testing(true)
		static function ghost() returns ExitCode
			return no_such_function_anywhere()
		end 'ghost'
	#endif

	static function value() returns ExitCode
		return 33
	end 'value'
end 'Holder'

function main() returns ExitCode
	return Holder.value()
end 'main'
```
```exitcode
33
```

<!-- test: directives.else-inside-dead-branch-stays-dead -->
⭐ **An `#else` nested inside a DEAD outer branch must NOT go live** — the one shape where "has an arm
of this `#if` been taken?" is not enough on its own, because no arm of the inner `#if` was ever
offered. Every other nested case in this file and in `specs/compiler-directives.md` has a LIVE outer
branch, so none of them can tell a correct implementation from one that resurrects the inner `#else`.

If the inner
`#else` went live, `ghostB` would be parsed and its undefined callee reported.
```maxon
#if testing(true)
	#if testing(true)
		function ghostA() returns ExitCode
			return no_such_function_a()
		end 'ghostA'
	#else
		function ghostB() returns ExitCode
			return no_such_function_b()
		end 'ghostB'
	#endif
#endif

function main() returns ExitCode
	return 36
end 'main'
```
```exitcode
36
```

<!-- test: directives.elseif-takes-the-first-true-arm -->
The first arm whose condition holds is the one compiled. A later arm whose condition holds too, and the
`#else`, are left out: each of them calls a function that does not exist.
```maxon
#if os(Plan9)
	function pick() returns ExitCode
		return no_such_function_a()
	end 'pick'
#elseif testing(false)
	function pick() returns ExitCode
		return 37
	end 'pick'
#elseif testing(false)
	function pick() returns ExitCode
		return no_such_function_b()
	end 'pick'
#else
	function pick() returns ExitCode
		return no_such_function_c()
	end 'pick'
#endif

function main() returns ExitCode
	return pick()
end 'main'
```
```exitcode
37
```

<!-- test: directives.elseif-with-no-else -->
A chain needs no `#else`: where no condition holds it leaves nothing, and the code around it stands.
```maxon
function main() returns ExitCode
	print("before\n")
	#if os(Plan9)
		print("first\n")
	#elseif testing(true)
		print("second\n")
	#endif
	print("after\n")
	return 38
end 'main'
```
```stdout
before
after
```
```exitcode
38
```

<!-- test: directives.elseif-condition-after-a-taken-arm-is-unread -->
An `#elseif` after the arm that was taken cannot take effect, so its condition is not read, as that of an
`#if` in a dead region is not.
```maxon
function main() returns ExitCode
	#if testing(false)
		return 39
	#elseif wibble(nonsense) and and
		return 99
	#endif
end 'main'
```
```exitcode
39
```

<!-- test: directives.elseif-inside-dead-branch-stays-dead -->
An `#elseif` nested inside a dead outer branch does not go live, though no arm of its `#if` was taken and
its condition holds.
```maxon
#if testing(true)
	#if testing(true)
		function ghostA() returns ExitCode
			return no_such_function_a()
		end 'ghostA'
	#elseif testing(false)
		function ghostB() returns ExitCode
			return no_such_function_b()
		end 'ghostB'
	#endif
#endif

function main() returns ExitCode
	return 40
end 'main'
```
```exitcode
40
```

<!-- test: directives.unknown-os-argument-is-false -->
`os(Plan9)` — an unknown ARGUMENT to a KNOWN predicate is silently FALSE, not an error. That is what
lets portable source name a platform this compiler does not target. Contrast
`error.unknown-predicate` below, where the FUNCTION is unknown.
```maxon
function main() returns ExitCode
	#if os(Plan9)
		return 96
	#else
		return 25
	#endif
end 'main'
```
```exitcode
25
```

<!-- test: directives.precedence-and-binds-tighter -->
`A or B and C` parses as `A or (B and C)`, not `(A or B) and C`. With A true and C false the two
readings give different answers, so the exit code pins the precedence rather than merely exercising
it: `and`-tighter gives `true or (false and false)` = true = 27, `or`-tighter would give
`(true or false) and false` = false = 95.
```maxon
function main() returns ExitCode
	#if testing(false) or testing(true) and testing(true)
		return 27
	#else
		return 95
	#endif
end 'main'
```
```exitcode
27
```

<!-- test: directives.parens-override-precedence -->
The same three operands, parenthesized the other way, giving the opposite answer — which is what
shows the parentheses are read rather than ignored. See position 2 above.
```maxon
function main() returns ExitCode
	#if (testing(false) or testing(true)) and testing(true)
		return 94
	#else
		return 28
	#endif
end 'main'
```
```exitcode
28
```

<!-- test: error.unknown-predicate -->
An unknown PREDICATE NAME is a hard error. The compiler gives it a parser-band code of its own.
```maxon
function main() returns ExitCode
	#if wibble(true)
		return 1
	#endif
	return 0
end 'main'
```
```maxoncstderr
error E2064: specs/compiler-directives-positions/error.unknown-predicate.maxon:3:6: Unknown conditional compilation function 'wibble'. Expected 'os', 'arch', 'testing', 'rcSanitize', 'leakReport', 'debugstream', or 'bootstrap'.
```

<!-- test: error.unterminated-if -->
⚠ An unterminated `#if` silently swallows every declaration after it, and the symptom surfaces as an
unrelated "undefined" elsewhere — so it is reported at the `#if` that has no partner.
```maxon
function main() returns ExitCode
#if testing(false)
	return 40
end 'main'
```
```maxoncstderr
error E2063: specs/compiler-directives-positions/error.unterminated-if.maxon:3:1: Unterminated '#if' -- the region is still open at end of file. Every '#if' needs a matching '#endif'
```

<!-- test: error.stray-endif -->
The other half of the same rule: an `#endif` closing nothing.
```maxon
function main() returns ExitCode
	return 41
#endif
end 'main'
```
```maxoncstderr
error E2063: specs/compiler-directives-positions/error.stray-endif.maxon:4:1: '#endif' has no matching '#if'
```

<!-- test: error.orphan-else -->
And an `#else` with no `#if`. Its own case because it takes a different arm of the filter from
`#endif` — one flips a region, the other closes one, and only a test of each proves both guard.
```maxon
function main() returns ExitCode
	return 42
#else
	return 43
#endif
end 'main'
```
```maxoncstderr
error E2063: specs/compiler-directives-positions/error.orphan-else.maxon:4:1: '#else' has no matching '#if'
```

<!-- test: error.orphan-elseif -->
An `#elseif` with no `#if` is refused as a stray `#else` is, naming itself.
```maxon
function main() returns ExitCode
	return 42
#elseif testing(false)
	return 43
#endif
end 'main'
```
```maxoncstderr
error E2063: specs/compiler-directives-positions/error.orphan-elseif.maxon:4:1: '#elseif' has no matching '#if'
```

<!-- test: error.trailing-condition-tokens -->
⭐⭐ **TEXT AFTER A CONDITION IS REFUSED, AND THE REASON IS THAT ACCEPTING IT WAS TARGET-DEPENDENT.**
The condition grammar stops at the first token no production wants, and the filter resumes its walk
from exactly there — so without this refusal, `os ( Linux )` here would be emitted **into the
program as code**. It would fail with an `E2015` about a top-level identifier on Windows, and compile
**clean** on a target where `os(Windows)` is false, because the region is dead and the junk is
skipped along with it. The same file, accepted or rejected according to who is building it, and
neither answer mentioning a directive.

Its own code (**E2065**, not E2064) because there is no predicate name to correct here.
```maxon
#if os(Windows) os(Linux)
	function main() returns ExitCode
		return 7
	end 'main'
#endif
```
```maxoncstderr
error E2065: specs/compiler-directives-positions/error.trailing-condition-tokens.maxon:2:17: Unexpected text after the '#if' condition -- a condition ends at the end of its own line
```

<!-- test: error.malformed-condition -->
The OTHER shape E2065 answers: a condition that does not parse.
A missing `)` is not an unknown predicate — the name `os` is perfectly good — which is why these two
faults do not share E2064, whose registry text promises the reader that a predicate name is
wrong.

Positioned at the token that had no reading, which for a condition running off the end of its line is
that line's `newline`.
```maxon
function main() returns ExitCode
	return 5
end 'main'

#if os(Windows
#endif
```
```maxoncstderr
error E2065: specs/compiler-directives-positions/error.malformed-condition.maxon:6:15: Malformed '#if' condition. Expected a predicate call -- 'os', 'arch', 'testing', 'rcSanitize', 'leakReport', 'debugstream', or 'bootstrap' -- optionally combined with 'and', 'or', 'not' and parentheses
```

<!-- test: error.directive-word-runs-on -->
A `#` word is a directive only where the whole word is one: a condition written against `#if` makes another word,
which is no directive.
```maxon
function main() returns ExitCode
	#ifos(Windows)
		return 1
	#endif
	return 0
end 'main'
```
```maxoncstderr
error E1009: specs/compiler-directives-positions/error.directive-word-runs-on.maxon:3:2: Unknown compiler directive '#ifos'
```

<!-- test: error.elseif-malformed-condition -->
The condition of an `#elseif` that could take effect is read as an `#if`'s is, and its line is a directive
line: the bracket it leaves open does not join it to the next, though a later line closes it.
```maxon
function main() returns ExitCode
	#if testing(true)
		return 1
	#elseif os(Windows
		)
		return 2
	#endif
	return 3
end 'main'
```
```maxoncstderr
error E2065: specs/compiler-directives-positions/error.elseif-malformed-condition.maxon:5:20: Malformed '#elseif' condition. Expected a predicate call -- 'os', 'arch', 'testing', 'rcSanitize', 'leakReport', 'debugstream', or 'bootstrap' -- optionally combined with 'and', 'or', 'not' and parentheses
```

<!-- test: error.dead-branch-lexically-invalid -->
**A DEAD BRANCH IS STILL LEXED.** The whole file is tokenized before this pass runs at all, so
lexical garbage in a branch nobody will parse is still an error — `E1002`, from the lexer, not from
the filter. That is the boundary that makes the rest of this file's behaviour coherent: a dead branch escapes PARSING and NAME RESOLUTION,
never TOKENIZATION.
```maxon
#if testing(true)

let x = "unterminated

#endif

function main() returns ExitCode
	return 9
end 'main'
```
```maxoncstderr
error E1002: specs/compiler-directives-positions/error.dead-branch-lexically-invalid.maxon:4:9: Unterminated string literal
```

<!-- test: directives.second-else-is-dead -->
A second `#else` for one `#if` is ACCEPTED, and every arm after the first taken one is dead — which
falls straight out of `takenAlready` and needs no special case. Pinned because it is a shape nothing
else covers.

Not an error, deliberately. Unlike an unbalanced region, a repeated `#else` swallows nothing and
leaves no declaration silently missing — the reading is unambiguous, so there is no wrong answer to
prevent.
```maxon
#if os(Plan9)
	function main() returns ExitCode
		return 1
	end 'main'
#else
	function main() returns ExitCode
		return 2
	end 'main'
#else
	function main() returns ExitCode
		return 3
	end 'main'
#endif
```
```exitcode
2
```

<!-- test: directives.trailing-text-unread-in-dead-region -->
The complement of `error.trailing-condition-tokens`, and the boundary of that refusal: a `#if` inside
a DEAD region has its condition **not evaluated at all**, so nothing there is checked — not the
predicate name, not the grammar, not the end of the line. `wibble(nonsense) and and` would be as
quiet as this.

That is not an oversight in the check's placement; it is the rule that makes a nested `#if` inside a
dead branch mean nothing, and both references have it. A directive fault only ever surfaces where the
directive could have taken effect.
```maxon
#if os(Plan9)
	#if os(Windows) this is not a condition
	#endif
#endif
function main() returns ExitCode
	return 21
end 'main'
```
```exitcode
21
```

<!-- test: error.refused-field-after-gated-first-field-poisons-the-type -->
A member refused for a lost declaration fact poisons the whole type when it is a field and only the method when it is inside one, and a type whose first member is a live `#if` field must still tell its later ungated field from the method before it. The refused `value` field is storage, so `h.absent` is a consequence of the refused type and goes unreported, while `other` stays independent.
```maxon
type Holder
	#if testing(false)
		export let flag as ExitCode
	#endif

	export function value() returns ExitCode
		return self.flag
	end 'value'
	export let value as ExitCode

	static function create() returns Holder
		return Holder{flag: 1, value: 2}
	end 'create'
end 'Holder'

function other() returns ExitCode
	let broken = "text"
	return broken + 1
end 'other'

function main() returns ExitCode
	let h = Holder.create()
	return h.flag + h.value + h.absent
end 'main'
```
```maxoncstderr
error E3006: specs/compiler-directives-positions/error.refused-field-after-gated-first-field-poisons-the-type.maxon:10:13: Duplicate field 'value': `Holder.value` is already a method declared earlier in the body of `Holder` at specs/compiler-directives-positions/error.refused-field-after-gated-first-field-poisons-the-type.maxon:7:18; give the field a name of its own
error E2004: specs/compiler-directives-positions/error.refused-field-after-gated-first-field-poisons-the-type.maxon:19:16: Cannot operate on String and int
```

<!-- test: error.branch-statement-syntax-error -->
A syntax error in a branch is reported as it is outside one, and not as a block that the branch leaves open, though the
line it is on reads as the header of a block.
```maxon
#if not os(Plan9)
	function two()
		if try x != 1 then print("b")
	end 'two'
#endif
```
```maxoncstderr
error E2010: specs/compiler-directives-positions/error.branch-statement-syntax-error.maxon:4:17: Expected a label but got 'then'
```

<!-- test: error.left-out-branch-syntax-error -->
A branch that the target leaves out has to end its blocks, so the error that keeps one from doing so is reported there too.
```maxon
#if os(Plan9)
	function two()
		if try x != 1 then print("b")
	end 'two'
#endif
```
```maxoncstderr
error E2010: specs/compiler-directives-positions/error.left-out-branch-syntax-error.maxon:4:17: Expected a label but got 'then'
```

<!-- test: error.else-branch-syntax-error -->
```maxon
function two()
	#if os(Plan9)
		print("a")
	#else
		if try x != 1 then print("b")
	#endif
end 'two'
```
```maxoncstderr
error E2010: specs/compiler-directives-positions/error.else-branch-syntax-error.maxon:6:17: Expected a label but got 'then'
```

<!-- test: error.branch-declaration-syntax-error -->
A declaration whose first word is no keyword opens no block, so its `end` is one too many for the branch.
```maxon
#if not os(Plan9)
	funtion two()
	end 'two'
#endif
```
```maxoncstderr
error E2010: specs/compiler-directives-positions/error.branch-declaration-syntax-error.maxon:3:2: Expected a declaration but got 'funtion'
```

<!-- test: error.branch-member-syntax-error -->
```maxon
#if os(Plan9)
	type Point
		var x as int

		funtion width() returns int
			return self.x
		end 'width'
	end 'Point'
#endif
```
```maxoncstderr
error E2010: specs/compiler-directives-positions/error.branch-member-syntax-error.maxon:6:3: Expected the end of the indented lines but got 'funtion'
```

<!-- test: error.nested-branch-syntax-error -->
```maxon
#if os(Plan9)
	function two()
		#if arch(x64)
			if try x != 1 then print("b")
		#endif
	end 'two'
#endif
```
```maxoncstderr
error E2010: specs/compiler-directives-positions/error.nested-branch-syntax-error.maxon:5:18: Expected a label but got 'then'
```

<!-- test: error.branch-syntax-error-before-an-open-block -->
The branch leaves its loop and its function open, and the syntax error above them is reported.
```maxon
#if os(Plan9)
	function two()
		let x = = 1
		while true 'forever'
	end 'two'
#endif
```
```maxoncstderr
error E2004: specs/compiler-directives-positions/error.branch-syntax-error-before-an-open-block.maxon:4:11: Expected expression but got '='
```

<!-- test: error.syntax-error-after-a-nested-branch -->
A syntax error in the outer branch says nothing about the blocks of the `#if` in it, so both are reported.
```maxon
#if not os(Plan9)
	function two()
		let x = = 1
		#if os(Plan9)
			while true 'forever'
		#endif
	end 'two'
#endif
```
```maxoncstderr
error E2004: specs/compiler-directives-positions/error.syntax-error-after-a-nested-branch.maxon:4:11: Expected expression but got '='
error E2010: specs/compiler-directives-positions/error.syntax-error-after-a-nested-branch.maxon:6:4: Expected an 'end' in the #if branch that opens this block but got 'while'
```

<!-- test: error.syntax-error-outside-the-branch-keeps-the-open-block -->
Only a syntax error inside the branch can be why its blocks do not balance.
```maxon
function one()
	let x = = 1
end 'one'

#if os(Plan9)
	function two()
		print("a")
#endif
```
```maxoncstderr
error E2004: specs/compiler-directives-positions/error.syntax-error-outside-the-branch-keeps-the-open-block.maxon:3:10: Expected expression but got '='
error E2010: specs/compiler-directives-positions/error.syntax-error-outside-the-branch-keeps-the-open-block.maxon:7:2: Expected an 'end' in the #if branch that opens this block but got 'function'
```

<!-- test: error.branch-syntax-error-beside-one-outside-it -->
An error before the `#if` does not take the place of the one in the branch.
```maxon
function one()
	let x = = 1
end 'one'

#if os(Plan9)
	function two()
		if try x != 1 then print("b")
	end 'two'
#endif
```
```maxoncstderr
error E2004: specs/compiler-directives-positions/error.branch-syntax-error-beside-one-outside-it.maxon:3:10: Expected expression but got '='
error E2010: specs/compiler-directives-positions/error.branch-syntax-error-beside-one-outside-it.maxon:8:17: Expected a label but got 'then'
```

<!-- test: error.lexical-error-in-a-sibling-branch-keeps-the-open-block -->
```maxon
function two()
	#if os(Plan9)
		$print("a")
	#else
		while true 'forever'
	#endif
end 'two'
```
```maxoncstderr
error E1010: specs/compiler-directives-positions/error.lexical-error-in-a-sibling-branch-keeps-the-open-block.maxon:4:3: unexpected character '$'; remove it, or move it into a string literal or a comment
error E2010: specs/compiler-directives-positions/error.lexical-error-in-a-sibling-branch-keeps-the-open-block.maxon:6:3: Expected an 'end' in the #else branch that opens this block but got 'while'
```

<!-- test: error.lexical-error-around-a-nested-branch-keeps-the-open-block -->
```maxon
#if os(Plan9)
	function two()
		$print("a")
		#if arch(x64)
			while true 'forever'
		#endif
	end 'two'
#endif
```
```maxoncstderr
error E1010: specs/compiler-directives-positions/error.lexical-error-around-a-nested-branch-keeps-the-open-block.maxon:4:3: unexpected character '$'; remove it, or move it into a string literal or a comment
error E2010: specs/compiler-directives-positions/error.lexical-error-around-a-nested-branch-keeps-the-open-block.maxon:6:4: Expected an 'end' in the #if branch that opens this block but got 'while'
```

<!-- test: error.unread-condition-is-not-why-a-block-is-open -->
The condition of an `#if` in a branch that the target leaves out is not read, so it is no fault of that branch.
```maxon
#if os(Plan9)
	function two()
		#if wibble(nonsense)
		#endif
		print("a")
#endif
```
```maxoncstderr
error E2010: specs/compiler-directives-positions/error.unread-condition-is-not-why-a-block-is-open.maxon:3:2: Expected an 'end' in the #if branch that opens this block but got 'function'
```

<!-- test: error.branch-syntax-error-after-an-unread-condition -->
```maxon
#if os(Plan9)
	function two()
		#if os(Windows) this is not a condition
		#endif
		if try x != 1 then print("b")
	end 'two'
#endif
```
```maxoncstderr
error E2010: specs/compiler-directives-positions/error.branch-syntax-error-after-an-unread-condition.maxon:6:17: Expected a label but got 'then'
```

<!-- test: error.branch-lexical-error-is-the-only-error -->
The lexer refused the line that opens the block, so the `end` it leaves over is no second error.
```maxon
#if os(Plan9)
	$function two()
		print("a")
	end 'two'
#endif
```
```maxoncstderr
error E1010: specs/compiler-directives-positions/error.branch-lexical-error-is-the-only-error.maxon:3:2: unexpected character '$'; remove it, or move it into a string literal or a comment
```
