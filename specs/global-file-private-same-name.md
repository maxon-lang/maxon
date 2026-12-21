---
feature: global-file-private-same-name
status: stable
keywords: let, global, unmarked, visibility, directory, data-section, aliasing
category: language
---
# File-Private Globals With The Same Name

## Documentation

A top-level binding that is not `export`ed is visible only inside its declaring directory and its
subdirectories. Two files in different directories may therefore each declare a binding of the same
bare name with different values, and each file's reads and writes resolve to its OWN directory's storage.
Two files of ONE directory may not: a top-level name is declared once per directory, whatever its
visibility (`top-level-name-scope.md`), and the second declaration is E3006.

This mirrors the rule `top-level-let.md` states for an unmarked `let`
(`unmarked-same-name-cross-file`), and it is the same rule: the directory is the scope a name is
declared in and resolved from.

The distinction a binding with storage adds is that its storage is REAL. A scalar `let` inlines as a
literal at every use, so there is no slot for two constants to collide in; a managed binding has a `.data`
slot, and that slot's identity must be per-DIRECTORY, exactly as the name resolution is. A compiler whose
resolver is directory-scoped while its data label is global-by-name will alias the two declarations onto
one slot and silently return a wrong number.

## Tests

<!-- test: file-private-same-name-in-two-directories-through-a-generic-instance -->
Two files in two DIRECTORIES each declare an unmarked `limit`, `tag` and `word`. A generic type
declared in `a.maxon` has a method that reads them, and `app/main.maxon` instantiates it and calls that method
from beside its own three declarations of the same names. The method reads `a.maxon`'s declarations
whichever file instantiated it or called it, never `main.maxon`'s.

The answers are distinct on purpose: `weighA` is `5 + 3 + 2`, and `weighMain` is that method's `10` plus its
own `70 + 6 + 5`, so reading `main.maxon`'s `limit`, `tag` or `word` in the method changes the total.
```maxon
// --- file: lib/a.maxon
let limit = 5

let tag = b"AAA"

let word = "ab"

export type Box uses T
	export var value as T

	export static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'

	export function weigh() returns Count
		return limit + tag.count() + word.byteLength()
	end 'weigh'
end 'Box'

export typealias CountBox = Box with Count

export function weighA() returns Count
	let box = CountBox.create(1)
	return box.weigh()
end 'weighA'

// --- file: app/main.maxon
let limit = 70

let tag = b"BBBBBB"

let word = "cdefg"

function weighMain() returns Count
	let box = lib.CountBox.create(2)
	return try box.weigh() + limit + tag.count() + word.byteLength() otherwise panic("out of range")
end 'weighMain'

function main() returns ExitCode
	print("{lib.weighA()} {weighMain()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10 91
```

<!-- test: exported-globals-of-one-name-in-two-directories-are-read-qualified -->
An `export`ed top-level binding is declared in its directory's scope, so two directories that each `export let
LIMIT` declare two bindings, and a file that sees both reads each qualified: `alpha.LIMIT` is 42 and `beta.LIMIT`
is 34.
```maxon
// --- file: alpha/a.maxon
export let LIMIT = 42

// --- file: beta/b.maxon
export let LIMIT = 34

// --- file: app/main.maxon
function main() returns ExitCode
	return alpha.LIMIT + beta.LIMIT
end 'main'
```
```exitcode
76
```

<!-- test: error.a-bare-read-of-a-name-two-directories-export-is-ambiguous -->
`app/main.maxon` sees both directories' `LIMIT`, so a bare read of it is ambiguous and is E3095, as a bare call to a
function two directories export is.
```maxon
// --- file: alpha/a.maxon
export let LIMIT = 42

// --- file: beta/b.maxon
export let LIMIT = 34

// --- file: app/main.maxon
function main() returns ExitCode
	return LIMIT
end 'main'
```
```maxoncstderr
error E2004: app/<fragment>:10:9: Undefined variable 'LIMIT': a declaration of another module is named with its module, as 'alpha.LIMIT' or 'beta.LIMIT'
```

<!-- test: a-root-binding-owns-the-bare-name-beside-a-subdirectorys -->
The root declares an unmarked `let LIMIT` and `sub/` exports another. The root reads its own as the bare name (40)
and the subdirectory's as `sub.LIMIT` (2), so the two never collide.
```maxon
// --- file: main.maxon
let LIMIT = 40

function main() returns ExitCode
	return LIMIT + sub.LIMIT
end 'main'

// --- file: sub/s.maxon
export let LIMIT = 2
```
```exitcode
42
```

<!-- test: error.exported-global-in-two-files-one-directory -->
The same refusal with both declarations in ONE directory, pinning that it is not a directory
rule wearing a duplicate's clothes: a global's name is flat and project-wide, so the two files'
relative position never enters into it.
```maxon
// --- file: lib/a.maxon
export let LIMIT = 42

// --- file: lib/b.maxon
export let LIMIT = 34

// --- file: app/main.maxon
function main() returns ExitCode
	return lib.LIMIT as ExitCode
end 'main'
```
```maxoncstderr
error E3006: lib/<fragment>:6:12: duplicate definition of 'LIMIT' — already declared as `let LIMIT`
```

<!-- test: global-file-private-same-name.error.two-files-of-one-directory-each-declare-a-private-helper-of-one-name -->
Each file declares an unmarked `pick` and calls its own, and the two share one directory, so the name is
declared twice there: the later in path order is refused at its name.
```maxon
// --- file: a.maxon
function pick(s String) returns String
	return s
end 'pick'

export function useA(s String) returns String
	return pick(s)
end 'useA'

// --- file: main.maxon
typealias Cnt = int(0 to 100)

function pick(n Cnt) returns Cnt
	return n
end 'pick'

function main() returns ExitCode
	print("{useA("hi")}\n")
	print("{pick(1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3006: <fragment>:14:10: duplicate definition of 'pick' — already declared as `function pick`
```

<!-- test: global-file-private-same-name.two-directories-each-declare-a-private-helper-of-one-name -->
The same two helpers in two DIRECTORIES are two names, and each file means its own. Typing every call to the
name from the last declaration the sweep read (`app/main.maxon`'s, returning a `Cnt`) would refuse `lib/a.maxon`
— the file that is CORRECT — with an `E3005` on its `return`. The program prints `hi` then `1`, exit 0.
```maxon
// --- file: lib/a.maxon
function pick(s String) returns String
	return s.clone()
end 'pick'

export function useA(s String) returns String
	return pick(s)
end 'useA'

// --- file: app/main.maxon
typealias Cnt = int(0 to 100)

function pick(n Cnt) returns Cnt
	return n
end 'pick'

function main() returns ExitCode
	print("{lib.useA("hi")}\n")
	print("{pick(1)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hi
1
```

<!-- test: global-file-private-same-name.two-private-helpers-of-one-name-in-two-directories-returning-different-managed-types -->
The `stripTrailingCR` shape: two files of two directories, one unmarked helper name, parameter types that differ
AND return types that differ — and both of them MANAGED, so the divergence is not one any later retype could
repair. A result typed from the wrong member here is a leak in one direction and a drop of a record the
callee never wrote in the other, which is why the pair is pinned by `exitcode` and not by `stdout` alone.
```maxon
// --- file: lib/a.maxon
export typealias Integer = int(i64.min to i64.max)

function stripTrailingCR(bytes ByteArray) returns ByteArray
	return bytes.clone()
end 'stripTrailingCR'

export function byteCount(b ByteArray) returns Integer
	return stripTrailingCR(b).count()
end 'byteCount'

// --- file: app/main.maxon
function stripTrailingCR(line String) returns String
	return line.clone()
end 'stripTrailingCR'

function main() returns ExitCode
	print("{lib.byteCount(b"ab\r")}\n")
	print("{stripTrailingCR("xy")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
xy
```

<!-- test: a-field-and-a-struct-literal-label-named-like-a-contested-binding-keep-their-spelling -->
`alpha/` and `beta/` each export a `let counter`, and a type in `alpha/` has a field of the same name. A name
that is not a reference to the top-level binding is never respelled: the field's declaration, the `counter:` label
of the struct literal and `self.counter` stay `counter`, so `app/main.maxon`'s `cell.counter` reaches it.
```maxon
// --- file: alpha/cell.maxon
export let counter = 1

export type Cell
	export var counter as ExitCode

	export static function make() returns Cell
		return Cell{counter: 5}
	end 'make'

	export function bump(mutates self)
		self.counter = try self.counter + 1 otherwise panic("out of range")
	end 'bump'
end 'Cell'

// --- file: beta/count.maxon
export let counter = 10

// --- file: app/main.maxon
function main() returns ExitCode
	var cell = alpha.Cell.make()
	cell.bump()
	return try cell.counter + alpha.counter + beta.counter otherwise panic("out of range")
end 'main'
```
```exitcode
17
```

<!-- test: a-method-named-like-a-contested-binding-keeps-its-spelling -->
A method named `counter` in `alpha/`, beside `alpha/`'s own `let counter` and `beta/`'s: the method's declaration is
not a reference to the binding, so `meter.counter()` in another directory still finds it.
```maxon
// --- file: alpha/meter.maxon
export let counter = 1

export type Meter
	export let base as ExitCode

	export static function make() returns Meter
		return Meter{base: 20}
	end 'make'

	export function counter() returns ExitCode
		return try self.base + 1 otherwise panic("out of range")
	end 'counter'
end 'Meter'

// --- file: beta/count.maxon
export let counter = 10

// --- file: app/main.maxon
function main() returns ExitCode
	let meter = alpha.Meter.make()
	return try meter.counter() + alpha.counter + beta.counter + 10 otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-parameter-and-an-argument-label-named-like-a-contested-binding-keep-their-spelling -->
A parameter named `counter` in `alpha/`, beside two directories' `let counter`: the parameter is not the binding,
so the call's `counter:` label in `app/main.maxon` still names it.
```maxon
// --- file: alpha/seed.maxon
export let counter = 1

export function seed(counter ExitCode = 3, step ExitCode = 1) returns ExitCode
	return try counter * 10 + step otherwise panic("out of range")
end 'seed'

// --- file: beta/count.maxon
export let counter = 10

// --- file: app/main.maxon
function main() returns ExitCode
	return try alpha.seed(counter: 4, step: 2) + alpha.counter + beta.counter - 11 otherwise panic("the sum is not an exit code")
end 'main'
```
```exitcode
42
```

<!-- test: error.a-local-named-like-a-contested-binding-is-reported-by-its-own-name -->
A local that shadows `alpha/`'s `let counter` is a block-scope name: the diagnostic for the local nothing reads names it as
written, and the read of the binding before it stays a read of the binding.
```maxon
// --- file: alpha/shadow.maxon
export let counter = 1

export function pad(counter ExitCode) returns ExitCode
	return 1
end 'pad'

export function note() returns ExitCode
	let before = counter
	let counter = before + 10
	return before
end 'note'

// --- file: beta/count.maxon
export let counter = 10

// --- file: app/main.maxon
function main() returns ExitCode
	print("{alpha.pad(1)} {alpha.note()} {alpha.counter} {beta.counter}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3219: alpha/<fragment>:11:6: unused local: 'counter' is bound and nothing reads it; delete it, or discard its value with '_ = '
```

<!-- test: a-parameter-and-a-read-local-named-like-a-contested-binding-shadow-it -->
A parameter and a local that shadow `alpha/`'s `let counter` are block-scope names, and the parameter that nothing
reads is not reported: the program is accepted, and the read of the binding before the local that shadows it stays a
read of the binding.
```maxon
// --- file: alpha/shadow.maxon
export let counter = 1

export function pad(counter ExitCode) returns ExitCode
	return 1
end 'pad'

export function note() returns ExitCode
	let before = counter
	let counter = before + 10
	return before + counter
end 'note'

// --- file: beta/count.maxon
export let counter = 10

// --- file: app/main.maxon
function main() returns ExitCode
	print("{alpha.pad(1)} {alpha.note()} {alpha.counter} {beta.counter}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 12 1 10
```

<!-- test: a-bare-binding-read-means-the-readers-own-directorys-function -->
`alpha/` declares a free function `limit` and `beta/` exports a `let limit`. A bare `limit` in `alpha/` means the
reader's own directory's declaration, so it is a function value there; `beta`'s binding is read as `beta.limit`.
```maxon
// --- file: alpha/limit.maxon
export function limit() returns ExitCode
	return 7
end 'limit'

export function viaValue() returns ExitCode
	let f = limit
	return f()
end 'viaValue'

// --- file: beta/limit.maxon
export let limit = 100

// --- file: app/main.maxon
function main() returns ExitCode
	return try alpha.viaValue() + alpha.limit() + beta.limit - 72 otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-bare-binding-read-means-the-readers-own-directorys-function-beside-two-lets -->
The same pair with a second directory exporting a `let limit`: two bindings of the name are visible to `alpha/`,
and still its own function is the bare name's meaning, because the reader's own directory decides first.
```maxon
// --- file: alpha/limit.maxon
export function limit() returns ExitCode
	return 7
end 'limit'

export function viaValue() returns ExitCode
	let f = limit
	return f()
end 'viaValue'

// --- file: beta/limit.maxon
export let limit = 100

// --- file: gamma/limit.maxon
export let limit = 3

// --- file: app/main.maxon
function main() returns ExitCode
	return try alpha.viaValue() + alpha.limit() + beta.limit + gamma.limit - 75 otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-programs-export-let-shadows-a-library-binding-of-its-name -->
`stdlib/helpers/sort/driftQuicksort.maxon` declares `public let SmallSortThreshold = 32` and its sorts read it. A
program's own `export let SmallSortThreshold` is a different scope: the program reads its own value, and the
library's sort of forty elements still reads the library's, so the array comes out ordered.
```maxon
// --- file: lib/sizes.maxon
export let SmallSortThreshold = 7

// --- file: app/main.maxon
typealias Numbers = Array with ExitCode

function main() returns ExitCode
	var xs = Numbers.create(0)
	for i in 0 upto 40 'fill'
		xs.push((40 - i) as ExitCode)
	end 'fill'
	xs.sort()
	let first = try xs.get(0) otherwise 0
	let last = try xs.get(39) otherwise 0
	return try first + lib.SmallSortThreshold + last - 7 otherwise panic("out of range")
end 'main'
```
```exitcode
41
```

<!-- test: every-block-scope-form-named-like-a-contested-binding-keeps-its-own-meaning -->
A loop variable, a closure parameter, a union payload with its match-arm binding, a tuple destructuring and an enum
case are each spelled `counter` in `alpha/`, beside `alpha/`'s own `let counter` and `beta/`'s. Each is a block-scope name that
shadows the binding exactly as far as its scope runs: the reads inside it mean the local, and the reads before or after
it mean `alpha`'s binding.
```maxon
// --- file: alpha/forms.maxon
export let counter = 1

union Pick
	one(counter ExitCode)
	empty
end 'Pick'

enum Mode
	counter
	other
end 'Mode'

export function viaLoop() returns ExitCode
	var total = 0 as ExitCode
	for counter in 0 upto 3 'loop'
		total = total + (counter as ExitCode)
	end 'loop'
	return total + counter
end 'viaLoop'

export function viaClosure() returns ExitCode
	let add = function(counter ExitCode) gives try counter + 10 otherwise panic("out of range")
	return try add(5) + counter otherwise panic("out of range")
end 'viaClosure'

export function viaMatch() returns ExitCode
	let pick = Pick.one(7)
	let doubled = match pick 'arm'
		one(counter) gives counter * 2
		empty gives 0
	end 'arm'
	return try doubled + counter otherwise panic("out of range")
end 'viaMatch'

export function viaTuple() returns ExitCode
	let before = counter
	let (counter, other) = (5, 6)
	return before + counter + other
end 'viaTuple'

export function viaCase() returns ExitCode
	let mode = Mode.counter
	let picked = match mode 'arm'
		counter gives 20
		other gives 0
	end 'arm'
	return picked + counter
end 'viaCase'

// --- file: beta/count.maxon
export let counter = 10

// --- file: app/main.maxon
function main() returns ExitCode
	return try alpha.viaLoop() + alpha.viaClosure() + alpha.viaMatch() + alpha.viaTuple() + alpha.viaCase() + alpha.counter + beta.counter otherwise panic("out of range")
end 'main'
```
```exitcode
79
```

<!-- test: a-directory-and-the-one-beneath-it-each-read-their-own-unmarked-scalar-let-of-one-name -->
A directory and a directory beneath it each declare an unmarked `Limit`, and each directory's function reads its own:
an unmarked declaration is its module's alone, so the nearer one is not the only one in reach, and neither reaches
the other. The parent reaches the child's export by the child's full path, `lib.sub`.
```maxon
// --- file: lib/a.maxon
let Limit = 7

export function limitA() returns Count
	return Limit
end 'limitA'

export function limitB() returns Count
	return lib.sub.limitB()
end 'limitB'
// --- file: lib/sub/b.maxon
let Limit = 900

export function limitB() returns Count
	return Limit
end 'limitB'
// --- file: main.maxon
function main() returns ExitCode
	print("{lib.limitA()} {lib.limitB()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 900
```

<!-- test: two-sibling-library-directories-each-read-their-own-unmarked-scalar-let-of-one-name -->
`helpers/string/` and `helpers/hashtable/` each declare an unmarked `Limit`; neither directory contains the other,
so no file can name both, and each public function reads its own directory's.
```maxon
// --- stdlib-overlay: core/StringHash.maxon
let Limit = 7

public function overlayLimitA() returns Count
	return Limit
end 'overlayLimitA'
// --- stdlib-overlay: _helpers/slotScan.maxon
let Limit = 900

public function overlayLimitB() returns Count
	return Limit
end 'overlayLimitB'
// --- file: main.maxon
function main() returns ExitCode
	print("{overlayLimitA()} {overlayLimitB()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 900
```

<!-- test: a-directory-and-the-one-beneath-it-each-read-their-own-unmarked-managed-let-of-one-name -->
The same shape with a managed binding, which owns a `.data` slot per directory rather than inlining.
```maxon
// --- file: lib/a.maxon
let Tagline = "alpha"

export function taglineA() returns String
	return Tagline.clone()
end 'taglineA'

export function taglineB() returns String
	return lib.sub.taglineB()
end 'taglineB'
// --- file: lib/sub/b.maxon
let Tagline = "be"

export function taglineB() returns String
	return Tagline.clone()
end 'taglineB'
// --- file: main.maxon
function main() returns ExitCode
	print("{lib.taglineA()} {lib.taglineB()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
alpha be
```

<!-- test: two-sibling-library-directories-each-read-their-own-unmarked-managed-let-of-one-name -->
The managed binding in two sibling library directories.
```maxon
// --- stdlib-overlay: core/StringHash.maxon
let Tagline = "alpha"

public function overlayTaglineA() returns String
	return Tagline
end 'overlayTaglineA'
// --- stdlib-overlay: _helpers/slotScan.maxon
let Tagline = "be"

public function overlayTaglineB() returns String
	return Tagline
end 'overlayTaglineB'
// --- file: main.maxon
function main() returns ExitCode
	print("{overlayTaglineA()} {overlayTaglineB()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
alpha be
```
