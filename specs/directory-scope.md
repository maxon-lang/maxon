---
feature: directory-scope
status: stable
keywords: [visibility, directory, module, export, field, E3008, E3014, E3092, E3167, E3219]
category: diagnostics
---

# Directory scope — an unmarked declaration belongs to its directory

## Documentation

A declaration written with no visibility modifier belongs to the module of its directory alone: it is visible to every
file of its declaring directory and to no other file, a subdirectory's included, which is a module of its own
(`feature.sub` beside `feature`). That holds for a top-level `function`, `let`, `type`, `enum`, `union`, `interface` and
`typealias`, for a method and a static member, for a nested typealias, and for a field. `export` makes a declaration
visible to the tree rooted at its module's parent, and `public` to every program. No tier narrower than a directory
exists. Another module's names are written with its module, `feature.Box`, and the project root's with `export.`.

A file that names an unmarked declaration of another directory is refused where it writes the name:
**E3008** `'<name>' is not exported from module <module>`, and **E3014** `field '<Type>.<field>' is not exported from
module <module>` for a field. A field's directory is its type's.

The root directory is a module like any other, so an unmarked declaration there belongs to the root alone.

### The directory test is by SEGMENT, never by character prefix

`feature2/` is not `feature/`. A prefix test that forgot the separator would say it was, and
that is a wrong ANSWER about what another directory may name, not a missing diagnostic.

### The audits draw the same boundary

An `export` declaration that nothing outside its declaring directory's subtree names is **E3092**. `public` is exempt. An
unmarked declaration that nothing live in its directory names is **E3219**. An exported surface that names an unmarked
declaration is **E3167**, which calls the unmarked tier `unexported`.

### `module` is an identifier

`module` names nothing special. Written where a modifier would go, it is a stray word, and the parser refuses it
as it refuses any other.

## Tests

<!-- test: an-unmarked-function-is-visible-to-another-file-of-its-directory -->
```maxon
// --- file: helper.maxon
function helper() returns ExitCode
	return 42
end 'helper'

// --- file: main.maxon
function main() returns ExitCode
	return helper()
end 'main'
```
```exitcode
42
```

<!-- test: every-unmarked-declaration-kind-is-visible-to-another-file-of-its-directory -->
A type, its static factory and its method, a typealias used as a cast target, and a top-level `let`, all
unmarked in `lib.maxon` and all named from `main.maxon` (30 + 7 + 5).
```maxon
// --- file: lib.maxon
typealias Score = int(0 to 100)

let BONUS = 5 as Score

type Counter
	var total as Score

	static function create(start Score) returns Self
		return Self{total: start}
	end 'create'

	function added(n Score) returns Score
		return try total + n otherwise panic("out of range")
	end 'added'
end 'Counter'

// --- file: main.maxon
function main() returns ExitCode
	let c = Counter.create(30)
	return c.added((7 as Score) + BONUS) as ExitCode
end 'main'
```
```exitcode
42
```

<!-- test: a-public-function-is-visible-from-a-subdirectory-reached-through-a-public-bridge -->
`feature/sub/b.maxon` is a module of its own, so it names `feature/a.maxon`'s `helper` by its module, which `helper`'s
`public` allows; the root reaches `feature/sub/` through its `public` `bridge`.
```maxon
// --- file: feature/a.maxon
public function helper() returns ExitCode
	return 40
end 'helper'

// --- file: feature/sub/b.maxon
public function bridge() returns ExitCode
	return try feature.helper() + 2 otherwise panic("out of range")
end 'bridge'

// --- file: main.maxon
function main() returns ExitCode
	return feature.sub.bridge()
end 'main'
```
```exitcode
42
```

<!-- test: error.an-unmarked-function-is-not-visible-from-a-sibling-directory -->
```maxon
// --- file: feature/helper.maxon
typealias Integer = int(i64.min to i64.max)

function helper() returns Integer
	return 42
end 'helper'

// --- file: other/main.maxon
function main() returns ExitCode
	return helper()
end 'main'
```
```maxoncstderr
error E3008: other/specs/directory-scope/error.an-unmarked-function-is-not-visible-from-a-sibling-directory.maxon:11:9: 'helper' is not exported from module feature: mark it 'export' to use it from module other
```

<!-- test: an-unmarked-field-is-read-and-written-by-another-type-and-a-sibling-files-extension -->
`Filler` is another type in `Box`'s file, and `grow.maxon` holds an `extension Box` in the same directory: both
read and write the unmarked `v` (11 + 31).
```maxon
// --- file: box.maxon
type Box
	var v as ExitCode

	static function create() returns Self
		return Self{v: 1}
	end 'create'
end 'Box'

type Filler
	var step as ExitCode

	static function create() returns Self
		return Self{step: 10}
	end 'create'

	function fill() returns ExitCode
		var b = Box.create()
		b.v = try b.v + step otherwise panic("out of range")
		return b.v
	end 'fill'
end 'Filler'

// --- file: grow.maxon
extension Box
	function grown(mutates self) returns ExitCode
		self.v = try self.v + 20 otherwise panic("out of range")
		return try v + 10 otherwise panic("out of range")
	end 'grown'
end 'Box'

// --- file: main.maxon
function main() returns ExitCode
	let filled = Filler.create().fill()
	var b = Box.create()
	return try filled + b.grown() otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error.an-unmarked-field-is-not-readable-outside-the-subtree -->
The TYPE is exported and the FIELD is unmarked, so the reader may name `Box` and may not read `v`.
```maxon
// --- file: feature/box.maxon
export typealias Integer = int(i64.min to i64.max)

export type Box
	var v as Integer

	export static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'
end 'Box'

// --- file: other/main.maxon
function main() returns ExitCode
	let b = feature.Box.create(42)
	return b.v
end 'main'
```
```maxoncstderr
error E3014: other/specs/directory-scope/error.an-unmarked-field-is-not-readable-outside-the-subtree.maxon:16:11: field 'Box.v' is not exported from module feature: mark it 'export' to use it from module other
```

<!-- test: an-exported-field-is-readable-from-a-subdirectory -->
```maxon
// --- file: feature/box.maxon
public type Box
	export var v as ExitCode

	export static function create(v ExitCode) returns Self
		return Self{v: v}
	end 'create'
end 'Box'

// --- file: feature/sub/main.maxon
function main() returns ExitCode
	let b = feature.Box.create(42)
	return b.v
end 'main'
```
```exitcode
42
```

<!-- test: error.module-before-a-declaration-is-a-stray-word -->
```maxon
module function helper() returns ExitCode
	return 42
end 'helper'

function main() returns ExitCode
	return helper()
end 'main'
```
```maxoncstderr
error E2010: <fragment>:2:1: Expected a declaration but got 'module'
error E3004: <fragment>:7:9: call to undefined function 'helper'
```

<!-- test: error.module-before-a-member-is-a-stray-word -->
```maxon
type Box
	module var n as Count
end 'Box'

function main() returns ExitCode
	return 0
end 'main'

typealias Count = int(0 to 100)
```
```maxoncstderr
error E2010: specs/directory-scope/error.module-before-a-member-is-a-stray-word.maxon:3:2: Expected '@', 'export', 'function', 'let', 'public', 'static', 'typealias' or 'var' but got 'module'
```

<!-- test: error.module-after-export-is-a-stray-word -->
```maxon
export module let LIMIT = 21

function main() returns ExitCode
	return LIMIT
end 'main'
```
```maxoncstderr
error E2010: <fragment>:2:8: Expected 'extension' but got 'module'
error E2004: <fragment>:5:9: Undefined variable 'LIMIT'
```

<!-- test: error.an-export-read-only-inside-its-directory-is-reported -->
`helper` is read by `lib/b.maxon` alone, which an unmarked `helper` would serve as well.
```maxon
// --- file: lib/a.maxon
export function helper() returns ExitCode
	return 40
end 'helper'

// --- file: lib/b.maxon
export function bridge() returns ExitCode
	return try helper() + 2 otherwise panic("out of range")
end 'bridge'

// --- file: main.maxon
function main() returns ExitCode
	return lib.bridge()
end 'main'
```
```maxoncstderr
error E3092: lib/<fragment>:3:17: exported function 'lib.helper' is never referenced outside its declaring directory
```

<!-- test: error.an-unmarked-function-nothing-in-its-directory-names-is-unused -->
```maxon
// --- file: lib/a.maxon
function helper() returns ExitCode
	return 40
end 'helper'

// --- file: lib/b.maxon
export function answer() returns ExitCode
	return 42
end 'answer'

// --- file: main.maxon
function main() returns ExitCode
	return lib.answer()
end 'main'
```
```maxoncstderr
error E3219: lib/<fragment>:3:10: unused function: 'helper' is not exported and nothing live in its directory names it; delete it
```

<!-- test: error.an-exported-function-naming-an-unmarked-typealias-is-reported -->
```maxon
// --- file: api/lib.maxon
typealias ElementIndex = int(0 to 100)

export function f(i ElementIndex) returns ExitCode
	return i as ExitCode
end 'f'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.f(7)
end 'main'
```
```maxoncstderr
error E3167: api/<fragment>:5:17: exported function 'api.f' names unexported typealias 'ElementIndex' in the type of parameter 'i'
```

<!-- test: module-is-an-ordinary-identifier -->
`module` names a top-level constant, a field, a static factory's parameter, a free function's
parameter and a local `var`.
```maxon
typealias Integer = int(i64.min to i64.max)

let module = 5

type Holder
	export var module as Integer

	static function create(module Integer) returns Self
		return Self{module: module}
	end 'create'
end 'Holder'

function twice(module Integer) returns Integer
	var doubled = module
	doubled = try doubled + module otherwise panic("out of range")
	return doubled
end 'twice'

function main() returns ExitCode
	let h = Holder.create(module + 11)
	var module = 5 as Integer
	module = module + 1
	return try (twice(module) + h.module + module) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
34
```

<!-- test: a-function-in-a-subdirectory-is-visible-to-its-sibling-file -->
```maxon
// --- file: feature/helper.maxon
typealias Integer = int(i64.min to i64.max)

function helper() returns Integer
	return 42
end 'helper'

// --- file: feature/main.maxon
function main() returns ExitCode
	return try helper() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-public-function-is-visible-from-a-deeper-subdirectory -->
```maxon
// --- file: feature/helper.maxon
public typealias Integer = int(i64.min to i64.max)

public function helper() returns Integer
	return 42
end 'helper'

// --- file: feature/sub/deep.maxon
function main() returns ExitCode
	return try feature.helper() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error.an-unmarked-function-is-not-visible-from-the-parent-directory -->
```maxon
// --- file: feature/helper.maxon
typealias Integer = int(i64.min to i64.max)

function helper() returns Integer
	return 42
end 'helper'

// --- file: main.maxon
function main() returns ExitCode
	return helper()
end 'main'
```
```maxoncstderr
error E3008: specs/directory-scope/error.an-unmarked-function-is-not-visible-from-the-parent-directory.maxon:11:9: 'helper' is not exported from module feature: mark it 'export' to use it from the project root
```

<!-- test: a-type-and-its-fields-are-visible-to-a-sibling-file -->
```maxon
// --- file: feature/point.maxon
typealias Integer = int(i64.min to i64.max)

type Point
	var x as Integer
	var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

// --- file: feature/main.maxon
function main() returns ExitCode
	let p = Point.create(20, y: 22)
	return try p.x + p.y otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: an-unmarked-enum-is-visible-to-a-sibling-file -->
```maxon
// --- file: feature/color.maxon
enum Color
	red
	green
	blue
end 'Color'

// --- file: feature/main.maxon
function main() returns ExitCode
	let c = Color.blue
	match c 'check'
		blue then return 42
		red then return 0
		green then return 0
	end 'check'
end 'main'
```
```exitcode
42
```

<!-- test: unmarked-functions-call-each-other-across-three-files-of-a-directory -->
```maxon
// --- file: feature/inner.maxon
typealias Integer = int(i64.min to i64.max)

function inner() returns Integer
	return 22
end 'inner'

// --- file: feature/outer.maxon
typealias Int = int(i64.min to i64.max)

function outer() returns Int
	return try inner() + 20 otherwise panic("out of range")
end 'outer'

// --- file: feature/main.maxon
function main() returns ExitCode
	return try outer() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: an-unmarked-let-is-readable-from-a-sibling-files-constant-initializer -->
```maxon
// --- file: feature/limits.maxon
let LIMIT = 21

// --- file: feature/main.maxon
let DOUBLE = LIMIT * 2

function main() returns ExitCode
	return DOUBLE
end 'main'
```
```exitcode
42
```

<!-- test: a-public-let-is-readable-from-a-constant-initializer-in-a-subdirectory -->
```maxon
// --- file: feature/limits.maxon
public let LIMIT = 21

// --- file: feature/sub/main.maxon
let DOUBLE = feature.LIMIT * 2

function main() returns ExitCode
	return DOUBLE
end 'main'
```
```exitcode
42
```

<!-- test: error.an-unmarked-let-is-not-readable-from-another-directorys-constant-initializer -->
The compiler collects every file's constant declarations before folding any of them, and that does not widen
what a file may read.
```maxon
// --- file: feature/limits.maxon
let LIMIT = 21

// --- file: other/main.maxon
let DOUBLE = LIMIT * 2

function main() returns ExitCode
	return DOUBLE
end 'main'
```
```maxoncstderr
error E2004: other/specs/directory-scope/error.an-unmarked-let-is-not-readable-from-another-directorys-constant-initializer.maxon:6:14: Undefined variable 'LIMIT': 'LIMIT' is not exported from module feature: mark it 'export' to use it from module other
```

<!-- test: error.an-unmarked-let-is-not-readable-from-another-directorys-body -->
```maxon
// --- file: feature/limits.maxon
let LIMIT = 21

// --- file: other/main.maxon
function main() returns ExitCode
	let double = LIMIT * 2
	return double
end 'main'
```
```maxoncstderr
error E2004: other/specs/directory-scope/error.an-unmarked-let-is-not-readable-from-another-directorys-body.maxon:7:15: Undefined variable 'LIMIT': 'LIMIT' is not exported from module feature: mark it 'export' to use it from module other
```

<!-- test: error.a-sibling-directory-sharing-a-name-prefix-is-outside-the-subtree -->
`feature2/` is not a subdirectory of `feature/`. A character-prefix subtree test would admit it.
```maxon
// --- file: feature/helper.maxon
typealias Integer = int(i64.min to i64.max)

function helper() returns Integer
	return 42
end 'helper'

// --- file: feature2/main.maxon
function main() returns ExitCode
	return helper()
end 'main'
```
```maxoncstderr
error E3008: feature2/specs/directory-scope/error.a-sibling-directory-sharing-a-name-prefix-is-outside-the-subtree.maxon:11:9: 'helper' is not exported from module feature: mark it 'export' to use it from module feature2
```

<!-- test: a-root-level-public-declaration-is-visible-from-a-subdirectory -->
The root directory is a module like any other: a `public` declaration written there is named from a subdirectory
as `export.helper`.
```maxon
// --- file: root.maxon
public typealias Integer = int(i64.min to i64.max)

public function helper() returns Integer
	return 42
end 'helper'

// --- file: sub/main.maxon
function main() returns ExitCode
	return try export.helper() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error.an-unmarked-typealias-is-not-a-cast-target-outside-the-subtree -->
A cast to an unmarked typealias of another directory is refused where the alias is written.
```maxon
// --- file: feature/types.maxon
typealias Score = int(0 to 100)

// --- file: other/main.maxon
function main() returns ExitCode
	let s = 42 as Score
	return s
end 'main'
```
```maxoncstderr
error E3008: other/<fragment>:7:16: 'Score' is not exported from module feature: mark it 'export' to use it from module other
```

<!-- test: error.an-unmarked-enum-binds-nothing-outside-the-subtree -->
A declared enum the reading file may not name is not an enum reference at all, so the base falls
through to the same diagnostic a misspelled name gets.
```maxon
// --- file: feature/color.maxon
enum Color
	red
	blue
end 'Color'

// --- file: other/main.maxon
function main() returns ExitCode
	let c = Color.blue
	return 0
end 'main'
```
```maxoncstderr
error E3008: other/specs/directory-scope/error.an-unmarked-enum-binds-nothing-outside-the-subtree.maxon:10:10: 'Color' is not exported from module feature: mark it 'export' to use it from module other
```

<!-- test: error.an-exported-field-of-an-unmarked-type-is-reported-and-a-method-called-through-it-is-not -->
A reader outside the subtree holds a `Shelf`'s `Box` without naming `Box`, and calls its exported `get`: the call is
accepted, and the field that names the unmarked type is the one error.
```maxon
// --- file: feature/box.maxon
export typealias Integer = int(i64.min to i64.max)

type Box
	var v as Integer

	static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'

	export function get() returns Integer
		return self.v
	end 'get'
end 'Box'

export type Shelf
	export var box as Box

	export static function make() returns Self
		return Self{box: Box.create(42)}
	end 'make'
end 'Shelf'

// --- file: other/main.maxon
function main() returns ExitCode
	let s = feature.Shelf.make()
	print("{s.box.get()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3167: feature/<fragment>:18:20: exported field 'feature.Shelf.box' names unexported type 'Box' in its type
```

<!-- test: a-public-type-is-reachable-from-a-subdirectory -->
```maxon
// --- file: feature/box.maxon
public typealias Integer = int(i64.min to i64.max)

public type Box
	export var v as Integer

	public static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'
end 'Box'

// --- file: feature/sub/main.maxon
function main() returns ExitCode
	let b = feature.Box.create(42)
	return try b.v as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-file-reads-its-own-directorys-alias-not-an-unrelated-directorys -->
`lib/b.maxon` sees `lib/a.maxon`'s `Score`, so `150` fits; `z/`'s `Score`, which `lib/` cannot see, admits only
0 to 5.
```maxon
// --- file: lib/a.maxon
typealias Score = int(0 to 200)

// --- file: lib/b.maxon
export function pick() returns ExitCode
	return 150 as Score
end 'pick'

// --- file: z/z.maxon
typealias Score = int(0 to 5)

export function tiny() returns ExitCode
	let s = 1 as Score
	return s
end 'tiny'

// --- file: main.maxon
function main() returns ExitCode
	return try lib.pick() + z.tiny() otherwise panic("out of range")
end 'main'
```
```exitcode
151
```

<!-- test: error.a-qualified-static-call-head-the-reader-cannot-see-is-refused-and-the-file-reads-on -->
A qualified static-call head the reader may not name is refused at the name, and the refusal does not stop the
file: a second hidden name later in it is reported too, exactly as two bare ones are.
```maxon
// --- file: feature/types.maxon
typealias Bag = Array with ExitCode

typealias Score = int(0 to 100)

// --- file: other/main.maxon
function main() returns ExitCode
	var b = feature.Bag.create(0)
	b.push(4)
	let s = 7 as feature.Score
	print("{s} {b.count()}")
	return 0
end 'main'
```
```maxoncstderr
error E3008: other/<fragment>:9:10: 'Bag' is not exported from module feature: mark it 'export' to use it from module other
error E3008: other/<fragment>:11:15: 'Score' is not exported from module feature: mark it 'export' to use it from module other
```

<!-- test: error.an-unmarked-root-function-is-told-public-for-a-use-from-a-subdirectory -->
The project root's unmarked `helper` is visible to the root alone. `lib` lies under the root's directory, so an `export`
would be a use inside its declaring directory, which `lint` refuses (E3092): the refusal names `public`, the one marking
that reaches `lib` and passes lint.
```maxon
// --- file: b.maxon
function helper() returns ExitCode
	return 3
end 'helper'

// --- file: lib/main.maxon
function main() returns ExitCode
	return export.helper()
end 'main'
```
```maxoncstderr
error E3008: lib/specs/directory-scope/error.an-unmarked-root-function-is-told-public-for-a-use-from-a-subdirectory.maxon:9:16: 'helper' is not exported from the project root: mark it 'public' to use it from module lib, which lies under the project root's directory: an 'export' that only a module there names is unused (E3092)
```

<!-- test: error.an-unmarked-function-is-told-export-for-a-use-from-a-sibling-directory -->
`other` is no directory under `feature`, so an `export` of `helper` is read from outside its directory: `export` is
the marking the refusal names.
```maxon
// --- file: feature/api.maxon
function helper() returns ExitCode
	return 3
end 'helper'

// --- file: other/use.maxon
function main() returns ExitCode
	return feature.helper()
end 'main'
```
```maxoncstderr
error E3008: other/specs/directory-scope/error.an-unmarked-function-is-told-export-for-a-use-from-a-sibling-directory.maxon:9:17: 'helper' is not exported from module feature: mark it 'export' to use it from module other
```
