---
feature: typealias-collision
status: stable
keywords: [typealias, namespace, export, collision, disambiguation, cross-file]
category: parser-edge-cases
---

# Typealias Collision (Namespace Disambiguation)

## Documentation

When two files in different directories both export a typealias with the same bare name, both declarations are accepted at decl time. A third module never reaches either by its bare name: another module's names are always qualified by its path, so the bare name is refused at its use, and the message names each declaring module:

```text
// api/types.maxon and legacy/types.maxon both export `Score`.
// In app/main.maxon:
let a = 50 as api.Score
let b = 100 as legacy.Score
```

A bare `Score` reference from `app/main.maxon` is **E3011**, which names the qualified spellings (a `from` head or a static call's base is **E2004** with the same words):

```text
error E3011: Unknown type 'Score': a declaration of another module is named with its module, as 'api.Score' or 'legacy.Score'
```

The qualifying namespace is the declaring file's directory (joined with `.` for nested directories — e.g. `lib.fmt.Score` for a file at `lib/fmt/types.maxon`). A declaration at the project root is spelled `export.Score`, and the standard library's is spelled `stdlib.Score`.

A bare type name means the declaration of the reading file's own directory, whether it is unmarked or exported, whatever other directories export. A declaration of another directory is written with its directory path, in every position a type name is written, including a static call's base, a `from` head and a top-level constant's cast target. A nested directory is a module of its own: a reader in `Compiler/` means `Compiler`'s `Tally` by the bare name and the nested one as `Compiler.Coverage.Tally`, and an `export` reaches the tree of its module's parent where `public` reaches every module.

What is NOT a candidate:

- **A standard-library declaration.** Beside an author declaration of the name, the bare name means the author's; `stdlib.Name` still reaches the library's.
- **An unmarked alias** (`typealias` with no modifier) outside the reader's directory subtree.
- **A library declaration without `public`**, which the reader may not see.
- **Author declarations, read from a library file.** A library file never sees them.

Two declarations of one name in ONE directory, whatever their visibility, are refused where they are declared (E3061 for two aliases, E3006 otherwise), and so are two in one file, because a top-level name is declared once per directory. A directory whose path cannot be written as a qualifier is refused when the compile starts (E3182): a top-level piece that is `stdlib`, `export`, `runtime` or a keyword, or any piece that is not a name (`my-dir`).

The rule is the same for a FUNCTION typealias (`export typealias Step = function(…) returns …`): a bare name that two other modules export is refused at the reference, whether or not the two shapes agree.

## Tests

<!-- test: error.a-bare-name-two-modules-export-is-refused-naming-both-modules -->
Two files in different directories both export `Score`. A bare reference from a third module is refused (E3011), and
the message names each declaring module so the author can qualify it.
```maxon
// --- file: api/types.maxon
export typealias Score = int(0 to 100)

// --- file: legacy/types.maxon
export typealias Score = int(0 to 200)

// --- file: app/main.maxon
function main() returns ExitCode
	let x = 50 as Score
	return x
end 'main'
```
```maxoncstderr
error E3011: app/<fragment>:10:13: Unknown type 'Score': a declaration of another module is named with its module, as 'api.Score' or 'legacy.Score'
```


<!-- test: exported-typealias-collision-qualified -->
Two files in different directories both export `Score`. A reader file disambiguates by writing `api.Score` and `legacy.Score`. Both qualified forms resolve to the alias declared in the matching directory.
```maxon
// --- file: api/types.maxon
export typealias Score = int(0 to 100)

// --- file: legacy/types.maxon
export typealias Score = int(0 to 80)

// --- file: app/main.maxon
function seed() returns ExitCode
	return 60
end 'seed'

function main() returns ExitCode
	let a = 50
	let score = try seed() as legacy.Score otherwise panic("out of range")
	return (a + (score as api.Score)) as ExitCode
end 'main'
```
```exitcode
110
```


<!-- test: exported-typealias-collision-multi-segment-namespace -->
A collision between a deeply-nested file (`lib/fmt/types.maxon`) and a top-level file (`legacy/types.maxon`) is
disambiguated by the full directory path, `lib.fmt.Score` against `legacy.Score`. The nested declaration is
`public`, since an `export` of `lib/fmt` reaches only the tree of `lib`.
```maxon
// --- file: lib/fmt/types.maxon
public typealias Score = int(0 to 50)

// --- file: legacy/types.maxon
export typealias Score = int(0 to 100)

// --- file: app/main.maxon
function seed() returns ExitCode
	return 10
end 'seed'

function main() returns ExitCode
	let b = 65
	let score = try seed() as lib.fmt.Score otherwise panic("out of range")
	return ((score as legacy.Score) + b) as ExitCode
end 'main'
```
```exitcode
75
```


<!-- test: exported-typealias-no-collision-bare-works -->
When only ONE declaration of a name is visible, the bare name resolves to it without qualification — here `api.Score`, and the same holds for every library name no author file redeclares (`ExitCode`, `ElementIndex`, ...).
```maxon
// --- file: api/types.maxon
export typealias Score = int(0 to 100)

// --- file: app/main.maxon
function main() returns ExitCode
	let x = 42 as api.Score
	return x
end 'main'
```
```exitcode
42
```


<!-- test: project-export-shadows-stdlib-export -->
A project file EXPORTS a typealias whose bare name the standard library also
declares `public` (here `StringArray`, from `stdlib/Json.maxon`). A library declaration
never takes part in ambiguity, so a bare reference from a file that declares neither
means the project's `lib.StringArray` — an array of `ExitCode` here, which the library's
`Array with String` could not hold.
```maxon
// --- file: lib/types.maxon
export typealias StringArray = Array with ExitCode

// --- file: app/main.maxon
function main() returns ExitCode
	var xs = lib.StringArray.create(0)
	xs.push(40)
	xs.push(2)
	return try (xs.get(0)) + (xs.get(1)) otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: a-directorys-own-export-outranks-its-nested-directorys -->
A file in `Compiler/` exports `Tally` over `int(0 to 200)`, and a file in the nested `Compiler/Coverage/`
subdirectory, a module of its own, declares another over `int(0 to 100)`. A third file in `Compiler/` means its own
directory's by the bare `Tally`: `150` fits only that one. The nested declaration is named through its directory,
`Compiler.Coverage.Tally`, and is `public` to be reached from `app/`.
```maxon
// --- file: Compiler/types.maxon
export typealias Tally = int(0 to 200)

// --- file: Compiler/Coverage/types.maxon
public typealias Tally = int(0 to 100)

// --- file: Compiler/main.maxon
export function readerOwn() returns ExitCode
	let x = 150 as Tally
	return x
end 'readerOwn'

// --- file: app/main.maxon
function seedNested() returns Compiler.Coverage.Tally
	return 40
end 'seedNested'

function seedOuter() returns Compiler.Tally
	return 10
end 'seedOuter'

function main() returns ExitCode
	return try Compiler.readerOwn() + (seedNested() as ExitCode) - (seedOuter() as ExitCode) - 100 otherwise panic("out of range")
end 'main'
```
```exitcode
80
```

<!-- test: a-nested-directorys-own-export-outranks-its-enclosing-directorys -->
The same pair read from the nested directory: a file in `Compiler/Coverage/` means its own directory's `Tally`, over
`int(0 to 100)`, by the bare name. `main` hands `nestedKeep` a value of `Compiler.Coverage.Tally`, which only a
parameter declared with that alias accepts: two declarations of one name are two types.
```maxon
// --- file: Compiler/types.maxon
export typealias Tally = int(0 to 200)

// --- file: Compiler/Coverage/types.maxon
public typealias Tally = int(0 to 100)

public function nestedKeep(n Tally) returns Tally
	return n
end 'nestedKeep'

// --- file: app/main.maxon
function seedNested() returns Compiler.Coverage.Tally
	return 90
end 'seedNested'

function seedWide() returns Compiler.Tally
	return 150
end 'seedWide'

function main() returns ExitCode
	return try (Compiler.Coverage.nestedKeep(seedNested()) as ExitCode) + (seedWide() as ExitCode) - 198 otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: two-unmarked-typealiases-in-two-directories-do-not-collide -->
An unmarked `typealias` is visible only in its declaring directory and its subdirectories. When `app/types.maxon` and `legacy/util.maxon` each declare an unmarked `Score`, `app/main.maxon`'s bare `Score` resolves to its own directory's without ambiguity: `legacy/`'s alias is not reachable from `app/`, and neither declaring file sees the other's.
```maxon
// --- file: app/types.maxon
typealias Score = int(0 to 100)

// --- file: legacy/util.maxon
typealias Score = int(0 to 999)

public function helper() returns ExitCode
	let x = 10 as Score
	return x
end 'helper'

// --- file: app/main.maxon
function main() returns ExitCode
	let x = 42 as Score
	return x
end 'main'
```
```exitcode
42
```


<!-- test: error.a-bare-name-three-modules-export-is-refused-naming-all-three -->
Three modules, `zulu`, `alpha` and `mid`, each export `Score`. The refusal of the bare name lists the three modules
in lexicographic order.
```maxon
// --- file: zulu/t.maxon
export typealias Score = int(0 to 100)

// --- file: alpha/t.maxon
export typealias Score = int(0 to 200)

// --- file: mid/t.maxon
export typealias Score = int(0 to 150)

// --- file: app/main.maxon
function main() returns ExitCode
	let x = 50 as Score
	return x
end 'main'
```
```maxoncstderr
error E3011: app/<fragment>:13:13: Unknown type 'Score': a declaration of another module is named with its module, as 'alpha.Score' or 'mid.Score' or 'zulu.Score'
```


<!-- test: error.a-bare-function-alias-two-modules-export-is-refused-at-the-reference -->
A function typealias is refused on the same terms as a ranged one. Two directories export `Step` over the identical
shape; the shapes agreeing does not make the bare reference reach either, so it is refused at the reference.
```maxon
// --- file: api/t.maxon
export typealias Step = function(int) returns int

// --- file: legacy/t.maxon
export typealias Step = function(int) returns int

// --- file: app/main.maxon
typealias Integer = int(i64.min to i64.max)

function run(f Step) returns Integer
	return f(1)
end 'run'

function main() returns ExitCode
	return run(function(n Integer) gives n + 1) as ExitCode
end 'main'
```
```maxoncstderr
error E3011: app/<fragment>:11:16: Unknown type 'Step': a declaration of another module is named with its module, as 'api.Step' or 'legacy.Step'
```

<!-- test: error.a-bare-name-two-modules-export-is-refused-at-the-as-of-a-cast -->
The refusal of a cast target points at the `as` of the cast. The binding name is 21 characters, so the `as` column
(33) cannot be confused with the binding's (6), the operand's (30), the type token's (36) or the statement's.
```maxon
// --- file: api/types.maxon
export typealias Score = int(0 to 100)

// --- file: legacy/types.maxon
export typealias Score = int(0 to 200)

// --- file: app/main.maxon
function main() returns ExitCode
	let averyveryverylongname = 50 as Score
	return averyveryverylongname
end 'main'
```
```maxoncstderr
error E3011: app/<fragment>:10:33: Unknown type 'Score': a declaration of another module is named with its module, as 'api.Score' or 'legacy.Score'
```


<!-- test: exported-cross-form-typealias-qualified -->
The same pair disambiguated, and it is the half that proves the two declarations both SURVIVED rather
than one having been discarded to silence the diagnostic: `api.Score` is used as a ranged type and
`legacy.Score` as a function type, in one file, at once. A cure that dropped either declaration would
still pass the E3063 case above.
```maxon
// --- file: api/types.maxon
export typealias Score = int(0 to 100)

// --- file: legacy/types.maxon
export typealias Score = function() returns ExitCode

// --- file: app/main.maxon
function run(f legacy.Score) returns ExitCode
	return f()
end 'run'

function seven() returns ExitCode
	return 7
end 'seven'

function main() returns ExitCode
	let score = try (seven() * 5) as api.Score otherwise panic("out of range")
	return try (score as ExitCode) + run(seven) otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error.a-user-directory-named-stdlib-cannot-be-a-namespace -->
A project directory named `stdlib` would be a namespace spelled exactly like the library's, so `stdlib.Score`
could name neither declaration for certain. The directory is refused when the program is loaded.
```maxon
// --- file: api/types.maxon
export typealias Score = int(0 to 100)

// --- file: stdlib/types.maxon
export typealias Score = int(0 to 200)

// --- file: app/main.maxon
function main() returns ExitCode
	let x = 50 as Score
	return x
end 'main'
```
```maxoncstderr
error E3182: <project>/stdlib:1:1: the directory 'stdlib' cannot be written as a qualifier; rename it to an identifier that is not reserved
```

<!-- test: an-author-export-beside-the-librarys-alias-over-another-primitive-is-what-the-bare-name-means -->
An author's `float` `Byte` beside the library's `int` one: the two declarations coexist whatever their
underlying primitives, and the bare read from a third file means the author's, because a library
declaration never takes part in ambiguity. `0.75` keeps its fraction only in the `float` alias.
```maxon
// --- file: legacy/types.maxon
export typealias Byte = float(0.0 to 1.0)

// --- file: app/main.maxon
function main() returns ExitCode
	let b = try 0.75 as legacy.Byte otherwise panic("out of range")
	return 3 if b > 0.5 else 4
end 'main'
```
```exitcode
3
```

<!-- test: an-author-export-beside-the-librarys-alias-over-another-primitive-is-named-by-its-directory -->
Both declarations stand and both qualified spellings work; `stdlib.Byte` is the same type as the `Byte` a
byte-string literal's elements carry (104 - 7 + 1).
```maxon
// --- file: legacy/types.maxon
export typealias Byte = float(0.0 to 1.0)

// --- file: app/main.maxon
function main() returns ExitCode
	let bytes = b"hi"
	let h = try bytes.get(0) otherwise 0
	let f = try 0.5 as legacy.Byte otherwise panic("out of range")
	return try (h - (7 as stdlib.Byte) + (1 if f > 0.25 else 0)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
98
```

<!-- test: a-project-export-and-the-librarys-are-each-named-by-their-directory -->
The qualified twin of `project-export-shadows-stdlib-export`, in a type position and as a static call's base.
```maxon
// --- file: lib/types.maxon
export typealias StringArray = Array with String

// --- file: app/main.maxon
function countMine(xs lib.StringArray) returns ExitCode
	return try xs.count() as ExitCode otherwise panic("out of range")
end 'countMine'

function countTheirs(xs stdlib.StringArray) returns ExitCode
	return try xs.count() as ExitCode otherwise panic("out of range")
end 'countTheirs'

function main() returns ExitCode
	var mine = lib.StringArray.create(0)
	mine.push("a")
	var theirs = stdlib.StringArray.create(0)
	theirs.push("b")
	theirs.push("c")
	return try (countMine(mine) * 10 + countTheirs(theirs)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
12
```

<!-- test: error.a-bare-generic-alias-two-modules-export-is-refused -->
A generic alias is refused on the same terms as a ranged one: two directories export `Bag`, and a bare `Bag` in a
parameter type of a third module is refused naming both.
```maxon
// --- file: lib/t.maxon
export typealias Bag = Array with ExitCode

// --- file: alt/u.maxon
export typealias Bag = Array with bool

// --- file: app/main.maxon
function first(b Bag) returns ExitCode
	return try b.get(0) otherwise 0
end 'first'

function main() returns ExitCode
	var b = lib.Bag.create(0)
	b.push(7)
	return first(b)
end 'main'
```
```maxoncstderr
error E3011: app/<fragment>:9:18: Unknown type 'Bag': a declaration of another module is named with its module, as 'alt.Bag' or 'lib.Bag'
```

<!-- test: generic-tuple-and-nominal-names-are-named-by-their-directory -->
Every kind an E3063 list can name resolves through its qualified spelling (7 + 3 + 5 + 1).
```maxon
// --- file: lib/t.maxon
export type Point
	export var x as ExitCode

	export static function make() returns Point
		return Point{x: 5}
	end 'make'
end 'Point'

export typealias Bag = Array with ExitCode

export typealias Pair = (ExitCode, ExitCode)

// --- file: alt/u.maxon
export typealias Bag = Array with bool

export typealias Pair = (bool, bool)

// --- file: app/main.maxon
function first(b lib.Bag) returns ExitCode
	return try b.get(0) otherwise 0
end 'first'

function sum(p lib.Pair) returns ExitCode
	let (a, b) = p
	return try a + b otherwise panic("out of range")
end 'sum'

function flags(p alt.Pair, marks alt.Bag) returns ExitCode
	let (a, b) = p
	let marked = try marks.get(0) otherwise false
	return 1 if a and not b and marked else 0
end 'flags'

function main() returns ExitCode
	var b = lib.Bag.create(0)
	b.push(7)
	let p = lib.Point.make()
	let marks = alt.Bag from [true]
	return try first(b) + sum((1, 2)) + p.x + flags((true, false), marks: marks) otherwise panic("out of range")
end 'main'
```
```exitcode
16
```

<!-- test: a-user-type-beside-the-librarys-alias-is-what-the-bare-name-means -->
The cross-KIND pair: a user `type` against `stdlib/Builtins.maxon`'s public `typealias FullRangeInt`, read from a
third file as a static call's base. The library's declaration takes no part in ambiguity, so the bare name
is the user's `type`, the only one of the two with a `create`.
```maxon
// --- file: lib/p.maxon
export type FullRangeInt
	export let value as ExitCode

	export static function create(value ExitCode) returns FullRangeInt
		return Self{value: value}
	end 'create'
end 'FullRangeInt'

// --- file: app/main.maxon
function main() returns ExitCode
	let p = lib.FullRangeInt.create(7)
	return p.value
end 'main'
```
```exitcode
7
```

<!-- test: a-user-type-and-the-librarys-alias-are-each-named-by-their-directory -->
The qualified twin of the case above.
```maxon
// --- file: lib/p.maxon
export type FullRangeInt
	export let value as ExitCode

	export static function create(value ExitCode) returns FullRangeInt
		return Self{value: value}
	end 'create'
end 'FullRangeInt'

// --- file: app/main.maxon
function valueOf(p lib.FullRangeInt) returns ExitCode
	return p.value
end 'valueOf'

function main() returns ExitCode
	let p = lib.FullRangeInt.create(7)
	let five = (valueOf(p) - 2) as stdlib.FullRangeInt
	return try valueOf(p) + (five as ExitCode) otherwise panic("out of range")
end 'main'
```
```exitcode
12
```

<!-- test: a-user-type-beside-the-librarys-type-is-what-the-bare-name-means -->
A user `type Clock` exported beside `stdlib/Clock.maxon`'s public `Clock`, read bare from a third file. The
library's declaration moves out of the user's way (`__Clock`) and takes no part in ambiguity, so the bare
name is the user's type, the one with a `make`.
```maxon
// --- file: lib/clock.maxon
export type Clock
	export var ticks as ExitCode

	export static function make() returns Clock
		return Clock{ticks: 7}
	end 'make'
end 'Clock'

// --- file: app/main.maxon
function main() returns ExitCode
	let c = lib.Clock.make()
	return c.ticks
end 'main'
```
```exitcode
7
```

<!-- test: a-user-type-and-the-librarys-type-are-each-named-by-their-directory -->
`stdlib.X` reaches the library's type and `lib.X` the user's, in a struct FIELD (recorded by the declaration
sweep), a throws clause, a static call and an enum case (7 + 10 + 2 + 20). The match on the library's `ParseError`
names all its cases, `outOfRange` too.
```maxon
// --- file: lib/clock.maxon
export type Clock
	export var ticks as ExitCode

	export static function make() returns Clock
		return Clock{ticks: 7}
	end 'make'
end 'Clock'

// --- file: lib/errors.maxon
export enum ParseError implements Error
	mine
	yours
end 'ParseError'

// --- file: app/main.maxon
type Holder
	export var mine as lib.Clock
	export var theirs as stdlib.ParseError
	export var ours as lib.ParseError

	static function make() returns Holder
		return Holder{mine: lib.Clock.make(), theirs: stdlib.ParseError.invalidFormat, ours: lib.ParseError.yours}
	end 'make'
end 'Holder'

function parsed(text String) returns ExitCode throws stdlib.ParseError
	let value = try int.fromString(text)
	return try value as ExitCode otherwise panic("out of range")
end 'parsed'

function main() returns ExitCode
	let h = Holder.make()
	let started = stdlib.Clock.nowMs()
	let theirs = match h.theirs 'which'
		invalidFormat gives 10
		outOfRange gives 11
	end 'which'
	let ours = match h.ours 'which'
		mine gives 1
		yours gives 2
	end 'which'
	let n = try parsed("x") otherwise 20
	return try h.mine.ticks + theirs + ours + n + (0 if started >= 0 else 1) otherwise panic("out of range")
end 'main'
```
```exitcode
39
```

<!-- test: error.a-bare-array-from-head-two-modules-export-is-refused -->
Two directories export an `Array` instance alias of one name, so a bare `from` head in a third module reaches
neither and is refused as an undefined name, with the qualified spellings.
```maxon
// --- file: api/types.maxon
export typealias Small = int(0 to 255)

export typealias Smalls = Array with Small

// --- file: legacy/types.maxon
export typealias Smalls = Array with bool

// --- file: app/main.maxon
function main() returns ExitCode
	let xs = Smalls from [1, 2]
	print("{xs.count()}")
	return 0
end 'main'
```
```maxoncstderr
error E2004: app/<fragment>:12:11: Undefined variable 'Smalls': a declaration of another module is named with its module, as 'api.Smalls' or 'legacy.Smalls'
```

<!-- test: a-bare-literal-init-head-beside-the-librarys-builds-the-users-type -->
A user `FilePath` exported beside the library's: a bare `FilePath from "…"` in a third file builds the user's
type, because the library's declaration takes no part in ambiguity. Only the user's has a `text` field.
```maxon
// --- file: lib/path.maxon
export type FilePath implements InitableFromStringLiteral
	export let text as String

	export static function init(value String) returns FilePath
		return Self{text: value.clone()}
	end 'init'
end 'FilePath'

// --- file: app/main.maxon
function main() returns ExitCode
	let p = lib.FilePath from "x"
	print("{p.text}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
x
```

<!-- test: a-qualified-literal-init-head-names-the-type-it-qualifies -->
The qualified spelling of that `FilePath` builds the user's type.
```maxon
// --- file: lib/path.maxon
export type FilePath implements InitableFromStringLiteral
	export let text as String

	export static function init(value String) returns FilePath
		return Self{text: value.clone()}
	end 'init'
end 'FilePath'

// --- file: app/main.maxon
function main() returns ExitCode
	let p = lib.FilePath from "abc"
	return try p.text.byteLength() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: a-qualified-array-from-head-names-the-alias-it-qualifies -->
The spelling E3063 prescribes for that `Smalls` builds the `Array` instance its directory declares.
```maxon
// --- file: api/types.maxon
export typealias Smalls = Array with ExitCode

// --- file: legacy/types.maxon
export typealias Smalls = Array with bool

// --- file: app/main.maxon
function main() returns ExitCode
	let xs = api.Smalls from [1, 2, 3]
	let flags = legacy.Smalls from [true]
	return try (xs.count() * flags.count()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: a-qualified-set-from-head-names-the-alias-it-qualifies -->
A user `CharSet` exported beside the library's: each qualified head builds the set its own declaration states.
```maxon
// --- file: api/chars.maxon
export typealias CharSet = Set with Character

// --- file: app/main.maxon
function main() returns ExitCode
	let mine = api.CharSet from ['a', 'b']
	let theirs = stdlib.CharSet from ['x', 'y', 'z']
	return try (mine.count() * 10 + theirs.count()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
23
```

<!-- test: a-qualified-array-from-head-names-the-alias-it-qualifies-at-top-level -->
A top-level constant's qualified `from` head builds the `Array` instance its directory declares, as a body's does.
```maxon
// --- file: api/types.maxon
export typealias Smalls = Array with ExitCode

// --- file: legacy/types.maxon
export typealias Smalls = Array with bool

// --- file: app/main.maxon
let Xs = api.Smalls from [1, 2, 3]

let Flags = legacy.Smalls from [true]

function main() returns ExitCode
	return try (Xs.count() * Flags.count()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: a-qualified-set-from-head-names-the-alias-it-qualifies-at-top-level -->
Each qualified `CharSet` head of a top-level constant builds the set its own declaration states.
```maxon
// --- file: api/chars.maxon
export typealias CharSet = Set with Character

// --- file: app/main.maxon
let Mine = api.CharSet from ['a', 'b']

let Theirs = stdlib.CharSet from ['x', 'y', 'z']

function main() returns ExitCode
	return try (Mine.count() * 10 + Theirs.count()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
23
```

<!-- test: error.a-bare-name-two-modules-export-is-refused-in-a-top-level-cast-target -->
A top-level constant's cast target is a type position like any other, so a bare name that two other modules export
is refused there too.
```maxon
// --- file: api/types.maxon
export typealias Score = int(0 to 100)

// --- file: legacy/types.maxon
export typealias Score = int(0 to 200)

// --- file: app/main.maxon
let K = 50 as Score

function main() returns ExitCode
	return K
end 'main'
```
```maxoncstderr
error E3011: app/<fragment>:9:12: Unknown type 'Score': a declaration of another module is named with its module, as 'api.Score' or 'legacy.Score'
```

<!-- test: two-unmarked-library-aliases-no-reader-can-both-name-coexist -->
Two unmarked aliases of one name in two library directories neither of which contains the other: no file can
name both, so neither is a duplicate of the other.
```maxon
// --- stdlib-overlay: core/StringHash.maxon
typealias OverlayLocalWidth = int(0 to 7)
// --- stdlib-overlay: _helpers/slotScan.maxon
typealias OverlayLocalWidth = int(0 to 9)
// --- file: main.maxon
function main() returns ExitCode
	return 3
end 'main'
```
```exitcode
3
```
