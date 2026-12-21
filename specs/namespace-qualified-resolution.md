---
feature: namespace-qualified-resolution
status: experimental
keywords: [namespace, directory, qualified, export, module, typealias]
category: organization
---

# Namespace-Qualified Resolution

## Documentation

`specs/namespaces.md` and `specs/typealias-collision.md` state the RULE — a file's namespace is its
directory, `.`-joined, and a declaration observable from outside its file may be named through it
(`utils.helper()`, `api.Score`, `lib.fmt.Score`). This file pins the parts of that rule those two do not
DISCRIMINATE:

- a qualified call is a FREE call, so it is legal in every position a bare call is — including a
  statement of its own, which is the only position a `void` function can be called from at all;
- a qualified alias resolves to the range of the declaration in THAT directory, even in a file that
  declares the same name itself;
- the project ROOT is qualified as `export` (`export.Score`, `export.pick()`), and the standard library as
  `stdlib` (`stdlib.Byte`); a directory path that cannot be written as a qualifier — a top-level piece
  `export`, `stdlib`, `runtime` or a keyword, or any piece that is not a name — is refused when the compile
  starts (E3182);
- the qualifier is a NAME LOOKUP and never a visibility bypass — `export`, `public` and unmarked each
  answer at the qualified spelling exactly as they answer at the bare one;
- a bare name declared as a free function in several directories means the one declaration the caller
  may name — a declaration it cannot see never counts toward ambiguity, and two visible ones are E3095;
- a bare TYPE name means the one AUTHOR declaration the reading file may name; two visible author
  declarations are E3063 in every file, including a file that declares one of them, whose remedy is to rename
  its own. The candidate list names each by its qualified spelling. The standard library's declarations never
  count toward that ambiguity: beside one, a visible author declaration is what the bare name means;
- a typealias's identity is its DECLARATION: two aliases of one spelling declared in two places are two
  types even over one range, so a value of one reaches the other (an operator, an argument, a return, a
  store, an `if` or `match` join) only through a cast, and E3005 otherwise;
- so that each qualified spelling names exactly one declaration, a directory declares a type name once,
  whatever the visibility of its declarations: a second one in the same directory is refused at its
  declaration, E3061 for two aliases and E3006 otherwise;
- a `Type.method` reading of the same tokens always wins, so a directory may be named after a type
  without moving a single call;
- the CALL position and the TYPE position read one and the same namespace, segment for segment — a
  directory name is a filesystem name and owes the grammar nothing.

## Tests

<!-- test: namespace-qualified-void-call-statement -->
<!-- skip: language difference: modules are Go's, so an unmarked declaration is its module's alone and an export reaches the tree of its module's parent, where maxon's unmarked declaration reaches its directory's subtree and its export the whole project (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
A qualified call written as a STATEMENT — the only position a `void` function can be called from.
Both segment counts are exercised, because they reach the parser through different lookaheads: the
statement door's bare-call arm tests `identifier (`, which a qualifier's `.` fails, so without a
qualified arm of its own a namespaced module could declare a void function that no file outside its own
directory could ever call.
```maxon
// --- file: lib/inner/deep.maxon
export typealias Integer = int(0 to 125)

export function bump(v Integer) returns Integer
	return v + 1
end 'bump'

export function shout()
	print("shouted")
end 'shout'

// --- file: lib/top.maxon
export function twice(v Integer) returns Integer
	return v + v
end 'twice'

// --- file: app/main.maxon
function main() returns ExitCode
	lib.inner.shout()
	let v = lib.inner.bump(20)
	return lib.twice(v)
end 'main'
```
```exitcode
42
```
```stdout
shouted
```


<!-- test: qualified-alias-carries-its-own-declaring-range -->
Two directories export a `Score` over different ranges. `api.Score` admits 50 and `legacy.Score`
admits 5, and each is checked against ITS OWN declaration — the discrimination the collision spec's
own cases cannot make, because both of their values happen to fit both ranges.
```maxon
// --- file: api/types.maxon
export typealias Score = int(0 to 100)

// --- file: legacy/types.maxon
export typealias Score = int(0 to 10)

// --- file: app/main.maxon
function seed() returns api.Score
	return 50
end 'seed'

function main() returns ExitCode
	let wide = seed()
	let low = try (wide - 45) as legacy.Score otherwise panic("out of range")
	return (wide + (low as api.Score)) as ExitCode
end 'main'
```
```exitcode
55
```


<!-- test: error.qualified-alias-out-of-its-own-range -->
The same two declarations, with a value that fits the WIDER one written against the narrower
qualified name, then widened to `api.Score`. The refusal quotes the qualified spelling the author wrote
and the bounds of the declaration in that directory — proof that the qualifier selected a declaration
rather than merely being accepted as a name.
```maxon
// --- file: api/types.maxon
export typealias Score = int(0 to 100)

// --- file: legacy/types.maxon
export typealias Score = int(0 to 10)

// --- file: app/main.maxon
function main() returns ExitCode
	let b = 50 as legacy.Score
	return b as api.Score
end 'main'
```
```maxoncstderr
error E3005: app/specs/namespace-qualified-resolution/error.qualified-alias-out-of-its-own-range.maxon:10:13: Value 50 is outside the range of 'Score' (int(0 to 10))
```

<!-- test: error.a-qualified-alias-beside-a-same-named-type-takes-its-own-declarations-range -->
An alias whose name another directory's type also holds is still selected by its qualifier: `stdlib.Byte` is
the library's `0 to 255` even in a file whose own alias of that primitive is wider.
```maxon
// --- file: a/t.maxon
export type Byte
	export let v as ExitCode

	export static function make() returns Byte
		return Byte{v: 0}
	end 'make'
end 'Byte'

// --- file: app/main.maxon
typealias WideByte = int(0 to 1000)

function main() returns ExitCode
	let wide = 300
	let narrow = 300 as stdlib.Byte
	return (wide - (narrow as WideByte)) as ExitCode + a.Byte.make().v
end 'main'
```
```maxoncstderr
error E3005: app/specs/namespace-qualified-resolution/error.a-qualified-alias-beside-a-same-named-type-takes-its-own-declarations-range.maxon:16:19: Value 300 is outside the range of 'Byte' (int(0 to 255))
```


<!-- test: qualified-alias-in-signature-positions -->
<!-- skip: language difference: modules are Go's, so an unmarked declaration is its module's alone and an export reaches the tree of its module's parent, where maxon's unmarked declaration reaches its directory's subtree and its export the whole project (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
A qualified alias is a TYPE, so it is legal wherever a type name is — a parameter and a return
clause, not only an `as` cast target. The call in the same program is qualified through a
multi-segment directory chain AND names a function declared with a keyword (`from`), which the
declaration rules admit and which a qualifier walk that demanded plain identifiers would have made
unreachable.
```maxon
// --- file: lib/inner/deep.maxon
export function from(v api.Score) returns api.Score
	return v + 1
end 'from'

// --- file: api/types.maxon
export typealias Score = int(0 to 100)

// --- file: app/main.maxon
function take(v api.Score) returns api.Score
	return v
end 'take'

function main() returns ExitCode
	let a = take(41)
	return lib.inner.from(a)
end 'main'
```
```exitcode
42
```


<!-- test: static-method-outranks-a-same-named-directory -->
A directory `Point/` exports a free `make`, and a `type Point` declares a static `make`. The tokens
`Point.make()` are identical for both readings and the TYPE reading wins, so naming a directory
after a type moves no existing call.
```maxon
// --- file: Point/free.maxon
public typealias Integer = int(0 to 125)

public function make() returns Integer
	return 11
end 'make'

// --- file: app/main.maxon
public type Point
	export var x as Point.Integer

	export static function make() returns Point.Integer
		return 22
	end 'make'
end 'Point'

function main() returns ExitCode
	return Point.make()
end 'main'
```
```exitcode
22
```


<!-- test: keyword-named-directory-segment-resolves-in-both-positions -->
<!-- skip: language difference: a word the grammar uses is reserved, so a directory named by one cannot be written as a qualifier (E3182), where maxon reads it as a name there (docs/DIFFERENCES.md: The reserved words are exactly the keywords the grammar uses) -->
A namespace segment whose name is a KEYWORD (`lib/from/`). A directory name is a FILESYSTEM name and owes
the grammar nothing, so the two positions that walk a dotted chain — the call door and the type door —
must admit the same segments. A type door that refused `5 as lib.from.Score` with
`E3011: Unknown type 'lib'` would be a wrong rejection quoting a fragment of the name the author
wrote, for a declaration filed under exactly that key. Both spellings appear here, in one program.
```maxon
// --- file: lib/from/h.maxon
export typealias Integer = int(0 to 125)

export typealias Score = int(0 to 100)

export function helper() returns Integer
	return 7
end 'helper'

// --- file: app/main.maxon
function main() returns ExitCode
	let s = 5
	return ((lib.from.helper() as lib.from.Score) + s) as ExitCode
end 'main'
```
```exitcode
12
```


<!-- test: a-nested-directory-types-static-is-called-by-its-qualified-name -->
<!-- skip: language difference: modules are Go's, so an unmarked declaration is its module's alone and an export reaches the tree of its module's parent, where maxon's unmarked declaration reaches its directory's subtree and its export the whole project (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
A static of a type declared two directories down is called through the whole chain: `outer.inner` is the
directory, `Calc` the type in it, and `make` its static.
```maxon
// --- file: outer/inner/calc.maxon
export type Calc
	export let v as ExitCode

	export static function make() returns Calc
		return Calc{v: 9}
	end 'make'
end 'Calc'

// --- file: app/main.maxon
function main() returns ExitCode
	return outer.inner.Calc.make().v
end 'main'
```
```exitcode
9
```


<!-- test: a-call-names-nothing-through-a-dotted-chain -->
Nothing declares `foo`, so `foo.bar` is no binding, directory or type, and the call is refused naming the
head of the chain that resolves to nothing.
```maxon
function main() returns ExitCode
	return foo.bar.baz() as ExitCode
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:17: call to undefined function 'foo.bar.baz': nothing declares a binding, directory or type `foo.bar`
```


<!-- test: a-void-static-of-a-directory-type-is-called-as-a-statement -->
A `void` static of a type declared in another directory is called through its directory chain as a
statement of its own, the only position a `void` call can take.
```maxon
// --- file: sub/calc.maxon
export type Calc
	export static function ping()
		print("ping\n")
	end 'ping'
end 'Calc'

// --- file: main.maxon
function main() returns ExitCode
	sub.Calc.ping()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ping
```


<!-- test: error.a-statement-call-names-nothing-through-a-dotted-chain -->
A call written as a statement is read by the same resolver as one written in an expression: nothing
declares `foo`, so `foo.bar` is no binding, directory or type, and the refusal is the expression's.
```maxon
function main() returns ExitCode
	foo.bar.baz()
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'foo.bar.baz': nothing declares a binding, directory or type `foo.bar`
```


<!-- test: a-throwing-static-of-a-directory-type-is-called-under-try -->
A throwing static reached through its directory chain is a throwing call under `try … otherwise`: `"7"`
parses and returns 7, and `"x"` throws, so the fallback 30 is taken (7 + 30).
```maxon
// --- file: sub/calc.maxon
export type Calc
	export static function parse(text String) returns ExitCode throws ParseError
		let n = try int.fromString(text)
		if n < 0 or n > 255 'outOfRange'
			throw ParseError.invalidFormat
		end 'outOfRange'
		return n as ExitCode
	end 'parse'
end 'Calc'

// --- file: main.maxon
function main() returns ExitCode
	let n = try sub.Calc.parse("7") otherwise 0
	let bad = try sub.Calc.parse("x") otherwise 30
	return try n + bad otherwise panic("out of range")
end 'main'
```
```exitcode
37
```


<!-- test: a-types-own-alias-is-named-through-its-directory -->
A type's own `typealias` named through its directory, `lib.Type.Inner`, is the alias the bare `Type.Inner`
names: it types a return and a parameter, and the field `make` fills, declared `Inner` inside `Type`, is
an argument to that parameter with no cast (37 + 5).
```maxon
// --- file: lib/t.maxon
export type Type
	export typealias Inner = int(0 to 100)
	export let v as Inner

	export static function make() returns Type
		return Type{v: 5}
	end 'make'
end 'Type'

// --- file: main.maxon
function seed() returns lib.Type.Inner
	return 37
end 'seed'

function take(n lib.Type.Inner) returns ExitCode
	return n as ExitCode
end 'take'

function main() returns ExitCode
	let n = seed()
	return try take(n) + take(lib.Type.make().v) otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: error.qualified-call-to-non-exported-function -->
The qualifier is a name LOOKUP, not a visibility bypass: an unmarked function named through its
directory is refused by the tier its declaration wrote, and the message is the one that says what is
actually wrong rather than "no such function".
```maxon
// --- file: utils/helper.maxon
export typealias Integer = int(0 to 125)

function hiddenHelper() returns Integer
	return 7
end 'hiddenHelper'

export function seen() returns Integer
	return hiddenHelper()
end 'seen'

// --- file: app/main.maxon
function main() returns ExitCode
	return utils.hiddenHelper()
end 'main'
```
```maxoncstderr
error E3008: app/specs/namespace-qualified-resolution/error.qualified-call-to-non-exported-function.maxon:15:15: 'hiddenHelper' is not exported from module utils: mark it 'export' to use it from module app
```


<!-- test: error.multi-segment-qualified-call-to-an-unmarked-function -->
The same rule through a multi-segment qualifier: an unmarked declaration named from outside its directory
subtree is refused.
```maxon
// --- file: lib/inner/deep.maxon
export typealias Integer = int(0 to 125)

function scopedHelper() returns Integer
	return 7
end 'scopedHelper'

export function seen() returns Integer
	return scopedHelper()
end 'seen'

// --- file: app/main.maxon
function main() returns ExitCode
	return lib.inner.scopedHelper()
end 'main'
```
```maxoncstderr
error E3008: app/specs/namespace-qualified-resolution/error.multi-segment-qualified-call-to-an-unmarked-function.maxon:15:19: 'scopedHelper' is not exported from module lib.inner: mark it 'export' to use it from module app
```


<!-- test: error.an-unmarked-alias-is-not-nameable-outside-its-subtree -->
An unmarked typealias named through its directory from a file outside that subtree. The
qualified spelling finds the declaration — which is what makes this the sharper diagnostic rather
than "unknown type" — and the tier then refuses it.
```maxon
// --- file: feature/types.maxon
typealias Level = int(0 to 50)

function seed() returns Level
	return 21
end 'seed'

// --- file: app/main.maxon
function main() returns ExitCode
	let x = 21 as feature.Level
	return x
end 'main'
```
```maxoncstderr
error E3008: app/specs/namespace-qualified-resolution/error.an-unmarked-alias-is-not-nameable-outside-its-subtree.maxon:11:16: 'Level' is not exported from module feature: mark it 'export' to use it from module app
```


<!-- test: error.hidden-alias-as-a-qualified-static-call-head -->
A typealias named through its directory as the HEAD of a static call, `lib.ScoreArray.create(0)`, is refused
like the same name in any other type position: the declaration is unmarked to `lib/scores.maxon`, and
the qualified spelling reaches it without making it visible.
```maxon
// --- file: lib/scores.maxon
typealias Score = int(0 to 100)

typealias ScoreArray = Array with Score

export function probeScores() returns ExitCode
	var held = ScoreArray.create(0)
	held.push(3)
	return 0 if held.isEmpty() else 3
end 'probeScores'

// --- file: app/main.maxon
function main() returns ExitCode
	let made = lib.ScoreArray.create(0)
	if made.isEmpty() 'nothingHeld'
		return lib.probeScores()
	end 'nothingHeld'
	return 1
end 'main'
```
```maxoncstderr
error E3008: app/specs/namespace-qualified-resolution/error.hidden-alias-as-a-qualified-static-call-head.maxon:15:13: 'ScoreArray' is not exported from module lib: mark it 'export' to use it from module app
```


<!-- test: error.hidden-type-written-qualified-in-a-parameter-is-refused-once -->
A parameter typed with a directory-qualified type its file may not name is refused at the written name. The
value the parameter binds is that refused name's, so reading its field is no second refusal.
```maxon
// --- file: lib/hidden.maxon
type Hidden
	export var first as ExitCode
end 'Hidden'

export function helper() returns ExitCode
	return 0
end 'helper'

// --- file: app/main.maxon
function total(g lib.Hidden) returns ExitCode
	return g.first
end 'total'

function main() returns ExitCode
	return lib.helper()
end 'main'
```
```maxoncstderr
error E3008: app/specs/namespace-qualified-resolution/error.hidden-type-written-qualified-in-a-parameter-is-refused-once.maxon:12:18: 'Hidden' is not exported from module lib: mark it 'export' to use it from module app
```

<!-- test: error.a-method-call-through-a-parameter-of-a-hidden-qualified-type-is-refused-once -->
The same holds for a method call and for a second read through the parameter: the refusal is the written
name's, and every use of the value it typed is that one refusal.
```maxon
// --- file: lib/hidden.maxon
type Hidden
	export var first as ExitCode

	export function get() returns ExitCode
		return self.first
	end 'get'
end 'Hidden'

export function helper() returns ExitCode
	return 0
end 'helper'

// --- file: app/main.maxon
function total(g lib.Hidden) returns ExitCode
	return g.first + g.get()
end 'total'

function main() returns ExitCode
	return lib.helper()
end 'main'
```
```maxoncstderr
error E3008: app/specs/namespace-qualified-resolution/error.a-method-call-through-a-parameter-of-a-hidden-qualified-type-is-refused-once.maxon:16:18: 'Hidden' is not exported from module lib: mark it 'export' to use it from module app
```

<!-- test: error.a-typealias-over-a-hidden-generic-type-is-refused-once -->
A typealias whose generic base is a type its file may not name is refused at the base. A parameter written
through the alias reads the alias's refused instance, so a field read through it is no second refusal.
```maxon
// --- file: lib/pair.maxon
type Pair uses A, B
	export var first as A
	export var second as B
end 'Pair'

export function helper() returns ExitCode
	return 0
end 'helper'

// --- file: app/main.maxon
typealias Good = lib.Pair with (ExitCode, ExitCode)

function total(g Good) returns ExitCode
	return g.first
end 'total'

function main() returns ExitCode
	return lib.helper()
end 'main'
```
```maxoncstderr
error E3008: app/specs/namespace-qualified-resolution/error.a-typealias-over-a-hidden-generic-type-is-refused-once.maxon:13:18: 'Pair' is not exported from module lib: mark it 'export' to use it from module app
```

<!-- test: error.a-hidden-qualified-type-as-a-static-call-head-is-refused-once -->
The head of a static call names its type, and the value the call returns is of the refused type: reading its
field is no second refusal.
```maxon
// --- file: lib/hidden.maxon
type Hidden
	export var first as ExitCode

	static function make() returns Self
		return Self{first: 1}
	end 'make'
end 'Hidden'

export function helper() returns ExitCode
	return 0
end 'helper'

// --- file: app/main.maxon
function main() returns ExitCode
	let k = lib.Hidden.make()
	return k.first
end 'main'
```
```maxoncstderr
error E3008: app/specs/namespace-qualified-resolution/error.a-hidden-qualified-type-as-a-static-call-head-is-refused-once.maxon:17:10: 'Hidden' is not exported from module lib: mark it 'export' to use it from module app
```

<!-- test: error.a-hidden-type-reached-without-being-written-is-refused-at-its-member -->
<!-- skip: language difference: a result may be a less visible type here (docs/DIFFERENCES.md: A result may be less visible than its function) -->
A file that never writes the hidden type's name has no refusal of it to rely on, so the first use of a value of
that type is the refusal.
```maxon
// --- file: lib/box.maxon
type Box uses T
	export var v as T

	static function make(v T) returns Self
		return Self{v: v}
	end 'make'
end 'Box'

export typealias StrBox = Box with String

export function made() returns StrBox
	return StrBox.make("boxed")
end 'made'

// --- file: app/main.maxon
function main() returns ExitCode
	let b = lib.made()
	print("{b.v}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3008: app/specs/namespace-qualified-resolution/error.a-hidden-type-reached-without-being-written-is-refused-at-its-member.maxon:20:12: type 'Box' is not exported
error E3167: lib/specs/namespace-qualified-resolution/error.a-hidden-type-reached-without-being-written-is-refused-at-its-member.maxon:11:18: exported typealias 'lib.StrBox' names unexported type 'Box' in its target
error E3167: lib/specs/namespace-qualified-resolution/error.a-hidden-type-reached-without-being-written-is-refused-at-its-member.maxon:13:17: exported function 'lib.made' names unexported type 'Box' in its return type
```

<!-- test: error.a-refused-member-of-a-hidden-type-leaves-its-later-uses-unreported -->
<!-- skip: language difference: a result may be a less visible type here (docs/DIFFERENCES.md: A result may be less visible than its function) -->
A file that reaches a hidden type without writing its name has its member read refused, and that refusal
stands. A top-level binding it loses is no fresh error where another file uses it.
```maxon
// --- file: lib/box.maxon
type Box uses T
	export var v as T

	static function make(v T) returns Self
		return Self{v: v}
	end 'make'
end 'Box'

export typealias StrBox = Box with String

export function made() returns StrBox
	return StrBox.make("boxed")
end 'made'

// --- file: app/first.maxon
export let n = lib.made().v

// --- file: app/main.maxon
function main() returns ExitCode
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3008: app/specs/namespace-qualified-resolution/error.a-refused-member-of-a-hidden-type-leaves-its-later-uses-unreported.maxon:18:27: type 'Box' is not exported
error E3167: lib/specs/namespace-qualified-resolution/error.a-refused-member-of-a-hidden-type-leaves-its-later-uses-unreported.maxon:11:18: exported typealias 'lib.StrBox' names unexported type 'Box' in its target
error E3167: lib/specs/namespace-qualified-resolution/error.a-refused-member-of-a-hidden-type-leaves-its-later-uses-unreported.maxon:13:17: exported function 'lib.made' names unexported type 'Box' in its return type
```

<!-- test: error.a-written-hidden-name-does-not-explain-another-hidden-type-reached-without-being-written -->
<!-- skip: language difference: a result may be a less visible type here (docs/DIFFERENCES.md: A result may be less visible than its function) -->
The file writes the hidden `Item` in a parameter and reaches the hidden `Box` through an exported function's
result. Only `Item` has a written refusal, so the member read of `Box` is refused as well.
```maxon
// --- file: lib/box.maxon
type Item
	export var first as ExitCode
end 'Item'

type Box uses T
	export var v as T

	static function make(v T) returns Self
		return Self{v: v}
	end 'make'
end 'Box'

export typealias StrBox = Box with String

export function made() returns StrBox
	return StrBox.make("boxed")
end 'made'

// --- file: app/main.maxon
function total(item lib.Item) returns ExitCode
	return 0
end 'total'

function main() returns ExitCode
	let b = lib.made()
	print("{b.v}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3008: app/specs/namespace-qualified-resolution/error.a-written-hidden-name-does-not-explain-another-hidden-type-reached-without-being-written.maxon:22:21: type 'lib.Item' is not exported
error E3008: app/specs/namespace-qualified-resolution/error.a-written-hidden-name-does-not-explain-another-hidden-type-reached-without-being-written.maxon:28:12: type 'Box' is not exported
error E3167: lib/specs/namespace-qualified-resolution/error.a-written-hidden-name-does-not-explain-another-hidden-type-reached-without-being-written.maxon:15:18: exported typealias 'lib.StrBox' names unexported type 'Box' in its target
error E3167: lib/specs/namespace-qualified-resolution/error.a-written-hidden-name-does-not-explain-another-hidden-type-reached-without-being-written.maxon:17:17: exported function 'lib.made' names unexported type 'Box' in its return type
```

<!-- test: error.a-written-hidden-name-explains-only-its-own-files-member-reads -->
<!-- skip: language difference: a result may be a less visible type here (docs/DIFFERENCES.md: A result may be less visible than its function) -->
`first.maxon` writes the hidden `Box`; `second.maxon` reaches it without writing it. The refusal of the name is
`first.maxon`'s, so the member read in `second.maxon` is refused on its own.
```maxon
// --- file: lib/box.maxon
type Box
	export var v as ExitCode

	static function make() returns Self
		return Self{v: 1}
	end 'make'
end 'Box'

export function made() returns Box
	return Box.make()
end 'made'

// --- file: app/first.maxon
function total(b lib.Box) returns ExitCode
	return 0
end 'total'

// --- file: app/second.maxon
function main() returns ExitCode
	let b = lib.made()
	print("{b.v}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3008: app/specs/namespace-qualified-resolution/error.a-written-hidden-name-explains-only-its-own-files-member-reads.maxon:16:18: type 'lib.Box' is not exported
error E3008: app/specs/namespace-qualified-resolution/error.a-written-hidden-name-explains-only-its-own-files-member-reads.maxon:23:12: type 'Box' is not exported
error E3167: lib/specs/namespace-qualified-resolution/error.a-written-hidden-name-explains-only-its-own-files-member-reads.maxon:11:17: exported function 'lib.made' names unexported type 'Box' in its return type
```

<!-- test: error.a-written-hidden-typealias-explains-the-member-reads-of-the-type-it-denotes -->
A parameter written through a typealias its file may not name is refused at that name. Reading a field of the
value is no second refusal, of the type the alias denotes.
```maxon
// --- file: lib/box.maxon
type Box uses T
	export var v as T
end 'Box'

typealias StrBox = Box with String

export function helper() returns ExitCode
	let unused = 0 as ExitCode
	return unused
end 'helper'

// --- file: app/main.maxon
function total(b lib.StrBox) returns ExitCode
	print("{b.v}\n")
	return 0
end 'total'

function main() returns ExitCode
	return lib.helper()
end 'main'
```
```maxoncstderr
error E3008: app/specs/namespace-qualified-resolution/error.a-written-hidden-typealias-explains-the-member-reads-of-the-type-it-denotes.maxon:15:18: 'StrBox' is not exported from module lib: mark it 'export' to use it from module app
```

<!-- test: error.same-directory-underlying-conflict-is-reported-once -->
Two files in ONE directory export a `Score` over different underlying primitives. The pair is one
mistake and earns exactly one diagnostic, E3061 at the second declaration — a directory-qualified
declaration is filed under its qualified spelling as well, and that second entry must not report the
duplicate a second time under a name no file contains.
```maxon
// --- file: api/a.maxon
export typealias Score = int(0 to 100)

// --- file: api/b.maxon
export typealias Score = float(0.0 to 1.0)

// --- file: app/main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3061: api/specs/namespace-qualified-resolution/error.same-directory-underlying-conflict-is-reported-once.maxon:6:18: Duplicate typealias 'Score'
```


<!-- test: contested-free-function-pair-routes-each-qualifier-to-its-own -->
The FUNCTION half of directory-as-module, and the case a bare-name registry cannot express: two
directories each `export function pick`, and BOTH are callable through their own qualifier.

The two answers are deliberately distinct and combined positionally (`a * 10 + b`), so neither
direction of aliasing can pass by coincidence: correct is 35; both calls reaching `alpha`'s gives
33, both reaching `beta`'s gives 55. That is exactly the wrong answer a compiler produces if it
accepts the two declarations at decl time — which the language requires — but leaves them sharing
one bare registration name, so a qualifier is a route rather than a name.
```maxon
// --- file: alpha/a.maxon
export typealias Integer = int(0 to 125)

export function pick() returns Integer
	return 3
end 'pick'

// --- file: beta/b.maxon
export function pick() returns alpha.Integer
	return 5
end 'pick'

// --- file: app/main.maxon
function main() returns ExitCode
	return try (alpha.pick() * 10 + beta.pick()) as ExitCode otherwise panic("alpha.pick() * 10 + beta.pick() is not an exit code")
end 'main'
```
```exitcode
35
```


<!-- test: contested-free-function-bare-call-means-its-own-directory -->
"Local namespace wins": once a name is contested, a file that declares one of the competitors goes
on calling it UNQUALIFIED and means its own. Without this tier a directory would be forced to
qualify its own declarations the moment an unrelated directory happened to pick the same name — and
the diagnostic it would get instead is E3095, an ambiguity that is not one.

Same 3/5/35 discrimination as the case above, reached through a bare call in each declaring file.
```maxon
// --- file: alpha/a.maxon
public typealias Integer = int(0 to 125)

public function pick() returns Integer
	return 3
end 'pick'

export function localCaller() returns Integer
	return pick()
end 'localCaller'

// --- file: beta/b.maxon
public function pick() returns alpha.Integer
	return 5
end 'pick'

export function localCaller() returns alpha.Integer
	return pick()
end 'localCaller'

// --- file: app/main.maxon
function main() returns ExitCode
	return try (alpha.localCaller() * 10 + beta.localCaller()) as ExitCode otherwise panic("the value is not an exit code")
end 'main'
```
```exitcode
35
```


<!-- test: error.free-function-pair-in-one-directory-still-collides -->
The boundary of the relaxation above, from the inside: two files in ONE directory share one
namespace, so their `pick` declarations are one name declared twice and stay a hard duplicate. The
reader qualifies with `dir.` and there is still only one thing that could mean.

⚠ **THE REFUSAL IS E3006**, the duplicate-definition diagnostic of a free function declared twice in one
directory.
```maxon
// --- file: dir/a.maxon
export typealias Integer = int(0 to 125)

export function pick() returns Integer
	return 3
end 'pick'

// --- file: dir/b.maxon
export function pick() returns Integer
	return 5
end 'pick'

// --- file: app/main.maxon
function main() returns ExitCode
	return dir.pick()
end 'main'
```
```maxoncstderr
error E3006: dir/specs/namespace-qualified-resolution/error.free-function-pair-in-one-directory-still-collides.maxon:10:17: duplicate definition of 'pick' — already declared as `function pick`
```


<!-- test: error.free-function-pair-in-one-directory-beside-another-directorys-declaration-still-collides -->
The same pair when a second directory declares `pick` too. `alpha/`'s two files still declare one name twice, so
the refusal is the plain duplicate at the later declaration; a collision with a method's mangled name is not what
it says, because no method is involved.
```maxon
// --- file: alpha/a.maxon
export function pick() returns ExitCode
	return 1
end 'pick'

// --- file: alpha/b.maxon
export function pick() returns ExitCode
	return 2
end 'pick'

// --- file: alpha/use.maxon
export function readA() returns ExitCode
	return pick()
end 'readA'

// --- file: beta/b.maxon
export function pick() returns ExitCode
	return 3
end 'pick'

// --- file: beta/use.maxon
export function readB() returns ExitCode
	return pick()
end 'readB'

// --- file: app/main.maxon
function main() returns ExitCode
	return alpha.readA() + beta.readB() + alpha.pick()
end 'main'
```
```maxoncstderr
error E3006: alpha/<fragment>:8:17: duplicate definition of 'pick' — already declared as `function pick`
```


<!-- test: error.flat-root-level-free-function-pair-still-collides -->
The same boundary from the other side, and the one every other cross-file collision case in
this suite stands on: ROOT is a directory — the global namespace — so two root-level files declaring
`pick` share a namespace and collide. A relaxation that keyed the contest
on "different FILE" rather than "different DIRECTORY" would un-collide the whole of
`type-name-collision.md` and `stdlib-user-shadows.md`, whose fixtures are all flat and root-level.

⚠ The refusal is E3006 for the case above's reason: two declarations of one free-function name
collide whichever directory they sit in.
```maxon
// --- file: a.maxon
export typealias Integer = int(0 to 125)

export function pick() returns Integer
	return 3
end 'pick'

// --- file: b.maxon
export function pick() returns Integer
	return 5
end 'pick'

// --- file: main.maxon
function main() returns ExitCode
	return pick()
end 'main'
```
```maxoncstderr
error E3006: specs/namespace-qualified-resolution/error.flat-root-level-free-function-pair-still-collides.maxon:10:17: duplicate definition of 'pick' — already declared as `function pick`
```


<!-- test: error.two-main-declarations-in-different-directories-still-collide -->
`main` is the ONE free function never qualified by its directory: the entry point is one name for the
whole program. Qualifying it would turn a
hard duplicate into two silently-accepted entry points, neither of which the entry-point check would
find under the name it looks for.
```maxon
// --- file: alpha/m.maxon
function main() returns ExitCode
	return 1
end 'main'

// --- file: beta/m.maxon
function main() returns ExitCode
	return 2
end 'main'
```
```maxoncstderr
error E3006: beta/specs/namespace-qualified-resolution/error.two-main-declarations-in-different-directories-still-collide.maxon:8:10: duplicate definition of 'main' — already declared as `function main`
```


<!-- test: same-directory-alias-pair-is-not-offered-as-its-own-disambiguation -->
Two files in ONE directory export `Score` over two RANGES of one primitive. Both would be spelled
`api.Score`, so no qualification could tell them apart: the pair is a duplicate whatever the ranges, E3061
at the second declaration, with no reader needed to provoke it.
```maxon
// --- file: api/a.maxon
export typealias Score = int(0 to 100)

// --- file: api/b.maxon
export typealias Score = int(0 to 200)

// --- file: app/main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3061: api/<fragment>:6:18: Duplicate typealias 'Score'
```


<!-- test: contested-free-function-defaults-follow-the-declaration -->
**A CONTESTED FUNCTION'S SYNTHESIZED DEFAULT HELPERS ARE RENAMED WITH IT.** A default value is
compiled as a nullary helper function whose name `Project.paramDefaultHelperName` mints from the
DECLARING function's name, and that mint's uniqueness cannot rest on
*"`funcName` is unique whole-program (a second declaration of one name is E3006)"*. Two
directories may each declare `pick`, and the sweep (which runs before any contest is known) mints
`__paramDefault#pick#0` for BOTH.

Left under that name, the pair would be refused as a duplicate definition of
`__paramDefault#pick#0` — a symbol absent from the source, against a program this file's own rule
accepts. The helper's name has to follow the DECLARATION's identity, which the fold has just decided.

3/5/35 again, so an aliased pair cannot pass by coincidence: both defaults reaching alpha's gives
33, both reaching beta's gives 55.
```maxon
// --- file: alpha/a.maxon
export typealias Integer = int(0 to 125)

export function pick(n Integer = 3) returns Integer
	return n
end 'pick'

// --- file: beta/b.maxon
export function pick(n alpha.Integer = 5) returns alpha.Integer
	return n
end 'pick'

// --- file: app/main.maxon
function main() returns ExitCode
	return try (alpha.pick() * 10 + beta.pick()) as ExitCode otherwise panic("alpha.pick() * 10 + beta.pick() is not an exit code")
end 'main'
```
```exitcode
35
```


<!-- test: contested-free-function-nested-directory-qualifier -->
<!-- skip: language difference: modules are Go's, so an unmarked declaration is its module's alone and an export reaches the tree of its module's parent, where maxon's unmarked declaration reaches its directory's subtree and its export the whole project (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
**A CONTESTED FREE FUNCTION IN A NESTED DIRECTORY, CALLED THROUGH ITS MULTI-SEGMENT QUALIFIER.**
The `declaresCallee` veto in `resolvesAsNamespaceQualifiedFunction` means "a `type lib.inner` already
wears this key, so the TYPE reading wins" — but a contested free function is registered under its own
directory-qualified spelling, so `declaresCallee("lib.inner.pick")` is true OF THE FREE FUNCTION
ITSELF, and the veto must not fire against the one name the call can reach.

The one-dot spelling cannot show this, because `parseQualifiedCall`'s static arm builds the same
string and finds the same declaration, so the two-dot shape is the one pinned.
```maxon
// --- file: lib/inner/x.maxon
export typealias Integer = int(0 to 125)

export function pick() returns Integer
	return 3
end 'pick'

// --- file: beta/y.maxon
export function pick() returns Integer
	return 5
end 'pick'

// --- file: app/main.maxon
function main() returns ExitCode
	return (lib.inner.pick() * 10 + beta.pick()) as ExitCode
end 'main'
```
```exitcode
35
```


<!-- test: contested-free-function-three-directories -->
The contest's first arm handles TWO declarations; this is the third. The first pair is what
mints the contest and re-files the INCUMBENT's already-folded entries; a third directory finds the
name already contested and has nothing left to move, so it takes a different arm of
`noteFreeFunctionDeclaration` entirely. Positional digits (100/10/1) so no pair of aliased calls
produces the right total.
```maxon
// --- file: alpha/f.maxon
export typealias Integer = int(0 to 125)

export function pick() returns Integer
	return 1
end 'pick'

// --- file: beta/f.maxon
export function pick() returns alpha.Integer
	return 2
end 'pick'

// --- file: gamma/f.maxon
export function pick() returns alpha.Integer
	return 4
end 'pick'

// --- file: app/main.maxon
function main() returns ExitCode
	return try (alpha.pick() * 100 + beta.pick() * 10 + gamma.pick()) as ExitCode otherwise panic("the value is not an exit code")
end 'main'
```
```exitcode
124
```


<!-- test: contested-free-function-root-declaration-keeps-the-bare-name -->
A ROOT declaration contests the name but contributes NO qualified spelling, because it has none —
the root IS the unqualified namespace. Its entries keep the bare key, so a bare call from anywhere
finds it while the subdirectory's is reached through `beta.`. This is the arm
`freeFunctionRegistrationName` and `addContestedSpelling` both return early from, and the only case
in which a contested name still answers to bare bytes.
```maxon
// --- file: r.maxon
public typealias Integer = int(0 to 125)

public function pick() returns Integer
	return 3
end 'pick'

// --- file: beta/b.maxon
export function pick() returns export.Integer
	return 5
end 'pick'

// --- file: app/main.maxon
function main() returns ExitCode
	return try (export.pick() * 10 + beta.pick()) as ExitCode otherwise panic("export.pick() * 10 + beta.pick() is not an exit code")
end 'main'
```
```exitcode
35
```


<!-- test: contested-free-function-void-call-statement -->
A contested pair called as VOID STATEMENTS through their qualifiers — the statement-position door
(`namespaceQualifiedCallStmt`), which admits ONE dot where expression position starts at two. It
reaches `parseNamespaceQualifiedCall` directly rather than through the static-call arm, so it is the
one door a `Type.method` fallthrough does not cover.
```maxon
// --- file: alpha/a.maxon
export function shout()
	print("A")
end 'shout'

// --- file: beta/b.maxon
export function shout()
	print("B")
end 'shout'

// --- file: app/main.maxon
function main() returns ExitCode
	alpha.shout()
	beta.shout()
	return 0
end 'main'
```
```stdout
AB
```


<!-- test: contested-bare-call-with-exactly-one-visible-candidate-resolves -->
**A DECLARATION THE CALLER CANNOT SEE NEVER COUNTS TOWARD A CONTEST.** `helper` is declared in two
directories; from `app/`, alpha's is unmarked and out of reach, so beta's exported one is the
only candidate and the bare call resolves to it. Ambiguity is a question about what a file could
MEAN, and a file cannot mean a name it may not write — otherwise an unmarked helper added inside
`alpha/` would break a call in `app/` that can only ever reach `beta/`.

alpha's helper answers 3 and beta's 7, so the exit code says which one was reached.
```maxon
// --- file: alpha/a.maxon
function helper() returns alpha.Integer
	return 3
end 'helper'

// --- file: alpha/use.maxon
export typealias Integer = int(0 to 125)

export function useAlpha() returns Integer
	return helper()
end 'useAlpha'

// --- file: beta/b.maxon
export function helper() returns alpha.Integer
	return 7
end 'helper'

// --- file: app/main.maxon
function main() returns ExitCode
	return try (alpha.useAlpha() * 10 + beta.helper()) as ExitCode otherwise panic("alpha.useAlpha() * 10 + beta.helper() is not an exit code")
end 'main'
```
```exitcode
37
```

<!-- test: contested-bare-call-inside-a-borrow-parses-on-a-worker -->
The same one-visible resolution, reached from a body that holds a borrow: `for cell in cells` borrows the
array, and `helper(cell.s)` hands the callee a field of the borrowed element, so the parse records the call
as a possible write under the name the call binds. That name is beta's qualified spelling, which the whole-
program index files; the parse's own record must be a copy of it, because the file's parse crosses back from
a front-end worker that keeps its index. alpha's helper answers 3 and beta's the length of `hello`.
```maxon
// --- file: alpha/a.maxon
function helper(s String) returns alpha.Integer
	return try (s.byteLength() + 2) as alpha.Integer otherwise panic("out of range")
end 'helper'

// --- file: alpha/use.maxon
export typealias Integer = int(0 to 125)

export function useAlpha() returns Integer
	return helper("a")
end 'useAlpha'

// --- file: beta/b.maxon
export function helper(s String) returns alpha.Integer
	return try s.byteLength() as alpha.Integer otherwise panic("out of range")
end 'helper'

// --- file: app/main.maxon
typealias Count = int(0 to 125)

type Cell
	export let s as String

	static function create(s String) returns Cell
		return Self{s: s.clone()}
	end 'create'
end 'Cell'

typealias Cells = Array with Cell

function total(cells Cells) returns Count
	var sum = 0 as Count
	for cell in cells 'each'
		sum = beta.helper(cell.s) as Count
	end 'each'
	return sum
end 'total'

function main() returns ExitCode
	var cells = Cells.create(0)
	cells.push(Cell.create("hello"))
	return (alpha.useAlpha() as Count + total(cells)) as ExitCode
end 'main'
```
```exitcode
8
```


<!-- test: contested-bare-call-resolves-past-a-file-private-competitor-declared-first -->
An unmarked competitor in another directory, folded BEFORE the exported declaration. The two
declarations disagree about the return type (`bool` against an integer), so a call that bound the
unmarked one would be refused at the cast rather than merely answer differently; `true 8` is only
reachable with each call reaching its own declaration.
```maxon
// --- file: alpha/a.maxon
function helper(raw beta.Integer) returns bool
	return raw > 3
end 'helper'

export function useAlpha() returns bool
	return helper(9)
end 'useAlpha'

// --- file: beta/b.maxon
export typealias Integer = int(0 to 125)

export function helper(raw Integer) returns Integer
	return try raw + 7 otherwise panic("out of range")
end 'helper'

// --- file: app/main.maxon
function main() returns ExitCode
	let flag = alpha.useAlpha()
	let n = beta.helper(1)
	print("{flag} {n}\n")
	return n as ExitCode
end 'main'
```
```exitcode
8
```
```stdout
true 8
```


<!-- test: contested-bare-call-resolves-past-a-file-private-competitor-declared-second -->
The same pair with the exported declaration folded FIRST, so neither order of the two can decide the
answer.
```maxon
// --- file: alpha/b.maxon
export typealias Integer = int(0 to 125)

export function helper(raw Integer) returns Integer
	return try raw + 7 otherwise panic("out of range")
end 'helper'

// --- file: zeta/a.maxon
function helper(raw alpha.Integer) returns bool
	return raw > 3
end 'helper'

export function useZeta() returns bool
	return helper(9)
end 'useZeta'

// --- file: app/main.maxon
function main() returns ExitCode
	let flag = zeta.useZeta()
	let n = alpha.helper(1)
	print("{flag} {n}\n")
	return n as ExitCode
end 'main'
```
```exitcode
8
```
```stdout
true 8
```


<!-- test: contested-bare-call-resolves-past-a-file-private-competitor-of-the-same-signature -->
The same pair with identical signatures: `b/`'s exported `larger` returns the smaller argument, so `a 7 main 2` is only reachable with each call reaching its own declaration.
```maxon
// --- file: a/a.maxon
function larger(a b.Tally, b b.Tally) returns b.Tally
	if a > b 'first'
		return a
	end 'first'
	return b
end 'larger'

export function runA()
	print("a {larger(3, b: 7)}\n")
end 'runA'

// --- file: b/b.maxon
export typealias Tally = int(0 to 100)

export function larger(a Tally, b Tally) returns Tally
	if a > b 'first'
		return b
	end 'first'
	return a
end 'larger'

// --- file: main.maxon
function main() returns ExitCode
	a.runA()
	print("main {b.larger(10, b: 2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a 7
main 2
```


<!-- test: contested-bare-call-resolves-to-the-roots-unmarked-declaration -->
<!-- skip: language difference: modules are Go's, so an unmarked declaration is its module's alone and an export reaches the tree of its module's parent, where maxon's unmarked declaration reaches its directory's subtree and its export the whole project (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
A ROOT declaration keeps the bare key, and an unmarked one is visible from every directory, so from `app/`
the bare call means the root's `helper` and not beta's `public` one.
```maxon
// --- file: r.maxon
public typealias Integer = int(0 to 125)

function helper() returns Integer
	return 3
end 'helper'

public function useRoot() returns Integer
	return helper()
end 'useRoot'

// --- file: beta/b.maxon
public function helper() returns Integer
	return 7
end 'helper'

// --- file: app/main.maxon
function main() returns ExitCode
	return (useRoot() * 10 + helper()) as ExitCode
end 'main'
```
```exitcode
33
```


<!-- test: a-let-initializer-call-resolves-past-an-invisible-competitor -->
A `let`'s initializer resolves its bare call the way a body does: gamma's `make` is unmarked, so it is
no candidate in `app/`, and beta's exported declaration is the one meant.
```maxon
// --- file: gamma/r.maxon
public typealias Integer = int(0 to 125)

public type Box
	export var n as Integer

	export static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function make(n Integer) returns Box
	return Box.create(try n + 2 otherwise panic("out of range"))
end 'make'

public function useRoot() returns Integer
	return make(1).n
end 'useRoot'

// --- file: beta/b.maxon
export function make(n gamma.Integer) returns gamma.Box
	return gamma.Box.create(n)
end 'make'

// --- file: app/main.maxon
function main() returns ExitCode
	let G = beta.make(7)
	return try (gamma.useRoot() * 10 + G.n) as ExitCode otherwise panic("gamma.useRoot() * 10 + G.n is not an exit code")
end 'main'
```
```exitcode
37
```


<!-- test: a-let-initializer-call-resolves-to-its-one-visible-contested-declaration -->
Two sibling directories declare `make`; `alpha`'s is unmarked, so `beta`'s is the one visible from
`app/`, and a `let`'s initializer means it as a body call would. Returns 37.
```maxon
// --- file: r.maxon
public typealias Integer = int(0 to 125)

public type Box
	export var n as Integer

	export static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

// --- file: alpha/a.maxon
function make(n export.Integer) returns export.Box
	return export.Box.create(try n + 2 otherwise panic("out of range"))
end 'make'

export function useAlpha() returns export.Integer
	return make(1).n
end 'useAlpha'

// --- file: beta/b.maxon
export function make(n export.Integer) returns export.Box
	return export.Box.create(n)
end 'make'

// --- file: app/main.maxon
function main() returns ExitCode
	let G = beta.make(7)
	return try (alpha.useAlpha() * 10 + G.n) as ExitCode otherwise panic("alpha.useAlpha() * 10 + G.n is not an exit code")
end 'main'
```
```exitcode
37
```


<!-- test: a-let-initializer-call-named-by-its-directory-resolves -->
A `let`'s initializer may name the callee by its directory, as a body call may. Returns 7.
```maxon
// --- file: r.maxon
public typealias Integer = int(0 to 125)

public type Box
	export var n as Integer

	export static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

// --- file: alpha/a.maxon
export function make(n export.Integer) returns export.Box
	return export.Box.create(try n + 2 otherwise panic("out of range"))
end 'make'

// --- file: beta/b.maxon
export function make(n export.Integer) returns export.Box
	return export.Box.create(n)
end 'make'

// --- file: app/main.maxon
function main() returns ExitCode
	let G = beta.make(7)
	return try (alpha.make(1).n * 10 + G.n) as ExitCode otherwise panic("alpha.make(1).n * 10 + G.n is not an exit code")
end 'main'
```
```exitcode
37
```

<!-- test: error.an-ambiguous-let-initializer-call-is-ambiguous -->
<!-- skip: language difference: another module's names are always qualified by its path, so a bare name never finds two (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
Two sibling directories export `make` and the `let` initializer names neither, so it is ambiguous as a body call
would be.
```maxon
// --- file: r.maxon
public typealias Integer = int(0 to 125)

public type Box
	export var n as Integer

	export static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

// --- file: alpha/a.maxon
export function make(n Integer) returns Box
	return Box.create(n + 2)
end 'make'

// --- file: beta/b.maxon
export function make(n Integer) returns Box
	return Box.create(n)
end 'make'

// --- file: app/main.maxon
function main() returns ExitCode
	let G = make(7)
	return G.n as ExitCode
end 'main'
```
```maxoncstderr
error E3095: app/<fragment>:25:10: Ambiguous bare-name call to 'make': more than one visible declaration matches it. Qualify it as one of: alpha.make, beta.make
```

<!-- test: error.an-undeclared-let-initializer-call-is-refused-as-a-body-call-is -->
A `let` initializer calling a function nobody declares is refused as a body call naming it is.
```maxon
public typealias Integer = int(0 to 125)

function main() returns ExitCode
	let G = nothere(7)
	return G as ExitCode
end 'main'
```
```maxoncstderr
error E3004: <fragment>:5:10: call to undefined function 'nothere'
```


<!-- test: error.a-let-initializer-call-to-a-name-only-invisible-declarations-carry -->
`gamma`'s and `alpha`'s `make` are both unmarked, so `app/` can name neither; the `let` initializer is
refused as a body call naming it is.
```maxon
// --- file: gamma/r.maxon
public typealias Integer = int(0 to 125)

function make(n Integer) returns Integer
	return try n + 1 otherwise panic("out of range")
end 'make'

public function useRoot() returns Integer
	return make(1)
end 'useRoot'

// --- file: alpha/a.maxon
function make(n gamma.Integer) returns gamma.Integer
	return try n + 2 otherwise panic("out of range")
end 'make'

export function useAlpha() returns gamma.Integer
	return make(1)
end 'useAlpha'

// --- file: app/main.maxon
function main() returns ExitCode
	let G = make(7)
	return (gamma.useRoot() + alpha.useAlpha() + G) as ExitCode
end 'main'
```
```maxoncstderr
error E3004: app/specs/namespace-qualified-resolution/error.a-let-initializer-call-to-a-name-only-invisible-declarations-carry.maxon:24:10: call to undefined function 'make': a declaration of another module is named with its module, as 'alpha.make' or 'gamma.make'
```


<!-- test: contested-bare-call-resolves-to-the-same-directory-declaration-of-another-file -->
The caller's OWN directory declares the name, in another file and unmarked. An unmarked declaration is
visible to every file of its directory, so the local tier answers and beta's `public` one is not reached.
```maxon
// --- file: app/other.maxon
public typealias Integer = int(0 to 125)

function helper() returns Integer
	return 3
end 'helper'

function useOther() returns Integer
	return helper()
end 'useOther'

// --- file: beta/b.maxon
public function helper() returns app.Integer
	return 7
end 'helper'

// --- file: app/main.maxon
function main() returns ExitCode
	return try (useOther() * 10 + helper()) as ExitCode otherwise panic("useOther() * 10 + helper() is not an exit code")
end 'main'
```
```exitcode
33
```


<!-- test: contested-bare-function-value-resolves-past-an-invisible-competitor -->
A bare name READ as a function value answers the same question a bare call does: the one declaration
the file may name, here beta's, whose return type the value's calls carry.
```maxon
// --- file: alpha/a.maxon
function helper(raw beta.Integer) returns bool
	return raw > 3
end 'helper'

export function useAlpha() returns bool
	return helper(9)
end 'useAlpha'

// --- file: beta/b.maxon
export typealias Integer = int(0 to 125)

export function helper(raw Integer) returns Integer
	return try raw + 7 otherwise panic("out of range")
end 'helper'

// --- file: app/main.maxon
function main() returns ExitCode
	let flag = alpha.useAlpha()
	let f = beta.helper
	let n = f(1)
	print("{flag} {n}\n")
	return n as ExitCode
end 'main'
```
```exitcode
8
```
```stdout
true 8
```


<!-- test: error.contested-bare-function-value-with-two-visible-candidates -->
<!-- skip: language difference: another module's names are always qualified by its path, so a bare name never finds two (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
A function value is refused for the ambiguity a call is refused for, rather than bound to either
declaration.
```maxon
// --- file: alpha/a.maxon
export typealias Integer = int(0 to 125)

export function helper(raw Integer) returns Integer
	return raw + 3
end 'helper'

// --- file: beta/b.maxon
export function helper(raw Integer) returns Integer
	return raw + 7
end 'helper'

// --- file: app/main.maxon
function main() returns ExitCode
	let f = helper
	return f(1) as ExitCode
end 'main'
```
```maxoncstderr
error E3095: app/<fragment>:16:10: Ambiguous bare function name 'helper' used as a value: more than one visible declaration matches it. Qualify it as one of: alpha.helper, beta.helper
```


<!-- test: contested-function-value-named-by-its-directory -->
The remedy E3095 names is writable at the value door: a directory-qualified name read as a value binds the
declaration that directory holds, exactly as a qualified call does.
```maxon
// --- file: alpha/a.maxon
export typealias Integer = int(0 to 125)

export function helper(raw Integer) returns Integer
	return try raw + 3 otherwise panic("out of range")
end 'helper'

// --- file: beta/b.maxon
export function helper(raw alpha.Integer) returns alpha.Integer
	return try raw + 7 otherwise panic("out of range")
end 'helper'

// --- file: app/main.maxon
function main() returns ExitCode
	let f = beta.helper
	let g = alpha.helper
	return try (f(1) * 10 + g(1)) as ExitCode otherwise panic("f(1) * 10 + g(1) is not an exit code")
end 'main'
```
```exitcode
84
```


<!-- test: function-value-named-by-its-directory -->
An uncontested name qualified by its directory is a route to the one declaration, as a value as well as a call.
```maxon
// --- file: lib/util.maxon
export typealias Integer = int(0 to 125)

export function triple(raw Integer) returns Integer
	return try raw * 3 otherwise panic("out of range")
end 'triple'

// --- file: app/main.maxon
function main() returns ExitCode
	let f = lib.triple
	return f(4) as ExitCode
end 'main'
```
```exitcode
12
```


<!-- test: error.a-directory-qualified-function-value-is-refused-by-the-name-it-was-written-as -->
A refusal at the value door quotes the name the author wrote, not the declaration it resolved to.
```maxon
// --- file: alpha/a.maxon
export typealias Integer = int(0 to 125)

export function risky(raw Integer) returns Integer
	return raw
end 'risky'

// --- file: beta/b.maxon
export enum Oops implements Error
	bad
end 'Oops'

export function risky(raw alpha.Integer) returns alpha.Integer throws Oops
	if raw > 100 'tooBig'
		throw Oops.bad
	end 'tooBig'
	return raw
end 'risky'

// --- file: app/main.maxon
function main() returns ExitCode
	let f = beta.risky
	return f(1) as ExitCode
end 'main'
```
```maxoncstderr
error E3101: app/specs/namespace-qualified-resolution/error.a-directory-qualified-function-value-is-refused-by-the-name-it-was-written-as.maxon:23:10: Cannot use throwing function 'risky' as a value: it throws 'Oops', and a function type cannot express 'throws'. Wrap the call in a non-throwing function that handles the error with 'try'.
```


<!-- test: two-subdirectory-candidates-are-no-ambiguity-beside-the-roots-unmarked-declaration -->
<!-- skip: language difference: modules are Go's, so an unmarked declaration is its module's alone and an export reaches the tree of its module's parent, where maxon's unmarked declaration reaches its directory's subtree and its export the whole project (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
An unmarked ROOT declaration keeps the bare key and is visible from `app/`, so the call means it: the two
subdirectory declarations visible beside it do not make the call ambiguous.
```maxon
// --- file: r.maxon
public typealias Integer = int(0 to 125)

function pick() returns Integer
	return 1
end 'pick'

public function useRoot() returns Integer
	return pick()
end 'useRoot'

// --- file: alpha/f.maxon
public function pick() returns Integer
	return 2
end 'pick'

// --- file: zulu/f.maxon
public function pick() returns Integer
	return 4
end 'pick'

// --- file: app/main.maxon
function main() returns ExitCode
	return (pick() + useRoot()) as ExitCode
end 'main'
```
```exitcode
2
```


<!-- test: error.two-visible-candidates-are-ambiguous-under-try -->
<!-- skip: language difference: another module's names are always qualified by its path, so a bare name never finds two (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
A `try` over the contested bare call gets the same ambiguity. Both candidates throw, so no claim about
whether "the" function throws can be made before the call is resolved.
```maxon
// --- file: r.maxon
public enum Oops implements Error
	bad
end 'Oops'

public typealias Integer = int(0 to 125)

// --- file: alpha/f.maxon
export function pick() returns Integer throws Oops
	throw Oops.bad
end 'pick'

// --- file: zulu/f.maxon
export function pick() returns Integer throws Oops
	return try int.fromString("4") otherwise throw Oops.bad
end 'pick'

// --- file: app/main.maxon
function main() returns ExitCode
	let v = try pick() otherwise 9
	return v as ExitCode
end 'main'
```
```maxoncstderr
error E3095: app/<fragment>:21:14: Ambiguous bare-name call to 'pick': more than one visible declaration matches it. Qualify it as one of: alpha.pick, zulu.pick
```


<!-- test: error.two-visible-candidates-with-different-results-are-ambiguous -->
<!-- skip: language difference: another module's names are always qualified by its path, so a bare name never finds two (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
The candidates disagree about the result, so the call's result is not typed from either of them ahead of
the ambiguity.
```maxon
// --- file: r.maxon
public enum Oops implements Error
	bad
end 'Oops'

public typealias Integer = int(0 to 125)

// --- file: alpha/f.maxon
export function pick() returns Integer
	return 3
end 'pick'

// --- file: zulu/f.maxon
export function pick() returns String
	return "abcd"
end 'pick'

// --- file: app/main.maxon
function main() returns ExitCode
	let v = pick()
	return v.byteLength() as ExitCode
end 'main'
```
```maxoncstderr
error E3095: app/<fragment>:21:10: Ambiguous bare-name call to 'pick': more than one visible declaration matches it. Qualify it as one of: alpha.pick, zulu.pick
```


<!-- test: error.two-visible-candidates-are-ambiguous-under-if-try -->
<!-- skip: language difference: another module's names are always qualified by its path, so a bare name never finds two (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
An `if let … = try` over the contested bare call gets the ambiguity.
```maxon
// --- file: r.maxon
public enum Oops implements Error
	bad
end 'Oops'

public typealias Integer = int(0 to 125)

// --- file: alpha/f.maxon
export function pick() returns Integer throws Oops
	throw Oops.bad
end 'pick'

// --- file: zulu/f.maxon
export function pick() returns Integer throws Oops
	return try int.fromString("4") otherwise throw Oops.bad
end 'pick'

// --- file: app/main.maxon
function main() returns ExitCode
	if let v = try pick() 'ok'
		return v as ExitCode
	end 'ok'
	return 9
end 'main'
```
```maxoncstderr
error E3095: app/<fragment>:21:17: Ambiguous bare-name call to 'pick': more than one visible declaration matches it. Qualify it as one of: alpha.pick, zulu.pick
```


<!-- test: error.two-visible-candidates-are-ambiguous-when-spawned-and-awaited-under-try -->
<!-- skip: language difference: another module's names are always qualified by its path, so a bare name never finds two (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
A spawn of the contested bare call gets the ambiguity, not a claim about whether its promise throws.
```maxon
// --- file: r.maxon
public enum Oops implements Error
	bad
end 'Oops'

public typealias Integer = int(0 to 125)

// --- file: alpha/f.maxon
export function pick() returns Integer throws Oops
	throw Oops.bad
end 'pick'

// --- file: zulu/f.maxon
export function pick() returns Integer throws Oops
	return try int.fromString("4") otherwise throw Oops.bad
end 'pick'

// --- file: app/main.maxon
function main() returns ExitCode
	let p = async pick()
	let v = try await p otherwise 9
	return v as ExitCode
end 'main'
```
```maxoncstderr
error E3095: app/<fragment>:21:16: Ambiguous bare-name call to 'pick': more than one visible declaration matches it. Qualify it as one of: alpha.pick, zulu.pick
```


<!-- test: error.two-visible-candidates-are-ambiguous-when-spawned-inside-try-await -->
<!-- skip: language difference: another module's names are always qualified by its path, so a bare name never finds two (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
The same spawn written inside the `try await` gets the ambiguity.
```maxon
// --- file: r.maxon
public enum Oops implements Error
	bad
end 'Oops'

public typealias Integer = int(0 to 125)

// --- file: alpha/f.maxon
export function pick() returns Integer throws Oops
	throw Oops.bad
end 'pick'

// --- file: zulu/f.maxon
export function pick() returns Integer throws Oops
	return try int.fromString("4") otherwise throw Oops.bad
end 'pick'

// --- file: app/main.maxon
function main() returns ExitCode
	let v = try await async pick() otherwise 9
	return v as ExitCode
end 'main'
```
```maxoncstderr
error E3095: app/<fragment>:21:26: Ambiguous bare-name call to 'pick': more than one visible declaration matches it. Qualify it as one of: alpha.pick, zulu.pick
```


<!-- test: error.two-visible-candidates-are-ambiguous-when-a-spawn-is-stored -->
<!-- skip: language difference: another module's names are always qualified by its path, so a bare name never finds two (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
Storing the spawn's promise gets the ambiguity, not a mismatch with the storage's throws clause.
```maxon
// --- file: r.maxon
public enum Oops implements Error
	bad
end 'Oops'

public typealias Integer = int(0 to 125)

// --- file: alpha/f.maxon
export function pick() returns Integer throws Oops
	throw Oops.bad
end 'pick'

// --- file: zulu/f.maxon
export function pick() returns Integer throws Oops
	return try int.fromString("4") otherwise throw Oops.bad
end 'pick'

// --- file: app/main.maxon
function main() returns ExitCode
	var ps = IntPromises.create(0)
	ps.push(async pick())
	let p = try ps.pop() otherwise return 8
	let v = try await p otherwise 9
	return v as ExitCode
end 'main'

typealias IntPromise = Promise with (Integer, Oops)

typealias IntPromises = Array with IntPromise
```
```maxoncstderr
error E3095: app/<fragment>:22:16: Ambiguous bare-name call to 'pick': more than one visible declaration matches it. Qualify it as one of: alpha.pick, zulu.pick
```


<!-- test: contested-free-function-root-declaration-does-not-inherit-a-subdirectory-candidates-facts -->
The root declaration keeps the bare name, and what is true of another directory's `pick` — here that it
never returns — is not true of it: the call returns and the statement after it runs.
```maxon
// --- file: alpha/f.maxon
public function pick()
	panic("alpha never returns")
end 'pick'

// --- file: beta/f.maxon
public function pick()
	print("beta pick\n")
end 'pick'

// --- file: main.maxon
function pick()
	print("root pick\n")
end 'pick'

function main() returns ExitCode
	pick()
	print("after\n")
	return 0
end 'main'
```
```stdout
root pick
after
```
```exitcode
0
```


<!-- test: contested-free-function-root-declaration-does-not-inherit-always-throwing -->
The same holds for "always throws": the root `pick` returns normally, so a propagating `try pick()` is
followed by the next statement.
```maxon
// --- file: alpha/f.maxon
public function pick() throws export.Oops
	throw export.Oops.bad
end 'pick'

// --- file: beta/f.maxon
public function pick()
	print("beta pick\n")
end 'pick'

// --- file: main.maxon
public enum Oops implements Error
	bad
end 'Oops'

function pick() throws Oops
	if File.exists(FilePath from "pick-fails.txt") 'present'
		throw Oops.bad
	end 'present'
	print("root pick\n")
end 'pick'

function run() throws Oops
	try pick()
	print("after\n")
end 'run'

function main() returns ExitCode
	try run() otherwise return 3
	return 0
end 'main'
```
```stdout
root pick
after
```
```exitcode
0
```


<!-- test: error.two-visible-candidates-are-ambiguous-past-an-invisible-third -->
<!-- skip: language difference: another module's names are always qualified by its path, so a bare name never finds two (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
Two VISIBLE declarations are still an ambiguity, and the invisible third is neither what makes it one
nor offered as a way out of it.
```maxon
// --- file: alpha/f.maxon
export typealias Integer = int(0 to 125)

export function pick() returns Integer
	return 1
end 'pick'

// --- file: mid/f.maxon
function pick() returns Integer
	return 2
end 'pick'

export function useMid() returns Integer
	return pick()
end 'useMid'

// --- file: zulu/f.maxon
export function pick() returns Integer
	return 4
end 'pick'

// --- file: app/main.maxon
function main() returns ExitCode
	return (pick() + mid.useMid()) as ExitCode
end 'main'
```
```maxoncstderr
error E3095: app/<fragment>:25:10: Ambiguous bare-name call to 'pick': more than one visible declaration matches it. Qualify it as one of: alpha.pick, zulu.pick
```


<!-- test: contested-free-function-in-a-directory-named-after-a-type-leaves-the-types-method-alone -->
A directory called `Point/` holding a contested `create` registers it as `Point~create`, and a
registration name built with `~` can never equal a method's mangled name, which is built with `.`. So the
type's own `Point.create` and the directory's `create` coexist, and `Point.create()` reaches the type's
method: 9, never 3 or 5.
```maxon
// --- file: app/main.maxon
public type Point
	public var x as Point.Integer

	public static function create() returns Self
		return Self{x: 9}
	end 'create'
end 'Point'

function main() returns ExitCode
	let p = Point.create()
	return p.x
end 'main'

// --- file: Point/p.maxon
public typealias Integer = int(0 to 125)

public function create() returns Integer
	return 3
end 'create'

// --- file: other/o.maxon
public function create() returns Point.Integer
	return 5
end 'create'
```
```exitcode
9
```

<!-- test: contested-free-function-in-a-type-named-directory-coexists-whichever-file-is-compiled-first -->
The case above with the files in the other order: the contested free function's file is compiled first.
The type's method is still the one `Point.create()` reaches.
```maxon
// --- file: Point/p.maxon
public typealias Integer = int(0 to 125)

public function create() returns Integer
	return 3
end 'create'

// --- file: app/main.maxon
public type Point
	public var x as Point.Integer

	public static function create() returns Self
		return Self{x: 9}
	end 'create'
end 'Point'

function main() returns ExitCode
	let p = Point.create()
	return p.x
end 'main'

// --- file: other/o.maxon
public function create() returns Point.Integer
	return 5
end 'create'
```
```exitcode
9
```

<!-- test: contested-free-function-in-a-type-named-directory-coexists-with-a-method-that-returns-a-plain-integer -->
The variant with no field to witness the answer: the method returns a plain `Integer`, so only the exit
code tells which of the three `create`s was reached. It is the type's: 9.
```maxon
// --- file: app/main.maxon
public typealias Integer = int(0 to 125)

public type Point
	public var x as Integer

	public static function create() returns Integer
		return 9
	end 'create'
end 'Point'

function main() returns ExitCode
	return Point.create()
end 'main'

// --- file: Point/p.maxon
public function create() returns app.Integer
	return 3
end 'create'

// --- file: other/o.maxon
public function create() returns app.Integer
	return 5
end 'create'
```
```exitcode
9
```

<!-- test: contested-free-function-in-a-type-named-directory-that-collides-with-nothing -->
**THE REFUSAL ABOVE MUST NOT BE A RULE ABOUT DIRECTORY NAMES.** `Point/` is still named after a type
and its `helper` is still contested with `other/`'s — but `type Point` declares no `helper`, so
`Point.helper` collides with nothing and both spellings resolve: the type's `create` through the
static-call door, the directory's `helper` through the namespace door, in one expression. 9*10+3.
```maxon
// --- file: Point/p.maxon
export function helper() returns other.Integer
	return 3
end 'helper'

// --- file: other/o.maxon
public typealias Integer = int(0 to 125)

public function helper() returns Integer
	return 5
end 'helper'

// --- file: app/main.maxon
public type Point
	export var x as other.Integer

	export static function create() returns other.Integer
		return 9
	end 'create'
end 'Point'

function main() returns ExitCode
	return try (Point.create() * 10 + Point.helper()) as ExitCode otherwise panic("Point.create() * 10 + Point.helper() is not an exit code")
end 'main'
```
```exitcode
93
```


<!-- test: uncontested-free-function-in-a-type-named-directory -->
The same shape with NO contest at all — one declaration of `helper`, in a directory named after a
type. It keeps its bare registration name and never goes near the `Type.method` space, so this is the
case the guard must not be able to reach however the contest logic changes.
```maxon
// --- file: Point/p.maxon
export typealias Integer = int(0 to 125)

export function helper() returns Integer
	return 3
end 'helper'

// --- file: app/main.maxon
public type Point
	export var x as Point.Integer

	export static function create() returns Point.Integer
		return 9
	end 'create'
end 'Point'

function main() returns ExitCode
	return try (Point.create() * 10 + Point.helper()) as ExitCode otherwise panic("Point.create() * 10 + Point.helper() is not an exit code")
end 'main'
```
```exitcode
93
```



<!-- test: error.three-way-ambiguous-bare-call -->
<!-- skip: language difference: another module's names are always qualified by its path, so a bare name never finds two (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
E3095's candidate list with THREE competitors, declared in an order the sorted output does not
preserve (`zulu`, `alpha`, `mid`). The list is rendered lexicographically because the compiler's `Map` is
open-addressed and its iteration is SLOT order — a function of two file paths' hashes — so an
unsorted list would reorder itself on a rename, on table growth, or on a host whose paths hash
differently, against a message pinned by this case's `maxoncstderr` block. Sorting is what makes the message reproducible.
```maxon
// --- file: zulu/f.maxon
export typealias Integer = int(0 to 125)

export function pick() returns Integer
	return 1
end 'pick'

// --- file: alpha/f.maxon
export function pick() returns Integer
	return 2
end 'pick'

// --- file: mid/f.maxon
export function pick() returns Integer
	return 4
end 'pick'

// --- file: app/main.maxon
function main() returns ExitCode
	return pick()
end 'main'
```
```maxoncstderr
error E3095: app/specs/namespace-qualified-resolution/error.three-way-ambiguous-bare-call.maxon:21:9: Ambiguous bare-name call to 'pick': more than one visible declaration matches it. Qualify it as one of: alpha.pick, mid.pick, zulu.pick
```


<!-- test: error.contested-free-function-default-is-not-inherited -->
⛔⛔ **A CONTESTANT'S PARAMETER DEFAULT BELONGS TO ITS OWN DECLARATION, NEVER TO WHICHEVER FILE FOLDED
FIRST.** The end-of-fold SELF refile moves this file's declaration
off the bare key — but the bare key ACCUMULATES, so a positive fact sitting there may be an earlier
directory's. `beta.pick` declares no default and takes one required argument; `alpha.pick`, folded
first, declares one.

⛔ Borrowing it would compile this program and answer **5** from `beta.pick()` — alpha's default
value, supplied to beta's parameter, in a file that declares no default at all. The control is the
byte-identical program with alpha's `= 5` removed, which reports exactly the refusal below. **The only variable is a DIFFERENT directory's declaration.**
```maxon
// --- file: alpha/a.maxon
export typealias Ms = int(0 to 125)

export function pick(ms Ms = 5) returns Ms
	return ms
end 'pick'

// --- file: beta/b.maxon
export typealias Slot = int(0 to 125)

export function pick(slot Slot) returns Slot
	return slot
end 'pick'

// --- file: app/main.maxon
function main() returns ExitCode
	return (alpha.pick() * 10) as ExitCode + (beta.pick() as ExitCode)
end 'main'
```
```maxoncstderr
error E3036: app/specs/namespace-qualified-resolution/error.contested-free-function-default-is-not-inherited.maxon:18:49: 'pick' expects 1 argument(s) but 0 were provided
```


<!-- test: error.a-root-contestant-does-not-inherit-a-subdirectorys-default -->
⛔⛔ **THE CASE ABOVE WITH THE SECOND CONTESTANT AT THE *ROOT*, AND THAT IS A DIFFERENT KEY.**
Above, `beta/` has a qualified key of its own and never looks at
the bare name, so leaving a stale fact there is harmless. A ROOT declaration has no qualified spelling:
the bare `pick` IS its registration key. So the incumbent's default, filed under that same bare name by a
fold that could not yet know, sits exactly where the root declaration is about to read from — and the root
states no default, so nothing of its own overwrites it.

⛔ **What keeps them apart is `ProgramSignatures.clearByNameSweepEntries`, and this case is its gate.**
Without its one call this program would **compile and answer 13** — `pick(2)` silently filling `b` from
`alpha/`'s default, on a declaration that declares none. The order matters and only one of the two shows it: with the root file folded FIRST the
incumbent is the root's own declaration and there is nothing stale to inherit.
```maxon
// --- file: alpha/a.maxon
export typealias Num = int(-1000 to 1000)

export function pick(a Num, b Num = 5) returns Num
	return try a + b otherwise panic("out of range")
end 'pick'

// --- file: rootpick.maxon
export typealias Small = int(-1000 to 1000)

export function pick(a Small, b Small) returns Small
	return try a + b otherwise panic("out of range")
end 'pick'

// --- file: app/main.maxon
function main() returns ExitCode
	return (export.pick(2) as ExitCode) + (alpha.pick(1) as ExitCode)
end 'main'
```
```maxoncstderr
error E3036: app/specs/namespace-qualified-resolution/error.a-root-contestant-does-not-inherit-a-subdirectorys-default.maxon:18:17: 'pick' expects 2 argument(s) but 1 were provided
```


<!-- test: error.a-root-contestant-does-not-inherit-a-subdirectorys-throws -->
<!-- skip: language difference: a try that covers nothing that can fail is E3944 whatever it covers (a call that does not throw, a try block, an operation or an access the range analysis proves), where maxon names two of those with E3055 and E3083 (docs/DIFFERENCES.md: A `get`, a `set` or a `remove` of an array at an index that the range analysis proves inside the count) -->
⛔ **THE SAME HOLE ON THE `throws` REGISTRY.** `error.contested-free-function-throws-is-not-inherited`
below is this program with the second contestant in `beta/` instead of at the root — and that one passes
whether or not the by-name clear runs, for the reason above. Without the clear this program would
**compile and answer 5**, a `try` accepted over a root `pick` that declares no `throws`, where the
correct answer is the E3055 below. Its twin fold order (root file first) refuses either way.
```maxon
// --- file: alpha/a.maxon
export enum Boom
	bad
end 'Boom'

export function pick() returns Integer throws Boom
	throw Boom.bad
end 'pick'

export typealias Integer = int(i64.min to i64.max)
// --- file: rootpick.maxon
export function pick() returns Integer
	return 5
end 'pick'
// --- file: app/main.maxon
function main() returns ExitCode
	let v = try pick() otherwise 0
	return v as ExitCode
end 'main'
```
```maxoncstderr
error E3055: app/<fragment>:18:10: try requires a throwing function: 'pick' does not throw'
```


<!-- test: contested-free-function-own-default-still-applies -->
The positive half of the case above, and the reason the cure is a SOURCE test rather than a clear of
the bare key: alpha's own default must still reach alpha's own qualified key. Only one of the two
contestants declares a default here, which is precisely the asymmetry the refusal above rests on —
so a cure that stopped copying defaults altogether would turn this green case red.
```maxon
// --- file: alpha/a.maxon
export typealias Ms = int(0 to 125)

export function pick(ms Ms = 5) returns Ms
	return ms
end 'pick'

// --- file: beta/b.maxon
export typealias Slot = int(0 to 125)

export function pick(slot Slot) returns Slot
	return slot
end 'pick'

// --- file: app/main.maxon
function main() returns ExitCode
	return try ((alpha.pick() * 10) + beta.pick(3)) as ExitCode otherwise panic("(alpha.pick() * 10) + beta.pick(3) is not an exit code")
end 'main'
```
```exitcode
53
```


<!-- test: error.contested-free-function-throws-is-not-inherited -->
<!-- skip: language difference: a word the grammar uses is reserved, so it names no function, case or type, where maxon reads it as a name there (docs/DIFFERENCES.md: The reserved words are exactly the keywords the grammar uses) -->
**THE SAME BORROWED FACT ON THE `throws` REGISTRY.** The six
facts the SELF refile moves travel together, so the `throws` clause could be inherited exactly as the
parameter default could — and it IS read: `Parser.requireThrowingNamedTryTarget` asks
`ProgramSignatures.throwsOf(callee)` to refuse a `try` on a callee that cannot throw.

⛔ Inherited, it would let `try beta.pick() otherwise 0` compile clean, against a `beta.pick` whose
declaration has no `throws` clause. The control — the same program with alpha's `throws Boom`
removed — reports exactly the refusal below. *(E3057, the other direction, is NOT affected:
`SemanticCheck.buildThrowsMap` rebuilds its map from the checked IR functions rather than from the
sweep, so a call that omits a needed `try` is never decided by this registry.)*
```maxon
// --- file: alpha/a.maxon
export enum Boom
	case bad
end 'Boom'

export function pick() returns Integer throws Boom
	throw Boom.bad
end 'pick'

export typealias Integer = int(i64.min to i64.max)
// --- file: beta/b.maxon
export function pick() returns Integer
	return 5
end 'pick'
// --- file: app/main.maxon
function main() returns ExitCode
	let v = try beta.pick() otherwise 0
	return v as ExitCode
end 'main'
```
```maxoncstderr
error E3055: app/specs/namespace-qualified-resolution/error.contested-free-function-throws-is-not-inherited.maxon:18:10: try requires a throwing function: 'beta.pick' does not throw'
```


<!-- test: contested-free-function-caller-location-slots-are-not-renamed -->
**A CONTESTED FUNCTION'S CALLER-LOCATION SLOTS ARE SKIPPED BY THE RENAME, AND ITS HELPER SLOT IS NOT.**
The sibling case above pins that a contested declaration's synthesized default helpers follow it onto
its directory-qualified registration name. There is a SECOND kind of default —
`__file__` / `__line__`, which synthesize nothing and are materialized at the caller — so
`renameParamDefaultHelpers` walks a column with four answers and must move exactly one of them.

A caller-location slot has no synthesized function anywhere to rename. Renamed anyway, the four
column moves each find nothing and `ParamDefaultInfo.renameHelper` INVENTS a helper at that slot that
the drain never declared: the call site then emits a `call` to `__paramDefault#alpha.note#2`, a symbol
no file produced. Skipped along with the undefaulted slots, the caller supplies the constant itself.

This is the combination nothing else runs. `source-location-defaults.md` is flat — every file of it
sits at the compile root, so `registrationName` equals `bareName` and the rename never fires — and the
sibling case here carries only an ordinary helper default, so neither reaches a caller-location arm.

3/5 again, so an aliased pair cannot pass by coincidence: the LEVELS prove each helper followed its own
declaration, while `__file__`/`__line__` prove the two skipped slots still answer for the CALLER —
`app/main.maxon` when main calls, each directory's own file when the sibling inside it does.
```maxon
// --- file: alpha/a.maxon
export typealias AlphaSeverity = int(0 to 9)

export function note(tag String, level AlphaSeverity = 3, file String = __file__, at SourceLineNumber = __line__) returns SourceLineNumber
	print("{tag} lvl={level} {file}:{at}\n")
	return at
end 'note'

export function fromAlpha() returns SourceLineNumber
	return note("inAlpha")
end 'fromAlpha'

// --- file: beta/b.maxon
export typealias BetaSeverity = int(0 to 9)

export function note(tag String, level BetaSeverity = 5, file String = __file__, at SourceLineNumber = __line__) returns SourceLineNumber
	print("{tag} lvl={level} {file}:{at}\n")
	return at
end 'note'

export function fromBeta() returns SourceLineNumber
	return note("inBeta")
end 'fromBeta'

// --- file: app/main.maxon
function main() returns ExitCode
	let a = alpha.note("a")
	let b = beta.note("b")
	let c = alpha.note("c", level: 8)
	let ia = alpha.fromAlpha()
	let ib = beta.fromBeta()
	print("sum={a}:{b}:{c}:{ia}:{ib}\n")
	return try (a * 10 + b) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
23
```
```stdout
a lvl=3 app/main.maxon:2
b lvl=5 app/main.maxon:3
c lvl=8 app/main.maxon:4
inAlpha lvl=3 alpha/a.maxon:9
inBeta lvl=5 beta/b.maxon:9
sum=2:3:4:9:9
```

<!-- test: error.two-directories-function-aliases-of-one-shape-do-not-interchange -->
**A DIRECTORY-QUALIFIED FUNCTION ALIAS IS A BRAND.** `api.Score` and `legacy.Score` are file-scope
declarations wearing their directory, and an author can write either in a type position — so the
nominal rule of `nominal-function-alias.md` applies to them exactly as it does to a bare `Handler` and
`Callback`. The qualifier is not what makes a name brandless; being unwritable outside its type is, and
these are writable.
```maxon
// --- file: api/types.maxon
export typealias Integer = int(i64.min to i64.max)

export typealias Score = function(Integer) returns Integer

// --- file: legacy/types.maxon
export typealias Score = function(api.Integer) returns api.Integer

// --- file: app/main.maxon
function addOne(n api.Integer) returns api.Integer
	return try n + 1 otherwise panic("out of range")
end 'addOne'

function pickLegacy() returns legacy.Score
	return addOne
end 'pickLegacy'

function runApi(f api.Score) returns api.Integer
	return f(20)
end 'runApi'

function main() returns ExitCode
	let h = pickLegacy()
	print("{runApi(h)}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: app/<fragment>:25:10: argument type mismatch for 'f': expected 'Score (declared in the module api)', got 'Score (declared in the module legacy)'
```

<!-- test: two-directories-export-one-alias-over-two-primitives-and-both-stand -->
Author against author across directories: the pair coexists and both qualified spellings work (50 + 1).
```maxon
// --- file: api/t.maxon
export typealias Score = int(0 to 100)

// --- file: legacy/t.maxon
export typealias Score = float(0.0 to 1.0)

// --- file: app/main.maxon
function main() returns ExitCode
	let a = 50 as api.Score
	let f = try 0.5 as legacy.Score otherwise panic("out of range")
	return (a + (1 if f > 0.25 else 0)) as ExitCode
end 'main'
```
```exitcode
51
```

<!-- test: the-librarys-supplied-aliases-are-named-through-stdlib -->
`Codepoint`, `ElementIndex` and `BytePos` are the library's public aliases. Each `stdlib.` spelling is the
same type a library value carries, and the bare spelling in the same file names the same declaration
(70 + 108 - 100 + 2).
```maxon
function seed() returns stdlib.Codepoint
	return 70
end 'seed'

function main() returns ExitCode
	let c = seed()
	let p = 3 as stdlib.BytePos
	let bytes = "hello".toByteArray()
	let b = try bytes.get(p) otherwise 0
	let i = try (c - 68) as stdlib.ElementIndex otherwise panic("out of range")
	return try (c + (b as Codepoint) - 100 + (i as Codepoint)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
80
```

<!-- test: error.an-unmarked-and-an-exported-alias-in-one-directory-are-a-duplicate -->
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (docs/DIFFERENCES.md: It checks only the rules that the generated code depends on) -->
Two declarations of one name in one directory are a duplicate at the second declaration, whatever tiers
they were written at.
```maxon
// --- file: api/a.maxon
typealias Score = int(0 to 100)

// --- file: api/b.maxon
export typealias Score = int(0 to 100)

// --- file: app/main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3062: api/<fragment>:3:11: unused typealias: 'Score'
error E3061: api/<fragment>:6:18: Duplicate typealias 'Score'
```

<!-- test: error.a-file-private-alias-beside-its-directorys-exported-one-is-a-duplicate -->
A directory declares a name once, whatever the visibility of its declarations: the unmarked alias that one file
reads beside the directory's exported one is a duplicate at the second declaration. The remedy is to rename it.
```maxon
// --- file: api/a.maxon
typealias Score = int(0 to 10)

export function small() returns ExitCode
	return 4 as Score
end 'small'

// --- file: api/b.maxon
export typealias Score = int(0 to 100)

// --- file: app/main.maxon
function main() returns ExitCode
	return api.small()
end 'main'
```
```maxoncstderr
error E3061: api/<fragment>:10:18: Duplicate typealias 'Score'
```

<!-- test: a-root-export-beside-the-librarys-alias-is-what-the-bare-name-means -->
<!-- skip: language difference: modules are Go's, so an unmarked declaration is its module's alone and an export reaches the tree of its module's parent, where maxon's unmarked declaration reaches its directory's subtree and its export the whole project (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
The standard library never takes part in ambiguity: beside the library's `Byte`, the bare `Byte` is the root's
alias, whose range admits 500.
```maxon
// --- file: wide.maxon
typealias Byte = int(0 to 1000)
// --- file: app/main.maxon
function main() returns ExitCode
	let b = 500 as Byte
	return (b - 458) as ExitCode
end 'main'
```
```exitcode
42
```

<!-- test: the-root-namespace-is-named-by-export -->
<!-- skip: language difference: modules are Go's, so an unmarked declaration is its module's alone and an export reaches the tree of its module's parent, where maxon's unmarked declaration reaches its directory's subtree and its export the whole project (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
`export.X` reaches a root declaration of every kind a directory qualifier reaches — an alias as a cast target
and an argument to a root function declared over the bare name, a type as a parameter and a static call's base,
and a free function called, called as a statement, and read as a value (5 + 3 + 3 + 1).
```maxon
// --- file: root.maxon
type Point
	var x as Integer

	static function make() returns Point
		return Point{x: 5}
	end 'make'
end 'Point'

function pick() returns Integer
	return 3
end 'pick'

function shout()
	print("root")
end 'shout'

typealias Integer = int(i64.min to i64.max)

typealias Byte = int(0 to 1000)

function widen(b Byte) returns Integer
	return b - 499
end 'widen'
// --- file: app/main.maxon
function take(p export.Point) returns ExitCode
	return p.x as ExitCode
end 'take'

function seed() returns export.Integer
	return 500
end 'seed'

function main() returns ExitCode
	let f = export.pick
	export.shout()
	let b = seed() as export.Byte
	return take(export.Point.make()) + (export.pick() as ExitCode) + (f() as ExitCode) + (widen(b) as ExitCode)
end 'main'
```
```exitcode
12
```
```stdout
root
```

<!-- test: a-root-types-statics-are-called-through-export -->
<!-- skip: language difference: modules are Go's, so an unmarked declaration is its module's alone and an export reaches the tree of its module's parent, where maxon's unmarked declaration reaches its directory's subtree and its export the whole project (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
A static of a root type is called through `export` both as a statement, the `void` `ping`, and as a value,
`make`.
```maxon
// --- file: root.maxon
type Calc
	export let v as ExitCode

	static function make() returns Calc
		return Calc{v: 13}
	end 'make'

	static function ping()
		print("ping\n")
	end 'ping'
end 'Calc'

// --- file: app/main.maxon
function main() returns ExitCode
	export.Calc.ping()
	return export.Calc.make().v
end 'main'
```
```exitcode
13
```
```stdout
ping
```

<!-- test: error.a-directory-named-export-cannot-be-a-namespace -->
A directory is a namespace, so its name must be one a qualified reference can spell. `export` already qualifies
the project root, so a directory named `export` is refused when the program is loaded, before any reference to
it could be offered a spelling that names the root instead.
```maxon
// --- file: r.maxon
typealias Score = int(0 to 100)
// --- file: export/t.maxon
export typealias Score = int(0 to 10)
// --- file: app/main.maxon
function main() returns ExitCode
	let s = 50 as export.Score
	return s
end 'main'
```
```maxoncstderr
error E3182: <project>/export:1:1: the directory 'export' cannot be written as a qualifier; rename it to an identifier that is not reserved
```

<!-- test: error.a-directory-named-runtime-cannot-be-a-namespace -->
`runtime` names the runtime tier's directory, so an author's directory of that name is refused when the program
is loaded.
```maxon
// --- file: runtime/h.maxon
export typealias Score = int(0 to 100)
// --- file: app/main.maxon
function main() returns ExitCode
	let s = 5 as Score
	return s
end 'main'
```
```maxoncstderr
error E3182: <project>/runtime:1:1: the directory 'runtime' cannot be written as a qualifier; rename it to an identifier that is not reserved
```


<!-- test: a-files-own-alias-beside-another-directorys-type-is-its-bare-name -->
A file's own declaration wins its bare name: the file also sees `a.Foo`, yet `Foo` written bare means the
file's own ranged alias, so `3 as Foo` is an integer, while the qualified spelling reaches the other
directory's struct.
```maxon
// --- file: a/foo.maxon
export type Foo
	export let v as ExitCode

	export static function make() returns Foo
		return Foo{v: 42}
	end 'make'
end 'Foo'

// --- file: app/main.maxon
typealias Foo = int(0 to 10)

function take(f a.Foo) returns ExitCode
	return f.v
end 'take'

function seed() returns Foo
	return 3
end 'seed'

function main() returns ExitCode
	let local = seed()
	return try take(a.Foo.make()) + (local as ExitCode) otherwise panic("out of range")
end 'main'
```
```exitcode
45
```

<!-- test: a-qualified-type-reaches-its-declaration-past-the-readers-own-alias -->
The qualified spelling reaches the other directory's declaration in a file that also declares a ranged alias of
its own: `a.Foo` is the struct in every position — a parameter type, a static call's base and the field read
through the parameter — while the file's alias, renamed to `LocalFoo` so its bare name is not ambiguous, is a
ranged integer.
```maxon
// --- file: a/foo.maxon
export type Foo
	export let v as ExitCode

	export static function make() returns Foo
		return Foo{v: 42}
	end 'make'
end 'Foo'

// --- file: app/main.maxon
typealias LocalFoo = int(0 to 10)

function take(f a.Foo) returns ExitCode
	return f.v
end 'take'

function seed() returns LocalFoo
	return 3
end 'seed'

function main() returns ExitCode
	let local = seed()
	return try take(a.Foo.make()) + (local as ExitCode) otherwise panic("out of range")
end 'main'
```
```exitcode
45
```

<!-- test: export-qualified-type-reaches-the-roots-declaration-past-the-readers-own-alias -->
<!-- skip: language difference: modules are Go's, so an unmarked declaration is its module's alone and an export reaches the tree of its module's parent, where maxon's unmarked declaration reaches its directory's subtree and its export the whole project (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
The same rule through the root qualifier: `export.Foo` is the root directory's struct in a parameter type and a
static call's base, beside the reading file's own ranged alias.
```maxon
// --- file: r.maxon
type Foo
	export let v as ExitCode

	static function make() returns Foo
		return Foo{v: 42}
	end 'make'
end 'Foo'

// --- file: app/main.maxon
typealias LocalFoo = int(0 to 10)

function take(f export.Foo) returns ExitCode
	return f.v
end 'take'

function seed() returns LocalFoo
	return 3
end 'seed'

function main() returns ExitCode
	let local = seed()
	return take(export.Foo.make()) + (local as ExitCode)
end 'main'
```
```exitcode
45
```

<!-- test: a-qualified-enum-keeps-its-identity-where-the-files-own-alias-takes-its-name -->
The qualified spelling reaches the enum in a file that declares a ranged alias of its own: the value
`a.Color.red` is the enum's, so `rawValue` reads it.
```maxon
// --- file: a/c.maxon
export enum Color
	red = 40
	blue = 41
end 'Color'

// --- file: app/main.maxon
typealias LocalColor = int(0 to 10)

function main() returns ExitCode
	let local = 3 as LocalColor
	let d = a.Color.red
	return try (d.rawValue - 38 + local) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: a-local-binding-named-like-a-directory-keeps-its-member-access -->
A local binding shadows a directory of the same name inside an expression: `api.Score` on a parameter named
`api` reads that value's `Score` field, while `api.Score.make()` written where no binding of that name exists
names the directory's type.
```maxon
// --- file: api/score.maxon
export type Score
	export let v as ExitCode

	export static function make() returns Score
		return Score{v: 30}
	end 'make'
end 'Score'

// --- file: app/main.maxon
type Panel
	let Score as ExitCode

	static function make() returns Panel
		return Panel{Score: 12}
	end 'make'

	function total(api Panel) returns ExitCode
		return try api.Score + self.Score otherwise panic("out of range")
	end 'total'
end 'Panel'

function main() returns ExitCode
	let p = Panel.make()
	return try p.total(Panel.make()) + api.Score.make().v otherwise panic("out of range")
end 'main'
```
```exitcode
54
```

<!-- test: an-argument-label-named-like-a-directory-does-not-shadow-it -->
A name that binds no value in the function, such as the argument label `api:`, leaves `api.Score` naming the
directory's type.
```maxon
// --- file: api/score.maxon
export type Score
	export let v as ExitCode

	export static function make() returns Score
		return Score{v: 30}
	end 'make'
end 'Score'

// --- file: app/main.maxon
typealias LocalScore = int(0 to 10)

function scaled(by ExitCode, api ExitCode) returns ExitCode
	return try by + api otherwise panic("out of range")
end 'scaled'

function seed() returns LocalScore
	return 4
end 'seed'

function main() returns ExitCode
	let local = seed()
	let base = scaled(1, api: 2)
	return try base + api.Score.make().v + (local as ExitCode) otherwise panic("out of range")
end 'main'
```
```exitcode
37
```

<!-- test: error.a-top-level-binding-named-like-a-directory-claims-a-call-in-an-expression -->
The binding claims a CALL through its name as it claims a field: in the file that declares `util`, `util.f()` is
a method call on the binding's `int`, which supplies no `f`, while a file in another directory, which the binding
is hidden from, calls the directory's function.
```maxon
// --- file: util/f.maxon
export function f() returns ExitCode
	return 1
end 'f'

// --- file: app/main.maxon
let util = 5

function main() returns ExitCode
	return util.f() + other()
end 'main'

// --- file: other/other.maxon
export function other() returns ExitCode
	return util.f()
end 'other'
```
```maxoncstderr
error E2015: app/<fragment>:11:14: Unsupported: 'int' has no method named 'f': the methods of 'int' are the members that the standard library's and the program's `extension int` declare
```

<!-- test: error.a-top-level-binding-named-like-a-directory-claims-a-call-statement -->
A call written as a statement resolves its chain as the same call written in an expression does.
```maxon
// --- file: util/f.maxon
export function f() returns ExitCode
	return 1
end 'f'

// --- file: app/main.maxon
let util = 5

function main() returns ExitCode
	util.f()
	return other()
end 'main'

// --- file: other/other.maxon
export function other() returns ExitCode
	return util.f()
end 'other'
```
```maxoncstderr
error E2015: app/<fragment>:11:7: Unsupported: 'int' has no method named 'f': the methods of 'int' are the members that the standard library's and the program's `extension int` declare
```

<!-- test: a-local-named-like-a-qualified-type-segment-leaves-a-static-call-statement -->
A local binding named like the chain's SECOND segment, not its head, binds nothing the chain reads: `sub` is
the directory, so `sub.Calc.ping()` written as a statement calls the directory type's static, and the bare
`Calc` beside it reads the local (3 - 3).
```maxon
// --- file: sub/calc.maxon
export type Calc
	export static function ping()
		print("ping\n")
	end 'ping'
end 'Calc'

// --- file: main.maxon
function main() returns ExitCode
	let Calc = 3
	sub.Calc.ping()
	return (Calc as ExitCode) - 3
end 'main'
```
```exitcode
0
```
```stdout
ping
```

<!-- test: a-local-named-like-a-qualified-type-segment-leaves-a-static-call-expression -->
The same local beside the same chain in an expression: `sub.Calc.make()` is the directory type's static, and
the bare `Calc` reads the local (7 + 3 - 3).
```maxon
// --- file: sub/calc.maxon
export type Calc
	export let v as ExitCode

	export static function make() returns Calc
		return Calc{v: 7}
	end 'make'
end 'Calc'

// --- file: main.maxon
function main() returns ExitCode
	let Calc = 3
	return try sub.Calc.make().v + ((Calc as ExitCode) - 3) otherwise panic("the sum is not an exit code")
end 'main'
```
```exitcode
7
```

<!-- test: a-local-named-like-a-qualified-type-segment-leaves-an-async-static -->
A spawn reads its chain as a direct call does: `async sub.Calc.seven()` spawns the directory type's static past
a local named `Calc`, and the bare `Calc` reads the local (7 + 3 - 3).
```maxon
// --- file: sub/calc.maxon
export type Calc
	export static function seven() returns ExitCode
		_ = File.exists(FilePath from "noyield.txt")
		return 7
	end 'seven'
end 'Calc'

// --- file: main.maxon
function main() returns ExitCode
	let Calc = 3
	let n = await async sub.Calc.seven()
	return try n + ((Calc as ExitCode) - 3) otherwise panic("the sum is not an exit code")
end 'main'
```
```exitcode
7
```

<!-- test: a-global-named-like-a-qualified-type-segment-leaves-a-static-field -->
A managed top-level binding named like the chain's second segment binds nothing the chain reads:
`sub.Calc.n` is the directory type's static field, and the global is read only as a whole value
(7 + 1 - 1).
```maxon
// --- file: sub/calc.maxon
export type Calc
	export static let n = 7 as ExitCode
end 'Calc'

// --- file: main.maxon
let Calc = FullRangeIntArray from [1]

function size(xs FullRangeIntArray) returns ExitCode
	return try xs.count() as ExitCode otherwise panic("out of range")
end 'size'

function main() returns ExitCode
	return try sub.Calc.n + (size(Calc) - 1) otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: a-local-array-named-like-a-qualified-type-segment-leaves-a-managed-static -->
A method call through a managed static reads the directory type's array past a local array named `Calc`, and
the bare `Calc.count()` counts the local (3 + 2).
```maxon
// --- file: sub/calc.maxon
export type Calc
	export static let managed = FullRangeIntArray from [4, 5, 6]
end 'Calc'

// --- file: main.maxon
function main() returns ExitCode
	let Calc = [1, 2]
	return try (sub.Calc.managed.count() + Calc.count()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: error.a-keyword-named-directory-cannot-be-a-namespace -->
A directory named with a keyword cannot begin a qualified name, so nothing in it could ever be named by
qualification; it is refused when the program is loaded. A keyword is still a legal LATER segment
(`lib/from/`).
```maxon
// --- file: from/h.maxon
export typealias Score = int(0 to 100)

// --- file: app/main.maxon
function main() returns ExitCode
	let s = 5 as Score
	return s
end 'main'
```
```maxoncstderr
error E3182: <project>/from:1:1: the directory 'from' cannot be written as a qualifier; rename it to an identifier that is not reserved
```

<!-- test: error.a-directory-whose-name-is-not-a-name-cannot-be-a-namespace -->
A directory name that does not lex as one name cannot be written as a qualifier segment at all.
```maxon
// --- file: my-dir/h.maxon
export typealias Score = int(0 to 100)

// --- file: app/main.maxon
function main() returns ExitCode
	let s = 5 as Score
	return s
end 'main'
```
```maxoncstderr
error E3182: <project>/my-dir:1:1: the directory 'my-dir' cannot be written as a qualifier; rename it to an identifier that is not reserved
```

<!-- test: an-enum-returned-into-a-file-whose-own-alias-takes-its-name-stays-the-enum -->
A value keeps the type it was declared with when it crosses into a file that declares a ranged alias of its own:
`a.pick()` hands back the enum, so its `rawValue` reads and it passes back to `a.rank` as the enum.
```maxon
// --- file: a/c.maxon
export enum Color
	red = 40
	blue = 41
end 'Color'

export function pick() returns Color
	return Color.blue
end 'pick'

export function rank(c Color) returns ExitCode
	return try c.rawValue as ExitCode otherwise panic("out of range")
end 'rank'

// --- file: app/main.maxon
typealias LocalColor = int(0 to 10)

function main() returns ExitCode
	let local = 3
	let c = a.pick()
	return try ((((c.rawValue - 38) as LocalColor) + local) as ExitCode) + a.rank(c) - 41 otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: a-union-keeps-its-identity-where-the-files-own-alias-takes-its-name -->
The union twin: a parameter typed `a.Shape`, a value returned by `a.longest()` and the case `a.Shape.dot` are
all the union, matched on its cases, in a file that declares a ranged alias of its own.
```maxon
// --- file: a/s.maxon
export union Shape
	dot
	line(length ExitCode)
end 'Shape'

export function longest() returns Shape
	return Shape.line(9)
end 'longest'

// --- file: app/main.maxon
typealias LocalShape = int(0 to 10)

function measure(s a.Shape) returns ExitCode
	match s 'kind'
		dot then return 1
		line(length) then return length
	end 'kind'
end 'measure'

function seed() returns LocalShape
	return 2
end 'seed'

function main() returns ExitCode
	let local = seed()
	return try measure(a.longest()) + measure(a.Shape.dot) + (local as ExitCode) otherwise panic("out of range")
end 'main'
```
```exitcode
12
```

<!-- test: one-alias-reached-by-its-bare-and-qualified-spellings-is-one-type -->
A typealias only one file declares is one type however it is spelled: `aaa.bump(3)` returns the alias as its
own file spells it and `5 as aaa.Small` names it through its directory, and the two add.
```maxon
// --- file: aaa/s.maxon
export typealias Small = int(0 to 1000)

export function bump(v Small) returns Small
	return try v + 1 otherwise panic("out of range")
end 'bump'

// --- file: app/main.maxon
function seed() returns aaa.Small
	return 5
end 'seed'

function main() returns ExitCode
	let x = seed()
	return try (aaa.bump(3) + x) as ExitCode otherwise panic("aaa.bump(3) + x is not an exit code")
end 'main'
```
```exitcode
9
```

<!-- test: an-authors-alias-reached-bare-and-qualified-beside-another-directorys-is-one-type -->
Two directories declare `Score`, and only one of them is visible to `a/t.maxon`, so that file's bare `Score` and
its `a.Score` name one declaration and are one type. `b`'s unmarked alias is read only inside `b`, where `a`'s
public alias is visible too, so it is read there as `b.Score`.
```maxon
// --- file: a/s.maxon
public typealias Score = int(0 to 100)

// --- file: a/t.maxon
export function mix() returns ExitCode
	let x = 5 as Score
	let y = 6 as a.Score
	return (x + y) as ExitCode
end 'mix'

// --- file: b/s.maxon
typealias Score = int(0 to 10)

// --- file: b/t.maxon
function seed() returns b.Score
	return 3
end 'seed'

export function tally() returns ExitCode
	let z = seed()
	return z as ExitCode
end 'tally'

// --- file: app/main.maxon
function main() returns ExitCode
	return try (a.mix() + b.tally()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
14
```

<!-- test: an-authors-enum-beside-the-librarys-element-index-leaves-the-alias-one-type -->
`ElementIndex` is the library's typealias, and an author's directory declares an enum of that name. The
alias keeps one identity: `xs.count()` returns it and `stdlib.ElementIndex` names it, so the two add,
while `a.ElementIndex` reaches the enum.
```maxon
// --- file: a/e.maxon
export enum ElementIndex
	below = -5
	above = 7
end 'ElementIndex'

export function pick(up bool) returns ElementIndex
	return ElementIndex.above if up else ElementIndex.below
end 'pick'

// --- file: app/main.maxon
function main() returns ExitCode
	let xs = [1, 2]
	let b = a.pick(false)
	let c = a.ElementIndex.above
	let q = 3
	return try (((b.rawValue + c.rawValue + 1) as stdlib.ElementIndex) + xs.count() + q) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

<!-- test: an-authors-type-beside-the-librarys-byte-pos-leaves-the-alias-one-type -->
<!-- tier: stdlib/text/unicode -->
`BytePos` is a public typealias of `stdlib/String.maxon`. An author's
`type BytePos` beside it makes the same pair any other library alias makes with an author's type: the
author's file means its own type by the bare name, and the library's positions stay one alias.
```maxon
// --- file: app/main.maxon
type BytePos
	export let v as ExitCode

	static function make(v ExitCode) returns BytePos
		return Self{v: v}
	end 'make'
end 'BytePos'

function origin() returns stdlib.BytePos
	return 1
end 'origin'

function main() returns ExitCode
	let s = "abc"
	let start = origin()
	let stop = findGraphemeEnd(s, startPos: start)
	let back = findGraphemeStart(s, beforePos: stop)
	return try (stop + back) as ExitCode + BytePos.make(4).v otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: namespace-qualified-resolution.a-parameter-type-qualified-through-several-segments-binds-the-call -->
A parameter type may be qualified through any number of namespace segments, and the call is bound against
it like any other: `pick(7)` fits `lib.fmt.Score` and not the tuple, so it calls the void member, which has
no result to type. It prints `n7`.
```maxon
// --- file: lib/fmt/score.maxon
public typealias Score = int(0 to 100)

// --- file: main.maxon
function pickScore(n lib.fmt.Score)
	print("n{n}\n")
end 'pickScore'

function main() returns ExitCode
	pickScore(7)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
n7
```
