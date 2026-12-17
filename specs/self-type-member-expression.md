---
feature: self-type-member-expression
status: experimental
keywords: [Self, static, enum, union, member, expression, type-system]
category: type-system
---

# `Self.<member>` in an EXPRESSION

## Documentation

`Self` names the type whose body encloses it. `specs/self-keyword.md` covers it in a **type**
position (`returns Self`, `other Self`) and every struct spec in the corpus covers `Self{…}`, the struct
literal. This file pins the third position — `Self` as the **base of a dotted expression**.

The rule is that there is no rule of its own: **`Self.<member>` means exactly what the enclosing type's
own NAME means there.** Inside `enum Toggle`, `Self.off` IS `Toggle.off`; inside `type Gate`,
`Self.make(v)` IS `Gate.make(v)`. So the two spellings take the same arm, mangle the same callee, and
report the same diagnostic on the same token — the parser resolves the keyword to the name it denotes at
the ONE place a type-named form reads its base (`Parser.typeBaseTokenAt`), and no arm downstream knows
the keyword exists.

⚠ **`Self` in an expression is not only `Self{…}`.** `Self.` is legal Maxon in a `type` body and in an
`enum` body alike, and neither is a struct literal with its `{` missing.

⚠ **A struct literal naming an `enum`/`union` is refused HERE rather than crashing**, and that is the
second half of the same door: `Self{…}` (and the `Toggle{…}` spelling of it) inside `enum Toggle`'s own
body is the only place the struct-literal path can be asked for a layout no `type` declared. There is
no prior spelling to match, so the refusal names the cure instead.

⚠ **A static call in STATEMENT position stays refused, for `Self` exactly as for a type name.**
`Gate.make(1)` on a line of its own discards a box nothing would then free. Both spellings are pinned
below so that a change which opens one cannot leave the other behind.

## Tests

<!-- test: enum-case-name-through-Self -->
### An enum CASE NAME through `Self`
`Self.off` is `Toggle.off`, in a comparison and in a `return`.
```maxon
enum Toggle
	off
	on

	function flipped() returns Toggle
		if self == Self.off 'isOff'
			return Self.on
		end 'isOff'
		return Self.off
	end 'flipped'
end 'Toggle'

function main() returns ExitCode
	let t = Toggle.off
	if t.flipped() == Toggle.on 'ok'
		return 42
	end 'ok'
	return 1
end 'main'
```
```exitcode
42
```

<!-- test: static-call-through-Self -->
### A qualified STATIC CALL through `Self`
`Self.make(self.n)` is `Gate.make(self.n)`.
```maxon
typealias Num = int(0 to 1000)

type Gate
	export var n as Num

	static function make(v Num) returns Gate
		return Self{n: v}
	end 'make'

	function twin() returns Gate
		return Self.make(self.n)
	end 'twin'
end 'Gate'

function main() returns ExitCode
	let g = Gate.make(21)
	return try (g.twin().n + 21) as ExitCode otherwise panic("g.twin().n + 21 is not an exit code")
end 'main'
```
```exitcode
42
```

<!-- test: static-call-through-Self-with-labelled-arguments -->
### A static call through `Self` with a LABELLED argument
The argument list is slotted against the declaration by the same `slotCallArgs` the type-named spelling
uses, so a reordering label has to land in the same slot.
```maxon
typealias Num = int(0 to 1000)

type Gate
	export var n as Num

	static function two(a Num, b Num) returns Gate
		return Self{n: try a + b otherwise panic("out of range")}
	end 'two'

	function twin() returns Num
		return Self.two(self.n, b: 1).n
	end 'twin'
end 'Gate'

function main() returns ExitCode
	return try Gate.two(40, b: 1).twin() as ExitCode otherwise panic("Gate.two(40, b: 1).twin() is not an exit code")
end 'main'
```
```exitcode
42
```

<!-- test: static-call-through-Self-from-another-static -->
### A static call through `Self` from inside ANOTHER static
There is no receiver here at all, which is what makes it worth its own case: `Self` is resolved from the
enclosing DECLARATION, never from an instance.
```maxon
typealias Num = int(0 to 1000)

type Gate
	export var n as Num

	static function make(v Num) returns Gate
		return Self{n: v}
	end 'make'

	static function twice(v Num) returns Gate
		return Self.make(try v + v otherwise panic("out of range"))
	end 'twice'
end 'Gate'

function main() returns ExitCode
	return try Gate.twice(21).n as ExitCode otherwise panic("Gate.twice(21).n is not an exit code")
end 'main'
```
```exitcode
42
```

<!-- test: union-payload-case-through-Self -->
### A UNION case through `Self` — payload-carrying and payload-free
`Self.ok(42)` constructs the box; `Self.none` is the bare case of the same boxed union.
```maxon
typealias Num = int(0 to 100)

union Res
	ok(v Num)
	none

	function bump() returns Res
		return Self.ok(42)
	end 'bump'

	function blank() returns Res
		return Self.none
	end 'blank'
end 'Res'

function main() returns ExitCode
	let r = Res.none
	let s = r.bump()
	let t = s.blank()
	return match t 'blanked'
		ok gives 1
		none gives match s 'bumped'
			ok(v) gives v
			none gives 2
		end 'bumped'
	end 'blanked'
end 'main'
```
```exitcode
42
```

<!-- test: throwing-static-through-Self-under-try -->
### A THROWING static through `Self` as a `try` target
A `try` target is its own dispatch position, so it must admit the `Self` spelling beside the type-named
one — or this program is `E2015 try must be applied to a call … (got 'Self')` for a call that is right there.
```maxon
typealias Num = int(0 to 1000)

enum Err
	bad
end 'Err'

type Gate
	export var n as Num

	static function make(v Num) returns Gate
		return Self{n: v}
	end 'make'

	static function check(v Num) returns Num throws Err
		if v == 0 'zero'
			throw Err.bad
		end 'zero'
		return v
	end 'check'

	function twin() returns Num
		return try Self.check(self.n) otherwise 3
	end 'twin'
end 'Gate'

function main() returns ExitCode
	return try Gate.make(42).twin() as ExitCode otherwise panic("Gate.make(42).twin() is not an exit code")
end 'main'
```
```exitcode
42
```

<!-- test: static-call-through-Self-inside-a-closure -->
### A static call through `Self` inside a CLOSURE body
The closure lifts to a top-level function, so the resolution has to have happened at parse time inside
the type's body — the lifted function has no enclosing type of its own.
```maxon
typealias Num = int(0 to 1000)

type Gate
	export var n as Num

	static function make(v Num) returns Gate
		return Self{n: v}
	end 'make'

	static function dbl(v Num) returns Num
		return try v + v otherwise panic("out of range")
	end 'dbl'

	function viaClosure() returns Num
		let f = function(v Num) gives Self.dbl(v)
		return f(21)
	end 'viaClosure'
end 'Gate'

function main() returns ExitCode
	return try Gate.make(1).viaClosure() as ExitCode otherwise panic("Gate.make(1).viaClosure() is not an exit code")
end 'main'
```
```exitcode
42
```

<!-- test: static-call-through-Self-in-a-generic-type -->
### A static call through `Self` in a GENERIC type's body
`Self` in a generic body is the base generic name, which is what the type-named spelling `Box.make(x)`
already resolves to — the instantiation is decided at the call site, not here.
```maxon
typealias Num = int(0 to 1000)

type Box uses T
	export var v as T

	static function make(x T) returns Self where T implements Copyable
		return Self{v: x.clone()}
	end 'make'

	static function twice(x T) returns Self where T implements Copyable
		return Self.make(x)
	end 'twice'
end 'Box'

typealias IntBox = Box with Num

function main() returns ExitCode
	return try IntBox.twice(42).v as ExitCode otherwise panic("IntBox.twice(42).v is not an exit code")
end 'main'
```
```exitcode
42
```

<!-- test: Self-as-a-type-and-as-an-expression-base-in-one-body -->
### `Self` as a RETURN type, a PARAMETER type and an expression base, in one declaration
The control in one program: the type positions and the expression position must all work in one
declaration.
```maxon
enum Toggle
	off
	on

	function same() returns Self
		return self
	end 'same'

	function matches(other Self) returns bool
		return self == other
	end 'matches'

	function isOff() returns bool
		return self.matches(Self.off)
	end 'isOff'
end 'Toggle'

function main() returns ExitCode
	let t = Toggle.off
	if t.isOff() 'ok'
		if t.same() == Toggle.off 'ok2'
			return 42
		end 'ok2'
	end 'ok'
	return 1
end 'main'
```
```exitcode
42
```

<!-- test: error.struct-literal-naming-the-enclosing-enum-through-Self -->
### A struct literal through `Self` inside an `enum` body is refused
`Self{}` in an enum's own body is the one place the struct-literal path can be handed a name no `type`
declared. It took the compiler down with a panic that blamed the declaration sweep.
```maxon
enum Toggle
	off
	on

	function bad() returns Toggle
		return Self{}
	end 'bad'
end 'Toggle'

function main() returns ExitCode
	let t = Toggle.off
	if t == Toggle.off 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```maxoncstderr
error E2015: <fragment>:7:10: Unsupported: a struct literal naming `enum`/`union` `Toggle` — an enum/union declares no fields to write; a value of it is a CASE (`Toggle.<case>`, or `Self.<case>` from inside its own body)
```

<!-- test: error.struct-literal-naming-the-enclosing-enum-by-name -->
### The same refusal for the enum's OWN NAME
The two spellings reach one door, so they must report one thing. Pinned separately because only one of
them is `Self`, and a fix that taught the keyword alone would leave this one crashing.
```maxon
enum Toggle
	off
	on

	function bad() returns Toggle
		return Toggle{}
	end 'bad'
end 'Toggle'

function main() returns ExitCode
	let t = Toggle.off
	if t == Toggle.off 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```maxoncstderr
error E2015: <fragment>:7:10: Unsupported: a struct literal naming `enum`/`union` `Toggle` — an enum/union declares no fields to write; a value of it is a CASE (`Toggle.<case>`, or `Self.<case>` from inside its own body)
```

<!-- test: error.unknown-static-through-Self -->
### A static that does not exist, called through `Self`
The diagnostic names the type `Self` DENOTES and is anchored at the `Self` the author wrote — the same
`E3004` the `Gate.nope()` spelling reports, on the same column.
```maxon
typealias Num = int(0 to 1000)

type Gate
	export var n as Num

	static function make(v Num) returns Gate
		return Self{n: v}
	end 'make'

	function bad() returns Num
		return Self.nope()
	end 'bad'
end 'Gate'

function main() returns ExitCode
	return try Gate.make(0).n as ExitCode otherwise panic("Gate.make(0).n is not an exit code")
end 'main'
```
```maxoncstderr
error E3004: <fragment>:12:15: call to undefined function 'Gate.nope'
```

<!-- test: error.unknown-member-through-Self -->
### A `Self.<member>` that is neither a case nor a call
It falls to the same static-member door `Gate.nope` falls to, and reports the same thing on the same
token rather than an `E2010` about the keyword. The noun is `Gate`, not `Self`: the keyword is
rewritten to the enclosing type before the door sees it, so the sentence names the type whose roster
was actually searched.
```maxon
typealias Num = int(0 to 1000)

type Gate
	export var n as Num

	static function make(v Num) returns Gate
		return Self{n: v}
	end 'make'

	function bad() returns Num
		return Self.nope
	end 'bad'
end 'Gate'

function main() returns ExitCode
	return try Gate.make(0).n as ExitCode otherwise panic("Gate.make(0).n is not an exit code")
end 'main'
```
```maxoncstderr
error E2073: <fragment>:12:15: type 'Gate' has no static member named 'nope'
```

<!-- test: error.Self-member-at-file-scope -->
### `Self.<member>` outside any type declaration
`Self` names nothing at file scope, and the expression position says so in the same words the type
position does — one reader answers both.
```maxon
function main() returns ExitCode
	let x = Self.foo
	return x
end 'main'
```
```maxoncstderr
error E2015: <fragment>:3:10: Unsupported: 'Self' outside a type declaration (`Self` names the type whose body encloses it, and there is none here)
```

<!-- test: error.Self-static-call-as-a-statement -->
<!-- skip: language difference: maxon refuses the program for one of its implementation limits (E2015), which this compiler's layout does not share: its argument slots, type arguments, byte strings, struct backings, try blocks and generic dispatch have no such bound (docs/DIFFERENCES.md) -->
### A static call through `Self` on a line of its own is refused
The `Self` base is not a statement shape at all — the parser's static-call door reads a plain identifier
base, so the chain falls to the member-expression refusal. The type-named spelling below differs: it IS
a statement, and is refused for its unused RESULT instead.
```maxon
typealias Num = int(0 to 1000)

type Gate
	export var n as Num

	static function make(v Num) returns Gate
		return Self{n: v}
	end 'make'

	function bad() returns Num
		Self.make(1)
		return 1
	end 'bad'
end 'Gate'

function main() returns ExitCode
	return Gate.make(0).n
end 'main'
```
```maxoncstderr
error E2015: <fragment>:12:3: Unsupported: Self statement
```

<!-- test: error.static-call-as-a-statement -->
### …and the type-named spelling is a statement whose RESULT nobody took
The same call written `Gate.make(1)` IS claimed by the statement door, so what refuses it is the discard
rule: `make` computes and returns without an effect, so its dropped result is E3064 — the anchor on the
member the author wrote, and the callee named. The two spellings therefore earn two different refusals
because they are two different mistakes.
```maxon
typealias Num = int(0 to 1000)

type Gate
	export var n as Num

	static function make(v Num) returns Gate
		return Self{n: v}
	end 'make'

	function bad() returns Num
		Gate.make(1)
		return 1
	end 'bad'
end 'Gate'

function main() returns ExitCode
	return try Gate.make(0).n as ExitCode otherwise panic("Gate.make(0).n is not an exit code")
end 'main'
```
```maxoncstderr
error E3064: <fragment>:12:8: result of pure function 'Gate.make' must be used
```

<!-- test: keyword-named-enum-case-through-Self -->
<!-- skip: 'end' is a keyword in minimaxon and cannot be used as a name; rename it -->
### A KEYWORD-named enum case through `Self`
Where `Self.` meets a keyword-named declaration: a case may be spelled with a keyword, and `Self.while` has to read `while` as the
member name while `Self` is itself a keyword being read as a type name. Two keyword rewrites in one
three-token expression.
```maxon
enum Kw
	while
	// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
	end

	function pick() returns Kw
		if self == Self.while 'w'
			return Self.end
		end 'w'
		return Self.while
	end 'pick'
end 'Kw'

function main() returns ExitCode
	let k = Kw.while
	if k.pick() == Kw.end 'ok'
		return 42
	end 'ok'
	return 1
end 'main'
```
```exitcode
42
```

<!-- test: Self-case-in-every-arm-of-a-match -->
### `Self.<case>` in every arm of a `match`, payload-carrying and payload-free
Each arm rebuilds the union through `Self`, so the box the arm CONSTRUCTS and the box the arm
DESTRUCTURED are live at the same time — the shape a per-arm refcount error shows up in.
```maxon
typealias Num = int(0 to 100)

union R
	a(v Num)
	b(v Num)
	c

	function norm() returns R
		return match self 'k'
			a(v) gives Self.b(v)
			b(v) gives Self.a(v)
			c gives Self.c
		end 'k'
	end 'norm'
end 'R'

function main() returns ExitCode
	let x = R.a(42)
	let y = x.norm()
	return match y 'k'
		a gives 1
		b(v) gives v
		c gives 2
	end 'k'
end 'main'
```
```exitcode
42
```

<!-- test: managed-payload-case-through-Self -->
### A MANAGED payload constructed through `Self`
The payload is a `String`, so the construct allocates and the box must be dropped exactly once — an
unbalanced refcount here is exit 101, not a wrong number.
```maxon
union Msg
	text(s String)
	silent

	function shout() returns Msg
		return Self.text("hi")
	end 'shout'
end 'Msg'

function main() returns ExitCode
	let m = Msg.silent
	let n = m.shout()
	return match n 'k'
		text(s) gives try s.byteLength() as ExitCode otherwise panic("out of range")
		silent gives 1
	end 'k'
end 'main'
```
```exitcode
2
```

<!-- test: Self-static-result-as-a-call-argument -->
### A `Self.` static's result passed as a call ARGUMENT
Argument position is its own drop site — the box is an unbound owned temporary here, freed at statement
end rather than at a binding's scope exit.
```maxon
typealias Num = int(0 to 1000)

function take(g Num) returns Num
	return g
end 'take'

type Gate
	export var n as Num

	static function make(v Num) returns Gate
		return Self{n: v}
	end 'make'

	function arg() returns Num
		return take(Self.make(42).n)
	end 'arg'
end 'Gate'

function main() returns ExitCode
	return try Gate.make(0).arg() as ExitCode otherwise panic("Gate.make(0).arg() is not an exit code")
end 'main'
```
```exitcode
42
```

<!-- test: a-local-named-after-the-enclosing-type-does-not-capture-Self -->
### A local named after the enclosing TYPE does not capture `Self.`
The arm-order safety argument, and the only case that pins it: `Gate.` would resolve to the local
binding (a value outranks a type name), and `Self.` must not — it cannot mean a local under any
spelling. Resolving the base before the scope-based arms would send this to `parseMethodCall`.
```maxon
typealias Num = int(0 to 1000)

type Gate
	export var n as Num

	static function make(v Num) returns Gate
		return Self{n: v}
	end 'make'

	function twin() returns Num
		let Gate = 1
		return try Self.make(41).n + Gate otherwise panic("out of range")
	end 'twin'
end 'Gate'

function main() returns ExitCode
	return try Gate.make(0).twin() as ExitCode otherwise panic("Gate.make(0).twin() is not an exit code")
end 'main'
```
```exitcode
42
```

<!-- test: Self-static-called-from-an-instance-method-of-a-generic -->
### `Self.` in a generic type's INSTANCE method
The sibling of the static-to-static generic case above: the receiver exists here, and `Self` still comes
from the enclosing DECLARATION rather than from the instance's type argument.
```maxon
typealias Num = int(0 to 1000)

type Holder uses T
	export var v as T

	static function make(x T) returns Self where T implements Copyable
		return Self{v: x.clone()}
	end 'make'

	function twin() returns T where T implements Copyable
		return Self.make(self.v).v.clone()
	end 'twin'
end 'Holder'

typealias NumHolder = Holder with Num

function main() returns ExitCode
	return try NumHolder.make(42).twin() as ExitCode otherwise panic("NumHolder.make(42).twin() is not an exit code")
end 'main'
```
```exitcode
42
```

<!-- test: Self-static-across-a-file-boundary -->
### `Self.` in a type declared in ANOTHER file
The rewritten token's name is a slice of THIS file's source buffer and it feeds this file's own artifact
interner, so a `Self.` resolved in one file must not leak an id the other file's merge cannot resolve.
```maxon
// --- file: gate.maxon
typealias Num = int(0 to 1000)

type Gate
	var n as Num

	static function make(v Num) returns Gate
		return Self{n: v}
	end 'make'

	static function twice(v Num) returns Gate
		return Self.make(try v + v otherwise panic("out of range"))
	end 'twice'
end 'Gate'

// --- file: main.maxon
function main() returns ExitCode
	return try Gate.twice(21).n as ExitCode otherwise panic("Gate.twice(21).n is not an exit code")
end 'main'
```
```exitcode
42
```

<!-- test: error.unknown-case-through-Self-on-an-enum -->
### A case that does not exist, named through `Self`
The enum-side twin of the unknown-static refusal — the `Self` spelling reaches the same `E3034` on the same column the
`Toggle.nope` spelling does.
```maxon
enum Toggle
	off
	on

	function bad() returns Toggle
		return Self.nope
	end 'bad'
end 'Toggle'

function main() returns ExitCode
	let t = Toggle.off
	if t == Toggle.off 'ok'
		return 0
	end 'ok'
	return 1
end 'main'
```
```maxoncstderr
error E3034: <fragment>:7:10: unknown enum case: 'nope'
```

<!-- test: error.struct-literal-naming-the-enclosing-union -->
### A struct literal naming the enclosing `union`
The `union` half of the enum refusal — the same guard, reached through the same door, and pinned
separately because it is a different declaration keyword arriving at it.
```maxon
typealias Num = int(0 to 100)

union Res
	ok(v Num)
	none

	function bad() returns Res
		return Self{}
	end 'bad'
end 'Res'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:9:10: Unsupported: a struct literal naming `enum`/`union` `Res` — an enum/union declares no fields to write; a value of it is a CASE (`Res.<case>`, or `Self.<case>` from inside its own body)
```

<!-- test: error.bare-Self-in-an-expression -->
### A bare `Self` in an expression, with neither `{` nor `.`
With `.` handled, `{` genuinely IS the only continuation left — so "Expected `{`" is an honest message
here, and it names the token the compiler stopped at.
```maxon
typealias Num = int(0 to 1000)

type Gate
	export var n as Num

	function bad() returns Num
		return Self
	end 'bad'
end 'Gate'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: specs/self-type-member-expression/error.bare-Self-in-an-expression.maxon:8:14: Expected '{' but got '\n'
```

<!-- test: error.Self-as-a-binding-name -->
<!-- skip: 'Self' is a keyword in minimaxon and cannot be used as a name; rename it -->
### `Self` cannot be bound by a `let`
A `let`/`var`, a `for … in` variable, a struct FIELD and a top-level binding each read their name with
the strict identifier reader, so none of them can be spelled `Self`.

⚠ **This is NOT what makes the arm order safe.** A function
or closure PARAMETER *can* be named `Self` — a parameter's name may be spelled with a keyword — so a
binding named `Self` genuinely can exist and the scope test genuinely can find it. What makes `Self.`
safe is the base position REFUSING to consult the value namespace about it
(`Parser.baseNamesAValueInScope`); the cases below pin that, and the ones above pin only the local
named after the enclosing type, which is a different question.
```maxon
function main() returns ExitCode
	// TODO: 'Self' is a keyword in minimaxon and cannot be used as a name; rename it
	let Self = 5
	return Self
end 'main'
```
```maxoncstderr
error E2010: <fragment>:3:6: Expected identifier but got 'Self'
```

<!-- test: parameter-named-Self-does-not-capture-a-static-call -->
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (docs/DIFFERENCES.md: It checks only the rules that the generated code depends on) -->
### A PARAMETER named `Self` does not capture `Self.` — and `Self{…}` agrees with it
⚠ **A parameter named `Self` — which the keyword-as-a-declared-name rule admits — is not consulted.**
Were `Self` to reach `parseDottedPrimary`'s value-based arms as a raw token, the scope test would find the
parameter and read `Self.make(41)` as a METHOD CALL on it: *"'int' has no method named 'make'"*. The same
body's `Self{n: v}` means the TYPE, because `parsePrimary`'s `selfType` arm claims `{` ahead of any scope
test — so that misread would have `Self` meaning two different things three lines apart. The compiler
accepts `Gate{n: 1}.n` — a field access applied to a struct LITERAL — and reports
`E3012 … unused variable: 'Self'`, exactly as on the two sibling cases below.

⭐ **IT PINS `E3012`, AND THE MISREAD IS WHAT IT TESTS.** A parameter named `Self`
is never read — reading one is refused outright (`error.bare-Self-read-under-a-Self-named-parameter`) — so
the NAME is the subject and `_` would delete the case. An unread parameter is `E3012` (see
`unused-parameters`), a SEMANTIC error: reaching it proves both `Self.make(41)` and `Self{n: v}` resolved
to the TYPE, because the misread would be a refusal this program could never get past.
```maxon
typealias Num = int(0 to 1000)

type Gate
	export var n as Num

	static function make(v Num) returns Gate
		return Self{n: v}
	end 'make'

	function twin(Self Num) returns Num
		return Self.make(41).n + Self{n: 1}.n
	end 'twin'
end 'Gate'

function main() returns ExitCode
	return Gate.make(0).twin(7)
end 'main'
```
```maxoncstderr
error E3012: <fragment>:11:16: unused variable: 'Self'
```

<!-- test: parameter-named-Self-does-not-capture-an-enum-case -->
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (docs/DIFFERENCES.md: It checks only the rules that the generated code depends on) -->
### A parameter named `Self` does not capture `Self.<case>` either
The enum-side face of the same rule, through a different arm: an enum case reference is not a call, so
a misread would fall to the FIELD-ACCESS arm and report *"a field access on 'Self', which is declared
'int' and not a struct type"* for a case that is right there in the enum.

⭐ **IT PINS `E3012`, AND THE MISREAD IS WHAT IT TESTS.** A parameter named
`Self` is never read — reading one is refused outright
(`error.bare-Self-read-under-a-Self-named-parameter`) — so the NAME is the subject and `_` would delete the
case. An unread parameter is `E3012` (see `unused-parameters`), a SEMANTIC error, so reaching it proves
`Self.on` resolved to the enum case and not to the parameter: the misread would be a refusal this program
could never get past.
```maxon
typealias Num = int(0 to 100)

enum Toggle
	off
	on

	function pick(Self Num) returns Toggle
		return Self.on
	end 'pick'
end 'Toggle'

function main() returns ExitCode
	let t = Toggle.off
	if t.pick(1) == Toggle.on 'ok'
		return 42
	end 'ok'
	return 1
end 'main'
```
```maxoncstderr
error E3012: <fragment>:8:16: unused variable: 'Self'
```

<!-- test: closure-parameter-named-Self-does-not-capture-Self -->
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (docs/DIFFERENCES.md: It checks only the rules that the generated code depends on) -->
### A CLOSURE parameter named `Self` does not capture `Self.`
A third door onto the same scope test — the closure's own parameter scope rather than the method's — so a
guard placed on the method path alone would leave this one misreading.

⭐ **IT PINS `E3012` RATHER THAN THE EXIT CODE, for the reason its method-level twin above does**: `Self`
alone is a TYPE in every expression position, so the parameter can be declared and never read, and an
unread closure parameter is E3012. What SURVIVES is the resolution under the shadow — E3012 is semantic,
so reaching it proves `Self.make(35)` bound the TYPE rather than the parameter.
```maxon
typealias Num = int(0 to 1000)

type Gate
	export var n as Num

	static function make(v Num) returns Gate
		return Self{n: v}
	end 'make'

	function twin() returns Num
		let f = function(Self Num) gives Self.make(35).n + 7
		return f(7)
	end 'twin'
end 'Gate'

function main() returns ExitCode
	return Gate.make(0).twin()
end 'main'
```
```maxoncstderr
error E3012: <fragment>:12:20: unused variable: 'Self'
```

<!-- test: managed-payload-through-Self-under-a-Self-named-parameter -->
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (docs/DIFFERENCES.md: It checks only the rules that the generated code depends on) -->
### A MANAGED payload through `Self` while a parameter shadows the name
The refcount half: a misread base would build the box through a different arm, so the drop site has to
be confirmed under the shadow too.

⭐ **IT PINS `E3012` RATHER THAN AN EXIT CODE, and the refcount half is what that costs.** A parameter
named `Self` is never read, so the name is the subject and `_` would delete the case; an unread parameter is
`E3012` (see `unused-parameters`), and a program that does not compile cannot be run. What SURVIVES is the
resolution under the shadow — E3012 is semantic, so reaching it proves `Self.text("hi")` bound the union
case rather than the parameter. What it cannot give is the drop-site confirmation, which needs the
program to run: the managed-payload refcount under a `Self`-named parameter is covered by no case at all.
```maxon
typealias Num = int(0 to 100)

union Msg
	text(s String)
	silent

	function shout(Self Num) returns Msg
		return Self.text("hi")
	end 'shout'
end 'Msg'

function main() returns ExitCode
	let m = Msg.silent
	let n = m.shout(1)
	return match n 'k'
		text(s) gives s.byteLength() as ExitCode
		silent gives 1
	end 'k'
end 'main'
```
```maxoncstderr
error E3012: <fragment>:8:17: unused variable: 'Self'
```

<!-- test: managed-payload-through-Self-runs-without-a-Self-named-parameter -->
### A MANAGED payload through `Self` — the RUNTIME half, with no shadowing parameter
⭐ **THIS CASE EXISTS BECAUSE THE ONE ABOVE DOES NOT RUN.** `managed-payload-through-Self-under-a-Self-named-parameter`
pins `E3012` (its parameter named `Self` is unread by construction, which is the whole subject), and a
program that does not compile cannot check a refcount. This is the program that reaches
`Self.<case>(<managed payload>)` at run time. The construction and the drop site are identical; only the shadowing
parameter is gone, so an unbalanced refcount here is still exit 101 rather than a wrong number.
```maxon
typealias Num = int(0 to 100)

union Msg
	text(s String)
	silent

	function shout(volume Num) returns Msg
		return Self.text("hi{volume}")
	end 'shout'
end 'Msg'

function main() returns ExitCode
	let m = Msg.silent
	let n = m.shout(1)
	return match n 'k'
		text(s) gives try s.byteLength() as ExitCode otherwise panic("out of range")
		silent gives 1
	end 'k'
end 'main'
```
```exitcode
3
```

<!-- test: error.bare-Self-read-under-a-Self-named-parameter -->
### A bare `Self` read is still refused when a parameter is named `Self`
The other half of the rule, and the one that makes the parameter harmless rather than merely
unreachable: `Self` alone is a TYPE in every expression position, so a parameter spelled that way can be
declared and never read. The compiler names the token it stopped at.
```maxon
typealias Num = int(0 to 1000)

type Gate
	export var n as Num

	function bad(Self Num) returns Num
		return Self
	end 'bad'
end 'Gate'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: specs/self-type-member-expression/error.bare-Self-read-under-a-Self-named-parameter.maxon:8:14: Expected '{' but got '\n'
```

<!-- test: enum-case-named-Self-through-Self -->
### An enum case NAMED `Self`, referenced through `Self`
Where keyword-named declarations and `Self.` cross at their sharpest: `Self.Self` reads the BASE as the
enclosing type and the MEMBER as a case whose own name is the same keyword. Two different rules about one
word in three tokens. Reserving `Self` at `requireUnreservedName` would silently refuse this program (it
runs, exit 42).
```maxon
enum Kw
	Self
	on

	function pick() returns Kw
		return Self.Self
	end 'pick'
end 'Kw'

function main() returns ExitCode
	let k = Kw.on
	if k.pick() == Kw.Self 'ok'
		return 42
	end 'ok'
	return 1
end 'main'
```
```exitcode
42
```

<!-- test: static-method-named-Self-through-Self -->
### A STATIC METHOD named `Self`, called through `Self`
The call-shaped twin of the case above: the base resolves to `Gate` and the callee mangles to
`Gate.Self`, so the member reader and the base reader disagree about the same word by design.
```maxon
typealias Num = int(0 to 1000)

type Gate
	export var n as Num

	static function make(v Num) returns Gate
		return Self{n: v}
	end 'make'

	static function Self(v Num) returns Num
		return v
	end 'Self'

	function twin() returns Num
		return Self.Self(42)
	end 'twin'
end 'Gate'

function main() returns ExitCode
	return try Gate.make(0).twin() as ExitCode otherwise panic("Gate.make(0).twin() is not an exit code")
end 'main'
```
```exitcode
42
```

<!-- test: error.store-through-Self-is-not-captured-by-a-Self-named-parameter -->
### A STORE through `Self.` is refused the same way whether or not a parameter shadows the name
The third door onto the shadowing rule: a chain store RESOLVES its base (it wants the binding's
`VarInfo`, not a yes/no), so it carries its own copy of the scope test. Resolved to the PARAMETER under
`bad(Self Gate)`, it would report *"cannot assign to immutable variable: 'Self'"* — no wrong answer, since
only a parameter may be named `Self` and a parameter is immutable, but the rule would hold at two doors of
three. It reports exactly what the `Gate.n = 5` spelling reports, on the same token.
```maxon
typealias Num = int(0 to 1000)

type Gate
	export var n as Num

	static function make(v Num) returns Gate
		return Self{n: v}
	end 'make'

	function bad(Self Gate) returns Num
		Self.n = 5
		return 1
	end 'bad'
end 'Gate'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2004: <fragment>:12:3: Undefined variable 'Self'
```

<!-- test: error.store-through-the-enclosing-type-name -->
### …and the type-named spelling it has to agree with
Pinned separately for the reason the enum struct-literal pair is: only one of the two is `Self`, and a
guard taught the keyword alone would let these two drift apart without a compile error anywhere.
```maxon
typealias Num = int(0 to 1000)

type Gate
	export var n as Num

	function bad() returns Num
		Gate.n = 5
		return 1
	end 'bad'
end 'Gate'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2004: <fragment>:8:3: Undefined variable 'Gate'
```
