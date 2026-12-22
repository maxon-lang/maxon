---
feature: library-hidden-names
status: stable
keywords: [visibility, stdlib, export, unknown, diagnostics]
category: language
---

# Names the library hides

## Documentation

A declaration of the standard library (or of a scriptlib package, or of the runtime) that a program cannot name does not
exist for the program: its author cannot edit the file, so no diagnostic tells of the declaration or asks to mark it.
Naming it is refused as naming what nothing declares: an undefined function or variable, an unknown type, a module that
declares no such name, a member the type lacks. No suggestion or roster offers it. A program that declares the name
itself means its own declaration.

The name of a hidden member of a library type is the program's to use, bare in an extension of the type and as a member the
extension adds (`library-hidden-members.md`).

Inside the library, a module staged in the library tier included, and between a program's own modules, a hidden name is
`E3008` (`E3014` for a field), which says what to mark.

## Tests

<!-- test: error.a-library-function-the-program-cannot-see-is-an-undefined-function -->
`stdlib/text/markdown` declares `successor` with no visibility mark. The program declares no `successor` and names no
such module.
```maxon
function main() returns ExitCode
	print("{successor(3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3004: specs/library-hidden-names/error.a-library-function-the-program-cannot-see-is-an-undefined-function.maxon:3:10: call to undefined function 'successor'
```

<!-- test: error.a-hidden-library-function-named-as-a-value-is-undefined -->
```maxon
function main() returns ExitCode
	let next = successor
	print("{next(3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/library-hidden-names/error.a-hidden-library-function-named-as-a-value-is-undefined.maxon:3:13: Undefined variable 'successor'
```

<!-- test: error.a-hidden-library-function-written-with-stdlib-is-not-declared-there -->
```maxon
function main() returns ExitCode
	print("{stdlib.successor(3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2073: specs/library-hidden-names/error.a-hidden-library-function-written-with-stdlib-is-not-declared-there.maxon:3:17: module <stdlib> declares no 'successor'
```

<!-- test: error.a-hidden-library-constant-is-undefined -->
```maxon
function main() returns ExitCode
	print("{dnsPort}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/library-hidden-names/error.a-hidden-library-constant-is-undefined.maxon:3:10: Undefined variable 'dnsPort'
```

<!-- test: error.a-hidden-library-type-is-undefined-where-a-static-is-called-on-it -->
```maxon
function main() returns ExitCode
	_ = DocumentScan.make()
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/library-hidden-names/error.a-hidden-library-type-is-undefined-where-a-static-is-called-on-it.maxon:3:6: Undefined variable 'DocumentScan'
```

<!-- test: error.a-hidden-library-typealias-is-undefined-where-it-is-created -->
```maxon
function main() returns ExitCode
	_ = JsonNodeArray.create(0)
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/library-hidden-names/error.a-hidden-library-typealias-is-undefined-where-it-is-created.maxon:3:6: Undefined variable 'JsonNodeArray'
```

<!-- test: error.a-case-of-a-hidden-library-enum-is-undefined -->
```maxon
function main() returns ExitCode
	_ = JsonListStep.comma
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/library-hidden-names/error.a-case-of-a-hidden-library-enum-is-undefined.maxon:3:6: Undefined variable 'JsonListStep'
```

<!-- test: error.a-case-of-a-hidden-library-union-is-undefined -->
```maxon
function main() returns ExitCode
	_ = DecimalField.absent
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/library-hidden-names/error.a-case-of-a-hidden-library-union-is-undefined.maxon:3:6: Undefined variable 'DecimalField'
```

<!-- test: error.a-hidden-library-interface-is-one-no-type-can-implement -->
```maxon
// --- stdlib-overlay: core/StringHash.maxon
interface OverlaySecretShape
	function sides() returns Count
end 'OverlaySecretShape'
// --- file: main.maxon
type Triangle implements OverlaySecretShape
end 'Triangle'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3015: specs/library-hidden-names/error.a-hidden-library-interface-is-one-no-type-can-implement.maxon:7:6: type 'Triangle' implements unknown interface 'OverlaySecretShape'
```

<!-- test: error.a-hidden-nested-typealias-of-a-library-type-is-an-unknown-type -->
```maxon
// --- stdlib-overlay: core/StringHash.maxon
public type OverlayShelf
	typealias Slots = Array with Count

	var used as Count
end 'OverlayShelf'
// --- file: main.maxon
function f(slots OverlayShelf.Slots)
	_ = slots
end 'f'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: specs/library-hidden-names/error.a-hidden-nested-typealias-of-a-library-type-is-an-unknown-type.maxon:9:18: Unknown type 'OverlayShelf.Slots'
```

<!-- test: error.a-hidden-static-of-a-library-type-is-a-static-the-type-lacks -->
`Expect` keeps the words of its reports to itself.
```maxon
function main() returns ExitCode
	print("{Expect.failureMarker}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2073: specs/library-hidden-names/error.a-hidden-static-of-a-library-type-is-a-static-the-type-lacks.maxon:3:17: type 'Expect' has no static member named 'failureMarker'
```

<!-- test: error.a-hidden-static-of-a-library-type-called-is-an-undefined-function -->
```maxon
function main() returns ExitCode
	_ = Expect.failureMarker()
	return 0
end 'main'
```
```maxoncstderr
error E3004: specs/library-hidden-names/error.a-hidden-static-of-a-library-type-called-is-an-undefined-function.maxon:3:13: call to undefined function 'Expect.failureMarker'
```

<!-- test: error.a-hidden-static-of-a-library-type-written-bare-is-undefined -->
```maxon
extension Expect
	static function marker() returns String
		return failureMarker
	end 'marker'
end 'Expect'

function main() returns ExitCode
	print("{Expect.marker()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/library-hidden-names/error.a-hidden-static-of-a-library-type-written-bare-is-undefined.maxon:4:10: Undefined variable 'failureMarker'
```

<!-- test: error.a-hidden-field-of-a-library-type-is-a-field-the-type-lacks -->
```maxon
typealias Index = Map with (String, Count)

function main() returns ExitCode
	var index = Index.create()
	print("{index.globalDepth}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3018: specs/library-hidden-names/error.a-hidden-field-of-a-library-type-is-a-field-the-type-lacks.maxon:6:16: type 'Map with (String, Count)' has no field named 'globalDepth'
```

<!-- test: error.a-hidden-method-called-through-self-is-a-method-the-type-lacks -->
```maxon
extension StreamReader
	function refill() returns ExitCode
		try self.fill() otherwise return 2
		return 0
	end 'refill'
end 'StreamReader'

function main() returns ExitCode
	var stdin = Console.stdin()
	return stdin.refill()
end 'main'
```
```maxoncstderr
error E4006: specs/library-hidden-names/error.a-hidden-method-called-through-self-is-a-method-the-type-lacks.maxon:4:12: Type 'StreamReader' has no method named 'fill'
```

<!-- test: error.a-hidden-method-read-as-a-value-is-a-field-the-type-lacks -->
```maxon
function main() returns ExitCode
	var stdin = Console.stdin()
	_ = stdin.fill
	return 0
end 'main'
```
```maxoncstderr
error E3018: specs/library-hidden-names/error.a-hidden-method-read-as-a-value-is-a-field-the-type-lacks.maxon:4:12: type 'StreamReader with StdinSource' has no field named 'fill'
```

<!-- test: error.a-hidden-method-written-bare-is-an-undefined-function -->
```maxon
extension StreamReader
	function refill() returns ExitCode
		try fill() otherwise return 2
		return 0
	end 'refill'
end 'StreamReader'

function main() returns ExitCode
	var stdin = Console.stdin()
	return stdin.refill()
end 'main'
```
```maxoncstderr
error E3004: specs/library-hidden-names/error.a-hidden-method-written-bare-is-an-undefined-function.maxon:4:7: call to undefined function 'fill'
```

<!-- test: error.a-hidden-equals-of-a-library-type-leaves-the-type-with-none -->
```maxon
// --- stdlib-overlay: core/StringHash.maxon
public type OverlaySealed
	var n as Count

	public static function make() returns OverlaySealed
		return OverlaySealed{n: 1}
	end 'make'

	function equals(other OverlaySealed) returns bool
		return n == other.n
	end 'equals'
end 'OverlaySealed'
// --- file: main.maxon
function main() returns ExitCode
	let a = OverlaySealed.make()
	let b = OverlaySealed.make()
	return 1 if a == b else 0
end 'main'
```
```maxoncstderr
error E3005: specs/library-hidden-names/error.a-hidden-equals-of-a-library-type-leaves-the-type-with-none.maxon:18:16: cannot compare two values of 'OverlaySealed' with '==': 'OverlaySealed' declares no 'equals', so the comparison would be answered by the two values' addresses; declare 'equals', or compare the contents explicitly
```

<!-- test: error.a-hidden-compare-of-a-library-type-leaves-the-type-with-none -->
```maxon
// --- stdlib-overlay: core/StringHash.maxon
public type OverlayUnranked
	var n as Count

	public static function make() returns OverlayUnranked
		return OverlayUnranked{n: 1}
	end 'make'

	function compare(other OverlayUnranked) returns Ordering
		return n.compare(other.n)
	end 'compare'
end 'OverlayUnranked'
// --- file: main.maxon
function main() returns ExitCode
	let a = OverlayUnranked.make()
	let b = OverlayUnranked.make()
	return 1 if a < b else 0
end 'main'
```
```maxoncstderr
error E3005: specs/library-hidden-names/error.a-hidden-compare-of-a-library-type-leaves-the-type-with-none.maxon:18:16: type mismatch: 'cannot compare OverlayUnranked with OverlayUnranked'
```

<!-- test: error.a-hidden-function-of-the-runtime-is-an-undefined-function -->
The runtime's declarations are filed with the program's names, and are no more the program's than the library's are.
```maxon
function main() returns ExitCode
	_ = schedulerOfThread()
	return 0
end 'main'
```
```maxoncstderr
error E3004: specs/library-hidden-names/error.a-hidden-function-of-the-runtime-is-an-undefined-function.maxon:3:6: call to undefined function 'schedulerOfThread'
```

<!-- test: a-program-that-declares-the-name-a-library-function-hides-means-its-own -->
```maxon
function successor(n ExitCode) returns ExitCode
	return try n + 1 otherwise panic("past the last exit code")
end 'successor'

function main() returns ExitCode
	return successor(3)
end 'main'
```
```exitcode
4
```

<!-- test: a-program-method-named-as-a-hidden-library-field-is-called -->
```maxon
typealias Index = Map with (String, Count)

extension Map
	function globalDepth() returns ExitCode
		return 5
	end 'globalDepth'
end 'Map'

function main() returns ExitCode
	var index = Index.create()
	return index.globalDepth()
end 'main'
```
```exitcode
5
```

<!-- test: error.a-program-is-offered-its-own-modules-declaration-and-not-the-librarys -->
The program's own `successor` is the suggestion: the library's hidden one is none.
```maxon
// --- file: steps/next.maxon
export function successor(n ExitCode) returns ExitCode
	return n
end 'successor'

// --- file: main.maxon
function main() returns ExitCode
	return successor(3)
end 'main'
```
```maxoncstderr
error E3004: specs/library-hidden-names/error.a-program-is-offered-its-own-modules-declaration-and-not-the-librarys.maxon:9:9: call to undefined function 'successor': a declaration of another module is named with its module, as 'steps.successor'
```

<!-- test: error.a-name-written-with-stdlib-is-offered-no-module-before-it -->
`stdlib.successor` is written qualified, so no other module's `successor` is offered to be written in front of it.
```maxon
// --- file: steps/next.maxon
export function successor(n ExitCode) returns ExitCode
	return n
end 'successor'

// --- file: main.maxon
function main() returns ExitCode
	return stdlib.successor(3)
end 'main'
```
```maxoncstderr
error E2073: specs/library-hidden-names/error.a-name-written-with-stdlib-is-offered-no-module-before-it.maxon:9:16: module <stdlib> declares no 'successor'
```

<!-- test: error.a-name-the-library-lacks-written-with-stdlib-is-offered-no-module-before-it -->
```maxon
// --- file: steps/next.maxon
export function zork(n ExitCode) returns ExitCode
	return n
end 'zork'

// --- file: main.maxon
function main() returns ExitCode
	return stdlib.zork(3)
end 'main'
```
```maxoncstderr
error E2073: specs/library-hidden-names/error.a-name-the-library-lacks-written-with-stdlib-is-offered-no-module-before-it.maxon:9:16: module <stdlib> declares no 'zork'
```

<!-- test: error.a-module-staged-in-the-library-is-told-what-to-mark-on-a-hidden-method -->
<!-- tier: stdlib -->
A module staged in the library tier is inside the library, whose files its author edits.
```maxon
function main() returns ExitCode
	var stdin = Console.stdin()
	try stdin.fill() otherwise return 2
	return 0
end 'main'
```
```maxoncstderr
error E3008: specs/library-hidden-names/error.a-module-staged-in-the-library-is-told-what-to-mark-on-a-hidden-method.maxon:4:12: '(StreamReader with Source).fill' is not exported from module stdlib.system.stream: mark it 'export' to use it from the program staged at the library's root
```

<!-- test: error.a-programs-own-module-is-told-what-to-mark -->
```maxon
// --- file: steps/next.maxon
function successor(n ExitCode) returns ExitCode
	return n
end 'successor'

// --- file: main.maxon
function main() returns ExitCode
	return successor(3)
end 'main'
```
```maxoncstderr
error E3008: specs/library-hidden-names/error.a-programs-own-module-is-told-what-to-mark.maxon:9:9: 'successor' is not exported from module steps: mark it 'export' to use it from the project root
```
