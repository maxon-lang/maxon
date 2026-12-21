---
feature: character-set
status: experimental
keywords: [character-set, set, trim, unicode, general-category, ownership]
category: types
---

# CharacterSet and Character-keyed Sets — the shapes the trim and Unicode specs do not reach

## Documentation

`specs/string-trim.md`, `specs/unicode-category.md` and `specs/unicode-escape.md` are the acceptance
test for `CharacterSet`. This file is **not** a second copy of them: every case below is a shape those three
specs do not reach.

| Behaviour | Covered by |
|---|---|
| `trimStart` and `trimEnd` on an entirely trimmable string | `trim-start-all-match`, `trim-end-all-match` |
| a `Character` as the key of a `Set` | `character-key-insert-contains`, `character-key-remove`, `character-set-create` |
| the category of a codepoint above the BMP | `supplementary-plane-category`, `supplementary-plane-trim` |
| the top of the supplementary table and the `Cn` of a codepoint in no range | `supplementary-plane-table-bounds` |
| a `CharacterSet` built `from` a member set | `member-set-co-owned-by-from`, `one-member-set-fills-two-character-sets` |
| a malformed `\uNNNN` with all six bytes present | `malformed-escape-full-window` |

## Tests

<!-- test: trim-start-all-match -->
### trimStart on a string that is entirely trimmable
`string-trim/trim-all-whitespace` pins `trim()` on an all-whitespace string, and nothing pins the
one-ended forms: an entirely trimmable string is trimmed to nothing by `trimStart` and by `trimEnd`
alike, whichever end is asked. These two pin that.
```maxon
function main() returns ExitCode
	let s = "   "
	let r = s.trimStart()
	print("[{r}]")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[]
```

<!-- test: trim-end-all-match -->
### trimEnd on a string that is entirely trimmable
```maxon
function main() returns ExitCode
	let s = "\t\n\r"
	let r = s.trimEnd()
	print("[{r}]")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[]
```

<!-- test: character-set-create -->
### A Character-keyed Set is constructible
`CharSet` is the builtin alias for `Set with Character` — `stdlib/CharacterSet.maxon`'s
`typealias CharSet = Set with Character`. A member set reached only through `CharSet from [...]` never
consults the key-type gate at all.
```maxon
function main() returns ExitCode
	let cs = CharSet.create()
	print("{cs.count()}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: character-key-insert-contains -->
### A single-byte character literal is a Character key, not an int
the compiler types a character literal by its byte WIDTH, so `'x'` is an `int` unless the position expects a
`Character`. Every `insert`/`contains`/`remove` on a `Set with Character` therefore has to make the
literal adopt the key type, and this is the case that exercises that door.
```maxon
function main() returns ExitCode
	var cs = CharSet.create()
	cs.insert('x')
	cs.insert('é')
	cs.insert('中')
	cs.insert('x')
	print("{cs.count()}\n")
	print("{cs.contains('x')}\n")
	print("{cs.contains('é')}\n")
	print("{cs.contains('y')}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
true
true
false
```

<!-- test: character-key-remove -->
### Removing a Character key drops it exactly once
```maxon
function main() returns ExitCode
	var cs = CharSet.create()
	cs.insert('a')
	cs.insert('🎉')
	print("{cs.remove('a')}\n")
	print("{cs.remove('a')}\n")
	print("{cs.count()}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
false
1
```

<!-- test: supplementary-plane-category -->
### A codepoint above the BMP is classified through the sorted range table
The BMP table is indexed directly; everything above U+FFFF takes a binary search. No other case
distinguishes the two — `string-trim/trim-end-emoji` only needs an emoji NOT to be whitespace, which a
search that always answered `Cn` would also give.
```maxon
function main() returns ExitCode
	let syms = CharacterSet.symbols
	let letters = CharacterSet.letters
	print("{syms.contains('🎉')}\n")
	print("{letters.contains('🎉')}\n")
	print("{letters.contains('𝐀')}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
false
true
```

<!-- test: supplementary-plane-trim -->
### A trim driven by a supplementary-plane category
The direct `contains` above and this reach the sorted table by different routes — one from a membership test,
one from inside the trim's cluster walk — so a search broken in either
direction is caught twice rather than once.
```maxon
function main() returns ExitCode
	let s = "🎉🎉ok🎉"
	let r = s.trim(CharacterSet.symbols)
	print("[{r}]")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[ok]
```

<!-- test: supplementary-plane-table-bounds -->
### The sorted table's TOP, and the `Cn` a codepoint in no range falls out to
`supplementary-plane-category` finds both its codepoints in the table's MIDDLE, so nothing above
reaches the last entry and nothing at all reaches the fall-out — a lookup that answered any
other category for an unmatched supplementary codepoint reddens no other case in the suite. The three here are, in order: inside
the highest range any preset's mask covers (U+E0100, `Mn`); one codepoint past that range's end, so the search
falls out between two entries; and above EVERY range (U+10FFFF), the input a search over the table reaches last.
```maxon
function main() returns ExitCode
	let letters = CharacterSet.letters
	print("{letters.contains('󠄀')}\n")
	print("{letters.contains('󠇰')}\n")
	print("{letters.contains('􏿿')}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
false
false
```

<!-- test: member-set-co-owned-by-from -->
### `CharacterSet.from` copies its member set
`CharacterSet.from` takes a copy of its argument, so `members` stays readable after the call and is
released once, at scope exit, while the new set holds members of its own.
```maxon
function main() returns ExitCode
	let members = CharSet from ['x']
	let adopted = CharacterSet.from(members)
	if not adopted.contains('x') then return 1
	print("{members.count()}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: one-member-set-fills-two-character-sets -->
### One member set can fill two CharacterSets
EACH `from` takes its own copy, so one member set fills two sets that are independent of each other and
of `members`; a move rule would make the second `from` E3102, because a moved value cannot be used again.
```maxon
function main() returns ExitCode
	let members = CharSet from ['x']
	let first = CharacterSet.from(members)
	let second = CharacterSet.from(members)
	print("{first.contains('x')}{second.contains('x')}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
truetrue
```

<!-- test: member-set-dropped-unused -->
### A member set that never reaches a box is still dropped
```maxon
function main() returns ExitCode
	let orphan = CharSet from ['q', 'r']
	print("{orphan.count()}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: character-set-dropped-unused -->
### A CharacterSet whose value is never inspected is still dropped
Both the box and the member set it owns; a leak here exits 101.

⚠ **THE ACCESSORS ARE PURE, SO THEIR RESULTS MUST BE BOUND** (E3064). A preset is built before `main`
and an accessor only reads the settled slot, so discarding one is code that cannot do anything — the
compiler is right to refuse it. Binding without inspecting is what this case needs, and it is enough:
the drop obligation is the binding's, not the reader's.
```maxon
function main() returns ExitCode
	let punctuation = CharacterSet.punctuation
	let blanks = CharacterSet.whitespacesAndNewlines
	print("ok" if punctuation.contains('!') and blanks.contains('	') else "no")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ok
```

<!-- test: trim-result-discarded -->
### A discarded trim result is dropped at statement end
```maxon
function main() returns ExitCode
	let s = "  hi  "
	_ = s.trim()
	print("ok")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ok
```

<!-- test: trim-in-a-loop -->
### A trim in a loop mints and drops a set and a Character per trip
Fifty trips, each building a fresh `CharacterSet` of seven members and minting one `Character` per
grapheme scanned. Anything held past its trip shows up as a leak.
```maxon
function main() returns ExitCode
	var i = 0 as Count
	var total = 0 as Count
	while i < 50 'loop'
		let padded = "  x  "
		let t = padded.trim()
		total = try total + t.byteLength() otherwise panic("out of range")
		i = i + 1
	end 'loop'
	print("{total}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
50
```

<!-- test: one-set-two-trims -->
### One CharacterSet serves two trims
The set is BORROWED by the scan, so trimming twice against one set neither frees it early nor twice.
```maxon
function main() returns ExitCode
	let d = CharacterSet.decimalDigits
	let mixed = "12a34"
	let head = mixed.trimStart(d)
	let tail = mixed.trimEnd(d)
	print("[{head}][{tail}]")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[a34][12a]
```

<!-- test: trim-crlf-is-one-cluster -->
### CR+LF is ONE grapheme, so a set holding CR but not LF trims neither
UAX#29 GB3 joins CR+LF into a single cluster, which is why the trim walks clusters rather than bytes:
the cluster `"\r\n"` is not a member of a set seeded with a bare CR, so nothing is cut.
```maxon
function main() returns ExitCode
	let s = "\r\nx\r\n"
	let cr = CharacterSet.from(CharSet from ['\r'])
	let r = s.trim(cr)
	print("{r.byteLength()}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5
```

<!-- test: malformed-unicode-escape-in-a-string -->
### A malformed `\uNNNN` in a string is blamed at the escape
`unicode-escape.invalid-too-few-digits` puts its escape at offset 0 of a character literal,
so it cannot tell a column that tracks the escape from one that always names the opening quote.
```maxon
function main() returns ExitCode
	let x = "ab\uZZ"
	return 0
end 'main'
```
```maxoncstderr
error E1004: <fragment>:3:12: Invalid unicode escape '\uZZ': expected 4 hex digits in string interpolation
```

<!-- test: malformed-escape-full-window -->
### A malformed `\uNNNN` quotes SIX bytes when six are there
A malformed `\uNNNN` is quoted as far as its text goes, and every other malformed-escape case in the corpus
quotes a TRUNCATED escape (`'\u00'` and `"ab\uZZ"` each have fewer than six bytes left at the backslash), so the
quote of the full `\u` + four is unpinned. Here the escape has a byte after it, so all six bytes
are there and the message quotes them all.
```maxon
function main() returns ExitCode
	let x = "z\uZZZZ!"
	return 0
end 'main'
```
```maxoncstderr
error E1004: <fragment>:3:11: Invalid unicode escape '\uZZZZ': expected 4 hex digits in string interpolation
```

<!-- test: a-programs-own-charset-leaves-the-librarys-untouched -->
### A user declaration of `CharSet` is its own
The library declares `typealias CharSet = Set with Character`. A program's module is its own
namespace, so `typealias CharSet = Set with String` in a program is the program's, and the library's `CharSet` is
what `trim` still takes: the `trim()` below walks the library's set of whitespace characters, and the program's
`CharSet` holds Strings.
```maxon
typealias CharSet = Set with String

function main() returns ExitCode
	let mine = CharSet from ["a", "b"]
	let padded = "  ab  "
	print("{mine.count()} {padded.trim()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 ab
```

<!-- test: a-programs-own-characterset-leaves-the-librarys-untouched -->
### And so is a `type` named `CharacterSet`
A `type` named `CharacterSet` in a program is the program's own, and the
`trim()` of the library still takes the library's `CharacterSet`. The program's `typealias Integer` is written after
`main`, as any declaration may be.
```maxon
type CharacterSet
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'CharacterSet'

function main() returns ExitCode
	let mine = CharacterSet.create(5)
	let padded = "  ab  "
	print("{mine.x} {padded.trim()}\n")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
5 ab
```

### A `CharacterSet` an aggregate OWNS is dropped by that aggregate's cascade

<!-- test: characterset-at-a-struct-field -->
### A `CharacterSet` at a struct field

⭐⭐ **A `CharacterSet` held in a struct field is built, read and released with the struct.** A value reached only through its
owner's drop must still be released there: the program below builds a `Trimmer`, reads its set and lets it go, and must compile,
link and exit 0.
```maxon
type Trimmer
	var chars as frozen with CharacterSet

	static function init(cs frozen with CharacterSet) returns Self
		return Self{chars: cs.clone()}
	end 'init'
end 'Trimmer'

function main() returns ExitCode
	let trimmer = Trimmer.init(freeze(CharacterSet.whitespaces))
	if not trimmer.chars.contains(' ') then return 1
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: characterset-at-a-union-payload -->
### A `CharacterSet` at a union payload

The union arm of the same declaration: a `CharacterSet` held as a union payload is read and released with the
union, as a field is.
```maxon
union Slot
	empty
	filled(chars CharacterSet)
end 'Slot'

function main() returns ExitCode
	let s = Slot.filled(CharacterSet.whitespaces)
	print("{s}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
filled

```

<!-- test: characterset-at-a-generic-instance-field -->
### A `CharacterSet` substituted into a generic instance's field

The third arm, which shows the three are one shape rather than three: a generic instance whose field type is substituted by a
`CharacterSet` releases it with the instance, as the struct field and the union payload do.
```maxon
typealias Tally = int(0 to 100)

type Box uses T
	var v as T

	// The instance is DISCARDED below, which is what runs the cascade — so the factory must have an effect
	// or the discard is E3064 (`discarded-results.md`).
	static function init(x T, mutates inits Tally) returns Self where T implements Copyable
		inits = try inits + 1 otherwise panic("out of range")
		return Self{v: x.clone()}
	end 'init'
end 'Box'

typealias CharacterSetBox = Box with CharacterSet

function main() returns ExitCode
	var inits = 0 as Tally
	_ = CharacterSetBox.init(CharacterSet.whitespaces, inits: inits)
	return try inits - 1 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: error.characterset-undeclared-static-at-a-top-level-initializer -->
### Error: an undeclared `CharacterSet` static at a TOP-LEVEL initializer

⭐ **THE TOP-LEVEL DOOR MUST NOT KEEP A ROSTER OF ITS OWN.** `stdlib/CharacterSet.maxon` declares the
presets, and a top-level initializer resolves `CharacterSet.<name>(` through those declarations as a body
does. A top-level arm that claimed `CharacterSet.<name>(` ahead of them would be a second transcription of
that module, and its
refusal would assert *"a global `CharacterSet` is one of the eleven predefined sets, whose members the
compiler holds as data"* — a false claim, and a more confident sentence than the true one the same name gets
inside a function.

⇒ what a stdlib-declared type's undeclared static earns here is the sentence EVERY declared type's
undeclared static earns, in the same code and words a read of it gets (E2073). Add such an arm and this case reads the roster claim instead.
```maxon
let bogus = CharacterSet.inverted()

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2073: <fragment>:2:26: 'CharacterSet' has no static method named 'inverted' — the compiler owns that type name, so a static of its own can only come from the module that declares it or from an `extension` of it, and no declaration of that name exists
```

<!-- test: characterset-from-in-a-body -->
### `CharacterSet.from` — a KEYWORD-named static — in a body
After a `.`, a keyword is a name, so `CharacterSet.from` is an ordinary static call wherever an expression stands.
```maxon
function main() returns ExitCode
	let custom = CharacterSet.from(CharSet from ['a', 'e'])
	let r = "aaxyzee".trim(custom)
	print("{r}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
xyz
```

<!-- test: characterset-from-at-a-top-level-initializer-is-accepted -->
### `CharacterSet.from` at a TOP-LEVEL initializer
A module-level `let` may be initialised by `CharacterSet.from` over a member set built in place, and each read of it
trims with the set: `aaxyzee` loses its leading `a`s and trailing `e`s.
```maxon
let custom = CharacterSet.from(CharSet from ['a', 'e'])

function main() returns ExitCode
	let r = "aaxyzee".trim(custom)
	print("{r}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
xyz
```
