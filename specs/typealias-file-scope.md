---
feature: typealias-file-scope
status: stable
keywords: [typealias, file-scope, ranged, stdlib, shadowing, cross-file]
category: diagnostics
---

# A typealias is its DECLARATION, and a bare name resolves per reading file

## Documentation

**A typealias's identity is its declaration, not its spelling.** Two declarations of one name — in two
files, in two directories, or one in an author file and one in the standard library — are two types, even
over the same range. A value of one meets the other only through a cast, and that cast is a real
conversion, never E3010; an operator mixing the two, an argument, a field store and an `if`/`match` join
are E3005 exactly as for two differently spelled aliases (`specs/nominal-typealias.md`), and a `return`
converts, because a `return` carries the cast.

A non-exported `typealias` is **directory-local** (`specs/duplicate-typealias.md`), so two files in different
directories may each declare an unmarked `Limit` with a different range and neither disturbs the other: neither
can see the other's. Two files of ONE directory may not, because a top-level name is declared once per
directory whatever its visibility (`specs/top-level-name-scope.md`). What a bare name means in a file is decided by the AUTHOR declarations visible there, nearest first:

- **The file's own directory's** declaration, when it has one: a file's own alias wins its bare name over
  every other directory's.
- **Else the project root's.**
- **Else the one** visible declaration, wherever it is.
- **Else E3063**, when two or more are visible and the file's directory and the root have none. The file
  qualifies the one it means (`<dir>.Limit`, `export.Limit` at the project root).
- **The standard library never takes part.** A library declaration is not a candidate beside an author
  one, so where one author declaration is visible the bare name means it — in its own file and in any
  other file that sees only that one — and the library's stays reachable as `stdlib.Limit`.

A single whole-program map keyed by the bare name would let the **last file merged win** and its range
silently replace everyone else's. That would be a wrong ANSWER, not a missing feature: a cast the declaring
file's own range forbids would compile clean, and a cast that range permits would be rejected against a
stranger's.

Two directions have to hold, and each catches the opposite failure:

- a **narrow** file's out-of-range cast is still **rejected** when another file's alias is wider
  (otherwise the wide one erases a guard the author wrote);
- a **wide** file's in-range cast is still **accepted** when another file's alias is narrower
  (otherwise the narrow one invents a guard the author never wrote).

The standard library answers the other way round too: a user file's own alias of a library name answers
the casts in that file, and library files never see author declarations, so the user's alias does not
disturb the library either. `stdlib/Sleep.maxon` declares `Milliseconds`, which is what makes it the case
a user actually meets.

## An unmarked alias is per directory. A name is declared once per directory.

An unmarked typealias belongs to its own directory, range and underlying primitive alike: two files in different
directories may each declare an unmarked `Measure`, one over `int` and one over `float`, and each file means
its own. An unmarked alias and an exported one of one name in one directory are not both legal: a directory
holds one declaration of a name, so the second is refused at that declaration with **E3061** `Duplicate
typealias`, whatever its visibility, range or underlying primitive. Two directories may each declare one
name, over any ranges or primitives; a reader that sees an exported one of each must qualify it (below), and
a file whose own directory's unmarked alias sits beside another directory's exported one means its own.

## A THIRD file resolves to a declaration it MAY NAME

A **third** file — one that names `Limit` and declares no `Limit` of its own — resolves to a declaration
it MAY name: an author declaration visible to it (`export`ed or `public`, or unmarked in its own
directory subtree), or, when no author one is, a `public` standard-library declaration. **An unmarked
`typealias` in another directory may not be named at all**, so it is never a candidate there.

- **One author candidate** is the answer, whatever the library declares.
- **No author candidate** leaves the library's `public` declaration, when there is one.
- **More than one author candidate** is **E3063**, `Ambiguous type name 'Limit': more than one visible
  declaration matches it. Qualify it as one of: …`, listing `<dir>.Limit` for each author directory
  (`export.Limit` for the project root); the library is not listed. The qualified spelling names exactly
  one.
- **None**, while a declaration the reader may not name exists, is reported as hidden (E3008).

**This is what keeps a user's unmarked alias from deciding what a STDLIB function accepts.** A user file may
declare `typealias Codepoint = int(0 to 100)`; `stdlib/helpers/string/utf16.maxon`'s
`utf16LeadSurrogate(codepoint Codepoint)` declares no `Codepoint` of its own and cannot see the user's,
so it resolves to `stdlib/Character.maxon`'s public `int(0 to 1114111)` and accepts `70000`.

## A GENERIC-INSTANCE typealias is directory-local too — `typealias Slots = Array with Big`

Everything above is about the RANGED form. A **generic-instance** typealias (`typealias Slots = Array
with Big`) is a `typealias` like any other: not exported, it is directory-local, and two files in different
directories may each declare `Slots` over a different instance without disturbing each other.

A whole-program map keyed by the bare name would let **the last file folded win, and every other file
silently get its instance.** That takes two forms, both wrong answers, and neither mentions the file that
causes it:

- a **compile-time refusal quoting a type the blamed file cannot name.** `main.maxon` declares
  `Slots = Array with Small` (`int(0 to 100)`) and `wide.maxon` declares `Slots = Array with Big`
  (`int(0 to 60000)`); `wide.maxon`'s own `push(50000)` would be refused against `'Small' (int(0 to 100))`
  — a range from a declaration `wide.maxon` does not contain and may not write down;
- a **runtime wrong answer**, which is the more dangerous shape and reaches a program that compiled
  clean. Where the two `Slots` differ only through a `Byte` the two files declare differently, the
  element identity is already correct (`bytearray-element-size.md`) and only the alias is shared, so
  the wide file's `push` of its own in-range `900` would reach the narrow file's element and panic
  `Range check failed: value outside typealias 'Byte'` — quoting the name of a declaration whose
  bounds permit the value.

⚠ **RESOLVING THE NAME IS NOT ENOUGH ON ITS OWN, AND THE MISSING HALF IS THE DROP ROUTER.** A struct
FIELD declared with a generic alias is recorded by the declaration sweep as a bare `named("Slots")` —
the alias is not interned yet — and the drop/clone cascade resolves that name with **no reader file to
ask from** (`managedFieldDropCallee`, `managedFieldCloneStrategy`, `fieldTypeIsArray`). Scoping only the
parser would make them **disagree** with it: a field whose element is an `int` would be routed to the destructor of
an `Array with String` and its integers freed as pointers. So the field's recorded type is resolved
ONCE, against the file that declared it, at the moment the contest is known — and the file-less door
**refuses a contested name outright** rather than answering it arbitrarily, so a recorded spelling
that was missed is a loud compiler panic and never a wild free.

⚠ **AN AGREEING NAME IS NOT CONTESTED, AND THAT IS THE LOAD-BEARING HALF**, exactly as it is for a
contested `Byte`. Two files that both declare `typealias Counts = Array with Tally` over ONE `Tally`
declaration name one instance between them: the name is not contested, every scoping door returns on its first
line, and no interned instance or mangled symbol moves.

## Tests

<!-- test: user-alias-wins-over-stdlib -->
A user file declares `Milliseconds`, the name `stdlib/Sleep.maxon` also declares. The user's own
range governs the cast written in the user's file, so `500` is out of range and rejected, although
`stdlib/Sleep.maxon`'s own `int(0 to u64.max)` would admit it.
```maxon
typealias Milliseconds = int(0 to 100)

function main() returns ExitCode
	let m = 500 as Milliseconds
	if m > 100 'chk'
		return 9
	end 'chk'
	return 3
end 'main'
```
```maxoncstderr
error E3005: <fragment>:5:14: Value 500 is outside the range of 'Milliseconds' (int(0 to 100))
```


<!-- test: narrow-file-cast-still-rejected -->
`a.maxon`'s unmarked `Limit` is `int(0 to 200)` and `b.maxon`'s unmarked one is `int(0 to 2000)`, so each
file sees only its own. The cast in `a.maxon` is checked against `a.maxon`'s range and rejected. This is
the direction where the WIDER alias would erase a guard the author wrote.

The diagnostic is anchored in **`a.maxon`**, the file that wrote the cast — never in `b.maxon`, which
declares the same name over a different, wider range.

⚠ **`a.maxon`'s BOUND IS INSIDE `ExitCode`'S NARROWEST PLATFORM RANGE, AND THAT IS DELIBERATE.**
`ExitCode` is `int(0 to 255)` on Linux, macOS and WASI, and a wider bound would make `return v` a SECOND
E3005, naming `ExitCode`, on three of four targets — a diagnostic that is not this case's subject (*which
file's `Limit` the cast in `a.maxon` is checked against*) and would sit in the expectation masking it.
`200` is under `255`, so `checkA`'s `return` is quiet on every target and the only
diagnostic left is the one the case exists for.
```maxon
// --- file: a/a.maxon
typealias Limit = int(0 to 200)

export function checkA() returns ExitCode
	let v = 600 as Limit
	return v
end 'checkA'

// --- file: b/b.maxon
typealias Limit = int(0 to 2000)

export function checkB() returns ExitCode
	let w = 1500 as Limit
	return (w / 100) as ExitCode
end 'checkB'

// --- file: main.maxon
function main() returns ExitCode
	return try a.checkA() + b.checkB() otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3005: a/specs/typealias-file-scope/narrow-file-cast-still-rejected.maxon:6:14: Value 600 is outside the range of 'Limit' (int(0 to 200))
```


<!-- test: wide-file-cast-still-accepted -->
The opposite direction, and the shape of a same-name collision across two files:
one file declares `Unit = int(1 to 2)` while another declares the same name as
`int(0 to u64.max)`. Each file's cast is checked against its OWN range, so the wide file's `40`
compiles even though a narrower alias of that name exists elsewhere. Under one whole-program registry
this program would not merely answer wrongly — whichever file merged last would decide whether it
compiled at all, from the order the directory walk happened to return.
```maxon
// --- file: narrow/narrow.maxon
typealias Unit = int(1 to 2)

export function unitVal() returns ExitCode
	let u = 2 as Unit
	return u
end 'unitVal'

// --- file: wide/wide.maxon
typealias Unit = int(0 to u64.max)

export function wideVal() returns ExitCode
	let w = 40 as Unit
	return w
end 'wideVal'

// --- file: main.maxon
function main() returns ExitCode
	return try narrow.unitVal() + wide.wideVal() otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: error.crossfile-alias-underlying-conflict -->
Two files of one directory each EXPORT `Measure`. A directory holds one declaration of a name, so the
second is a duplicate: E3061 at `b.maxon`'s
declaration — the newcomer — and never at `a.maxon`, which declared it first.
```maxon
// --- file: a.maxon
export typealias Measure = int(0 to 100)

export function useInt(x Measure) returns Measure
	return x + 1
end 'useInt'

// --- file: b.maxon
export typealias Measure = float(0.0 to 1.0)

export function useFloat(x Measure) returns Measure
	return x
end 'useFloat'

// --- file: main.maxon
function main() returns ExitCode
	return trunc(useInt(41))
end 'main'
```
```maxoncstderr
error E3061: <fragment>:10:18: Duplicate typealias 'Measure'
```


<!-- test: error.crossfile-alias-conflict-is-reported-in-name-byte-order -->
Which declaration is the newcomer is decided by the files' names compared byte by byte, on every host —
never by the order the filesystem lists them. `B.maxon` precedes `a.maxon` (`B` is 0x42, `a` 0x61), so
E3061 lands on `a.maxon`'s declaration, although NTFS, which folds case, lists `a.maxon` first and ext4
lists in hash order.
```maxon
// --- file: a.maxon
export typealias Measure = int(0 to 100)

export function useInt(x Measure) returns Measure
	return x + 1
end 'useInt'

// --- file: B.maxon
export typealias Measure = float(0.0 to 1.0)

export function useFloat(x Measure) returns Measure
	return x
end 'useFloat'

// --- file: main.maxon
function main() returns ExitCode
	return trunc(useInt(41))
end 'main'
```
```maxoncstderr
error E3061: <fragment>:3:18: Duplicate typealias 'Measure'
```


<!-- test: crossfile-alias-same-underlying-different-range-still-legal -->
The guard the rule must not overreach into: two files of two directories, one name, two RANGES, both
unmarked. Each file's cast is checked against its own range, so both compile.
```maxon
// --- file: a/a.maxon
typealias Span = int(0 to 20)

export function fromA() returns ExitCode
	return 20 as Span
end 'fromA'

// --- file: b/b.maxon
typealias Span = int(0 to 4000)

export function fromB() returns ExitCode
	return 22 as Span
end 'fromB'

// --- file: main.maxon
function main() returns ExitCode
	return try a.fromA() + b.fromB() otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: third-file-resolves-to-the-nameable-declaration -->
A **third** file is what the two-file rule does not answer. `lib.maxon` names `Codepoint` and declares
none, and `app/main.maxon`'s unmarked `int(0 to 100)`, in another directory, is not a declaration it may name. The one declaration
`lib.maxon` may NAME is the library's public `Codepoint`, and that is the one it gets, so a legal `70000`
is accepted. `main.maxon` declares no `Integer` and means `lib.maxon`'s exported one, the only one it sees.
```maxon
// --- file: lib/lib.maxon
export function widen(c Codepoint) returns Integer
	return c / 1000
end 'widen'

export typealias Integer = int(i64.min to i64.max)
// --- file: app/main.maxon
typealias Codepoint = int(0 to 100)

function narrow(c Codepoint) returns lib.Integer
	return c
end 'narrow'

function main() returns ExitCode
	return try (lib.widen(70000) - narrow(28)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: third-file-runtime-guard-uses-the-nameable-declaration -->
The same collision through the door that emits CODE rather than a diagnostic: `big` is opaque, so
`widen`'s parameter is enforced by its ENTRY GUARD, and that guard reads its bounds through the
very lookup this rule fixes. Read from `main.maxon`'s `int(0 to 100)` instead, the program would die
`Range check failed: value outside typealias 'Codepoint'` on a value the alias `lib.maxon` can name
admits. A false panic would be the runtime form of the false rejection above. `main.maxon`'s bare
`Codepoint` is its own narrow one, so the conversion is `lib.maxon`'s, where the name means the library's
declaration. `Integer` is `lib.maxon`'s alone, and `main.maxon` names it bare.
```maxon
// --- file: lib/lib.maxon
export typealias Integer = int(i64.min to i64.max)

export function lift(n Integer) returns Codepoint
	return try n as Codepoint otherwise panic("out of range")
end 'lift'

export function widen(c Codepoint) returns Codepoint
	return c
end 'widen'

// --- file: app/main.maxon
typealias Codepoint = int(0 to 100)

function opaque(n lib.Integer) returns lib.Integer
	return n
end 'opaque'

function narrow(c Codepoint) returns lib.Integer
	return c
end 'narrow'

function main() returns ExitCode
	let big = opaque(70000)
	return try (((lib.widen(lib.lift(big)) / 1000) as lib.Integer) - narrow(28)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: error.file-private-alias-still-binds-in-its-own-file -->
The direction the rule must not overreach into: an author declaration beats the library's. `main.maxon`
declares `Codepoint` unmarked and sees no other author `Codepoint`, so `narrow`'s parameter means
`int(0 to 100)` **in `main.maxon`** — the library's declaration does not widen it. Only a file that sees
no author declaration resolves to the library's.
```maxon
// --- file: lib/lib.maxon
export function widen(c Codepoint) returns Integer
	return c
end 'widen'

export typealias Integer = int(i64.min to i64.max)
// --- file: app/main.maxon
typealias Codepoint = int(0 to 100)

function narrow(c Codepoint) returns lib.Integer
	return c
end 'narrow'

function main() returns ExitCode
	return (lib.widen(70000) + narrow(150)) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: app/specs/typealias-file-scope/error.file-private-alias-still-binds-in-its-own-file.maxon:16:29: Value 150 is outside the range of 'Codepoint' (int(0 to 100))
```

### ⛔⛔ AN ARM-SERVED DOOR RESOLVES ITS ALIAS IN THE *CALLEE'S* FILE, AND THE ANSWER HAS TO TRAVEL

Every door above resolves the alias where it was WRITTEN, so the site's file and the alias's file are
one. `Array.get`/`set`/`resize` are the exception: The compiler serves them from an ARM rather than a call, so
there is no callee entry to guard and the bound is fetched from `stdlib/Array.maxon`'s declaration and
applied at the CALL (`Parser.recordArmServedIndexRangeCheck`). The site carries the declaration it
resolved (`RangeCheckSite.aliasFilePath`), so the emitted check reads the callee file's alias rather than
one the CALLING file declares under the same name.

⛔ **A user program's own UNMARKED `typealias ElementIndex = int(0 to 3)` does not decide what
`stdlib/Array.maxon`'s `set` accepts**: on a 20-element array, `a.set(9, value: 42)` is legal.

<!-- test: a-contested-element-index-does-not-govern-the-array-door -->
`main.maxon` and `lib.maxon` each declare an unmarked `ElementIndex` over a range of their own, and
neither may reach `Array`'s. Index 9 is legal for `stdlib/Array.maxon`'s `int(0 to u64.max)` and illegal
for both user declarations, so a door reading either one refuses a legal program. Each file's own alias is
exercised beside it — `ownClamp(3)` and `libClamp()` — so the case cannot pass with directory-scoped
resolution disabled.
```maxon
// --- file: lib/lib.maxon
typealias ElementIndex = int(0 to 2)

export function libClamp() returns ExitCode
	let i = 2 as ElementIndex
	return i
end 'libClamp'

// --- file: main.maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias ElementIndex = int(0 to 3)

function ownClamp(i ElementIndex) returns ElementIndex
	return i
end 'ownClamp'

function main() returns ExitCode
	var a = IntArray.create(0)
	a.resize(20)
	try a.set(9, value: 42) otherwise ignore
	print("{try a.get(9) otherwise 0} {ownClamp(3)} {lib.libClamp()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42 3 2
```

<!-- test: error.a-contested-element-index-still-governs-its-own-file -->
The direction the rule must not overreach into — `error.unmarked-alias-still-binds-in-its-own-file`
one door over. `main.maxon`'s `ElementIndex` means `int(0 to 3)` for `main.maxon`'s OWN cast, even though the
same name does not reach `Array.get`. If this case stops being an error, resolution has stopped being by
file.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias ElementIndex = int(0 to 3)

function main() returns ExitCode
	var a = IntArray.create(0)
	a.resize(20)
	try a.set(9, value: 42) otherwise ignore
	let mine = 9 as ElementIndex
	print("{mine}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/typealias-file-scope/error.a-contested-element-index-still-governs-its-own-file.maxon:12:15: Value 9 is outside the range of 'ElementIndex' (int(0 to 3))
```


<!-- test: generic-alias-resolves-in-its-own-file -->
Each file declares `Slots` over its own element and pushes a value its own element permits, and each
`push` is checked against its own file's range. The answer is 55.

⚠ **THE TWO RANGES ARE DISJOINT, AND THAT IS WHAT MAKES THIS A TEST.** Written with a NARROW and a
WIDE range it passed against the broken compiler for half the possible fold orders — whichever file
wins, the wide element accepts the narrow file's value too, so only one of the two directions is
observable and the directory walk decides which. `int(0 to 100)` and `int(1000 to 2000)` admit none of
each other's values, so a name resolved to the wrong file is refused whichever file won.
```maxon
// --- file: high/high.maxon
export typealias High = int(1000 to 2000)

typealias Slots = Array with High

export function fromHigh() returns High
	var w = Slots.create(0)
	w.push(1500)
	return w.get(0)
end 'fromHigh'

// --- file: main.maxon
typealias Low = int(0 to 100)

typealias Slots = Array with Low

function main() returns ExitCode
	var w = Slots.create(0)
	w.push(40)
	return (((high.fromHigh() / 100) as Low) + (w.get(0))) as ExitCode
end 'main'
```
```exitcode
55
```


<!-- test: generic-alias-runtime-guard-uses-its-own-files-element -->
The RUNTIME half, and the dangerous one, because a wrong answer here compiles. The two `Bytes` differ only
through `Byte`, whose two declarations are two element types (`bytearray-element-size.md`), so the
instances are distinct and only the alias name is shared. `wide.maxon`'s own in-range `900` meets the guard
for its own `Byte`, not `main.maxon`'s `int(0 to u8.max)`. The answer is 209.

The two ranges are disjoint for the reason the case above states. The value reaching `push` here comes
from a PARAMETER and not a literal, so the guard it meets is the runtime one — which is what makes this
the form that compiles and then answers wrongly. Both `Byte`s are unmarked, so each file sees only its own.
```maxon
// --- file: wide/wide.maxon
typealias Byte = int(300 to 1000)

typealias Bytes = Array with Byte

export function wide(v Integer) returns Integer
	var b = Bytes.create(0)
	b.push(try v as Byte otherwise panic("out of range"))
	return b.get(0)
end 'wide'

export typealias Integer = int(i64.min to i64.max)

// --- file: main.maxon
typealias Byte = int(0 to u8.max)

typealias Bytes = Array with Byte

function main() returns ExitCode
	var b = Bytes.create(0)
	let two = 200 as Byte
	b.push(two)
	return try (b.get(0)) + ((wide.wide(900) / 100) as Byte) otherwise panic("out of range")
end 'main'
```
```exitcode
209
```


<!-- test: generic-alias-field-drops-through-its-own-files-element -->
The half a scoped parser alone does not buy: `Bag` names an `Array with String` in one file and an
`Array with Num` in the other, and each is a struct FIELD. A field's declared type is recorded by the
sweep as a bare `named("Bag")`, and the drop and clone cascades resolve that name with no reader file,
so a parser scoped on its own would route `Nums.items` — a buffer of integers — to the destructor of
an array of Strings and free each element as a pointer. Both halves have to land together, and the
leak gate plus the exit code are what say they did.
```maxon
// --- file: words/words.maxon
typealias Bag = Array with String

type Words
	export var items as Bag

	static function create() returns Words
		var b = Bag.create(0)
		b.push("hi")
		return Words{items: b}
	end 'create'
end 'Words'

export function wordCount() returns ElementIndex
	let w = Words.create()
	return w.items.count()
end 'wordCount'

// --- file: main.maxon
typealias Num = int(0 to 1000)

typealias Bag = Array with Num

type Nums
	export var items as Bag

	static function create() returns Nums
		var b = Bag.create(0)
		b.push(7)
		return Nums{items: b}
	end 'create'
end 'Nums'

function main() returns ExitCode
	let n = Nums.create()
	return try ((try n.items.get(0) otherwise 0) + (words.wordCount() as Num)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
8
```


<!-- test: agreeing-generic-alias-is-not-contested -->
The load-bearing negative: two files declare an unmarked `Counts` over ONE `Tally` declaration, so both
fold to ONE interned instance and the name is not contested at all. Nothing is scoped and nothing is
re-keyed, so every program whose generic aliases have exactly this shape keeps one instance and one set of
emitted symbols.
```maxon
// --- file: a/a.maxon
export typealias Tally = int(0 to 1000)

typealias Counts = Array with Tally

export function fromA() returns Tally
	var c = Counts.create(0)
	c.push(40)
	return c.get(0)
end 'fromA'

// --- file: main.maxon
typealias Counts = Array with a.Tally

function main() returns ExitCode
	var c = Counts.create(0)
	c.push(2)
	return try (a.fromA() + (c.get(0))) as ExitCode otherwise panic("a.fromA() + (c.get(0)) is not an exit code")
end 'main'
```
```exitcode
42
```


<!-- test: generic-alias-nested-inside-another-generic-alias -->
An alias whose ARGUMENT is a contested alias. `Grid` is spelled identically in both files, so both
declarations would intern to the one instance `Array with <the bare name "Slots">` and `Grid` would look like a
name they AGREE about — while its element denotes two different arrays. Resolving a declaration's
arguments against its own file splits `Grid` in two, which is what makes `Grid` contested in turn — so
the contest is a fixpoint and not a single walk.
```maxon
// --- file: high/high.maxon
export typealias High = int(1000 to 2000)

typealias Slots = Array with High

typealias Grid = Array with Slots

export function fromHigh() returns High
	var g = Grid.create(0)
	var row = Slots.create(0)
	row.push(1500)
	g.push(row)
	let back = g.get(0)
	return try back.get(0) otherwise 1000
end 'fromHigh'

// --- file: main.maxon
typealias Low = int(0 to 100)

typealias Slots = Array with Low

typealias Grid = Array with Slots

function main() returns ExitCode
	var g = Grid.create(0)
	var row = Slots.create(0)
	row.push(40)
	g.push(row)
	let back = g.get(0)
	return (((high.fromHigh() / 100) as Low) + (try back.get(0) otherwise 0)) as ExitCode
end 'main'
```
```exitcode
55
```


<!-- test: error.a-contested-alias-is-quoted-as-source-spells-it -->
A diagnostic names a declaration back at the author, and the compiler's contest mint (`Byte$300_1000`)
is a name NO SOURCE LINE HOLDS. The narrowing E3005 and the `otherwise` E3005 are worded in one place
and share the strip, so one alias prints one way whichever of the two an out-of-range value meets. Both
`Byte`s are unmarked, so each file sees only its own.
```maxon
// --- file: narrow/narrow.maxon
typealias Byte = int(0 to 255)

export function narrowByte() returns ExitCode
	let v = 5 as Byte
	return v
end 'narrowByte'

// --- file: main.maxon
typealias Byte = int(300 to 1000)

typealias Bytes = Array with Byte

function main() returns ExitCode
	var b = Bytes.create(0)
	let v = 500 as Byte
	b.push(v)
	let r = (try b.get(0) otherwise 0) / 100
	return (r as ExitCode) + narrowByte()
end 'main'
```
```maxoncstderr
error E3005: specs/typealias-file-scope/error.a-contested-alias-is-quoted-as-source-spells-it.maxon:19:11: otherwise value 0 is outside the range of 'Byte' (int(300 to 1000))
```


<!-- test: generic-alias-union-payload-drops-through-its-own-files-element -->
The union-payload twin of the field case: `Bag` names an `Array with String` in one file and an
`Array with Num` in the other, and each is a boxed union's PAYLOAD. A payload's declared type is
recorded by the same sweep, read by the same drop and deep-clone walks
(`unionPayloadsSupportDeepClone`), and so needs the same one-time resolution against its declaring
file. The payload is not BOUND here, and what this case is about is the DROP.

⭐ A generic-alias payload binds: `classifyUnionPayload` resolves a bare `named` through the same
generic-alias arm `declaredSlotType` has, and `specs/generic-types.md` binds one. What is deliberate here is
only the SCOPE: this case is the two-file one, and the reader-free walks are what it pins. Classified as the
instance it is, the payload is managed, the construct MOVES the array into the box, and the union's
`__destruct_<U>` cascade frees it. Both spellings exit 8 and neither leaks.
```maxon
// --- file: words/words.maxon
typealias Bag = Array with String

union WordBox
	empty
	filled(items Bag)
end 'WordBox'

export function words() returns ExitCode
	var b = Bag.create(0)
	b.push("hi")
	let w = WordBox.filled(b)
	return match w 'm'
		empty gives 0
		filled gives 1
	end 'm'
end 'words'

// --- file: main.maxon
typealias Num = int(0 to 1000)

typealias Bag = Array with Num

union NumBox
	empty
	filled(items Bag)
end 'NumBox'

function main() returns ExitCode
	var b = Bag.create(0)
	b.push(7)
	let n = NumBox.filled(b)
	let mine = match n 'm'
		empty gives 0
		filled gives 7
	end 'm'
	return try mine + words.words() otherwise panic("out of range")
end 'main'
```
```exitcode
8
```


<!-- test: third-file-resolves-a-contested-generic-alias-to-the-nameable-one -->
<!-- skip: language difference: modules are Go's, so an unmarked declaration is its module's alone and an export reaches the tree of its module's parent, where maxon's unmarked declaration reaches its directory's subtree and its export the whole project (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
The generic twin of `third-file-resolves-to-the-nameable-declaration`, and the case that pins the whole
visibility tier: `lib/main.maxon` declares no `Slots` and sees two, `priv.maxon`'s at the root and
`lib/shared.maxon`'s in its own directory, and it resolves to its own directory's. Its
`push(1500)` meets `lib`'s `int(1000 to 2000)`, while `priv.maxon`, outside `lib/` and so blind to
`lib`'s `Slots`, means its own `int(0 to 100)`.
```maxon
// --- file: lib/shared.maxon
typealias Elem = int(1000 to 2000)

typealias Slots = Array with Elem

// --- file: priv.maxon
typealias Elem = int(0 to 100)

typealias Slots = Array with Elem

function fromPriv() returns ExitCode
	let w = Slots.create(0)
	w.push(40)
	return try w.get(0) otherwise 0
end 'fromPriv'

// --- file: lib/main.maxon
function main() returns ExitCode
	let w = Slots.create(0)
	w.push(1500)
	let high = (try w.get(0) otherwise 1000) / 100
	return (high as ExitCode) + fromPriv()
end 'main'
```
```exitcode
55
```


<!-- test: error.cross-file-generic-alias-cycle-is-a-type-cycle -->
<!-- skip: language difference: modules are Go's, so an unmarked declaration is its module's alone and an export reaches the tree of its module's parent, where maxon's unmarked declaration reaches its directory's subtree and its export the whole project, and a typealias is its module's, where maxon's E3091 for a cycle through type arguments rests on two files of a directory declaring its names (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
⛔ **A CYCLE THROUGH A CONTESTED ARGUMENT IS A TYPE CYCLE.** The mint a contested argument gets is derived
from that argument's instance, so each pass of the contest adds one nesting level — bounded on an acyclic
declaration graph by its depth, and unbounded on a cyclic one. `a.maxon` closes a cycle between its own
`P` and `Q`, and the contest does not converge.

⚠ **THE CYCLE WALK CANNOT CATCH IT.** `buildInstanceArgGraph` gives a `named`
argument whose name is contested no edge, and `P` and `Q` each mean a different type in `a.maxon` and in
`main.maxon` — so the graph has no edge through either, though the program cycles as soon as each file's
declarations are read as that file's own. The non-convergence IS the detection.
```maxon
// --- file: a/a.maxon
typealias P = Array with Q

typealias Q = Array with P

export function fromA() returns ExitCode
	return 1
end 'fromA'

// --- file: main.maxon
typealias High = int(1000 to 2000)

typealias P = Array with High

typealias Q = Array with P

function main() returns ExitCode
	var q = Q.create(0)
	return fromA() + (q.count() as ExitCode)
end 'main'
```
```maxoncstderr
error E3091: a/<fragment>:3:11: typealias 'P' forms a type cycle: its type arguments refer back to 'P'
```

<!-- test: error.cross-file-generic-alias-cycle-through-one-contested-name -->
A cycle through exactly one contested name. `a.maxon` closes `A` and `B` over each other and `main.maxon` declares
its own `B`, so `B` is the only contested name in the loop. The cycle is reported against the declaration in
`a.maxon`, whichever order the files and declarations are read in.
```maxon
// --- file: a/a.maxon
typealias A = Array with B

typealias B = Array with A

export function fromA() returns ExitCode
	return 1
end 'fromA'

// --- file: main.maxon
typealias High = int(1000 to 2000)

typealias B = Array with High

function main() returns ExitCode
	var b = B.create(0)
	return try a.fromA() + (b.count() as ExitCode) otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2012: a/specs/typealias-file-scope/error.cross-file-generic-alias-cycle-through-one-contested-name.maxon:5:26: Circular typealias dependency: A -> B -> A
```


<!-- test: per-instance-alias-on-a-contested-generic-alias -->
<!-- skip: ranged typealiases in a generic type are not supported in minimaxon: each instance has a type of its own -->
`W.Idx` is a PER-INSTANCE alias, whose identity is keyed on the instance-alias NAME — so on a `W` two
files declare differently it asks the very question the file-less door refuses. The prefix is a source spelling and every caller resolving one has a reading file, so it is resolved as
that file means it; the two callers that structurally cannot (the coercion authority, which is handed two
names, and the file-less type erasure) resolve as a stranger would.
```maxon
// --- file: wrap/wrap.maxon
export type Wrapper uses T
	// TODO: ranged typealiases in a generic type are not supported in minimaxon: each instance has a type of its own
	export typealias Idx = int(0 to u64.max)
	export var value as T
	export var tag as Idx

	export static function create(value T) returns Self
		return Self{value: value, tag: 0}
	end 'create'

	export function getTag() returns Idx
		return self.tag
	end 'getTag'
end 'Wrapper'

// --- file: a/a.maxon
typealias Elem = int(0 to 100)

typealias W = Wrapper with Elem

export function fromA() returns ExitCode
	let w = W.create(5)
	return w.getTag() as ExitCode
end 'fromA'

// --- file: main.maxon
typealias Elem = int(1000 to 2000)

typealias W = Wrapper with Elem

function takes(i W.Idx) returns ExitCode
	return i as ExitCode
end 'takes'

function main() returns ExitCode
	let w = W.create(1500)
	return takes(w.getTag()) + fromA()
end 'main'
```
```exitcode
0
```

<!-- test: contested-generic-alias-as-a-type-argument-is-not-a-panic -->
⛔ **A generic instance's TYPE ARGUMENT is not a declared SLOT, and `settleGenericAliasContest` rewrites
slots.** `Box with Bag` is interned once, by whichever pass first met it — the declaration SWEEP, which
runs before any contest can be known — so its argument stays a bare `named("Bag")`. The settle then
re-interns each declaration SCOPED, and the registry is append-only, so the pre-settle instance survives
beside its two scoped replacements and every whole-program walk over `instancesOfBase` still meets it,
including `isManagedOpaqueTypeParamField` and `noteDestructorUsage`'s opaque-element drop rooting. A
superseded spelling classifies NOTHING (`genericAliasSpellingIsSuperseded`), so the shared body's
reassignment drops what each file's own declarations make the box own, identical to the single-file
program's, and the run exits clean.
```maxon
// --- file: aboxdef/aboxdef.maxon
export type Box uses T
	export var value as T

	export static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'

	export function swap(mutates self, v T) where T implements Copyable
		self.value = v.clone()
	end 'swap'
end 'Box'

// --- file: bhigh/bhigh.maxon
typealias High = int(1000 to 2000)

typealias Bag = Array with High

typealias BB = aboxdef.Box with Bag

export function fromHigh() returns Integer
	var b = Bag.create(0)
	b.push(1500)
	let box = BB.create(b)
	return 1 if box.value.count() == 1 else 0
end 'fromHigh'

export typealias Integer = int(i64.min to i64.max)
// --- file: cmain.maxon
typealias Low = int(0 to 100)

typealias Bag = Array with Low

typealias BB = aboxdef.Box with Bag

function main() returns ExitCode
	var b = Bag.create(0)
	b.push(40)
	var box = BB.create(b)
	box.swap(Bag.create(0))
	return try bhigh.fromHigh() - 1 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: error.contested-generic-alias-at-the-opaque-copy-gate -->
<!-- skip: language difference: a generic body is checked once against its bounds, never per instance, so what its bounds do not give is refused in the body (docs/DIFFERENCES.md: Generics are checked once against their bounds, never per instantiation) -->
<!-- tier: stdlib -->
The twin of the case above at the OTHER reader-free classifier: `typeSupportsDeepClone` carries the identical
`isGenericAlias → genericAliasInstance` arm, and `requireOpaqueArrayCopyable` drives it over the same
`instancesOfBase` walk. A superseded spelling refuses nothing, so the refusal that stands is the one the live instantiations earn — the
`Bag` whose element is an OS handle genuinely has no `copyFunc`, while the `int(0 to 100)` spelling in
`cmain.maxon` is a byte blit and earns nothing.

⛔ **THE UNCOPYABLE ELEMENT IS AN OS HANDLE.** What this case pins is the CONTESTED-ALIAS arm not panicking
out of a file-less door; the refusal is only the observable that proves the arm was walked. A
managed-element array is deep-cloneable (it has a per-instance one-argument cloner thunk), so the observable
is the residue the gate always refuses — an OS handle, which cannot be deep-copied by anything.

⚠ **THE REFUSAL IS THE LIBRARY'S, AND BLAME GIVES IT THE USER'S SPAN** — `arr.clone()` is the library's own
declaration, so this program is refused by the
OPAQUE copy gate inside that body rather than by the concrete gate at the call, and the sentence printed is
the opaque one. What the refusal is POSITIONED at is the user's own instantiation, with `stdlib/Array.maxon`'s
line kept as a `note:`; `specs/array-conditional-conformance-withheld.md` explains that relocation and
the blame edge once, for every case it touches.
```maxon
// --- file: acontainer/acontainer.maxon
export type Container uses Element
	typealias ElementArray = Array with Element
	export var items as ElementArray

	export static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	export function push(item Element)
		self.items.push(item)
	end 'push'

	export function duplicate() returns Self
		return Self{items: self.items.clone()}
	end 'duplicate'
end 'Container'

// --- file: bhandles/bhandles.maxon
export type Handle
	export var f as __ManagedFile

	export static function create(f __ManagedFile) returns Self
		return Self{f: f}
	end 'create'
end 'Handle'

typealias Bag = Array with Handle

typealias NestedContainer = Container with Bag

export function useHandles() returns Integer
	var sa = Bag.create(0)
	sa.push(Handle.create(try __ManagedFile.openRead(b"DATA.BIN".managed) otherwise return 0))
	var nc = NestedContainer.create()
	nc.push(sa)
	return 1
end 'useHandles'

export typealias Integer = int(i64.min to i64.max)
// --- file: cmain.maxon
typealias Low = int(0 to 100)

typealias Bag = Array with Low

typealias NestedContainer = Container with Bag

function main() returns ExitCode
	var sa = Bag.create(0)
	sa.push(7)
	var nc = NestedContainer.create()
	nc.push(sa)
	var dup = nc.duplicate()
	return useHandles() - 1
end 'main'
```
```maxoncstderr
error E2015: bhandles/<fragment>:31:11: Unsupported: `slice` COPIES each element of an `Array with <type parameter>` field, but this generic type is instantiated with a type whose managed element cannot be deep-cloned — a compiler-owned aggregate (`__ManagedFile`), a base-struct-less generic instance with no runtime copy of its own, an ELEMENT held at an interface type (an element slot is one machine word and a fat pointer is two), or a generic instance that owns one of those. String / struct / boxed-union / container (`Array with int`, `List with String`, `Array with (Array with String)`) / trivial instantiations, a record holding an interface-typed FIELD, and a declared generic's instance whose own substituted fields are all deep-cloneable (`Box with String`), ARE supported.
note: stdlib/Array.maxon:83:32: raised inside the library, on behalf of the construct above
```

<!-- test: contested-generic-alias-argument-that-owns-heap-is-not-co-owned-trivial -->
⛔⛔ **A SUPERSEDED SPELLING MUST CLASSIFY NOTHING AT *EVERY* REFUSING ARGUMENT DOOR.** The pre-settle
`Box with named("N0")` orphan stays in the by-base bucket, and `anyInstanceTypeArgHasKind` is an OR, so a
vote from it would be a kind no live instantiation has. Every LIVE instantiation of `Box` here OWNS a
String, and `v1.swap(…)` runs to exit 0 — as does the
byte-identical program whose second file spells its aliases `M0`/`M1`, and the INLINE
`Box with (Box with S0)` spelling of this very program.
```maxon
// --- file: adef/adef.maxon
export type S0
	export var s as String

	export static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'S0'

export type S1
	export var s as String

	export static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'S1'

export type Box uses T
	export var value as T

	export static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'

	export function swap(mutates self, v T) where T implements Copyable
		self.value = v.clone()
	end 'swap'
end 'Box'

// --- file: bother/bother.maxon
typealias N0 = adef.Box with adef.S1

typealias N1 = adef.Box with N0

export function useOther() returns Integer
	var w1 = N1.create(N0.create(adef.S1.make("other")))
	w1.swap(N0.create(adef.S1.make("other2")))
	return 1
end 'useOther'

export typealias Integer = int(i64.min to i64.max)
// --- file: cmain.maxon
typealias N0 = adef.Box with adef.S0

typealias N1 = adef.Box with N0

function main() returns ExitCode
	let v0 = N0.create(adef.S0.make("x"))
	var v1 = N1.create(v0)
	v1.swap(N0.create(adef.S0.make("y")))
	return try bother.useOther() - 1 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: contested-generic-alias-argument-that-owns-heap-agrees-with-the-inline-spelling -->
The control that makes the case above a statement about AGREEMENT rather than about one spelling: the
same three files with the outer box spelled INLINE, so no `Box with named("N0")` is ever interned and
no orphan exists. It compiles, so the alias spelling must too — a refusal of only one spelling would be a
disagreement, not a policy.
```maxon
// --- file: adef/adef.maxon
export type S0
	export var s as String

	export static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'S0'

export type S1
	export var s as String

	export static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'S1'

export type Box uses T
	export var value as T

	export static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'

	export function swap(mutates self, v T) where T implements Copyable
		self.value = v.clone()
	end 'swap'
end 'Box'

// --- file: bother/bother.maxon
typealias N0 = adef.Box with adef.S1

typealias N1 = adef.Box with (adef.Box with adef.S1)

export function useOther() returns Integer
	var w1 = N1.create(N0.create(adef.S1.make("other")))
	w1.swap(N0.create(adef.S1.make("other2")))
	return 1
end 'useOther'

export typealias Integer = int(i64.min to i64.max)
// --- file: cmain.maxon
typealias N0 = adef.Box with adef.S0

typealias N1 = adef.Box with (adef.Box with adef.S0)

function main() returns ExitCode
	var v1 = N1.create(N0.create(adef.S0.make("x")))
	v1.swap(N0.create(adef.S0.make("y")))
	return try bother.useOther() - 1 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: tuple-alias-over-a-contested-generic-alias -->
⛔⛔ **A USER-DECLARED TUPLE `typealias` HAS AN HONEST DECLARING FILE, AND ITS ELEMENTS RESOLVE THERE.** A
tuple's canonical name is keyed on its ELEMENT types. The STRANGER convention (`CompilerOwnedDeclFilePath`)
is right for a compiler-SYNTHESIZED tuple, which is declared in no file, and wrong for one the source wrote a
`typealias` for, so `adef.maxon`'s `Pair = (Bag, Num)` is interned over `adef.maxon`'s own `Bag`.

`adef.maxon` constructs its own `Keeper.p` from its own `Pair`: each file's tuple alias is keyed on the
element types that file's own names denote.

⚠ The two files' `(Bag, Num)` are two DIFFERENT tuple types, which is what the language says: `Bag` denotes different things in them. A tuple stays STRUCTURAL where the spellings agree —
per-file resolution then lands on identical element types and therefore on one canonical name.
```maxon
// --- file: adef/adef.maxon
export typealias Num = int(0 to 125)

typealias Bag = Array with Num

typealias Pair = (Bag, Num)

public type Keeper
	var p as Pair

	export static function make() returns Self
		var b = Bag.create(0)
		b.push(7)
		return Self{p: (b, 1)}
	end 'make'

	function first() returns Num
		return try self.p.0.get(0) otherwise 0
	end 'first'
end 'Keeper'

export function useA() returns Num
	return Keeper.make().first()
end 'useA'

// --- file: bother/bother.maxon
typealias Bag = Array with String

export function useB() returns Integer
	var b = Bag.create(0)
	b.push("x")
	return b.count()
end 'useB'

export typealias Integer = int(i64.min to i64.max)
// --- file: cmain.maxon
function main() returns ExitCode
	return try ((adef.useA() as bother.Integer) + bother.useB()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

<!-- test: contested-generic-alias-in-a-cross-file-return-type -->
<!-- skip: language difference: modules are Go's, so an unmarked declaration is its module's alone and an export reaches the tree of its module's parent, where maxon's unmarked declaration reaches its directory's subtree and its export the whole project (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
**A CROSS-FILE RETURN TYPE SPELLED WITH A CONTESTED GENERIC ALIAS RESOLVES IN THE CALLEE'S FILE, AND
THIS CASE EXISTS TO KEEP IT THAT WAY.** `makeBag` returns `StringArray`, and the CALLER is itself a
contestant that means something else by that name — the shape that would bite hardest if the return
type were resolved against the reader's file. The caller's alias is unmarked in `app/`, so `adef.maxon`, at
the root, sees only the library's `StringArray`; the library takes no part in ambiguity, so the caller's bare name is its
own `Array with Num`. `ProgramSignatures.funcReturnDeclFiles` is the per-callee declaring-file index that
decides it, and `copyFreeFunctionSweepEntries` carries it across a contest refile; nothing else pins
either, so a regression in them would be silent.

The element type is what discriminates: `theirs.get(1)` is a `String` only if `StringArray` meant the
library's `Array with String`. Had it resolved against `cmain.maxon`, the element would be a `Num`, and
neither the `otherwise ""` nor the `byteLength()` would compile.
```maxon
// --- file: adef.maxon
function makeBag() returns StringArray
	let b = StringArray.create(0)
	b.push("four")
	b.push("nine")
	return b
end 'makeBag'

// --- file: app/cmain.maxon
typealias Num = int(0 to 125)

typealias StringArray = Array with Num

function main() returns ExitCode
	let mine = StringArray.create(0)
	mine.push(4)
	let theirs = makeBag()
	let word = try theirs.get(1) otherwise ""
	return (word.byteLength() * 20 + mine.count() * 11) as ExitCode
end 'main'
```
```exitcode
91
```

<!-- test: a-caller-writes-its-own-generic-alias-beside-an-exported-one -->
A CALLER that declares its own `Bag` while it sees `adef.maxon`'s exported one writes the bare name for its
own: `Bag` in `cmain.maxon` is the `Array with String`, and the exported one reaches it through `makeBag`.
```maxon
// --- file: adef/adef.maxon
export typealias Num = int(0 to 125)

export typealias Bag = Array with Num

export function makeBag() returns Bag
	var b = Bag.create(0)
	b.push(4)
	b.push(9)
	return b
end 'makeBag'

// --- file: cmain.maxon
typealias Bag = Array with String

function main() returns ExitCode
	var mine = Bag.create(0)
	mine.push("x")
	let theirs = adef.makeBag()
	return try ((try theirs.get(1) otherwise 0) * 10 + (mine.count() as adef.Num)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
91
```

<!-- test: tuple-alias-over-a-contested-generic-alias-either-order -->
⭐⭐ **THE RULE ABOVE IS A STATEMENT ABOUT THE PROGRAM, NOT ABOUT THE FILESYSTEM, AND THIS IS THE CASE
THAT SAYS SO.** The tuple rule keys a SWEEP-minted spelling per (spelling, file), and the
first file to mint one keeps the unsuffixed key — so *which* file that is comes off the fold order,
which is `Directory.list` order, which is NTFS index order on Windows and APFS hash order on macOS.
A cure whose answer moved with that would be the same wrong answer wearing
a different hat.

Both files here declare their OWN `Bag` and their OWN tuple over it, and each constructs its own
field — so whichever folds first, the other is the one that would fail. `zdef`/`abother` sort the
opposite way to `adef`/`bother` above, which is what makes the pair a two-order test rather than one
program written twice.

Both orders answer 72, and the emitted symbol sets are identical between them —
the ordinal never reaches a name anything renders or emits, because `sweepScopedTupleName` returns
early once `allFilesFolded` and every name crossing out of the index is canonicalized past it.
```maxon
// --- file: abother/abother.maxon
typealias Bag = Array with String

typealias Pair = (Bag, int)

public type Holder
	var q as Pair

	export static function make() returns Self
		var b = Bag.create(0)
		b.push("xy")
		return Self{q: (b, 1)}
	end 'make'

	function first() returns String
		return (try self.q.0.get(0) otherwise "").clone()
	end 'first'
end 'Holder'

export function useB() returns Integer
	return Holder.make().first().count()
end 'useB'

export typealias Integer = int(i64.min to i64.max)
// --- file: cmain.maxon
function main() returns ExitCode
	return try (zdef.useA() * 10 + abother.useB()) as ExitCode otherwise panic("out of range")
end 'main'

// --- file: zdef/zdef.maxon
typealias Num = int(0 to 125)

typealias Bag = Array with Num

typealias Pair = (Bag, int)

public type Keeper
	var p as Pair

	export static function make() returns Self
		var b = Bag.create(0)
		b.push(7)
		return Self{p: (b, 1)}
	end 'make'

	function first() returns Num
		return try self.p.0.get(0) otherwise 0
	end 'first'
end 'Keeper'

export function useA() returns abother.Integer
	return Keeper.make().first()
end 'useA'
```
```exitcode
72
```

<!-- test: two-directories-tuple-alias-of-one-name-resolves-in-its-own-file -->
⛔⛔ **A TUPLE `typealias` MUST MEAN WHAT ITS OWN FILE MEANS BY IT, AND THE REGISTRY THAT ANSWERS FOR IT
HOLDS ONE ROW PER BARE NAME.** `ProgramSignatures.tupleAliases` is a
`Map with (ByteArray, DeclaredTupleAlias)` keyed on the BARE NAME, and `writeTupleAlias` `upsert`s into
it — one row per name, LAST-WINS — so the declaration the fold reached last owns the name for the whole
program. `tupleAliasTargetInAnyFile` then reads that single row and is handed NO READING FILE at all, so
a reference from the other declaring file is answered with a stranger's tuple.

Two declarations of `Pair` over DIFFERENT tuples that no file sees both of are legal — `a/`'s unmarked
one is invisible outside `a/`, and `z/`'s outside `z/` — so what the
bare row costs is the LOSER's own legal program, the same trade every contest case in this file refuses.

This one drives the SWEEP-REPAIR door: `a/`'s `Pair` is declared BELOW its use, so the declaration
sweep records a bare `named` and `resolveNamedAlias` is what resolves it afterwards. `useGamma()` is
called first, so the right answer prints `gamma x y` before `alpha 7`.

Each use resolves `Pair` in its own file, whichever file folds last, so `a` is `a/m-alpha.maxon`'s tuple.
```maxon
// --- file: a/a-main.maxon
function main() returns ExitCode
	z.useGamma()
	let a = relayA()
	print("alpha {try a.0 - a.1 otherwise panic("out of range")}\n")
	return 0
end 'main'

// --- file: a/m-alpha.maxon
function relayA() returns Pair
	return (9, 2)
end 'relayA'

typealias Pair = (int, int)

// --- file: z/z-gamma.maxon
typealias Pair = (String, String)

export function useGamma()
	let g = makeGamma()
	print("gamma {g.0} {g.1}\n")
end 'useGamma'

function makeGamma() returns Pair
	return ("x", "y")
end 'makeGamma'
```
```exitcode
0
```
```stdout
gamma x y
alpha 7
```

<!-- test: two-directories-tuple-alias-of-one-name-crosses-as-a-parameter -->
⭐ **THE SAME ONE-ROW REGISTRY ANSWERS A PARAMETER TYPE, AND A READER THAT DECLARES NO `Pair` AT ALL
HAS TO GET THE CALLEE'S.** `parseTypeReference` is the second door onto `tupleAliasTargetInAnyFile`,
and it asks the same fileless question, so `relayA`'s own parameter `p Pair` is typed by whichever
file folded last rather than by `a/m-alpha.maxon`, which declares it. `a/a-main.maxon` declares no `Pair`
and only passes one across — it is the innocent third file, and it cannot be the one that decides.

The literal `(4, 1)` is what discriminates: `p.0 - p.1` is arithmetic only if `Pair` meant
`a/m-alpha.maxon`'s `(int, int)`, and the difference reaches the exit code.

`a/m-alpha.maxon` does arithmetic on its own tuple.
```maxon
// --- file: a/a-main.maxon
function main() returns ExitCode
	z.useGamma()
	return relayA((4, 1))
end 'main'

// --- file: a/m-alpha.maxon
function relayA(p Pair) returns ExitCode
	return try (p.0 - p.1) as ExitCode otherwise panic("out of range")
end 'relayA'

typealias Pair = (int, int)

// --- file: z/z-gamma.maxon
typealias Pair = (String, String)

export function useGamma()
	let g = makeGamma()
	print("gamma {g.0} {g.1}\n")
end 'useGamma'

function makeGamma() returns Pair
	return ("x", "y")
end 'makeGamma'
```
```exitcode
3
```
```stdout
gamma x y
```

<!-- test: two-directories-tuple-alias-of-one-name-resolves-in-its-own-file-either-order -->
⭐⭐ **An UNMARKED TUPLE ALIAS IS A STATEMENT ABOUT THE PROGRAM, NOT ABOUT THE FILESYSTEM, AND THIS
IS THE CASE THAT SAYS SO.** The fold walks `Directory.list` order — NTFS index order on Windows, APFS
hash order on macOS — so a one-row last-wins registry hands a different file
the name on a different host, and a cure that only happened to pick the right row would be the same
wrong answer wearing a different hat. This is the program above with the two ALIAS-DECLARING files'
directories and sort prefixes swapped, so the `(int, int)` file is the one sorting last; the answer must
not move.

⚠ The directory names and the `a-`/`m-`/`z-` prefixes are load-bearing in all three of these programs.
Renaming one changes which declaration currently wins and is what this pair exists to hold fixed.

Both orders give the same answer: each file's `Pair` means its own tuple, whichever file sorts last.
```maxon
// --- file: z/a-main.maxon
function main() returns ExitCode
	m.useGamma()
	let a = relayA()
	print("alpha {try a.0 - a.1 otherwise panic("out of range")}\n")
	return 0
end 'main'

// --- file: m/m-gamma.maxon
typealias Pair = (String, String)

export function useGamma()
	let g = makeGamma()
	print("gamma {g.0} {g.1}\n")
end 'useGamma'

function makeGamma() returns Pair
	return ("x", "y")
end 'makeGamma'

// --- file: z/z-alpha.maxon
function relayA() returns Pair
	return (9, 2)
end 'relayA'

typealias Pair = (int, int)
```
```exitcode
0
```
```stdout
gamma x y
alpha 7
```

<!-- test: two-directories-tuple-alias-of-one-name-owns-heap-in-every-declared-position -->
⭐⭐ **ADMITTING THE PROGRAM ABOVE PUTS A CONTESTED TUPLE ALIAS IN FRONT OF THE MEMORY
CLASSIFIERS FOR THE FIRST TIME, AND THIS IS THE CASE THAT SAYS WHAT THEY MUST ANSWER.** The three cases
above resolve a contested `Pair` in a RETURN type and a PARAMETER — positions where a wrong answer is a
diagnostic. Every other position a tuple alias can hold reaches OWNERSHIP instead: a struct FIELD's drop
cascade, an `Array` ELEMENT's `element_destroy` stamp, a union PAYLOAD's release, and a generic type's
opaque `T` field, whose drop is gated on `ProgramSignatures.typeArgIsOwned` over the instances of its base.
There a wrong tuple is a LEAK or a DOUBLE FREE and not a message — `(int, int)` owns no heap and
`(String, String)` owns two records — so the answer is unobservable in the output and the suite stays
green either way. **The leak gate is what makes it observable: a missed release is exit 101, and this case
pins `0`.**

⚠ **THE TWO FILES DISAGREE ABOUT WHETHER `Pair` OWNS HEAP AT ALL, WHICH IS WHAT MAKES ONE ANSWER
REACHABLE PER ORDER.** Whichever declaration the fold reaches last owns the bare row, so one of the two
files is always the one a whole-program reading would answer wrongly — the scalar file's tuple released
through the String tuple's destructor (two integers decref'd as pointers), or the String file's released
through the scalar's (`__mm_decref` alone, and both records stranded). Neither is what this asserts.

⭐ **`Pair` IS DECLARED BELOW THE DECLARATIONS THAT NAME IT, DELIBERATELY — AND ITS CONTAINER ALIASES ARE
NOT.** A `typealias` the sweep has already read in the reader's own file is resolved at the declaration
sweep; one it has not is recorded as a bare `named` and repaired by the read doors, and only that second
shape reaches a classifier as an unresolved alias spelling. `type HolderA`, `union SlotA` and
`alphaSide` all sit ABOVE `typealias Pair`, so the FIELD, the PAYLOAD and the values are swept bare and
are what this case exercises.

⚠ **`PairsA` AND `BoxA` SIT *BELOW* `Pair`, SO THE GENERIC TYPE ARGUMENT HERE IS ALREADY RESOLVED WHEN
IT IS INTERNED — THIS CASE DOES NOT REACH THAT DOOR.** `Array with Pair` and `Box with Pair` are read
after `Pair` is in the reader's own file, so the instance is interned over the tuple's own `structRef`
and never over the alias spelling. The door where a type ARGUMENT arrives as an unresolved `named` is
`two-directories-tuple-alias-of-one-name-as-a-generic-type-argument` below, which orders those two
declarations the other way round for exactly that reason. Read the pair together: this case owns the
field, the payload and the element VALUES; that one owns the interned type ARGUMENT.

⚠ Resolved per file, the program compiles, and the contested program's binary is **byte-identical** to
the control with one alias renamed. That identity is the
property, and it is the reason a wrong answer cannot hide: the type check and the drop cascade read the
SAME resolution (`declaredSlotType`), so a tuple wrong enough to leak is refused instead.

⚠ **THE CLONE SIDE IS HERE BECAUSE THE DROP SIDE IS.** `managedNameDropCallee` and
`managedNameCascadeStrategy` are duals by contract — a value one routes must be a value the other can
route — so a case that released a contested tuple without also COPYING one would pin half of a pair
whose halves are required to agree. `xs.clone()` and `h.clone()` are that half: the array's
per-element copy and the struct's field copy, each of which must build a fresh record for the String
tuple and a plain word copy for the scalar one.

```maxon
// --- file: a-main.maxon
function main() returns ExitCode
	zgamma.gammaSide()
	malpha.alphaSide()
	return 0
end 'main'

// --- file: bbox/b-box.maxon
export type Box uses T
	export var item as T

	export static function create(item T) returns Box where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Box'

// --- file: malpha/m-alpha.maxon
type HolderA
	export var p as Pair

	static function create() returns HolderA
		return Self{p: (9, 2)}
	end 'create'
end 'HolderA'

union SlotA
	empty
	some(v Pair)
end 'SlotA'

export function alphaSide()
	let h = HolderA.create()
	var xs = PairsA.create(0)
	xs.push((4, 1))
	let e = xs.get(0)
	let b = BoxA.create((6, 3))
	let s = SlotA.some((8, 5))
	let ys = xs.clone()
	let e2 = try ys.get(0) otherwise return
	let h2 = h.clone()
	let sv = match s 'm'
		empty gives 0 as Count
		some(v) gives try v.0 - v.1 otherwise panic("out of range")
	end 'm'
	print("alpha {try h.p.0 - h.p.1 otherwise panic("out of range")} {try e.0 - e.1 otherwise panic("out of range")} {try b.item.0 - b.item.1 otherwise panic("out of range")} {sv} {try e2.0 - e2.1 otherwise panic("out of range")} {try h2.p.0 - h2.p.1 otherwise panic("out of range")}\n")
end 'alphaSide'

typealias Pair = (Count, Count)

typealias PairsA = Array with Pair

typealias BoxA = bbox.Box with Pair

// --- file: zgamma/z-gamma.maxon
type HolderG
	export var p as Pair

	static function create() returns HolderG
		return Self{p: ("a", "b")}
	end 'create'
end 'HolderG'

union SlotG
	empty
	some(v Pair)
end 'SlotG'

export function gammaSide()
	let h = HolderG.create()
	var xs = PairsG.create(0)
	xs.push(("c", "d"))
	let e = xs.get(0)
	let b = BoxG.create(("e", "f"))
	let s = SlotG.some(("g", "h"))
	let ys = xs.clone()
	let e2 = try ys.get(0) otherwise return
	let h2 = h.clone()
	let sv = match s 'm'
		empty gives ""
		some(v) gives v.0.clone()
	end 'm'
	print("gamma {h.p.0}{h.p.1} {e.0}{e.1} {b.item.0}{b.item.1} {sv} {e2.0}{e2.1} {h2.p.0}{h2.p.1}\n")
end 'gammaSide'

typealias Pair = (String, String)

typealias PairsG = Array with Pair

typealias BoxG = bbox.Box with Pair
```
```exitcode
0
```
```stdout
gamma ab cd ef g cd ab
alpha 7 3 3 3 3 7
```

<!-- test: two-directories-tuple-alias-of-one-name-owns-heap-in-every-declared-position-either-order -->
⭐ **THE SAME PROGRAM WITH THE TWO ALIAS-DECLARING FILES' SORT PREFIXES SWAPPED**, so the file whose
`Pair` owns NO heap is the one sorting last and holding the bare row. The pair exists for the reason every
other either-order pair in this file does: the fold walks `Directory.list` order, so half a pair measures
the ticket that happened to win rather than the rule. Here it also swaps WHICH DIRECTION a whole-program
reading fails in — one order strands two String records, the other releases two integers as pointers —
and the answer must not move.

```maxon
// --- file: a-main.maxon
function main() returns ExitCode
	mgamma.gammaSide()
	zalpha.alphaSide()
	return 0
end 'main'

// --- file: bbox/b-box.maxon
export type Box uses T
	export var item as T

	export static function create(item T) returns Box where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Box'

// --- file: mgamma/m-gamma.maxon
type HolderG
	export var p as Pair

	static function create() returns HolderG
		return Self{p: ("a", "b")}
	end 'create'
end 'HolderG'

union SlotG
	empty
	some(v Pair)
end 'SlotG'

export function gammaSide()
	let h = HolderG.create()
	var xs = PairsG.create(0)
	xs.push(("c", "d"))
	let e = xs.get(0)
	let b = BoxG.create(("e", "f"))
	let s = SlotG.some(("g", "h"))
	let ys = xs.clone()
	let e2 = try ys.get(0) otherwise return
	let h2 = h.clone()
	let sv = match s 'm'
		empty gives ""
		some(v) gives v.0.clone()
	end 'm'
	print("gamma {h.p.0}{h.p.1} {e.0}{e.1} {b.item.0}{b.item.1} {sv} {e2.0}{e2.1} {h2.p.0}{h2.p.1}\n")
end 'gammaSide'

typealias Pair = (String, String)

typealias PairsG = Array with Pair

typealias BoxG = bbox.Box with Pair

// --- file: zalpha/z-alpha.maxon
type HolderA
	export var p as Pair

	static function create() returns HolderA
		return Self{p: (9, 2)}
	end 'create'
end 'HolderA'

union SlotA
	empty
	some(v Pair)
end 'SlotA'

export function alphaSide()
	let h = HolderA.create()
	var xs = PairsA.create(0)
	xs.push((4, 1))
	let e = xs.get(0)
	let b = BoxA.create((6, 3))
	let s = SlotA.some((8, 5))
	let ys = xs.clone()
	let e2 = try ys.get(0) otherwise return
	let h2 = h.clone()
	let sv = match s 'm'
		empty gives 0 as Count
		some(v) gives try v.0 - v.1 otherwise panic("out of range")
	end 'm'
	print("alpha {try h.p.0 - h.p.1 otherwise panic("out of range")} {try e.0 - e.1 otherwise panic("out of range")} {try b.item.0 - b.item.1 otherwise panic("out of range")} {sv} {try e2.0 - e2.1 otherwise panic("out of range")} {try h2.p.0 - h2.p.1 otherwise panic("out of range")}\n")
end 'alphaSide'

typealias Pair = (Count, Count)

typealias PairsA = Array with Pair

typealias BoxA = bbox.Box with Pair
```
```exitcode
0
```
```stdout
gamma ab cd ef g cd ab
alpha 7 3 3 3 3 7
```

<!-- test: two-directories-tuple-alias-of-one-name-as-a-generic-type-argument -->
⭐⭐ **A TUPLE ALIAS NAMED AS A GENERIC TYPE ARGUMENT IS INTERNED INTO THE INSTANCE, AND AN INSTANCE HAS NO
READER TO ASK.** Every other position a contested `Pair` can hold is resolved at a door that takes the
reading file — `declaredSlotType` for a field, an element and a payload, `parseTypeReference` for a
parameter, `resolveNamedAlias` for a call result. A generic INSTANCE is not a position: it is a
whole-program identity, keyed on `(baseId, args, fixedSize)`, and `Box with Pair` interned from a bare
`named` is ONE row that both files then share. `ProgramSignatures.fileScopedArg` is the one walk that
turns a contested name inside an interned instance into the spelling a particular file means, and it knew
two leaf rules — a range-contested RANGED alias and an instance-contested GENERIC alias. A leaf naming a
TUPLE alias fell through it untouched.

⚠ **THE DECLARATION ORDER IS THE WHOLE CASE.** `typealias BoxA = Box with Pair` sits ABOVE
`typealias Pair`, so when the sweep reads the instantiation its own file has not yet declared `Pair` and
the argument is recorded as a bare `named`. Written the other way round the argument is resolved as it is
interned and this door is never reached — which is exactly what
`two-directories-tuple-alias-of-one-name-owns-heap-in-every-declared-position` above does, and why that case
covers the field and the payload and not this.

⚠ Each file's type argument resolves to that file's own tuple, so each file constructs its own value.

⭐ **`sizeof(T)` IS THE SECOND CHANNEL AND IT DISCRIMINATES.** The two tuples are deliberately different
widths — three words against two pointers — so the shared body's `sizeof(T)` is **24** for one file and
**16** for the other. One instance cannot answer both, and the answer is silent: a program taking the
wrong one still compiles and runs. `6 - 3 + 1 + 24` is the exit code; `ef 16` is the other file's.

```maxon
// --- file: a-main.maxon
function main() returns ExitCode
	zgamma.gammaSide()
	return malpha.alphaSide()
end 'main'

// --- file: bbox/b-box.maxon
export typealias Integer = int(i64.min to i64.max)

export type Box uses T
	export var item as T

	export static function create(item T) returns Box where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	export function size() returns Integer
		return sizeof(T)
	end 'size'
end 'Box'

// --- file: malpha/m-alpha.maxon
export function alphaSide() returns ExitCode
	let b = BoxA.create((6, 3, 1))
	return try (b.item.0 - b.item.1 + b.item.2 + b.size()) as ExitCode otherwise panic("out of range")
end 'alphaSide'

typealias BoxA = bbox.Box with Pair

typealias Pair = (bbox.Integer, bbox.Integer, bbox.Integer)

// --- file: zgamma/z-gamma.maxon
export function gammaSide()
	let b = BoxG.create(("e", "f"))
	print("{b.item.0}{b.item.1} {b.size()}\n")
end 'gammaSide'

typealias BoxG = bbox.Box with Pair

typealias Pair = (String, String)
```
```exitcode
28
```
```stdout
ef 16
```

<!-- test: two-directories-tuple-alias-of-one-name-as-a-generic-type-argument-either-order -->
⭐ **THE SAME PROGRAM WITH THE TWO ALIAS-DECLARING FILES' SORT PREFIXES SWAPPED.** Each file's interned
argument is scoped to that file in both orders, so the answer does not move. A scoping that served only
whichever file the fold reached last would pass one order and fail the other, and nothing else in the
suite would notice.

```maxon
// --- file: a-main.maxon
function main() returns ExitCode
	mgamma.gammaSide()
	return zalpha.alphaSide()
end 'main'

// --- file: bbox/b-box.maxon
export typealias Integer = int(i64.min to i64.max)

export type Box uses T
	export var item as T

	export static function create(item T) returns Box where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	export function size() returns Integer
		return sizeof(T)
	end 'size'
end 'Box'

// --- file: mgamma/m-gamma.maxon
export function gammaSide()
	let b = BoxG.create(("e", "f"))
	print("{b.item.0}{b.item.1} {b.size()}\n")
end 'gammaSide'

typealias BoxG = bbox.Box with Pair

typealias Pair = (String, String)

// --- file: zalpha/z-alpha.maxon
export function alphaSide() returns ExitCode
	let b = BoxA.create((6, 3, 1))
	return try (b.item.0 - b.item.1 + b.item.2 + b.size()) as ExitCode otherwise panic("out of range")
end 'alphaSide'

typealias BoxA = bbox.Box with Pair

typealias Pair = (bbox.Integer, bbox.Integer, bbox.Integer)
```
```exitcode
28
```
```stdout
ef 16
```

<!-- test: two-directories-tuple-alias-of-one-name-beside-a-nominal-declaration -->
⭐⭐ **THE CROSS-KIND CONTEST RANKS A SET OF CLAIMS, AND THE TUPLE FORM CONTRIBUTES ONE CLAIM PER DECLARING
FILE.** `ProgramSignatures.typeNameClaimsOf` assembles every declaration a type name holds so
`contestedTypeNameKindFor` can answer what a given file means by it. Two files may legally declare one tuple
alias, so its arm pushes a claim per declaring file, as the RANGED arm does — a dropped claim would not be a
missing diagnostic but a file being told it means somebody else's KIND.

⚠ **IT TAKES A THIRD FILE DECLARING THE NAME NOMINALLY TO OBSERVE IT.** With only the two aliases the
name is not cross-kind contested at all and the ranking never runs; `type Pair` is what makes the name
contested across kinds and sends every reader through the claim set. A file whose tuple claim were
dropped would rank as meaning the STRUCT.

All three declarations are unmarked, each in a directory of its own, so no file sees two of them and each bare `Pair` has one
answer. Each declaring file keeps its own tuple claim and returns its own tuple from its own function; the
twin below swaps the files' sort order, and the answer does not move.

```maxon
// --- file: a-main.maxon
function main() returns ExitCode
	zgamma.useGamma()
	return try malpha.alphaSide() + nnominal.nominalQ() otherwise panic("out of range")
end 'main'

// --- file: malpha/m-alpha.maxon
export function alphaSide() returns ExitCode
	let p = makeA()
	return try (p.0 - p.1) as ExitCode otherwise panic("out of range")
end 'alphaSide'

function makeA() returns Pair
	return (9, 2)
end 'makeA'

typealias Pair = (int, int)

// --- file: nnominal/n-nominal.maxon
type Pair
	export var q as Slot

	static function create() returns Pair
		return Self{q: 5}
	end 'create'
end 'Pair'

typealias Slot = int(0 to 100)

export function nominalQ() returns ExitCode
	return Pair.create().q
end 'nominalQ'

// --- file: zgamma/z-gamma.maxon
export function useGamma()
	let g = makeG()
	print("{g.0}{g.1}\n")
end 'useGamma'

function makeG() returns Pair
	return ("x", "y")
end 'makeG'

typealias Pair = (String, String)
```
```exitcode
12
```
```stdout
xy
```

<!-- test: two-directories-tuple-alias-of-one-name-beside-a-nominal-declaration-either-order -->
⭐ **THE SAME PROGRAM WITH THE TWO ALIAS-DECLARING FILES' SORT PREFIXES SWAPPED.** Each file keeps its own
claim whichever the fold reaches first, so the program's meaning does not depend on the directory walk.

```maxon
// --- file: a-main.maxon
function main() returns ExitCode
	mgamma.useGamma()
	return try zalpha.alphaSide() + nnominal.nominalQ() otherwise panic("out of range")
end 'main'

// --- file: mgamma/m-gamma.maxon
export function useGamma()
	let g = makeG()
	print("{g.0}{g.1}\n")
end 'useGamma'

function makeG() returns Pair
	return ("x", "y")
end 'makeG'

typealias Pair = (String, String)

// --- file: nnominal/n-nominal.maxon
type Pair
	export var q as Slot

	static function create() returns Pair
		return Self{q: 5}
	end 'create'
end 'Pair'

typealias Slot = int(0 to 100)

export function nominalQ() returns ExitCode
	return Pair.create().q
end 'nominalQ'

// --- file: zalpha/z-alpha.maxon
export function alphaSide() returns ExitCode
	let p = makeA()
	return try (p.0 - p.1) as ExitCode otherwise panic("out of range")
end 'alphaSide'

function makeA() returns Pair
	return (9, 2)
end 'makeA'

typealias Pair = (int, int)
```
```exitcode
12
```
```stdout
xy
```


<!-- test: an-exported-signature-through-a-contested-tuple-alias-resolves-the-readers-alias -->
The same three declarations, with `malpha/`'s `Pair` exported and crossing into the root through `makeA`'s
signature. The root declares no `Pair` and sees only `malpha/`'s, so `sum` takes the `(int, int)` that
`makeA` returns, and `zgamma/`'s `(String, String)` stays its own (9 + 2).
```maxon
// --- file: a-main.maxon
function sum(p malpha.Pair) returns ExitCode
	return try (p.0 + p.1) as ExitCode otherwise panic("out of range")
end 'sum'

function main() returns ExitCode
	zgamma.useGamma()
	return sum(malpha.makeA())
end 'main'

// --- file: malpha/m-alpha.maxon
export typealias Pair = (int, int)

export function makeA() returns Pair
	return (9, 2)
end 'makeA'

// --- file: nnominal/n-nominal.maxon
type Pair
	export var q as Slot

	static function create() returns Pair
		return Self{q: 5}
	end 'create'
end 'Pair'

typealias Slot = int(0 to 100)

public function nominalQ() returns ExitCode
	return Pair.create().q
end 'nominalQ'

// --- file: zgamma/z-gamma.maxon
export function useGamma()
	let g = makeG()
	print("{g.0}{g.1}\n")
end 'useGamma'

function makeG() returns Pair
	return ("x", "y")
end 'makeG'

typealias Pair = (String, String)
```
```exitcode
11
```
```stdout
xy
```

<!-- test: a-sized-fixed-array-keeps-its-element-count-when-its-element-is-contested -->
⭐ **A `FixedArray`'s SIZE is part of its type, and the per-file rescoping a contest causes must carry it.**
When two files disagree about a ranged alias, every generic instance over that element is re-interned
once per reading file (`SignatureIndex.fileScopedInstance`) so each file gets its own. That re-intern is
keyed on `(base, args, fixedSize)`, so a `FixedArray with 8 W` stays a `FixedArray with 8`: `create()` produces
eight slots, and the answer is `42 8 1779033703`.

⚠ **NO `Array` CASE CAN CATCH IT**, which is why this one is a `FixedArray`: every base but `FixedArray` is
unsized, so `fixedSize` is already `NoFixedSize` there and dropping it is a no-op. The contest cases in
`bytearray-element-size.md` are all `Array with Byte`.
```maxon
// --- file: lib/lib.maxon
typealias W = int(i64.min to i64.max)

typealias WVec = FixedArray with 8 W

export function wideCount() returns Wide
	let v = WVec.create()
	return v.count()
end 'wideCount'

export function wideSlot() returns Wide
	var v = WVec.create()
	v.set(7, value: 1779033703)
	return v.get(7)
end 'wideSlot'

export typealias Wide = int(i64.min to i64.max)

// --- file: main.maxon
typealias W = int(0 to 100)

function double(w W) returns W
	return try w * 2 otherwise panic("out of range")
end 'double'

function main() returns ExitCode
	print("{double(21)} {lib.wideCount()} {lib.wideSlot()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42 8 1779033703
```

<!-- test: a-library-files-private-alias-does-not-claim-the-name -->
```maxon
typealias ProbeWord = float(0.0 to 1.0)

function half(x ProbeWord) returns ProbeWord
	return try (x / 2.0) as ProbeWord otherwise panic("out of range")
end 'half'

function main() returns ExitCode
	print("{half(0.5)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0.25
```

<!-- test: two-files-private-aliases-of-one-name-over-different-primitives -->
```maxon
// --- file: a/a.maxon
typealias Measure = int(0 to 100)

export function fromA() returns ExitCode
	let m = 41 as Measure
	return m + 1
end 'fromA'

// --- file: b/b.maxon
typealias Measure = float(0.0 to 1.0)

export function fromB() returns ExitCode
	let m = try 0.5 as Measure otherwise panic("out of range")
	return try trunc(m * 2.0) as ExitCode otherwise panic("out of range")
end 'fromB'

// --- file: main.maxon
function main() returns ExitCode
	return try a.fromA() + b.fromB() otherwise panic("out of range")
end 'main'
```
```exitcode
43
```

<!-- test: private-aliases-over-different-primitives-as-generic-arguments -->
```maxon
// --- file: a/a.maxon
typealias Measure = int(0 to 100)

typealias IntMeasures = Array with Measure

export function sumA() returns ExitCode
	var xs = IntMeasures.create(0)
	xs.push(40 as Measure)
	xs.push(2 as Measure)
	var total = 0 as Measure
	for x in xs 'each'
		total = try total + x otherwise panic("out of range")
	end 'each'
	return total
end 'sumA'

// --- file: b/b.maxon
typealias Measure = float(0.0 to 1.0)

typealias FloatMeasures = Array with Measure

export function sumB() returns ExitCode
	var xs = FloatMeasures.create(0)
	xs.push(try 0.25 as Measure otherwise panic("out of range"))
	xs.push(try 0.25 as Measure otherwise panic("out of range"))
	var total = try 0.0 as Measure otherwise panic("out of range")
	for x in xs 'each'
		total = try (total + x) as Measure otherwise panic("out of range")
	end 'each'
	return try trunc(total * 2.0) as ExitCode otherwise panic("out of range")
end 'sumB'

// --- file: main.maxon
function main() returns ExitCode
	return try a.sumA() + b.sumB() otherwise panic("out of range")
end 'main'
```
```exitcode
43
```

<!-- test: private-aliases-over-different-primitives-as-struct-fields -->
```maxon
// --- file: a/a.maxon
typealias Measure = int(0 to 100)

type IntBox
	var m as Measure

	static function of(m Measure) returns Self
		return Self{m: m}
	end 'of'
end 'IntBox'

export function fromA() returns ExitCode
	let b = IntBox.of(41)
	return b.m + 1
end 'fromA'

// --- file: b/b.maxon
typealias Measure = float(0.0 to 1.0)

type FloatBox
	var m as Measure

	static function of(m Measure) returns Self
		return Self{m: m}
	end 'of'
end 'FloatBox'

export function fromB() returns ExitCode
	let b = FloatBox.of(0.5)
	return try trunc(b.m * 2.0) as ExitCode otherwise panic("out of range")
end 'fromB'

// --- file: main.maxon
function main() returns ExitCode
	return try a.fromA() + b.fromB() otherwise panic("out of range")
end 'main'
```
```exitcode
43
```

<!-- test: private-aliases-over-different-primitives-as-interface-parameters -->
```maxon
// --- file: a/a.maxon
typealias Measure = int(0 to 100)

interface IntScaled
	function scale(k Measure) returns Measure
end 'IntScaled'

type IntCell implements IntScaled
	let n as Measure

	static function of(n Measure) returns Self
		return Self{n: n}
	end 'of'

	function scale(k Measure) returns Measure
		return try n + k otherwise panic("out of range")
	end 'scale'
end 'IntCell'

type IntRunner uses T where T implements IntScaled
	let item as T

	static function of(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'of'

	function run() returns Measure
		return self.item.scale(1)
	end 'run'
end 'IntRunner'

typealias IntCellRunner = IntRunner with IntCell

export function fromA() returns ExitCode
	return IntCellRunner.of(IntCell.of(41)).run()
end 'fromA'

// --- file: b/b.maxon
typealias Measure = float(0.0 to 1.0)

interface FloatScaled
	function scale(k Measure) returns Measure
end 'FloatScaled'

type FloatCell implements FloatScaled
	let n as Measure

	static function of(n Measure) returns Self
		return Self{n: n}
	end 'of'

	function scale(k Measure) returns Measure
		return try (n * k) as Measure otherwise panic("out of range")
	end 'scale'
end 'FloatCell'

type FloatRunner uses T where T implements FloatScaled
	let item as T

	static function of(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'of'

	function run() returns Measure
		return self.item.scale(0.5)
	end 'run'
end 'FloatRunner'

typealias FloatCellRunner = FloatRunner with FloatCell

export function fromB() returns ExitCode
	return try trunc(FloatCellRunner.of(FloatCell.of(1.0)).run() * 2.0) as ExitCode otherwise panic("out of range")
end 'fromB'

// --- file: main.maxon
function main() returns ExitCode
	return try a.fromA() + b.fromB() otherwise panic("out of range")
end 'main'
```
```exitcode
43
```

<!-- test: private-aliases-over-different-primitives-as-associated-type-bindings -->
```maxon
// --- file: a/a.maxon
typealias Measure = int(0 to 100)

interface IntSource uses Element
	function first() returns Element
end 'IntSource'

type IntCell implements IntSource with Measure
	let n as Measure

	static function of(n Measure) returns Self
		return Self{n: n}
	end 'of'

	function first() returns Measure
		return n
	end 'first'
end 'IntCell'

typealias MeasureSource = IntSource with Measure

function takeInt(s MeasureSource) returns Measure
	return s.first()
end 'takeInt'

export function fromA() returns ExitCode
	return takeInt(IntCell.of(42))
end 'fromA'

// --- file: b/b.maxon
typealias Measure = float(0.0 to 1.0)

interface FloatSource uses Element
	function first() returns Element
end 'FloatSource'

type FloatCell implements FloatSource with Measure
	let n as Measure

	static function of(n Measure) returns Self
		return Self{n: n}
	end 'of'

	function first() returns Measure
		return n
	end 'first'
end 'FloatCell'

function takeFloat(s FloatCell) returns Measure
	return s.first()
end 'takeFloat'

export function fromB() returns ExitCode
	return try trunc(takeFloat(FloatCell.of(0.5)) * 2.0) as ExitCode otherwise panic("out of range")
end 'fromB'

// --- file: main.maxon
function main() returns ExitCode
	return try a.fromA() + b.fromB() otherwise panic("out of range")
end 'main'
```
```exitcode
43
```

<!-- test: error.an-exported-interface-instance-over-a-file-private-argument-is-refused -->
<!-- skip: language difference: a result may be a less visible type here (docs/DIFFERENCES.md: A result may be less visible than its function) -->
`lib/b.maxon` and `app/main.maxon` each declare an unmarked `Measure` and `Items`, and `ItemsSource` is `Source with Items` of `lib/b.maxon`'s. An exported alias and an exported function cannot name an unmarked alias, so both are refused and no dispatch through `ItemsSource` reaches `app/main.maxon`'s own `Items`.
```maxon
// --- file: lib/b.maxon
typealias Measure = int(0 to 1000)

typealias Items = Array with Measure

export interface Source uses Element
	function first() returns Element
end 'Source'

type Cell implements Source with Items
	var n as Items

	static function of(n Items) returns Self
		return Self{n: n}
	end 'of'

	function first() returns Items
		return n
	end 'first'
end 'Cell'

export typealias ItemsSource = Source with Items

export function makeSource() returns ItemsSource
	var items = Items.create(0)
	items.push(500)
	return Cell.of(items)
end 'makeSource'

// --- file: app/main.maxon
typealias Measure = int(0 to 100)

typealias Items = Array with Measure

function main() returns ExitCode
	var local = Items.create(0)
	local.push(1)
	let one = try local.get(0) otherwise 0
	let s = makeSource()
	let first = try s.first().get(0) otherwise 0
	return ((first - 450) as ExitCode) + (one as ExitCode)
end 'main'
```
```maxoncstderr
error E3167: lib/<fragment>:22:18: exported typealias 'lib.ItemsSource' names unexported typealias 'Items' in its target
error E3167: lib/<fragment>:24:17: exported function 'lib.makeSource' names unexported typealias 'Items' in its return type
```

<!-- test: error.an-array-literal-stored-into-another-files-field-is-refused-at-the-field -->
`lib/bag.maxon` and `app/main.maxon` each declare an unmarked `Measure` and `Items`. `Bag.items` is typed by `lib/bag.maxon`'s `Items`, and an exported field cannot be typed by an unmarked alias, so no array literal can be stored into it from another file.
```maxon
// --- file: lib/bag.maxon
typealias Measure = int(0 to 1000)

typealias Items = Array with Measure

export type Bag
	export var items as Items

	export static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	export function second() returns ExitCode
		let v = try items.get(1) otherwise 0
		return (v - 475) as ExitCode
	end 'second'
end 'Bag'

// --- file: app/main.maxon
typealias Measure = int(0 to 10)

typealias Items = Array with Measure

function main() returns ExitCode
	var local = Items.create(0)
	local.push(1)
	var b = lib.Bag.create()
	b.items = [400, 500]
	let one = try local.get(0) otherwise 0
	return try b.second() + (one as ExitCode) otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3167: lib/specs/typealias-file-scope/error.an-array-literal-stored-into-another-files-field-is-refused-at-the-field.maxon:8:22: exported field 'lib.Bag.items' names unexported typealias 'Items' in its type
```

<!-- test: two-readers-in-two-directories-each-instantiate-their-own-directorys-alias -->
Two directories each declare an unmarked `Level` with its own range, and a file in each that declares
neither builds a `Map with (String, Level)`. Each reader sees only its own directory's alias, so each instance
carries that alias, and the wider one holds 90000.
```maxon
// --- file: a/alias.maxon
typealias Level = int(0 to 255)

// --- file: a/use.maxon
typealias ALevels = Map with (String, Level)

export function firstOfA() returns String
	var xs = ALevels.create()
	xs.upsert("k", value: 200)
	let first = try xs.get("k") otherwise 0
	return "{first} {xs.count()}"
end 'firstOfA'

// --- file: b/alias.maxon
typealias Level = int(0 to 100000)

// --- file: b/use.maxon
typealias BLevels = Map with (String, Level)

export function firstOfB() returns String
	var xs = BLevels.create()
	xs.upsert("k", value: 90000)
	let first = try xs.get("k") otherwise 0
	return "{first} {xs.count()}"
end 'firstOfB'

// --- file: main.maxon
function main() returns ExitCode
	print("{a.firstOfA()} {b.firstOfB()}\n")
	return 0
end 'main'
```
```stdout
200 1 90000 1
```
```exitcode
0
```

<!-- test: error.a-hidden-alias-named-before-a-same-named-member-is-refused -->
<!-- skip: language difference: modules are Go's and another module's names are always qualified, so a bare name never reaches another module, and a type's nested declaration is in scope through its whole body, where maxon walks a body in order and reaches the hidden file-scope name (docs/DIFFERENCES.md: modules are Go's) -->
A field written before its type's own nested `Idx` does not name that member — the body walk has not reached
it — so it names the file-scope `Idx`, which another directory keeps unexported.
```maxon
// --- file: other/other.maxon
typealias Idx = int(0 to 9)

export function otherIdx() returns ExitCode
	let i = 3 as Idx
	return i
end 'otherIdx'

// --- file: main.maxon
type Holder
	export let at as Idx
	typealias Idx = int(0 to 5)

	static function make() returns Holder
		return Holder{at: 2}
	end 'make'
end 'Holder'

function main() returns ExitCode
	let h = Holder.make()
	print("{h.at}")
	return otherIdx()
end 'main'
```
```maxoncstderr
error E3008: <fragment>:12:19: typealias 'Idx' is not exported
```

<!-- test: an-extension-body-names-its-types-nested-function-alias-beside-a-hidden-one -->
<!-- skip: language difference: modules are Go's, so an unmarked declaration is its module's alone and an export reaches the tree of its module's parent, where maxon's unmarked declaration reaches its directory's subtree and its export the whole project (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
An extension body names its type's nested function alias bare, and resolves it to that member even though
another file keeps an unmarked alias of the same name.
```maxon
// --- file: other/other.maxon
typealias Step = int(0 to 9)

export function otherStep() returns ExitCode
	let s = 3 as Step
	return s
end 'otherStep'

// --- file: holder/holder.maxon
export type Holder
	export let base as ExitCode
	typealias Step = function(ExitCode) returns ExitCode

	export static function make() returns Holder
		return Holder{base: 4}
	end 'make'
end 'Holder'

// --- file: main.maxon
extension Holder
	function apply(f Step) returns ExitCode
		return f(self.base)
	end 'apply'
end 'Holder'

function main() returns ExitCode
	let h = Holder.make()
	return h.apply(function(n) gives n + otherStep())
end 'main'
```
```exitcode
7
```

### Two declarations of one spelling are two types, and a reader means its own directory's

`alpha/` and `beta/` each export `Integer` over the SAME range. Each is its own declaration, so the two are
two types: they meet only through a cast. Each declaring file sees the other directory's export too, so it
names the other through its directory (`beta.Integer`); its bare `Integer` is its own.

<!-- test: error.two-same-range-declarations-are-two-types-at-an-operator -->
```maxon
// --- file: alpha/a.maxon
export typealias Integer = int(0 to 1000)

export function pickA() returns alpha.Integer
	return 40
end 'pickA'

// --- file: beta/b.maxon
export typealias Integer = int(0 to 1000)

export function pickB() returns beta.Integer
	return 2
end 'pickB'

// --- file: main.maxon
function main() returns ExitCode
	let sum = alpha.pickA() + beta.pickB()
	print("{sum}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/typealias-file-scope/error.two-same-range-declarations-are-two-types-at-an-operator.maxon:18:26: operator '+' requires both operands to be the same type: 'Integer (declared in the module alpha)' and 'Integer (declared in the module beta)' are different typealiases — cast one side with 'as'
```

<!-- test: error.two-same-range-declarations-are-two-types-at-an-argument -->
```maxon
// --- file: alpha/a.maxon
export typealias Integer = int(0 to 1000)

export function pickA() returns alpha.Integer
	return 40
end 'pickA'

// --- file: beta/b.maxon
export typealias Integer = int(0 to 1000)

export function settle(v beta.Integer) returns beta.Integer
	return try v + 2 otherwise panic("out of range")
end 'settle'

// --- file: main.maxon
function main() returns ExitCode
	let a = alpha.pickA()
	print("{beta.settle(a)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/typealias-file-scope/error.two-same-range-declarations-are-two-types-at-an-argument.maxon:19:15: argument type mismatch for 'v': expected 'Integer (declared in the module beta)', got 'Integer (declared in the module alpha)'
```

<!-- test: a-return-converts-between-two-same-range-declarations -->
A `return` carries the cast to the declared result (`specs/nominal-typealias.md`), so `alpha`'s value
returned from a function declared `returns beta.Integer` is converted, as `as beta.Integer` would convert
it; the result is `beta`'s and passes to `beta`'s parameter.
```maxon
// --- file: alpha/a.maxon
export typealias Integer = int(0 to 1000)

export function pickA() returns alpha.Integer
	return 40
end 'pickA'

// --- file: beta/b.maxon
export typealias Integer = int(0 to 1000)

export function settle(v beta.Integer) returns beta.Integer
	return try v + 2 otherwise panic("out of range")
end 'settle'

// --- file: main.maxon
function asBeta() returns beta.Integer
	return alpha.pickA()
end 'asBeta'

function main() returns ExitCode
	print("{beta.settle(asBeta())}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42
```

<!-- test: error.two-same-range-declarations-do-not-join -->
```maxon
// --- file: alpha/a.maxon
export typealias Integer = int(0 to 1000)

export function pickA() returns alpha.Integer
	return 40
end 'pickA'

// --- file: beta/b.maxon
export typealias Integer = int(0 to 1000)

export function pickB() returns beta.Integer
	return 2
end 'pickB'

// --- file: main.maxon
function main() returns ExitCode
	let v = alpha.pickA() if true else beta.pickB()
	print("{v}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2028: specs/typealias-file-scope/error.two-same-range-declarations-do-not-join.maxon:18:24: ternary expression type mismatch: true branch is 'Integer (declared in the module alpha)' but false branch is 'Integer (declared in the module beta)'
```

<!-- test: error.two-same-range-declarations-do-not-join-in-a-match -->
```maxon
// --- file: alpha/a.maxon
export typealias Integer = int(0 to 1000)

export function pickA() returns alpha.Integer
	return 40
end 'pickA'

// --- file: beta/b.maxon
export typealias Integer = int(0 to 1000)

export function pickB() returns beta.Integer
	return 2
end 'pickB'

// --- file: main.maxon
enum Side
	left
	right
end 'Side'

function pick(s Side) returns ExitCode
	let v = match s 's'
		left gives alpha.pickA()
		right gives beta.pickB()
	end 's'
	print("{v}\n")
	return 0
end 'pick'

function main() returns ExitCode
	return pick(Side.right)
end 'main'
```
```maxoncstderr
error E3005: specs/typealias-file-scope/error.two-same-range-declarations-do-not-join-in-a-match.maxon:23:10: match arms give incompatible types: 'Integer (declared in the module beta)' vs 'Integer (declared in the module alpha)'
```

<!-- test: error.two-same-range-declarations-are-two-types-at-a-field-store -->
```maxon
// --- file: alpha/a.maxon
export typealias Integer = int(0 to 1000)

export function pickA() returns alpha.Integer
	return 40
end 'pickA'

// --- file: beta/b.maxon
export typealias Integer = int(0 to 1000)

export function pickB() returns beta.Integer
	return 2
end 'pickB'

// --- file: main.maxon
type Holder
	var v as beta.Integer

	static function make() returns Holder
		return Holder{v: beta.pickB()}
	end 'make'

	function settle() returns ExitCode
		self.v = alpha.pickA()
		return self.v as ExitCode
	end 'settle'
end 'Holder'

function main() returns ExitCode
	var h = Holder.make()
	return h.settle()
end 'main'
```
```maxoncstderr
error E3005: specs/typealias-file-scope/error.two-same-range-declarations-are-two-types-at-a-field-store.maxon:25:8: cannot assign a value of type 'Integer (declared in the module alpha)' to field 'v' of 'Holder', which holds 'Integer (declared in the module beta)'
```

<!-- test: a-cast-between-two-same-range-declarations-converts -->
The cast is the door between the two, and it is a conversion: neither declaration is the other, so it is
never an unneeded cast.
```maxon
// --- file: alpha/a.maxon
export typealias Integer = int(0 to 1000)

export function pickA() returns alpha.Integer
	return 40
end 'pickA'

// --- file: beta/b.maxon
export typealias Integer = int(0 to 1000)

export function settle(v beta.Integer) returns beta.Integer
	return try v + 2 otherwise panic("out of range")
end 'settle'

// --- file: main.maxon
function main() returns ExitCode
	print("{beta.settle(alpha.pickA() as beta.Integer)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42
```

<!-- test: error.a-files-own-declaration-is-another-type-than-the-visible-one -->
`main.maxon` declares its own `Integer` and sees `alpha`'s exported one. Its own wins the bare name, so
`2 as Integer` is `main.maxon`'s, a type of its own that `alpha`'s `pickA` result does not meet at `+`.
```maxon
// --- file: alpha/a.maxon
export typealias Integer = int(0 to 1000)

export function pickA() returns Integer
	return 40
end 'pickA'

// --- file: main.maxon
typealias Integer = int(0 to 1000)

function main() returns ExitCode
	let n = alpha.pickA() + (2 as Integer)
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/typealias-file-scope/error.a-files-own-declaration-is-another-type-than-the-visible-one.maxon:13:24: operator '+' requires both operands to be the same type: 'Integer (declared in the module alpha)' and 'Integer (declared in main.maxon)' are different typealiases — cast one side with 'as'
```

<!-- test: a-library-alias-never-makes-an-authors-name-ambiguous -->
`alpha/` exports `StringArray`, a name `stdlib/Json.maxon` declares `public` too. The library never takes
part in ambiguity, so `main.maxon`, which declares none, means `alpha`'s, the one author declaration it
sees.
```maxon
// --- file: alpha/a.maxon
export typealias StringArray = Array with String

export function countAll(xs StringArray) returns ExitCode
	return try xs.count() as ExitCode otherwise panic("out of range")
end 'countAll'

// --- file: main.maxon
function main() returns ExitCode
	var xs = alpha.StringArray.create(0)
	xs.push("a")
	xs.push("b")
	print("{alpha.countAll(xs)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: error.two-authors-beside-the-library-are-still-ambiguous -->
<!-- skip: language difference: another module's names are always qualified by its path, so a bare name never finds two (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
Two author declarations are ambiguous whatever the library declares, and the candidate list names only the
authors'.
```maxon
// --- file: alpha/a.maxon
export typealias StringArray = Array with String

export function countA(xs alpha.StringArray) returns ExitCode
	return xs.count() as ExitCode
end 'countA'

// --- file: beta/b.maxon
export typealias StringArray = Array with String

export function countB(xs beta.StringArray) returns ExitCode
	return xs.count() as ExitCode
end 'countB'

// --- file: main.maxon
function main() returns ExitCode
	var xs = StringArray.create(0)
	xs.push("a")
	return countA(xs) + countB(xs)
end 'main'
```
```maxoncstderr
error E3063: <fragment>:18:11: Ambiguous type name 'StringArray': more than one visible declaration matches it. Qualify it as one of: alpha.StringArray, beta.StringArray
```

<!-- test: a-factory-argument-cast-to-a-contested-name-keeps-the-casting-files-alias -->
⭐ **A CAST ARGUMENT CARRIES THE ALIAS ITS FILE MEANS, NOT THE BARE SPELLING.** `2 as Small` in the
second file names that file's unmarked `int(0 to 100)` alias, a subtype of the factory's `Wide` parameter; a
sibling declares `type Small`. The scalar is typed through the reading file's identity, so the factory
argument is a `Small` of the alias and never the sibling's struct.

```maxon
// --- file: a-main.maxon
function main() returns ExitCode
	return try malpha.cellValue() + nnominal.nominalQ() otherwise panic("out of range")
end 'main'

// --- file: malpha/m-alpha.maxon
typealias Small = int(0 to 100) implements Wide

typealias Wide = int(0 to 1000)

type Holder
	export var n as Wide

	static function create(n Wide) returns Holder
		return Self{n: n}
	end 'create'
end 'Holder'

export function cellValue() returns ExitCode
	let cell = Holder.create(2 as Small)
	return try cell.n as ExitCode otherwise panic("cell.n is not an exit code")
end 'cellValue'

// --- file: nnominal/n-nominal.maxon
type Small
	export var q as Slot

	static function create() returns Small
		return Self{q: 5}
	end 'create'
end 'Small'

typealias Slot = int(0 to 100)

export function nominalQ() returns ExitCode
	return Small.create().q as ExitCode
end 'nominalQ'
```
```exitcode
7
```

<!-- test: a-function-body-factory-argument-cast-to-a-contested-name-keeps-the-casting-files-alias -->
The same factory call in a function body.

```maxon
// --- file: a-main.maxon
function main() returns ExitCode
	return try malpha.cellValue() + nnominal.nominalQ() otherwise panic("out of range")
end 'main'

// --- file: malpha/m-alpha.maxon
typealias Small = int(0 to 100) implements Wide

typealias Wide = int(0 to 1000)

type Holder
	export var n as Wide

	static function create(n Wide) returns Holder
		return Self{n: n}
	end 'create'
end 'Holder'

export function cellValue() returns ExitCode
	let cell = Holder.create(2 as Small)
	return try cell.n as ExitCode otherwise panic("cell.n is not an exit code")
end 'cellValue'

// --- file: nnominal/n-nominal.maxon
type Small
	export var q as Slot

	static function create() returns Small
		return Self{q: 5}
	end 'create'
end 'Small'

typealias Slot = int(0 to 100)

export function nominalQ() returns ExitCode
	return Small.create().q as ExitCode
end 'nominalQ'
```
```exitcode
7
```

<!-- test: error.a-files-own-alias-is-no-generic-base-beside-another-directorys-generic-type -->
<!-- skip: language difference: a result may be a less visible type here (docs/DIFFERENCES.md: A result may be less visible than its function) -->
`b/shadow.maxon` declares its own `Pair`, so the bare `Pair` in `Pair with ExitCode` names that alias and not the
generic type `a/` exports under the same name. An alias is not a generic base, so the `with` is refused as one
and nothing else is said about `Pair`: the alias is used by it, and the exported signature names `Bad`.
```maxon
// --- file: a/pair.maxon
export type Pair uses A, B
	export var first as A
	export var second as B
end 'Pair'

export function aHelper() returns ExitCode
	return 0
end 'aHelper'

// --- file: b/shadow.maxon
typealias Pair = int(0 to 5)

typealias Bad = Pair with ExitCode

export function create() returns Bad
	panic("never built")
end 'create'

// --- file: main.maxon
function main() returns ExitCode
	let h = b.create()
	return h.first + a.aHelper()
end 'main'
```
```maxoncstderr
error E2055: b/<fragment>:15:17: Type 'Pair' has no associated types
error E3167: b/<fragment>:17:17: exported function 'b.create' names unexported typealias 'Bad' in its return type
```

<!-- test: a-files-own-alias-leaves-a-directory-qualified-generic-base-meaning-that-directorys-type -->
The same file that declares its own `Pair` writes `a.Pair with …`: the directory qualifier names the generic type
`a/` exports, whatever the bare `Pair` means in this file.
```maxon
// --- file: a/pair.maxon
export type Pair uses A, B
	export var first as A
	export var second as B

	export static function create(first A, second B) returns Self where A implements Copyable, B implements Copyable
		return Self{first: first.clone(), second: second.clone()}
	end 'create'
end 'Pair'

// --- file: b/shadow.maxon
typealias Pair = int(0 to 5)

typealias Good = a.Pair with (ExitCode, ExitCode)

function narrow(p Pair) returns Pair
	return p
end 'narrow'

export function total() returns ExitCode
	let g = Good.create(40, second: 2)
	let kept = narrow(3)
	return try g.first + g.second + (kept as ExitCode) - 3 otherwise panic("out of range")
end 'total'

// --- file: main.maxon
function main() returns ExitCode
	return b.total()
end 'main'
```
```exitcode
42
```
