---
feature: reserved-double-underscore
status: stable
keywords: [parse-error, reserved-identifier, naming, compiler-internals]
category: diagnostics
---

# Reserved Double-Underscore Identifiers

## Documentation

Identifiers starting with two underscores (`__`) are reserved for compiler-internal
symbols — runtime intrinsics (`__gt_spawn`, `__chkstk`), built-in types
(`__ManagedMemory`, `__Builtins`), synthetic destructor names (`__destruct_String`),
and parser-generated temporaries (`__discard_*`, `__try_result_*`).

Only a module of a library tier — the standard library and the `runtime/` tier — may write these names: no other
file may **declare** one (E2051), **call** one that does not exist (E3004), **name** one as a function value (E3155)
or write any other that the library declares (E3185, `library-tier-surface.md`), but for the few the documentation gives
to programs. Any binding site that introduces a
fresh `__`-prefixed name — function, type, typealias, field, parameter, local
variable, enum case, match binding — is a compile-time error. A file's name does not make it a
library file: a user file called `Builtins.maxon` is refused as any other is.

The check fires at the parser, before any later stage runs, so the error message
points at the offending name's source location.

A library may declare a name that the compiler emits itself (`__write_stdout`, `__mm_leak_check`): every link name
starts with its module, so the library's declaration and the compiler's own never meet, and `print` keeps writing
through the compiler's.

### Error Example

```maxon
function main() returns ExitCode
	let __value = 5
	return __value
end 'main'
```
```maxoncstderr
error E2051: specs/reserved-double-underscore/docs-example-1.maxon:3:6: identifier '__value' is reserved: declarations starting with '__' are reserved for compiler internals
```

### Why This Matters

Without the check, user code could collide with runtime symbols (`__gt_spawn`)
or shadow builtin types (`__ManagedMemory`), producing confusing link-time
failures or silently breaking memory management invariants. Reserving the prefix
makes the boundary between user identifiers and compiler internals explicit.

## Tests

<!-- test: let-declaration -->
```maxon
function main() returns ExitCode
	let __foo = 5
	return 0
end 'main'
```
```maxoncstderr
error E2051: specs/reserved-double-underscore/let-declaration.maxon:3:6: identifier '__foo' is reserved: declarations starting with '__' are reserved for compiler internals
```

<!-- test: var-declaration -->
```maxon
function main() returns ExitCode
	var __counter = 0
	__counter = __counter + 1
	return 0
end 'main'
```
```maxoncstderr
error E2051: specs/reserved-double-underscore/var-declaration.maxon:3:6: identifier '__counter' is reserved: declarations starting with '__' are reserved for compiler internals
```

<!-- test: function-declaration -->
```maxon
function __helper() returns ExitCode
	return 0
end '__helper'

function main() returns ExitCode
	return __helper()
end 'main'
```
```maxoncstderr
error E2051: specs/reserved-double-underscore/function-declaration.maxon:2:10: identifier '__helper' is reserved: declarations starting with '__' are reserved for compiler internals
```

<!-- test: function-parameter -->
```maxon
typealias Integer = int(i64.min to i64.max)

function id(__x Integer) returns Integer
	return __x
end 'id'

function main() returns ExitCode
	_ = id(0)
	return 0
end 'main'
```
```maxoncstderr
error E2051: specs/reserved-double-underscore/function-parameter.maxon:4:13: identifier '__x' is reserved: declarations starting with '__' are reserved for compiler internals
```

<!-- test: type-declaration -->
```maxon
type __Hidden
	export var x as Integer
end '__Hidden'

function main() returns ExitCode
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E2051: specs/reserved-double-underscore/type-declaration.maxon:2:6: identifier '__Hidden' is reserved: declarations starting with '__' are reserved for compiler internals
```

<!-- test: type-field -->
```maxon
type Point
	export var __x as Integer
	export var y as Integer
end 'Point'

function main() returns ExitCode
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E2051: specs/reserved-double-underscore/type-field.maxon:3:13: identifier '__x' is reserved: declarations starting with '__' are reserved for compiler internals
```

<!-- test: typealias-declaration -->
```maxon
typealias __Score = int(0 to 100)

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2051: specs/reserved-double-underscore/typealias-declaration.maxon:2:11: identifier '__Score' is reserved: declarations starting with '__' are reserved for compiler internals
```

<!-- test: enum-case -->
```maxon
enum Color
	red
	__green
	blue
end 'Color'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2051: specs/reserved-double-underscore/enum-case.maxon:4:2: identifier '__green' is reserved: declarations starting with '__' are reserved for compiler internals
```

<!-- test: closure-parameter -->
```maxon
typealias Integer = int(i64.min to i64.max)

function apply(f Integer, n Integer) returns Integer
	return f + n
end 'apply'

function main() returns ExitCode
	let f = function(__n Integer) gives __n + 1
	_ = f(0)
	return 0
end 'main'
```
```maxoncstderr
error E2051: specs/reserved-double-underscore/closure-parameter.maxon:9:19: identifier '__n' is reserved: declarations starting with '__' are reserved for compiler internals
```

<!-- test: enum-name -->
A `__`-prefixed enum/union NAME is rejected just as every other declaration is, though the older spec
covered only the enum CASE. The compiler guards it at `parseEnumDeclaration`'s name consume, the site distinct
from `readEnumCaseInto` (which covers cases).
```maxon
enum __Color
	red
	green
end '__Color'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2051: specs/reserved-double-underscore/enum-name.maxon:2:6: identifier '__Color' is reserved: declarations starting with '__' are reserved for compiler internals
```

<!-- test: union-name -->
The same guard covers a `union` name — `parseEnumDeclaration` handles both via `isUnion`, so ONE
`requireUnreservedName` call reserves both.
```maxon
union __Shape
	circle
	square
end '__Shape'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2051: specs/reserved-double-underscore/union-name.maxon:2:7: identifier '__Shape' is reserved: declarations starting with '__' are reserved for compiler internals
```

<!-- test: user-file-named-builtins-is-not-exempt -->
The library tiers are the only modules that DECLARE the reserved space (the error enums a builtin throws, the
parse helpers `int.fromString` rewrites to), rather than merely using it.

This is the NEGATIVE CONTROL on that exemption, and it is the half that matters: the exemption belongs to a
module of a library tier, never to a file's name. Were it keyed on the basename, any program could opt out of
the reservation for a whole file by naming it `Builtins.maxon` — and every guarantee that leans on "no user `__`
name can be declared" would leak through it.

The POSITIVE direction is pinned by the `// --- stdlib-overlay:` cases at the end of this file, which stage a
library file that declares `__`-prefixed names and a program that reaches them.
```maxon
// --- file: Builtins.maxon
export enum __ParseError implements Error
	invalidFormat
end '__ParseError'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2051: <fragment>:3:13: identifier '__ParseError' is reserved: declarations starting with '__' are reserved for compiler internals
```

<!-- test: user-file-cannot-call-a-reserved-name -->
**THE CALL SIDE OF THE SAME EXEMPTION.** Beside the DECLARATION door, the CALL door is open for exactly
the file that declares the name, so the library can both declare `__int_fromString` and call
it — and this is the pin that the call door is open no wider.

`__int_fromString` is a name the library genuinely DOES declare, which is what makes
this case distinct from `builtins-clock.unknown-internal-callee`'s `__whatever`: the refusal here is not
"no such name anywhere" but "not a name YOUR file may write". The reserved-prefix wording is deliberate
and stays — it tells the author the prefix is the problem, rather than giving a source-written `__` call
the same generic *"Undefined function"* any typo gets.

⚠ It also narrows the paragraph above: a `__` name may be REFERENCED from exactly one file, not
from user code generally. `String`/`Array`/`Map` are synthesized builtins here rather than stdlib sources,
so no other file has a reason to reach for one.
```maxon
function main() returns ExitCode
	return __int_fromString("42") as ExitCode
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:9: call to undefined function '__int_fromString': the '__' prefix names a compiler intrinsic, and no intrinsic of that name exists
```

<!-- test: user-file-cannot-name-a-reserved-entry-as-a-value -->
⛔⛔ **THE VALUE DOOR, THE CALL DOOR'S OTHER HALF.** `requireCalleeIsNotReservedName` refuses a reserved
CALLEE and `requireFunctionValueNameIsNotReserved` refuses the same name in VALUE position, so the tier's
protection is a property of the NAME and not of how an entry is reached. This case is what holds the two
doors to one rule: without it the name resolves to the tier's declaration, links, and reaches the entry
through a synthesized `__fnref_` thunk when the value is called.

⚠ The subject is a `runtime/` entry rather than a library name because a tier entry is
the case that LINKS, and the value is CALLED so that nothing about the case turns on an unused binding:
unrefused, this program compiles, links and exits 0, reaching the checkpoint through the thunk. A case
that only BOUND the name would rest on E3012 to fail, which is a different rule and would go green the
day that one moved.

⚠ The refusal is E3155 rather than the call door's E3004 because there is no call here and E3004's
subject is one; the registry entry argues it. What makes the two one rule is the classifier they share
(`MmRuntime.reservedCalleeReasonOf`), which supplies both sentences' second half.
```maxon
function main() returns ExitCode
	let f = __parallel_boundary
	f()
	return 0
end 'main'
```
```maxoncstderr
error E3155: <fragment>:3:10: reference to undefined function '__parallel_boundary': the '__' prefix names a compiler intrinsic, and no intrinsic of that name exists
```

<!-- test: user-file-named-builtins-cannot-name-a-reserved-entry-as-a-value -->
**THE NEGATIVE CONTROL ON THE VALUE DOOR'S EXEMPTION** — the program above, one file name over. The
exemption `Parser.requireFunctionValueNameIsNotReserved` reads is the CALL door's
(`fileMayUseReservedNames`), which is keyed on PROVENANCE and never on a spelling: for a file named
`Builtins.maxon` that is the library tier test, which no file's name satisfies. Both doors are pinned on both sides, because a rule
pinned on one side is a rule that can lapse on the other.
```maxon
// --- file: Builtins.maxon
function main() returns ExitCode
	let f = __parallel_boundary
	f()
	return 0
end 'main'
```
```maxoncstderr
error E3155: <fragment>:4:10: reference to undefined function '__parallel_boundary': the '__' prefix names a compiler intrinsic, and no intrinsic of that name exists
```

<!-- test: error.the-fault-probe-name-is-an-ordinary-undefined-name -->
**A NAME WITHOUT THE PREFIX IS NOT RESERVED.** The runtime has no fault probe, so `maxon_force_segfault` is an
ordinary name: it names nothing here, and a program that writes it as a value is refused as any program is that
writes a name nothing declares.
```maxon
function main() returns ExitCode
	let f = maxon_force_segfault
	f()
	return 0
end 'main'
```
```maxoncstderr
error E2004: <fragment>:3:10: Undefined variable 'maxon_force_segfault'
```

<!-- test: error.function-backed-enum-case-cannot-name-a-reserved-entry -->
**THE SECOND POSITION A NAME BECOMES A FUNCTION VALUE, AND IT IS A DECLARATION RATHER THAN AN
EXPRESSION.** A function-backed enum case IS a function reference written in a declaration, so it is asked the
same question `let f = doubleFn` is. It is refused at the name the case is backed by, whether or not any program
ever reads the enum: `.rawValue` would otherwise hand a caller the tier entry's address.
```maxon
enum Boundary
	checkpoint = __parallel_boundary
end 'Boundary'

function main() returns ExitCode
	let f = Boundary.checkpoint.rawValue
	f()
	return 0
end 'main'
```
```maxoncstderr
error E3155: <fragment>:3:15: reference to undefined function '__parallel_boundary': the '__' prefix names a compiler intrinsic, and no intrinsic of that name exists
```

<!-- test: a-reserved-space-file-may-name-its-own-entry-as-a-value -->
⭐ **THE POSITIVE CONTROL ON THE VALUE DOOR'S EXEMPTION — the branch the three refusals above never
reach.** `Parser.requireFunctionValueNameIsNotReserved` admits a reserved name in value position on
`fileMayUseReservedNames() and declaresCallee`, and this is the only program that exercises it: the
compiler's OWN function addresses (`__destruct_<T>`, `__str_decref`) are minted at `emitCodeAddress`
and emit their op directly, so they pass no door at all. Without this case the admit branch could be
deleted or inverted and every case in this file would stay green while a library module lost the
right to name what it declares.

⚠ The overlay declares the entry AND names it, because the exemption is the DECLARING file's — a user
file spelling the same name is the negative control two cases up. The 42 is routed through the function
VALUE, so a run that admitted the name and then mis-lowered the reference cannot pass either.
```maxon
// --- stdlib-overlay: core/Interfaces.maxon
public typealias OverlayHalf = int(0 to 100)

public function __overlayDouble(n OverlayHalf) returns OverlayHalf
	return try n * 2 otherwise panic("out of range")
end '__overlayDouble'

public function overlayApplyDouble(n OverlayHalf) returns OverlayHalf
	let f = __overlayDouble
	return f(n)
end 'overlayApplyDouble'
// --- file: main.maxon
function main() returns ExitCode
	return overlayApplyDouble(21) as ExitCode
end 'main'
```
```exitcode
42
```

<!-- test: a-reserved-space-files-top-level-constant-may-name-its-own-entry-as-a-value -->
The same exemption for a top-level constant: its initializer is parsed with the declaring file's own
privileges, so `Builtins.maxon` may name its own entry there too.
```maxon
// --- stdlib-overlay: core/Interfaces.maxon
public typealias OverlayTriple = int(0 to 100)

public function __overlayTriple(n OverlayTriple) returns OverlayTriple
	return try n * 3 otherwise panic("out of range")
end '__overlayTriple'

let overlayTripleFunction = __overlayTriple

public function overlayApplyTriple(n OverlayTriple) returns OverlayTriple
	return overlayTripleFunction(n)
end 'overlayApplyTriple'
// --- file: main.maxon
function main() returns ExitCode
	return overlayApplyTriple(14) as ExitCode
end 'main'
```
```exitcode
42
```

<!-- test: user-file-named-builtins-cannot-call-a-reserved-name -->
**THE NEGATIVE CONTROL ON THE CALL-SIDE EXEMPTION, and it is the half that matters** — the exact mirror of
`user-file-named-builtins-is-not-exempt` one door over. The exemption belongs to a module of a library
tier, and a file's name is never the answer. Keyed on the basename, any program could reach every compiler internal —
`__mm_free`, `__gt_spawn` — by naming one of its own files `Builtins.maxon`.

Both sides of one rule are therefore pinned the same way, because a rule pinned on one side is a rule that
can lapse on the other.
```maxon
// --- file: Builtins.maxon
function main() returns ExitCode
	return __int_fromString("42") as ExitCode
end 'main'
```
```maxoncstderr
error E3004: <fragment>:4:9: call to undefined function '__int_fromString': the '__' prefix names a compiler intrinsic, and no intrinsic of that name exists
```

<!-- test: user-file-named-builtins-cannot-call-a-runtime-entry-point -->
**THE SHAPE WITH NO DIAGNOSTIC WAITING BEHIND IT.** The two cases above name a stdlib helper, so a widened
door lands them on `resolveCallFixups`' *"call to unknown function"* — a panic, but a loud one. `__mm_free`
is worse in the one way that matters: it is a symbol the emitted runtime really HAS, and naming it is
itself what pulls the heap runtime into the image (`MmRuntime.isRuntimeCallee`). So a widened door does not
fail to link here — it links, and frees address 0.

Nothing declares a runtime entry point (they are built at the Std tier, after the merge that fills
`funcSignatures`), which is why the exemption is "a name some file DECLARES" and not merely "this file may
write `__`": the second reading would hand this module every entry point in the runtime, unvalidated and
un-arity-checked. See `Parser.requireCalleeIsNotReservedName`.
```maxon
// --- file: Builtins.maxon
function main() returns ExitCode
	__mm_free(0)
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:4:2: call to undefined function '__mm_free': the '__' prefix names a compiler intrinsic, and no intrinsic of that name exists
```

<!-- test: user-file-named-builtins-cannot-async-call-a-reserved-name -->
**THE SECOND DOOR.** There are exactly two source call doors — `Parser.emitCall` and
`Parser.emitAsyncCall` — and `async __name(…)` reaches the second one from ordinary user source
(`builtins-clock.unknown-internal-callee-async` is the plain-user-file half of it). The exemption is
plumbed into the one decision function both doors call, so the file test must hold at both; pinned at only
one, a spawn would be the way around it.
```maxon
// --- file: Builtins.maxon
function main() returns ExitCode
	let p = async __int_fromString("42")
	return await p as ExitCode
end 'main'
```
```maxoncstderr
error E3004: <fragment>:4:16: call to undefined function '__int_fromString': the '__' prefix names a compiler intrinsic, and no intrinsic of that name exists
```

<!-- test: error.a-builtin-error-of-the-reserved-space-is-refused -->
A built-in type of the reserved space is the library's and the compiler's to name, as every `__` name is: a user file that
writes `__ManagedMemoryError` is refused at each place that does.
```maxon
function rank(e __ManagedMemoryError) returns ExitCode
	return match e 'which'
		indexOutOfBounds gives 1
		emptySlot gives 2
		sliceOutOfBounds gives 3
		invalidLength gives 4
		invalidCapacity gives 5
		shiftOutOfBounds gives 6
		invalidByteRange gives 7
		invalidAllocation gives 8
	end 'which'
end 'rank'

function main() returns ExitCode
	return rank(__ManagedMemoryError.sliceOutOfBounds)
end 'main'
```
```maxoncstderr
error E3185: <fragment>:2:17: '__ManagedMemoryError' named outside the library tiers: a name that starts with '__' is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
error E3185: <fragment>:16:14: '__ManagedMemoryError' named outside the library tiers: a name that starts with '__' is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — it has no public replacement
```

<!-- test: a-builtin-error-of-the-reserved-space-is-named-in-the-library-tier -->
<!-- tier: stdlib -->
The same program in the library tier. The `match` names the cases in their declared order, and `sliceOutOfBounds` is third,
so the answer reads the declaration's order and not only its membership.
```maxon
function rank(e __ManagedMemoryError) returns ExitCode
	return match e 'which'
		indexOutOfBounds gives 1
		emptySlot gives 2
		sliceOutOfBounds gives 3
		invalidLength gives 4
		invalidCapacity gives 5
		shiftOutOfBounds gives 6
		invalidByteRange gives 7
		invalidAllocation gives 8
	end 'which'
end 'rank'

function main() returns ExitCode
	return rank(__ManagedMemoryError.sliceOutOfBounds)
end 'main'
```
```exitcode
3
```

<!-- test: a-program-writes-the-plain-members-of-values-whose-types-are-of-the-reserved-space -->
A program holds values of types whose names start with `__`: a service's handle and owner, what `float.bitsFromText`
answers, and the error of a built-in lookup. Only such a name is kept from it: their members of plain names are written
as those of any value are, and none is refused.
```maxon
typealias Tally = int(0 to u64.max)

service Counter has stopPolicy Drain
	var count as Tally

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function bump(mutates self, by Tally)
		self.count = try self.count + by otherwise panic("overflow")
	end 'bump'

	export function total() returns Tally
		return self.count
	end 'total'
end 'Counter'

enum Color
	red
	green
end 'Color'

function asked(handle Counter.handle) returns Tally
	let twin = handle.clone()
	try twin.bump(2) otherwise panic("the counter takes a message")
	_ = handle.isStopRequested()
	return try await handle.total() otherwise 0
end 'asked'

function ended(consumes owner Counter.owner) returns Tally
	let total = asked(owner.handle)
	let handle = owner.handle.clone()
	let done = handle.stopped()
	handle.requestStop()
	owner.stop()
	await done
	return total
end 'ended'

function bitsOf(text String) returns String
	match float.bitsFromText(text) 'read'
		bits(value) then return "{value}"
		overflow then return "overflow"
		malformed then return "malformed"
	end 'read'
end 'bitsOf'

function lookedUp(name String) returns String
	let color = try Color.fromName(name) otherwise (e) 'unknown'
		return "{e.name} {e.ordinal} {e == __EnumLookupError.noSuchCaseName}"
	end 'unknown'
	return color.name
end 'lookedUp'

function main() returns ExitCode
	let counter = spawn Counter.create()
	print("{ended(counter)} {bitsOf("1.5")} {bitsOf("x")} {lookedUp("red")} {lookedUp("blue")}")
	return 0
end 'main'
```
```stdout
2 4609434218613702656 malformed red noSuchCaseName 1 true
```
```exitcode
0
```

<!-- test: reserved-space-functions-reach-a-user-program-through-their-primitive-static-spelling -->
**THE POSITIVE CONTROL ON THE *CALL*-SIDE RULE, AND IT IS THE HALF THE FOUR REFUSALS ABOVE LEAVE
UNSTATED.** `user-file-cannot-call-a-reserved-name` pins that `__int_fromString("42")` is refused from
ordinary source. On its own that reads as *"the reserved free functions are unreachable"*, and they are
not: the library marks three of them `public` (`__float_bitsFromText`,
`__float_textFromBits`, `__int_fromString`) precisely so that a program CAN reach them — through the
PRIMITIVE-STATIC spelling, which is the surface, where `__` is the mangling.

⇒ **The rule is about the NAME the author wrote, not about the function.** `float.textFromBits(bits)`
mints exactly the callee `__float_textFromBits` that the reserved spelling would have named
(`Parser.primitiveStaticCallee`), meets `requireCalleeIsNotReservedName`'s `primitiveStatic` mint
exemption, and links to the same body. Two spellings, one function, opposite verdicts — because one of
them is bytes the author typed into the reserved space and the other is not.

⚠ **THE COMPILER ITSELF IS A CALLER, WHICH IS WHY THIS IS PINNED RATHER THAN MERELY TRUE.**
`Compiler/NumberParsing.scalarConstantText` renders the f64 bounds of a ranged float alias into an E3005
sentence — and, through the same one renderer, a `data {}` slot's initial value and the `__fconst_<value>`
label of a float island — while `Compiler/Parser.floatLiteralBits` decodes every float literal. All of
them through this surface. The compiler compiling its own source is an ordinary program calling ordinary stdlib
functions, and it gets no exemption from this file's rule; it spells the surface instead.

⚠ The rendered digits are not `float.toString`'s — `100` and not `100.0`,
and `-0` keeping its sign. the library's float text code states why the two spellings are
deliberately different, and `ranged-typealias.md` pins the same digits as they reach an E3005 message.
```maxon
typealias FBits = int(i64.min to i64.max)

function main() returns ExitCode
	print("{float.textFromBits(4636737291354636288 as FullRangeInt)} {float.textFromBits(4614253070214989087 as FullRangeInt)} {float.textFromBits(-9223372036854775808 as FullRangeInt)}")
	match float.bitsFromText("3.14") 'decoded'
		bits(value) then return 7 if value == 4614253070214989087 else 1
		overflow then return 2
		malformed then return 3
	end 'decoded'
end 'main'
```
```stdout
100 3.14 -0
```
```exitcode
7
```

<!-- test: error.the-reserved-spelling-of-a-primitive-static-stays-shut -->
**THE NEGATIVE HALF OF THE CASE ABOVE, on the SAME function.** Reaching `__float_textFromBits` by the
name the library wrote is the author reaching into the reserved space, and it is refused —
so the positive control cannot be read as "the door opened". It is `user-file-cannot-call-a-reserved-name`
one function over, stated here because this is the pair that makes the mint exemption's shape legible.
```maxon
typealias FBits = int(i64.min to i64.max)

function main() returns ExitCode
	print("{__float_textFromBits(4636737291354636288 as FBits)}")
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:5:10: call to undefined function '__float_textFromBits': the '__' prefix names a compiler intrinsic, and no intrinsic of that name exists
```

### The `// --- stdlib-overlay:` fixture — a library that declares the reserved space

A declaration carrying the reserved prefix is legal only in a module of a library tier, and a spec fragment is a
program, so nothing in a fragment can declare one. The cases below reach the library side with a
`// --- stdlib-overlay: <path under stdlib/>` section: it names a stdlib file, and the runner copies the compiler
under test and the whole of ITS `stdlib/` into a directory of the case's own, writes the section's text at the TOP
of the named copy, and compiles with the copied binary, which locates `stdlib/` by walking up from its own path, so
the copy is the one it loads. The checkout's `stdlib/` is never written to, and no two cases can see each other's
overlay.

The section is placed at the top of the file, so a diagnostic in the overlay names a line the reader can find: the
overlay's own line 1 is the copy's line 1, and it normalizes to the merged fragment as a `// --- file:` section does.
The compiler sweeps every file's declarations before parsing any of them, so nothing about a stdlib module depends on
where in the file a declaration sits.

The overlay's declarations are `public` where the program reads them: an unmarked declaration is its module's alone,
and an `export` reaches only the tree of its module's parent.

<!-- test: stdlib-overlay-declaration-reaches-the-user-program -->
⭐ **THE POSITIVE CONTROL ON THE FIXTURE ITSELF, and every case below is worthless without it.** A runner
that staged the overlay and then compiled with the ORIGINAL binary — or that dropped the section on the
floor — would leave the cases below passing for a reason that has nothing to do with an overlay: an unknown
type refuses a program too. This case can only be answered by the overlay actually being the library this compile
loaded, and it answers 42 rather than merely compiling.
```maxon
// --- stdlib-overlay: core/Interfaces.maxon
public enum OverlayProbe
	first
	second
end 'OverlayProbe'
// --- file: main.maxon
function rank(e OverlayProbe) returns ExitCode
	return match e 'which'
		first gives 1
		second gives 42
	end 'which'
end 'rank'

function main() returns ExitCode
	return rank(OverlayProbe.second)
end 'main'
```
```exitcode
42
```

<!-- test: a-library-function-named-as-a-symbol-the-compiler-emits-leaves-print-alone -->
⭐ **A LIBRARY'S DECLARATION AND THE COMPILER'S OWN SYMBOL OF ONE NAME ARE TWO FUNCTIONS.** `__write_stdout` is
the symbol the compiler emits for `print`. A library may declare a function of that name as well, because every link
name starts with its module, and the program holds both: `print` keeps writing through the compiler's, which is the
one that knows the `String` record's layout, and the library's function is the one a library call reaches.

⚠ The case needs both halves to be told apart. `hi` reaches standard output, which the library's `__write_stdout`
never writes to, and the exit code is the library's own answer, 3, which the compiler's symbol cannot give.
```maxon
// --- stdlib-overlay: core/Interfaces.maxon
public function __write_stdout(value String) returns Count
	return value.byteLength()
end '__write_stdout'

public function overlayWritten(text String) returns Count
	return __write_stdout(text)
end 'overlayWritten'
// --- file: main.maxon
function main() returns ExitCode
	print("hi")
	return try overlayWritten("abc") as ExitCode otherwise panic("out of range")
end 'main'
```
```stdout
hi
```
```exitcode
3
```

<!-- test: stdlib-overlay-write-stdout-alone-is-legal -->
⭐ **THE SAME DECLARATION IN A PROGRAM THAT NEVER PRINTS.** The library's `__write_stdout` is declared and nothing
reaches it, and the program is accepted. The case above is the same declaration beside a call of `print`, so the
pair shows that the declaration is legal whether or not the compiler's own symbol of that name is in the program.

⚠ The exit code is routed through a SECOND declaration in the same overlay, and that is deliberate: a
program returning a bare `42` would compile with the overlay dropped on the floor, so the case would go on
passing for a compiler that had never staged one. What a case asserts has to be unavailable to a run that
skipped the mechanism.
```maxon
// --- stdlib-overlay: core/Interfaces.maxon
public typealias WrittenByteCount = int(0 to u64.max)

public function __write_stdout(value String) returns WrittenByteCount
	return value.byteLength()
end '__write_stdout'

public enum UnprintedProbe
	answer
end 'UnprintedProbe'
// --- file: main.maxon
function main() returns ExitCode
	return match UnprintedProbe.answer 'which'
		answer gives 42
	end 'which'
end 'main'
```
```exitcode
42
```

<!-- test: a-library-function-named-as-a-name-the-compiler-roots-is-accepted -->
⭐ **THE SAME RULE FOR A NAME THE COMPILER KEEPS ALIVE IN EVERY PROGRAM.** `__mm_leak_check` is one of the names the
compiler emits whether or not a program allocates. A library may declare a function of that name as well, and a
program that never allocates is accepted and runs: the compiler's symbol and the library's never meet.

⚠ The exit code is the library function's own answer, 7, routed through a wrapper, so a run that dropped the overlay
cannot pass.
```maxon
// --- stdlib-overlay: core/Interfaces.maxon
public function __mm_leak_check() returns Count
	return 7
end '__mm_leak_check'

public function overlayLeakCheck() returns Count
	return __mm_leak_check()
end 'overlayLeakCheck'
// --- file: main.maxon
function main() returns ExitCode
	return try overlayLeakCheck() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```
