---
feature: match-payload-discard-bindings
status: experimental
keywords: [union, match, payload, discard, underscore]
category: type-system
---

# An ALL-DISCARD payload binding list (`value(_)`) is refused; a PARTIAL one is not

## Documentation

`specs/enum-full.md`'s `error.match-discarded-bindings` pins the single-payload half of this rule.
This file pins the **boundary**, which that spec never exercises, and the boundary is the whole
content of the rule:

> **E3081 fires if and only if the binding list is NON-EMPTY and EVERY binding is `_`** — because
> then the list is exactly equivalent to omitting it, which is the spelling the diagnostic recommends.

Three neighbours have to stay legal for that to be the rule rather than a blanket ban on `_`, and each
is a case below:

- **A PARTIAL discard is legal** (`two(_, b)`) — the list is not equivalent to omitting it: `b` is
  bound. This is the case that stops the check widening to "any `_` in a binding list".
- **A BARE case name is legal** (`value then …` on a payload-carrying case) — it is the canonical
  alternative the message names, so a compiler that refused it would be recommending a rejection.
- **The rule is about the LIST, not about the match FORM** — a `gives` (expression) arm and a `then`
  (statement) arm read the same binding list through the same routine, so both are refused.
- **The rule is about the LIST, not about the case NAME either** — a case spelled with a KEYWORD
  (`end(_, _)`, `keyword-named-case-members.md`) is refused with the keyword in the message. That case is
  here because the two facts INTERSECT: the arm has to be recognized as an arm at all before this check
  can run, and `keywordIsAName` is what decides that a keyword followed by a payload binding list is a
  case name rather than a block closer. Before it knew that shape, this program was `E2026` instead.

The message spells the list back as the user wrote it (`two(_, _)`, one `_` per slot, joined with
`, `) and is anchored on the ARM's case-name token, not on the offending `_`.

## Tests

<!-- test: error.all-discard-two-payloads -->
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (README, Where it differs from Maxon: It checks only the rules that the generated code depends on) -->
```maxon
typealias Integer = int(i64.min to i64.max)

union Container
	empty
	two(a Integer, b Integer)
end 'Container'

function main() returns ExitCode
	let c = Container.two(1, b: 2)
	match c 'check'
		empty then return 1
		two(_, _) then return 0
	end 'check'
end 'main'
```
```maxoncstderr
error E3081: specs/match-payload-discard-bindings/error.all-discard-two-payloads.maxon:13:3: use 'two' instead of 'two(_, _)' to ignore associated values
```

<!-- test: error.all-discard-in-a-gives-arm -->
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (README, Where it differs from Maxon: It checks only the rules that the generated code depends on) -->
```maxon
typealias Integer = int(i64.min to i64.max)

union Container
	empty
	value(n Integer)
end 'Container'

function main() returns ExitCode
	let c = Container.value(42)
	let r = match c 'check'
		empty gives 1
		value(_) gives 0
	end 'check'
	return r as ExitCode
end 'main'
```
```maxoncstderr
error E3081: specs/match-payload-discard-bindings/error.all-discard-in-a-gives-arm.maxon:13:3: use 'value' instead of 'value(_)' to ignore associated values
```

<!-- test: error.all-discard-on-a-keyword-named-case -->
<!-- skip: 'end' is a keyword in minimaxon and cannot be used as a name; rename it -->
<!-- positions: moved -->
```maxon
typealias Integer = int(i64.min to i64.max)

union Kw
	alpha(n Integer)
	// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
	end(a Integer, b Integer)
end 'Kw'

function main() returns ExitCode
	let k = Kw.end(1, b: 2)
	match k 'check'
		alpha(n) then return 1
		// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
		end(_, _) then return 0
	end 'check'
end 'main'
```
```maxoncstderr
error E3081: specs/match-payload-discard-bindings/error.all-discard-on-a-keyword-named-case.maxon:13:3: use 'end' instead of 'end(_, _)' to ignore associated values
```

<!-- test: partial-discard-is-legal -->
```maxon
typealias Integer = int(i64.min to i64.max)

union Container
	empty
	two(a Integer, b Integer)
end 'Container'

function main() returns ExitCode
	let c = Container.two(1, b: 2)
	match c 'check'
		empty then return 1
		two(_, b) then return try b as ExitCode otherwise panic("out of range")
	end 'check'
end 'main'
```
```exitcode
2
```

<!-- test: bare-case-name-ignores-the-payload -->
```maxon
typealias Integer = int(i64.min to i64.max)

union Container
	empty
	value(n Integer)
end 'Container'

function main() returns ExitCode
	let c = Container.value(42)
	match c 'check'
		empty then return 1
		value then return 7
	end 'check'
end 'main'
```
```exitcode
7
```
