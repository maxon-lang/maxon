---
feature: void-call-result
status: stable
keywords: [void, functions, call, statement, type-mismatch]
category: diagnostics
---

# Using the Result of a Void Call

## Documentation

A function that declares no return type returns **nothing**. There is no value, so there is nothing
to use:

```text
function noop()
	return
end 'noop'

let x = noop()      // error: Function 'noop' does not return a value
```

The grammar has exactly two positions a call can appear in, and they differ by precisely this:

- a **bare-call statement** — `noop()` on a line of its own. The call is evaluated for its effect;
  a result it returns must be discarded with `_ =` (`discarded-results.md`). A void callee is what
  this position is *for*.
- a call inside an **expression** — `let x = f()`, `f() + 1`, `if f()`, `g(f())`. The result *is*
  the expression. A void callee has nothing to give here, and the program is rejected.

### Why "no value" has its own tag, and what it has to do with cross-file calls

It is the same hazard as the cross-file one, wearing different clothes: **one sentinel, two
meanings.** "I could not see this callee" is `unresolved`, and `unresolved` is the tag that
**agrees with everything**, because deferring is the right thing to do about a type you cannot know.
Reported for "this callee returns nothing" too, "there is no value" would be classified as "I cannot
judge this value", every type rule would correctly defer on it, and

```text
let x = noop()
return x + 4
```

would compile — returning whatever happened to be in the return register.

The deferral is not the defect. "No value" has its own tag, so the two meanings cannot be confused.

## Tests

<!-- test: void-result-in-binding -->
```maxon
function noop()
	return
end 'noop'

function main() returns ExitCode
	let x = noop()
	return x + 4
end 'main'
```
```maxoncstderr
error E2004: <fragment>:7:10: Function 'noop' does not return a value
```

<!-- test: void-result-in-arithmetic -->
```maxon
function noop()
	return
end 'noop'

function main() returns ExitCode
	return noop() + 4
end 'main'
```
```maxoncstderr
error E2004: <fragment>:7:9: Function 'noop' does not return a value
```

<!-- test: void-result-in-condition -->
```maxon
function noop()
	return
end 'noop'

function main() returns ExitCode
	if noop() 'branch'
		return 1
	end 'branch'
	return 0
end 'main'
```
```maxoncstderr
error E2004: <fragment>:7:5: Function 'noop' does not return a value
```

<!-- test: void-result-as-argument -->
```maxon
typealias Integer = int(i64.min to i64.max)

function noop()
	return
end 'noop'

function takeInt(n Integer) returns Integer
	return n
end 'takeInt'

function main() returns ExitCode
	return takeInt(noop())
end 'main'
```
```maxoncstderr
error E2004: <fragment>:13:17: Function 'noop' does not return a value
```

<!-- test: void-result-returned -->
```maxon
function noop()
	return
end 'noop'

function main() returns ExitCode
	return noop()
end 'main'
```
```maxoncstderr
error E2004: <fragment>:7:9: Function 'noop' does not return a value
```

<!-- test: cross-file-void-result -->
A void callee in ANOTHER file is the same error, and it is the case the two-meaning sentinel hid
best: the parser could see neither the callee nor its voidness, and reported the same `unresolved`
for both.
```maxon
// --- file: a.maxon
export function noop()
	return
end 'noop'

// --- file: b.maxon
function main() returns ExitCode
	let x = noop()
	return x + 4
end 'main'
```
```maxoncstderr
error E2004: <fragment>:9:10: Function 'noop' does not return a value
```

<!-- test: void-call-statement-is-legal -->
⚠ THE OVER-REJECTION GUARD. A void call in STATEMENT position is exactly what that position is for,
and it must keep compiling — the check is about the RESULT being used, not about the call.
```maxon
function noop()
	return
end 'noop'

function main() returns ExitCode
	noop()
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: value-call-result-may-still-be-discarded -->
A value-returning call whose result nobody wants is discarded with `_ =`, and that is not this
error: the void check is about a call that has NO result being used as if it had one.

⚠ `answer` writes a module counter, so it HAS an effect. That is deliberate and it is a different
rule: a bare statement of it would be E3065 and a pure callee's E3064 (`discarded-results.md`); this
case is about the void check, so the discard is spelled the way both rules accept.
```maxon
typealias Integer = int(i64.min to i64.max)

function answer(mutates calls Integer) returns Integer
	calls = try calls + 1 otherwise panic("out of range")
	return 42
end 'answer'

function main() returns ExitCode
	var calls = 0 as Integer
	_ = answer(calls)
	return try 41 + calls otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

### A container's void method — and the name it has to actually HAVE

⚠ **THIS ERROR ASSERTS TWO THINGS ABOUT THE CALLEE — that it EXISTS and that it is VOID — so raising
it about a name the receiver has never heard of is false twice over.** The builtin containers dispatch
a method by NAME, arm by arm, and a name matching no arm is the roster refusal (E2015). A check
between the value-yielding arms and the void ones, reading only `resultUsed`, would reach an unknown
name in VALUE position first: `let x = arr.frobnicate()` would report *"Function 'frobnicate' does not
return a value"* — a claim that `frobnicate` is a real, void `Array` method — while the identical call
in STATEMENT position reports the roster. The refusal is inside the arm the name matched.

⚠⚠ **THE FOUR RED CASES AND THE THREE CONTROLS ARE ONE TEST.** Simply deleting the void check would
turn every case below green in the first group and every one in the second into a confusing downstream
type error — a real void mutator in value position must STILL be E2004, because for those names the
sentence is TRUE. The pairs are what distinguish *"the check is name-scoped"* from *"the check is
gone"*.

<!-- test: error.unknown-array-method-in-value-position -->
An unknown `Array` method in value position is the roster refusal, not a claim that it exists.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	let x = arr.frobnicate()
	return x
end 'main'
```
```maxoncstderr
error E2015: specs/void-call-result/error.unknown-array-method-in-value-position.maxon:9:14: Unsupported: `Array` member 'frobnicate' — the compiler provides append/appendString/appendWord16/appendWord32/appendWord64/awaitAny/capacity/clear/clone/contains/containsSequence/containsWhere/count/createIterator/cursor/dropEmpty/equals/filter/first/get/growFilled/hash/insert/isEmpty/last/map/pop/push/readWord16/readWord32/readWord64/refill/remove/reserve/resize/set/slice/swapRemove/truncate/writeWord16/writeWord32/writeWord64; that list IS the surface, so nothing else is served here
```

<!-- test: error.unknown-set-method-in-value-position -->
The same for a `Set`.

⭐ **`Set` IS NOT SYNTHESIZED, SO THE SENTENCE IS THE ORDINARY ONE.** With `stdlib/Set.maxon` listed there
is no builtin roster to quote: an unknown member of a declared type is the ordinary undefined-callee refusal,
which is character-for-character what `Map` answers for `m.frobnicate()`
(`error E3004: … call to undefined function 'Map.frobnicate'`). What this case is FOR is checked — the
refusal is about the member being unknown, not about the call being in value position.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntSet = Set with Int

function main() returns ExitCode
	var s = IntSet.create()
	s.insert(1)
	let x = s.frobnicate()
	return x
end 'main'
```
```maxoncstderr
error E4006: specs/void-call-result/error.unknown-set-method-in-value-position.maxon:9:12: Type 'Set' has no method named 'frobnicate'
```

<!-- test: error.unknown-buffer-member-in-value-position -->
<!-- tier: stdlib -->
The `__ManagedMemory` buffer surface has its own roster, and it is the one the reader needs — the two
method sets differ, so naming the `Array`'s here would send them to the wrong question. A buffer is the
array seen through `managed`.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	let mm = arr.managed
	let x = mm.frobnicate()
	return x
end 'main'
```
```maxoncstderr
error E2015: specs/void-call-result/error.unknown-buffer-member-in-value-position.maxon:10:13: Unsupported: `__ManagedMemory` member 'frobnicate' — the compiler provides append/byteAt/capacity/clear/clone/createCursor/elementSize/get/grow/length/remove/set/setLength/slice/swap/swapRemove; that list IS the surface, so nothing else is served here
```

<!-- test: error.buffer-only-method-on-an-array-in-value-position -->
⭐ The sharpest spelling of the false claim: `grow` IS a name this dispatcher knows, but only on the
BUFFER surface — so on a plain `Array` it is as absent as `frobnicate`, and it was reported as an
existing void method of it.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	let x = arr.grow(8)
	return x
end 'main'
```
```maxoncstderr
error E2015: specs/void-call-result/error.buffer-only-method-on-an-array-in-value-position.maxon:9:14: Unsupported: `Array` member 'grow' — the compiler provides append/appendString/appendWord16/appendWord32/appendWord64/awaitAny/capacity/clear/clone/contains/containsSequence/containsWhere/count/createIterator/cursor/dropEmpty/equals/filter/first/get/growFilled/hash/insert/isEmpty/last/map/pop/push/readWord16/readWord32/readWord64/refill/remove/reserve/resize/set/slice/swapRemove/truncate/writeWord16/writeWord32/writeWord64; that list IS the surface, so nothing else is served here
```

<!-- test: error.array-void-mutator-in-value-position -->
⚠ THE CONTROL. `push` really is a void `Array` mutator, so here the sentence is TRUE and E2004 is the
right answer. `specs/stdlib-array.md`'s `push-self-assignment` documents this exact program as
the mutators-hand-the-receiver-back behaviour it is waiting on; this pins what the compiler says
about it TODAY, so the property is tested rather than described.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr = arr.push(1)
	return arr.count()
end 'main'
```
```maxoncstderr
error E2004: specs/void-call-result/error.array-void-mutator-in-value-position.maxon:8:12: Function 'arr.push' does not return a value
```

<!-- test: error.set-void-mutator-in-value-position -->
⚠ THE CONTROL for `Set` — `insert` is its one void mutator.

`Set` is declared by the library, so this is the ordinary refusal every void call gets, and it names the call
the author wrote.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntSet = Set with Int

function main() returns ExitCode
	var s = IntSet.create()
	let x = s.insert(1)
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/void-call-result/error.set-void-mutator-in-value-position.maxon:8:12: Function 's.insert' does not return a value
```

### One control PER VOID ARM — because the guard is written once per arm

The refusal is written in each void arm, so each void member needs a control of its own: a member whose
guard is missing silently accepts `arr = arr.push(1)` (the members that hand the receiver back) or hands a
`void` result to a binding (the throwing buffer members).

Every arm below is reachable with the result USED. The cases above cover `push` and `Set.insert`; these
cover the remaining members of the `Array` and the buffer.

<!-- test: error.array-reserve-in-value-position -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	let x = arr.reserve(4)
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/void-call-result/error.array-reserve-in-value-position.maxon:9:14: Function 'arr.reserve' does not return a value
```

<!-- test: error.array-resize-in-value-position -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	let x = arr.resize(4)
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/void-call-result/error.array-resize-in-value-position.maxon:9:14: Function 'arr.resize' does not return a value
```

<!-- test: error.array-clear-in-value-position -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	let x = arr.clear()
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/void-call-result/error.array-clear-in-value-position.maxon:9:14: Function 'arr.clear' does not return a value
```

<!-- test: error.array-insert-in-value-position -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	let x = arr.insert(0, value: 1)
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/void-call-result/error.array-insert-in-value-position.maxon:9:14: Function 'arr.insert' does not return a value
```

<!-- test: error.array-append-in-value-position -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	let other = IntArray.create(0)
	let x = arr.append(other)
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/void-call-result/error.array-append-in-value-position.maxon:9:14: Function 'arr.append' does not return a value
```

<!-- test: error.buffer-setlength-in-value-position -->
<!-- tier: stdlib -->
The buffer's void mutators throw, and a `try` around one is a value position of its own — so
this spelling is the one WITHOUT the `try`, a bare call whose result is used.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	var mm = arr.managed
	let x = mm.setLength(1)
	return 0
end 'main'
```
```maxoncstderr
error E2004: <fragment>:10:13: Function 'mm.setLength' does not return a value
```

<!-- test: error.buffer-grow-in-value-position -->
<!-- tier: stdlib -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	var mm = arr.managed
	let x = mm.grow(8)
	return 0
end 'main'
```
```maxoncstderr
error E2004: <fragment>:10:13: Function 'mm.grow' does not return a value
```

<!-- test: error.buffer-append-in-value-position -->
<!-- tier: stdlib -->
`append` has a void arm on the buffer and one on the `Array`, so it needs a control on each receiver.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	var mm = arr.managed
	let other = arr.managed
	let x = mm.append(other)
	return 0
end 'main'
```
```maxoncstderr
error E2004: <fragment>:11:13: Function 'mm.append' does not return a value
```

### THE THIRTEENTH ARM — `set`, whose only reachable value spelling is under a `try`

⚠⚠ **A `resultUsed` GUARD CANNOT SEE A THROWING METHOD'S VALUE POSITION, because a `try` target is
parsed with `resultUsed: false` BY DESIGN** — the `try` decides value-ness at its OWN position, from the
TAG of the result the target minted (`parseTry`'s `voidInValue`). That is the derived, single-site half of
this rule, and it is why the buffer's throwing void mutators need no more than an honest tag: a
value-position `try mm.setLength(1)` is refused by it. `set` is throwing and valueless too — its runtime
entry ok-returns a literal `0` and `dispatchArrayMethod`'s own comment calls it *"a discarded dummy"* —
so an arm that tagged that dummy `integer` would say "there IS a value here" and answer the one check
able to look wrongly.

⇒ Under such a tag, `let x = try arr.set(0, value: 7) otherwise return 1` **compiles, links and runs,
exit 0**, binding `x` to the dummy, where the program has to be refused with
`E3059: type mismatch: ''stdlib.Array.set' does not return a value'`. It is the dual of the unknown-name
defect above: not a false claim that a method exists, but a silent fabricated value for a method that
has none.

⚠⚠ **A THROWING VOID METHOD NEEDS BOTH HALVES, BECAUSE THE TWO SPELLINGS OF ITS VALUE POSITION ARE SEEN
BY DIFFERENT CHECKS.** Under a `try` the arm's `resultUsed` is false and only the TAG can refuse; written
BARE the arm's `resultUsed` is true and only the GUARD can refuse — and there the tag is not merely
insufficient, it is dangerous: an honest `void` with no guard reaches `declareInitializedBinding` and
**PANICS the compiler** (*"maxonTypeOfTag: a `void` tag names no value"*), because the bare-throwing-call
E3057 lives a whole pass later, in `SemanticCheck`. It is the same panic the buffer mutators'
guards prevent. Both spellings are pinned below.

⚠ The STATEMENT position is what these methods are FOR and it is unaffected:
`arrays.md:index-assignment` and `managed-memory-builtin.md:set-and-get` run
`try …set(…) otherwise …` and assert the value it stored, on both surfaces.

<!-- test: error.array-set-in-value-position -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	let x = try arr.set(0, value: 7) otherwise return 1
	return x
end 'main'
```
```maxoncstderr
error E3059: specs/void-call-result/error.array-set-in-value-position.maxon:9:10: type mismatch: ''set' does not return a value'
```

<!-- test: error.buffer-set-in-value-position -->
<!-- tier: stdlib -->
The buffer's `set` is a second callee beside the `Array`'s, reached through the same arm, so it needs its
own case: both messages quote `set`, since the author wrote `set` on both surfaces, and the cases are told
apart by their programs.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	var mm = arr.managed
	let x = try mm.set(0, 7) otherwise return 2
	return x
end 'main'
```
```maxoncstderr
error E3059: <fragment>:10:10: type mismatch: ''set' does not return a value'
```

<!-- test: error.bare-array-set-in-value-position -->
⚠ THE OTHER HALF — the same call WITHOUT the `try`, which is the arm's guard's case and not the tag's. One
case covers both surfaces here, because one guard in one arm does (the surface only picks the callee), and
what it pins is that the parser refuses this itself rather than handing a `void` to a binding.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	let x = arr.set(0, value: 7)
	return x
end 'main'
```
```maxoncstderr
error E2004: specs/void-call-result/error.bare-array-set-in-value-position.maxon:9:14: Function 'arr.set' does not return a value
```

### THE NOUN A VALUELESS `try` QUOTES IS THE AUTHOR'S METHOD, NOT THE EMITTED SYMBOL

A `try` in value position quotes the method the author wrote: `mm.setLength(1)` is `'setLength'`, never the
name of a runtime entry that no author can type (the `__` prefix is refused, E2051). The members that
throw and return nothing are the `set` of an `Array` and of a buffer, the buffer's `setLength`, `grow` and
`append`, `File.delete`, `File.rename` and `Directory.createAll`; each has a case, since each is its own
callee.

The bare spellings of the buffer's members are pinned above as E2004 (`Function 'mm.setLength' does not
return a value`). Two codes, two checks, one sentence: both are here, because a check lost from either
passes on the other's case.

<!-- test: error.buffer-try-setlength-in-value-position -->
<!-- tier: stdlib -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	var mm = arr.managed
	let x = try mm.setLength(1) otherwise return 2
	return x
end 'main'
```
```maxoncstderr
error E3059: <fragment>:10:10: type mismatch: ''setLength' does not return a value'
```

<!-- test: error.buffer-try-grow-in-value-position -->
<!-- tier: stdlib -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	var mm = arr.managed
	let x = try mm.grow(8) otherwise return 2
	return x
end 'main'
```
```maxoncstderr
error E3059: <fragment>:10:10: type mismatch: ''grow' does not return a value'
```

<!-- test: error.buffer-try-append-in-value-position -->
<!-- tier: stdlib -->
The buffer's `append` throws and returns nothing, as `setLength` and `grow` do, so its `try` in value
position is the same refusal, quoting the method the author wrote.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	var mm = arr.managed
	let other = arr.managed
	let x = try mm.append(other) otherwise return 3
	return x
end 'main'
```
```maxoncstderr
error E3059: <fragment>:11:10: type mismatch: ''append' does not return a value'
```

<!-- test: error.file-try-delete-in-value-position -->
The file and directory members that throw and return nothing are enumerated here, not in
`managed-file.md` or `managed-directory.md`: a value-position `try` quotes the author's method for each.
This is compile-time, ahead of every target gate, so the case needs no file to exist.
```maxon
function main() returns ExitCode
	let path = FilePath from "no_such_file_void_try_xyz.txt"
	let x = try File.delete(path) otherwise return 1
	return x
end 'main'
```
```maxoncstderr
error E3059: <fragment>:4:10: type mismatch: ''delete' does not return a value'
```

<!-- test: error.file-try-rename-in-value-position -->
```maxon
function main() returns ExitCode
	let from = FilePath from "no_such_a_xyz.txt"
	let to = FilePath from "no_such_b_xyz.txt"
	let x = try File.rename(from, to) otherwise return 1
	return x
end 'main'
```
```maxoncstderr
error E3059: <fragment>:5:10: type mismatch: ''rename' does not return a value'
```

<!-- test: error.dir-try-create-in-value-position -->
`Directory.createAll` throws and returns nothing: the `try` in value position quotes the method the author
wrote, `createAll`.
```maxon
function main() returns ExitCode
	let path = FilePath from "no_such_dir_void_try_xyz"
	let x = try Directory.createAll(path) otherwise return 1
	return x
end 'main'
```
```maxoncstderr
error E3059: <fragment>:4:10: type mismatch: ''createAll' does not return a value'
```

<!-- test: error.user-void-try-in-value-position -->
⭐⭐ **THE CONTROL THAT SEPARATES THE MAP FROM THE MESSAGE.** An ordinary user function reaches the very
same refusal, and its callee IS its source spelling — so it must be quoted UNCHANGED by the map lookup
above it. `declaresCallee` is what routes it past the map, and it is the SAME door
`requireThrowingNamedTryTarget` uses to admit this `try` one line earlier, so the two cannot come to
disagree about whether the name has a declaration.

⚠ **The doubled quotes are CORRECT and are not a defect** — `''mayFail' does not return a value'` is
pinned byte-for-byte by `specs/error-handling.md:634`. The outer pair is E3059's own
`type mismatch: '…'` frame; the inner pair quotes the noun inside it. Do not "fix" either half.
```maxon
enum MyError
	bad
end 'MyError'

function mayFail() throws MyError
	throw MyError.bad
end 'mayFail'

function main() returns ExitCode
	let x = try mayFail() otherwise return 1
	return x
end 'main'
```
```maxoncstderr
error E3059: <fragment>:11:10: type mismatch: ''mayFail' does not return a value'
```

<!-- test: error.user-method-void-try-in-value-position -->
⭐ **THE SECOND HALF OF THE `declaresCallee` CONTROL: a QUALIFIED callee.** A user METHOD is registered under
`Gate.bump`, so the arm that returns the callee unchanged returns something the author did not literally
type — they wrote `g.bump(1)`. That is NOT the emitted-symbol defect and must not be "fixed" into `bump`: the
qualified spelling `'Gate.bump'` IS the specified noun, and pinning that is the point of the case.
```maxon
typealias Integer = int(i64.min to i64.max)

enum E implements Error
	bad
end 'E'

type Gate
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function bump(v Integer) throws E
		if v < 0 'neg'
			throw E.bad
		end 'neg'
	end 'bump'
end 'Gate'

function main() returns ExitCode
	var g = Gate.create()
	let x = try g.bump(1) otherwise return 8
	return x
end 'main'
```
```maxoncstderr
error E3059: <fragment>:24:10: type mismatch: ''Gate.bump' does not return a value'
```
