---
feature: discarded-results
status: stable
keywords: [functions, purity, discard, unused, results]
category: diagnostics
---

# Discarded Function Results

## Documentation

Maxon requires function return values to be used. The rules depend on whether the function is pure, impure, or chainable.

### Pure Functions

A function is **pure** if it has no side effects: it doesn't write to stdout/stderr, doesn't modify global state, doesn't mutate parameters, and only calls other pure functions. Pure function results **must** be used — they cannot be discarded, even with `_ =`.

```text
function double(x int(i64.min to i64.max)) returns int(i64.min to i64.max)
  return x * 2
end 'double'

// Error: result of pure function 'double' must be used
double(5)

// Error: result of pure function 'double' must be used
_ = double(5)

// OK: result is used
let result = double(5)
```

### Impure Functions

A function is **impure** if it has side effects (e.g., prints output, modifies global state, mutates parameters). Impure function results **must** be assigned, but can be explicitly discarded with `_ =`:

```text
// OK: result is used
let count = processAndCount(data)

// OK: explicitly discarded
_ = processAndCount(data)

// Error: result is not used
processAndCount(data)
```

### Chainable Functions (Methods Returning Own Type)

Methods that return their own type (e.g., builder pattern) are chainable — their results may be freely discarded:

```text
type Counter
  var value as int(0 to i64.max)

  function increment() returns Counter
    value = value + 1
    return self
  end 'increment'
end 'Counter'

function demo()
  var c = Counter{value: 0}
  c.increment()  // OK: chainable, result can be discarded
end 'demo'
```

### Discarding Tuple Elements

When destructuring a tuple, individual elements can be discarded with `_`. If the function is pure, at least one element must be assigned and used:

```text
// OK: one element used
let (result, _) = pureFunc()

// Error: all elements discarded for pure function
(_, _) = pureFunc()
```

### The `_` Discard

The variable name `_` is a special discard identifier. It does not create a binding and is not subject to unused variable checks. Only the exact name `_` is a discard — names like `_x` are regular variables subject to normal unused checks.

## Tests

<!-- test: pure-function-discarded -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
```maxon

typealias Integer = int(i64.min to i64.max)

function double(x Integer) returns Integer
	return x * 2
end 'double'

function main() returns ExitCode
	double(5)
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/pure-function-discarded.maxon:10:2: result of pure function 'double' must be used
```

<!-- test: pure-function-let-discard -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
```maxon

typealias Integer = int(i64.min to i64.max)

function double(x Integer) returns Integer
	return x * 2
end 'double'

function main() returns ExitCode
	_ = double(5)
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/pure-function-let-discard.maxon:10:2: result of pure function 'double' must be used
```

<!-- test: pure-method-underscore-discard -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
A pure STDLIB method is under the same rule as a pure declaration: `_ =` does not license a discard of a
result nobody reads.
```maxon
function main() returns ExitCode
	let s = "hello"
	_ = s.count()
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/pure-method-underscore-discard.maxon:4:2: result of pure function 'String.count' must be used
```

<!-- test: fixed-array-create-discard -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
Creating a `FixedArray` is a pure call, as creating an `Array` is: nothing is written but the record the call
returns, so `_ =` does not license discarding it.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

function main() returns ExitCode
	_ = Vec3.create()
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/fixed-array-create-discard.maxon:6:2: result of pure function 'FixedArray.create' must be used
```

<!-- test: fixed-array-static-factory-discard -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
A static that returns `Self{}` of a `FixedArray` is pure for the same reason.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

extension FixedArray
	static function makeOf(extra Int) returns Self
		if (countof(Self) as Int) + extra == 0 'never'
			panic("never")
		end 'never'
		return Self{}
	end 'makeOf'
end 'FixedArray'

function main() returns ExitCode
	_ = Vec3.makeOf(1)
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/fixed-array-static-factory-discard.maxon:16:2: result of pure function 'FixedArray.makeOf' must be used
```

<!-- test: pure-function-used -->
```maxon

typealias Integer = int(i64.min to i64.max)

function double(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
end 'double'

function main() returns ExitCode
	let result = double(5)
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: impure-function-discarded -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
```maxon

typealias Integer = int(i64.min to i64.max)

function incrementAndGet(mutates counter Integer) returns Integer
	counter = counter + 1
	return counter
end 'incrementAndGet'

function main() returns ExitCode
	var counter = 0 as Integer
	incrementAndGet(counter)
	return 0
end 'main'
```
```maxoncstderr
error E3065: specs/discarded-results/impure-function-discarded.maxon:12:2: result of 'incrementAndGet' is not used (use '_ = expr' to discard)
```

<!-- test: impure-method-statement-discarded -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
A method that writes `self` is IMPURE, so its result may not fall off a statement: E3065, the same
cure as a free function.

A write the caller observes afterwards is an effect, so the compiler refuses under the impure code and
offers the discard: `_ = c.bump()` compiles, where the pure code E3064 would admit no `_ =` opt-out. The
subject is spelled under the name the method is keyed by (`Counter.bump`, as `String.count` is spelled above).
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function bump() returns Integer
		self.n = self.n + 1
		return self.n
	end 'bump'
end 'Counter'

function main() returns ExitCode
	var c = Counter.create()
	c.bump()
	return c.n as ExitCode
end 'main'
```
```maxoncstderr
error E3065: specs/discarded-results/impure-method-statement-discarded.maxon:19:4: result of 'Counter.bump' is not used (use '_ = expr' to discard)
```

⭐ **EVERY BARE-STATEMENT DOOR FILES THE SAME VERDICT, AND THIS PINS ONE THE TWO CASES ABOVE DO NOT REACH.**
Six call shapes reach the bare-statement door — a plain call, a one-hop method, a ≥2-hop field chain, a
static member's method, a qualified STATIC call, a namespace-qualified call — and each names its own position
when it files the site. E3064 never reads that position, so only an E3065 case can tell a shape that names it
correctly from one that does not. `impure-function-discarded` is the plain call,
`impure-method-statement-discarded` the one-hop method, this is the FIELD CHAIN, and
`impure-static-member-statement-discarded` below is the static call.

<!-- test: impure-field-chain-statement-discarded -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function bump() returns Integer
		self.n = self.n + 1
		return self.n
	end 'bump'
end 'Inner'

type Outer
	export var inner as Inner

	static function create() returns Self
		return Self{inner: Inner.create()}
	end 'create'
end 'Outer'

function main() returns ExitCode
	var o = Outer.create()
	o.inner.bump()
	return 0
end 'main'
```
```maxoncstderr
error E3065: specs/discarded-results/impure-field-chain-statement-discarded.maxon:27:10: result of 'Inner.bump' is not used (use '_ = expr' to discard)
```

<!-- test: impure-static-member-statement-discarded -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
⭐⭐ **A STATIC CALLED ON A LINE OF ITS OWN.** `Clock.tick()` is a statement, not
`E2015: Unsupported: identifier statement` — the compiler lowers the same shape one line up in expression
position. The statement door claims a qualified static call
whatever it returns and files the site here, so the RESULT is what earns the refusal: an impure static is
E3065 with the `_ =` cure, exactly as the three shapes above are, the subject spelled under the
`Type.method` key it is stored by.
```maxon
typealias Integer = int(i64.min to i64.max)

type Clock
	static function tick(mutates ticks Integer) returns Integer
		ticks = ticks + 1
		return ticks
	end 'tick'
end 'Clock'

function main() returns ExitCode
	var ticks = 0 as Integer
	Clock.tick(ticks)
	return ticks as ExitCode
end 'main'
```
```maxoncstderr
error E3065: specs/discarded-results/impure-static-member-statement-discarded.maxon:12:8: result of 'Clock.tick' is not used (use '_ = expr' to discard)
```

<!-- test: pure-static-member-statement-discarded -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
The PURE half of the same door, and the half that says the verdict is the discard rule's rather than the
statement door's: a static with nothing to do but compute is E3064, which admits no `_ =` opt-out at all.
Without it the door would be provable only in its impure direction.
```maxon
typealias Integer = int(i64.min to i64.max)

type Clock
	static function now() returns Integer
		return 7
	end 'now'
end 'Clock'

function main() returns ExitCode
	Clock.now()
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/pure-static-member-statement-discarded.maxon:11:8: result of pure function 'Clock.now' must be used
```

<!-- test: void-static-member-statement-ok -->
⭐ **A VOID RESULT IS NOT A DISCARD, and this is the case that keeps the statement door from refusing the
programs it exists to admit.** `recordDiscardedCallResult` drops a void result before filing anything, so a
static that returns nothing compiles clean through the same arm the two cases above are refused by. It must
RUN, not merely compile: `bump` is the only writer of `ticks`, so the exit code is what tells the two apart.
```maxon
typealias Integer = int(i64.min to i64.max)

type Clock
	static function bump(mutates ticks Integer)
		ticks = try ticks + 3 otherwise panic("out of range")
	end 'bump'
end 'Clock'

function main() returns ExitCode
	var ticks = 0 as Integer
	Clock.bump(ticks)
	return try ticks as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: impure-function-let-discard -->
```maxon

typealias Integer = int(i64.min to i64.max)

function incrementAndGet(mutates counter Integer) returns Integer
	counter = try counter + 1 otherwise panic("out of range")
	return counter
end 'incrementAndGet'

function main() returns ExitCode
	var counter = 0 as Integer
	_ = incrementAndGet(counter)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: void-function-ok -->
```maxon

function doNothing()
end 'doNothing'

function main() returns ExitCode
	doNothing()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: chainable-method-discarded -->
```maxon

typealias Count = int(i64.min to i64.max)

type Counter
	export var value as Count

	function increment(mutates self) returns Counter
		value = try value + 1 otherwise panic("out of range")
		return self.clone()
	end 'increment'

	static function create(value Count) returns Self
		return Self{value: value}
	end 'create'
end 'Counter'

function main() returns ExitCode
	var c = Counter.create(0)
	c.increment()
	return try c.value as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: impure-print-discarded -->
```maxon

typealias Integer = int(i64.min to i64.max)

function computeAndPrint(x Integer) returns Integer
	print("computing")
	return try x * 2 otherwise panic("out of range")
end 'computeAndPrint'

function main() returns ExitCode
	_ = computeAndPrint(5)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
computing
```

<!-- test: impure-mutating-param -->
```maxon

typealias Integer = int(i64.min to i64.max)

function doubleInPlace(mutates x Integer) returns Integer
	x = try x * 2 otherwise panic("out of range")
	return x
end 'doubleInPlace'

function main() returns ExitCode
	var n = 5 as Integer
	_ = doubleInPlace(n)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: underscore-not-prefix-suppression -->
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (README, Where it differs from Maxon: It checks only the rules that the generated code depends on) -->
An unused BINDING is E3012 and has nothing to do with a discarded RESULT: the name is what went unread, not a
call's answer, and a `_` prefix does not suppress it.
```maxon

function main() returns ExitCode
	let x = 42
	return 0
end 'main'
```
```maxoncstderr
error E3012: specs/discarded-results/underscore-not-prefix-suppression.maxon:4:6: unused variable: 'x'
```

<!-- test: underscore-exact-discard -->
<!-- skip: language difference: E3067 refuses only a discard here, of any value that no call, send, await or panic made, a bare name too, where maxon's also refuses a self-assignment and admits a bare name, a let _ and a value it constructs (README, Where it differs from Maxon: A discard takes a value something made) -->
<!-- positions: moved -->
```maxon

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3067: specs/discarded-results/underscore-exact-discard.maxon:4:2: expected a function call
```

<!-- test: tuple-partial-discard -->
```maxon

typealias Small = int(0 to 100)

function makePair() returns (Small, Small)
	return (10, 20)
end 'makePair'

function main() returns ExitCode
	let (a, _) = makePair()
	return a
end 'main'
```
```exitcode
10
```

<!-- test: tuple-all-discard-pure -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
```maxon

typealias Small = int(0 to 100)

function makePair() returns (Small, Small)
	return (10, 20)
end 'makePair'

function main() returns ExitCode
	(_, _) = makePair()
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/tuple-all-discard-pure.maxon:10:2: result of pure function 'makePair' must be used
```

<!-- test: math-intrinsic-discarded -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
⭐ **A MATH INTRINSIC DISCARDED IN STATEMENT POSITION IS E3064, AND IT NEEDS NO PURITY ANALYSIS TO SAY SO.**
`round`, `floor`, `ceil`, `sqrt`, `abs`, `trunc`, `min` and `max` are compiler-owned: each IS a machine
instruction over its arguments, reading no memory and writing none. A statement that takes none of the
answer therefore has no other reason to run, and the parser can prove it at the call — where the
whole-program effect summary the DECLARED-callee doors wait on cannot even be asked, since an intrinsic
emits no call and has no entry in the module's function index.
```maxon
function main() returns ExitCode
	round(1.5)
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/math-intrinsic-discarded.maxon:3:2: result of pure function 'round' must be used
```

<!-- test: transitive-impure -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
```maxon

typealias Integer = int(i64.min to i64.max)

function printValue(x Integer)
	print("{x}")
end 'printValue'

function computeAndPrint(x Integer) returns Integer
	printValue(x)
	return x * 2
end 'computeAndPrint'

function main() returns ExitCode
	computeAndPrint(5)
	return 0
end 'main'
```
```maxoncstderr
error E3065: specs/discarded-results/transitive-impure.maxon:15:2: result of 'computeAndPrint' is not used (use '_ = expr' to discard)
```

<!-- test: try-pure-let-discard -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
```maxon

typealias Integer = int(i64.min to i64.max)

enum ParseError implements Error
	invalidFormat
end 'ParseError'

function parseNum(s String) returns Integer throws ParseError
	if s.byteLength() == 0 'empty'
		throw ParseError.invalidFormat
	end 'empty'
	return s.byteLength()
end 'parseNum'

function main() returns ExitCode
	_ = try parseNum("abc") otherwise 0
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/try-pure-let-discard.maxon:17:2: result of pure function 'parseNum' must be used
```

<!-- test: try-impure-let-discard -->
```maxon

typealias Integer = int(i64.min to i64.max)

enum ParseError implements Error
	invalidFormat
end 'ParseError'

function parseNum(s String, mutates counter Integer) returns Integer throws ParseError
	counter = try counter + (s.byteLength() as Integer) otherwise panic("out of range")
	throw ParseError.invalidFormat
end 'parseNum'

function main() returns ExitCode
	var counter = 0 as Integer
	_ = try parseNum("abc", counter: counter) otherwise 0
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: try-statement-impure-ok -->
```maxon

typealias Integer = int(i64.min to i64.max)

enum MyError implements Error
	failed
end 'MyError'

function doWork(mutates counter Integer) returns Integer throws MyError
	counter = try counter + 1 otherwise panic("out of range")
	throw MyError.failed
end 'doWork'

function main() returns ExitCode
	var counter = 0 as Integer
	try doWork(counter) otherwise ignore
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: param-mutating-method-is-impure -->
A function that mutates a parameter through a mutating method (`arr.remove(i)`)
is IMPURE — even though it neither writes a global nor calls a known impure
builtin directly. Its `bool` result is therefore `_=`-discardable (E3065-style),
not must-use (E3064): the purity pass taints param-derived receivers and treats
a mutating method (`push`/`pop`/`insert`/`remove`/`set`/`add`/…) on one as a
side effect. The first `_ = removeFirst(...)` discard must compile; the function
removes `2` from `[2, 5]`, leaving one element. Returns `1`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function removeFirst(mutates arr IntArray, value Integer) returns bool
	var i = 0 as ElementIndex
	while i < arr.count() 'scan'
		let cur = arr.get(i)
		if cur == value 'hit'
			_ = arr.remove(i)
			return true
		end 'hit'
		i = i + 1
	end 'scan'
	return false
end 'removeFirst'

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(2)
	a.push(5)
	_ = removeFirst(a, value: 2)
	return try a.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

### Container reads the parser lowers straight to a runtime entry

`Array.first`/`get`/`count` are not corpus bodies in the compiler — the parser lowers each straight to a runtime
symbol — so the discarded-result site names `__managed_first` where the author wrote `items.first()`. The
rule is the same one door over and the SUBJECT is the member, never the symbol.

<!-- test: pure-array-read-underscore-discard -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

function main() returns ExitCode
	var arr = TallyArray.create(0)
	arr.push(1)
	_ = try arr.first() otherwise 0
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/pure-array-read-underscore-discard.maxon:8:2: result of pure function 'Array.first' must be used
```

A read that MOVES the element out is not one of them: `pop` vacates the slot, so the call changes the
container and `_ =` is the explicit discard the language asks for.

<!-- test: move-out-read-underscore-discard -->
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

function main() returns ExitCode
	var arr = TallyArray.create(0)
	arr.push(1)
	_ = arr.pop()
	return try arr.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

### A generic container's read is pure through its constraint

`Map.get`, `Map.contains` and `Set.contains` each call `key.hash()` and `existing == key` on a constrained
type parameter. Those bind to a REQUIREMENT rather than to a callee, and the effect summary judges them by
the members that can fill the slot — so a probe that only reads the table is pure, and `_ =` does not
license dropping its answer.

<!-- test: map-get-underscore-discard -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyMap = Map with (String, Tally)

function main() returns ExitCode
	var m = TallyMap.create()
	m.upsert("a", value: 1)
	_ = try m.get("a") otherwise 0
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/map-get-underscore-discard.maxon:8:2: result of pure function 'Map.get' must be used
```

<!-- test: set-contains-underscore-discard -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
```maxon
typealias Tally = int(0 to u64.max)

typealias TallySet = Set with Tally

function main() returns ExitCode
	var s = TallySet.create()
	s.insert(1)
	_ = s.contains(1)
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/set-contains-underscore-discard.maxon:8:2: result of pure function 'Set.contains' must be used
```

⚠ The compiler reports the member's registration name, the bare `Set.contains`.

The control is the read that CHANGES the table: `remove` tombstones a slot, so the call has a reason to run
and its `bool` answer may be discarded.

<!-- test: map-remove-underscore-discard -->
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyMap = Map with (String, Tally)

function main() returns ExitCode
	var m = TallyMap.create()
	m.upsert("a", value: 1)
	_ = m.remove("a")
	return try m.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

### A bare method-call statement is the same door

A method written on a line of its own takes none of what the call produced, exactly as a bare `f()` does —
so a pure callee reached that way is refused there too. The diagnostic anchors on the METHOD NAME rather
than on the receiver (at `arr.count()`, `b.ops.count()` and `utils.twice(4)` alike).

<!-- test: method-call-statement-discarded -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

function main() returns ExitCode
	var arr = TallyArray.create(0)
	arr.push(1)
	arr.count()
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/method-call-statement-discarded.maxon:8:6: result of pure function 'Array.count' must be used
```

The chainable rule holds at this door too: a builder step written for its receiver is legal on a line of
its own, however pure its body is.

<!-- test: chainable-method-statement-ok -->
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

function main() returns ExitCode
	var arr = TallyArray.create(0)
	arr.push(7)
	arr.clone()
	return try arr.count() - 1 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

⭐ **AND AN ARGUMENT THAT FORKS IS NOT THE STATEMENT'S OWN PRODUCER.** `push` is void, so the statement
discards nothing — but the `try` inside its argument leaves the call on a merge block, and the probe that
names a discarded producer must not reach past `push` to it. Every `x.push(try y.get(i) otherwise …)` in
`stdlib/` and `maxon-bin/` is this shape.

<!-- test: void-method-statement-with-forking-argument -->
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

function main() returns ExitCode
	var src = TallyArray.create(0)
	src.push(3)
	var dst = TallyArray.create(0)
	dst.push(src.get(0))
	return try dst.count() - 1 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

### A chainable method's result may be dropped

`Array.clone` takes the receiver and returns the receiver's own type, so it is a builder step: its result is
droppable however pure the body is. Every callee `clone` reaches is on the effect-free roster, so the
summary calls it pure — and the chainable rule is what keeps this legal program legal.

<!-- test: chainable-clone-underscore-discard -->
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

function main() returns ExitCode
	var arr = TallyArray.create(0)
	arr.push(7)
	_ = arr.clone()
	return try arr.count() - 1 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

⭐⭐ **`_ = <rhs>` OPTS OUT OF A VERDICT ON AN EFFECT, SO THERE MUST BE ONE — E3067, "expected a function
call".** The three cases below each compute a value nothing was ever going to complain about: an intrinsic
folds to an instruction, a field read loads a word, and `a + b` adds two. None can be the subject of E3064
or E3065, so `_` claims an exemption from a rule the statement is not under and the whole line does nothing.
All three are E3067 at the `_`, same message, same column.

⚠ The refusal reads the ops the statement EMITTED, not its tokens, which is why `_ = round(1.5)` is E3067
and not E3064 — an intrinsic emits no call, so there is no callee for a "result must be used" sentence to
name (contrast `math-intrinsic-discarded` above, where the same intrinsic in STATEMENT position is E3064).

<!-- test: error.underscore-discard-of-an-intrinsic -->
<!-- skip: language difference: E3067 refuses only a discard here, of any value that no call, send, await or panic made, a bare name too, where maxon's also refuses a self-assignment and admits a bare name, a let _ and a value it constructs (README, Where it differs from Maxon: A discard takes a value something made) -->
```maxon
function main() returns ExitCode
	_ = round(1.5)
	return 0
end 'main'
```
```maxoncstderr
error E3067: specs/discarded-results/error.underscore-discard-of-an-intrinsic.maxon:3:2: expected a function call
```

<!-- test: error.underscore-discard-of-a-field-read -->
<!-- skip: language difference: E3067 refuses only a discard here, of any value that no call, send, await or panic made, a bare name too, where maxon's also refuses a self-assignment and admits a bare name, a let _ and a value it constructs (README, Where it differs from Maxon: A discard takes a value something made) -->
<!-- positions: moved -->
```maxon
typealias Tally = int(0 to u64.max)

type Counter
	export var count as Tally

	static function create(count Tally) returns Self
		return Self{count: count}
	end 'create'
end 'Counter'

function main() returns ExitCode
	let c = Counter.create(3)
	return 0
end 'main'
```
```maxoncstderr
error E3067: specs/discarded-results/error.underscore-discard-of-a-field-read.maxon:14:2: expected a function call
```

<!-- test: error.underscore-discard-of-an-arithmetic-expression -->
<!-- skip: language difference: E3067 refuses only a discard here, of any value that no call, send, await or panic made, a bare name too, where maxon's also refuses a self-assignment and admits a bare name, a let _ and a value it constructs (README, Where it differs from Maxon: A discard takes a value something made) -->
```maxon
typealias Tally = int(0 to u64.max)

function main() returns ExitCode
	let a = 3 as Tally
	let b = 4 as Tally
	_ = a + b
	return 0
end 'main'
```
```maxoncstderr
error E3067: specs/discarded-results/error.underscore-discard-of-an-arithmetic-expression.maxon:7:2: expected a function call
```

⭐⭐ **THE ONE CALL-FREE DISCARD THAT STAYS LEGAL IS A BARE BINDING NAME, BECAUSE E3012 LEAVES NOWHERE ELSE
TO STAND.** `_ = seen` is the only spelling that names a binding without using it, and E3012 requires every
binding to be named — delete the acknowledgement and `unused variable` is what you get.
A spawned promise deliberately never awaited is the shape that needs it: the binding must live
to scope exit, because that is where the drop happens.

The line is drawn at ONE name token: every longer call-free right-hand side is
refused above, because `_ = c.count` already names `c` and so acknowledges nothing a bare `c` would not.

<!-- test: underscore-discard-of-a-bare-binding-is-the-e3012-acknowledgement -->
```maxon
typealias Tally = int(0 to u64.max)

function main() returns ExitCode
	let seen = 3 as Tally
	return 0
end 'main'
```
```exitcode
0
```

⭐⭐ **THE CONTROL THAT PINS THE PROBE'S DIRECTION: A CALL THE `try` FORK LAUNDERED IS STILL A CALL.**
`try f() otherwise panic(…)` hands its value back from a block the failing arm never rejoins, so the
"which callee produced this value" probe E3064 files its site through cannot follow it. That probe answering
"none" is silence for E3064 and would be a REFUSAL here — `maxon-bin/` and `stdlib/` both spell this
shape. The fallback has to DIVERGE
for the launder: `otherwise 0` merges, and the probe's backward walk does follow that one, which is why
`try-pure-let-discard` above still answers E3064. So the discard asks the weaker question whose misses are
safe: did the statement call anything AT ALL.

<!-- test: try-otherwise-panic-underscore-discard -->
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

function main() returns ExitCode
	var stack = TallyArray.create(0)
	stack.push(7)
	_ = stack.pop()
	return 0
end 'main'
```
```exitcode
0
```

⭐ **AND THE SAME WEAKER QUESTION MAKES A CALL FEEDING AN OPERATOR A DISCARD OF SOMETHING.** `_ = bump() + 1`
computes a sum nobody reads, but a call DID happen, so the statement is not the empty gesture E3067 refuses.
A rule that asked only whether the LAST op is a call would refuse it with E3067 — this case is what pins
the widening, which the laundered `try` statements above are the reason for.

<!-- test: call-feeding-an-operator-underscore-discard -->
```maxon
typealias Integer = int(i64.min to i64.max)

function bump(mutates hits Integer) returns Integer
	hits = try hits + 1 otherwise panic("out of range")
	return hits
end 'bump'

function main() returns ExitCode
	var hits = 0 as Integer
	_ = try bump(hits) + 1 otherwise panic("out of range")
	return try hits - 1 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: error.pure-throwing-call-statement-in-a-test-body -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
A bare call to a pure throwing function, written as a statement in a `test` body, takes the test's implied
handler and still discards the value it produced. The discard is refused exactly as it is outside a test.
```maxon
// --- file: suite.maxtest
typealias Integer = int(i64.min to i64.max)

enum ParseError implements Error
	invalidFormat
end 'ParseError'

function parseNum(s String) returns Integer throws ParseError
	if s.byteLength() == 0 'empty'
		throw ParseError.invalidFormat
	end 'empty'
	return s.byteLength()
end 'parseNum'

test 'discards a pure result'
	parseNum("abc")
end 'discards a pure result'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.pure-throwing-call-statement-in-a-test-body.maxon:17:2: result of pure function 'parseNum' must be used
```

<!-- test: try-pure-propagating-discard -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
The propagating twin of `try-pure-let-discard`: `_ = try parseNum("abc")` with no `otherwise`, inside a
function that throws the same error, still discards a pure result.
```maxon

typealias Integer = int(i64.min to i64.max)

enum ParseError implements Error
	invalidFormat
end 'ParseError'

function parseNum(s String) returns Integer throws ParseError
	if s.byteLength() == 0 'empty'
		throw ParseError.invalidFormat
	end 'empty'
	return s.byteLength()
end 'parseNum'

function check() returns Integer throws ParseError
	_ = try parseNum("abc")
	return 0
end 'check'

function main() returns ExitCode
	let n = try check() otherwise 1
	return n as ExitCode
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/try-pure-propagating-discard.maxon:17:2: result of pure function 'parseNum' must be used
```

<!-- test: try-block-pure-discard -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
The try-block twin: a pure throwing call routed to a block-form `try`'s handler and discarded with `_ =`.
```maxon

typealias Integer = int(i64.min to i64.max)

enum ParseError implements Error
	invalidFormat
end 'ParseError'

function parseNum(s String) returns Integer throws ParseError
	if s.byteLength() == 0 'empty'
		throw ParseError.invalidFormat
	end 'empty'
	return s.byteLength()
end 'parseNum'

function main() returns ExitCode
	try 'work'
		_ = parseNum("abc")
	end 'work' otherwise (e) 'h'
		match e 'why'
			invalidFormat then print("failed\n")
		end 'why'
	end 'h'
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/try-block-pure-discard.maxon:18:3: result of pure function 'parseNum' must be used
```

<!-- test: error.try-otherwise-return-underscore-discard-of-a-pure-function -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
A pure throwing function whose result is discarded is refused in every form the discard can take. A
fallback that leaves the function (`otherwise return`, `otherwise panic(…)`) hands the value back from a
block the failing arm never rejoins, but the call was still made for nothing but its result.
```maxon
typealias Integer = int(i64.min to i64.max)

enum LookupError implements Error
	notFound
end 'LookupError'

function find(key Integer) returns Integer throws LookupError
	if key < 0 'missing'
		throw LookupError.notFound
	end 'missing'
	return key + 1
end 'find'

function check(key Integer) returns bool
	_ = try find(key) otherwise return false
	return true
end 'check'

function main() returns ExitCode
	if check(3) 'found'
		return 0
	end 'found'
	return 1
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.try-otherwise-return-underscore-discard-of-a-pure-function.maxon:16:2: result of pure function 'find' must be used
```

<!-- test: error.try-otherwise-return-underscore-discard-of-a-pure-method -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
A pure throwing function whose result is discarded is refused in every form the discard can take. A
fallback that leaves the function (`otherwise return`, `otherwise panic(…)`) hands the value back from a
block the failing arm never rejoins, but the call was still made for nothing but its result.
```maxon
typealias Integer = int(i64.min to i64.max)

enum LookupError implements Error
	notFound
end 'LookupError'

type Registry
	var base as Integer

	static function create(base Integer) returns Registry
		return Registry{base: base}
	end 'create'

	function lookup(key Integer) returns Integer throws LookupError
		if key < 0 'missing'
			throw LookupError.notFound
		end 'missing'
		return key + self.base
	end 'lookup'
end 'Registry'

type Holder
	var registry as Registry

	static function create(registry Registry) returns Holder
		return Holder{registry: registry}
	end 'create'

	function has(key Integer) returns bool
		_ = try self.registry.lookup(key) otherwise return false
		return true
	end 'has'
end 'Holder'

function main() returns ExitCode
	let holder = Holder.create(Registry.create(1))
	if holder.has(3) 'found'
		return 0
	end 'found'
	return 1
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.try-otherwise-return-underscore-discard-of-a-pure-method.maxon:31:3: result of pure function 'Registry.lookup' must be used
```

<!-- test: error.try-otherwise-panic-underscore-discard-of-a-pure-function -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
A pure throwing function whose result is discarded is refused in every form the discard can take. A
fallback that leaves the function (`otherwise return`, `otherwise panic(…)`) hands the value back from a
block the failing arm never rejoins, but the call was still made for nothing but its result.
```maxon
typealias Integer = int(i64.min to i64.max)

enum LookupError implements Error
	notFound
end 'LookupError'

function find(key Integer) returns Integer throws LookupError
	if key < 0 'missing'
		throw LookupError.notFound
	end 'missing'
	return key + 1
end 'find'

function main() returns ExitCode
	_ = try find(3) otherwise panic("find only fails below zero")
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.try-otherwise-panic-underscore-discard-of-a-pure-function.maxon:16:2: result of pure function 'find' must be used
```

<!-- test: error.pure-map-lookup-discarded-while-another-key-type-has-an-effectful-hash -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
A pure lookup in a `Map` is judged by the key type it is instantiated with. Another `Map` in the same
program keyed by a type whose `hash` has an effect must not make this one look impure.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Count = int(0 to 1000)

typealias Widths = Map with (String, Count)

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias HashCalls = SharedValue with Integer

type Loud implements Hashable, Equatable
	export let id as Integer
	export let calls as HashCalls

	static function create(id Integer, calls HashCalls) returns Loud
		return Loud{id: id, calls: calls}
	end 'create'

	function hash() returns HashValue
		calls.publish(calls.current() + 1)
		return (id and 0xFFFF) as HashValue
	end 'hash'

	function equals(other Loud) returns bool
		return id == other.id
	end 'equals'
end 'Loud'

typealias LoudMap = Map with (Loud, Integer)

type Registry
	var widths as Widths

	static function create() returns Registry
		return Registry{widths: Widths.create()}
	end 'create'

	function widthOf(name String) returns Count throws MapError
		return try self.widths.get(name)
	end 'widthOf'

	function declares(name String) returns bool
		_ = try self.widthOf(name) otherwise return false
		return true
	end 'declares'
end 'Registry'

function main() returns ExitCode
	let hashCalls = HashCalls.create(0 as Integer)
	var loud = LoudMap.create()
	try loud.insert(Loud.create(1, calls: hashCalls.clone()), value: 2) otherwise return 2
	let registry = Registry.create()
	if registry.declares("a") 'found'
		return 1
	end 'found'
	return hashCalls.current() as ExitCode
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.pure-map-lookup-discarded-while-another-key-type-has-an-effectful-hash.maxon:40:3: result of pure function 'Registry.widthOf' must be used
```

<!-- test: error.filepath-keyed-map-lookup-discarded-is-refused-on-every-target -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
A lookup in a `Map` keyed by `FilePath` is pure on every target. On Windows a `FilePath` compares in its lower-cased
spelling, which `toLower` builds in a string the call created itself, so the verdict must not turn on the host.
```maxon
typealias Count = int(0 to 1000)

typealias Sizes = Map with (FilePath, Count)

type Catalog
	var sizes as Sizes

	static function create() returns Catalog
		return Catalog{sizes: Sizes.create()}
	end 'create'

	function sizeOf(path FilePath) returns Count throws MapError
		return try self.sizes.get(path)
	end 'sizeOf'

	function knows(path FilePath) returns bool
		_ = try self.sizeOf(path) otherwise return false
		return true
	end 'knows'
end 'Catalog'

function main() returns ExitCode
	let catalog = Catalog.create()
	if catalog.knows(FilePath from "a.txt") 'found'
		return 1
	end 'found'
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.filepath-keyed-map-lookup-discarded-is-refused-on-every-target.maxon:17:3: result of pure function 'Catalog.sizeOf' must be used
```

<!-- test: error.lowering-a-string-is-pure -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
`toLower` writes only into the string it builds, so discarding its result is refused whatever the host.
```maxon
function lowered(text String) returns String
	return text.toLower()
end 'lowered'

function main() returns ExitCode
	_ = lowered("ABC")
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.lowering-a-string-is-pure.maxon:7:2: result of pure function 'lowered' must be used
```

<!-- test: error.a-builder-writing-only-its-own-array-is-pure -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
A function that fills an array it created and returns it has no effect beyond its result.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function squares(count Integer) returns IntArray
	var out = IntArray.create(0)
	for i in 0 upto count 'each'
		out.push(i * i)
	end 'each'
	return out
end 'squares'

function main() returns ExitCode
	_ = squares(3)
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.a-builder-writing-only-its-own-array-is-pure.maxon:16:2: result of pure function 'squares' must be used
```

<!-- test: error.a-method-writing-its-receiver-is-pure-when-the-receiver-is-the-callers-own -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
A method that writes its receiver is an effect to a caller that was handed the receiver, and none to a caller that created it.
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	var total as Integer

	static function create() returns Counter
		return Counter{total: 0}
	end 'create'

	function bump() returns Integer
		self.total = self.total + 1
		return self.total
	end 'bump'
end 'Counter'

function once() returns Integer
	var counter = Counter.create()
	return counter.bump()
end 'once'

function main() returns ExitCode
	_ = once()
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.a-method-writing-its-receiver-is-pure-when-the-receiver-is-the-callers-own.maxon:23:2: result of pure function 'once' must be used
```

<!-- test: a-function-writing-an-array-it-was-handed-keeps-its-result-droppable -->
Writing an array that arrived as an argument is an effect, so `_ =` is the legal way to drop the count.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function fill(mutates target IntArray, count Integer) returns Integer
	for i in 0 upto count 'each'
		target.push(i)
	end 'each'
	return count
end 'fill'

function main() returns ExitCode
	var values = IntArray.create(0)
	_ = fill(values, count: 3)
	if values.count() != 3 'wrong'
		return 1
	end 'wrong'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.a-function-writing-an-array-it-was-handed-is-impure -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function fill(target IntArray, count Integer) returns Integer
	for i in 0 upto count 'each'
		target.push(i)
	end 'each'
	return count
end 'fill'

function main() returns ExitCode
	var values = IntArray.create(0)
	fill(values, count: 3)
	return 0
end 'main'
```
```maxoncstderr
error E3065: specs/discarded-results/error.a-function-writing-an-array-it-was-handed-is-impure.maxon:15:2: result of 'fill' is not used (use '_ = expr' to discard)
```

<!-- test: a-function-that-stores-a-fresh-array-into-its-argument-then-writes-it-is-impure -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
An array stored into a record the caller holds has left the function, so the later write is visible.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Sink
	var items as IntArray

	static function create() returns Sink
		return Sink{items: IntArray.create(0)}
	end 'create'

	function attach(extra IntArray)
		self.items = extra
	end 'attach'

	function size() returns Integer
		return self.items.count() as Integer
	end 'size'
end 'Sink'

function stash(sink Sink, count Integer) returns Integer
	let extra = IntArray.create(0)
	sink.attach(extra)
	extra.push(count)
	return count
end 'stash'

function main() returns ExitCode
	let sink = Sink.create()
	_ = stash(sink, count: 4)
	if sink.size() != 1 'wrong'
		return 1
	end 'wrong'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.a-search-over-a-pure-closure-literal-is-pure -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
A call through a closure whose identity is known where it is written is judged by the closure's own body.
```maxon
typealias Position = int(0 to 1000)

typealias PositionTest = function(Position) returns bool

enum SearchError implements Error
	absent
end 'SearchError'

function firstWhere(limit Position, test PositionTest) returns Position throws SearchError
	for i in 0 upto limit 'each'
		if test(i) 'hit'
			return i
		end 'hit'
	end 'each'
	throw SearchError.absent
end 'firstWhere'

function firstOver(threshold Position) returns Position throws SearchError
	return try firstWhere(100, test: function(i) gives i > threshold)
end 'firstOver'

function exceeds(threshold Position) returns bool
	_ = try firstOver(threshold) otherwise return false
	return true
end 'exceeds'

function main() returns ExitCode
	if exceeds(5) 'found'
		return 0
	end 'found'
	return 1
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.a-search-over-a-pure-closure-literal-is-pure.maxon:24:2: result of pure function 'firstOver' must be used
```

<!-- test: error.a-search-over-a-named-function-is-pure -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
A named function passed as the predicate is as known as a closure literal.
```maxon
typealias Position = int(0 to 1000)

typealias PositionTest = function(Position) returns bool

enum SearchError implements Error
	absent
end 'SearchError'

function firstWhere(limit Position, test PositionTest) returns Position throws SearchError
	for i in 0 upto limit 'each'
		if test(i) 'hit'
			return i
		end 'hit'
	end 'each'
	throw SearchError.absent
end 'firstWhere'

function isLarge(position Position) returns bool
	return position > 50
end 'isLarge'

function firstLarge() returns Position throws SearchError
	return try firstWhere(100, test: isLarge)
end 'firstLarge'

function hasLarge() returns bool
	_ = try firstLarge() otherwise return false
	return true
end 'hasLarge'

function main() returns ExitCode
	if hasLarge() 'found'
		return 0
	end 'found'
	return 1
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.a-search-over-a-named-function-is-pure.maxon:28:2: result of pure function 'firstLarge' must be used
```

<!-- test: a-search-whose-predicate-prints-keeps-its-result-droppable -->
The same search with a predicate that prints is an effect, so discarding its result is legal.
```maxon
typealias Position = int(0 to 1000)

typealias PositionTest = function(Position) returns bool

enum SearchError implements Error
	absent
end 'SearchError'

function firstWhere(limit Position, test PositionTest) returns Position throws SearchError
	for i in 0 upto limit 'each'
		if test(i) 'hit'
			return i
		end 'hit'
	end 'each'
	throw SearchError.absent
end 'firstWhere'

function noisy(position Position) returns bool
	print("probe {position}\n")
	return position > 1
end 'noisy'

function firstNoisy() returns Position throws SearchError
	return try firstWhere(100, test: function(i) gives noisy(i))
end 'firstNoisy'

function main() returns ExitCode
	_ = try firstNoisy() otherwise return 1
	return 0
end 'main'
```
```exitcode
0
```
```stdout
probe 0
probe 1
probe 2
```

<!-- test: a-search-whose-predicate-writes-captured-state-keeps-its-result-droppable -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
A predicate that writes the receiver it captured writes state the caller can see.
```maxon
typealias Position = int(0 to 1000)

typealias PositionTest = function(Position) returns bool mutates captures

typealias PositionArray = Array with Position

enum SearchError implements Error
	absent
end 'SearchError'

function firstWhere(limit Position, test PositionTest) returns Position throws SearchError
	for i in 0 upto limit 'each'
		if test(i) 'hit'
			return i
		end 'hit'
	end 'each'
	throw SearchError.absent
end 'firstWhere'

type Recorder
	var seen as PositionArray

	static function create() returns Recorder
		return Recorder{seen: PositionArray.create(0)}
	end 'create'

	function record(position Position) returns bool
		self.seen.push(position)
		return position > 1
	end 'record'

	function firstRecorded() returns Position throws SearchError
		return try firstWhere(100, test: function(i) gives self.record(i))
	end 'firstRecorded'

	function recorded() returns Position
		return self.seen.count() as Position
	end 'recorded'
end 'Recorder'

function main() returns ExitCode
	let recorder = Recorder.create()
	_ = try recorder.firstRecorded() otherwise return 1
	if recorder.recorded() != 3 'wrong'
		return 2
	end 'wrong'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-let-whose-method-hands-a-closure-writing-its-captured-self-is-written -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The same program with the recorder bound by `let`: the closure writes the receiver it captured, and a `let` forbids only reassigning `recorder`, so the call is accepted and the writes land in the recorder.
```maxon
typealias Position = int(0 to 1000)

typealias PositionTest = function(Position) returns bool mutates captures

typealias PositionArray = Array with Position

enum SearchError implements Error
	absent
end 'SearchError'

function firstWhere(limit Position, test PositionTest) returns Position throws SearchError
	for i in 0 upto limit 'each'
		if test(i) 'hit'
			return i
		end 'hit'
	end 'each'
	throw SearchError.absent
end 'firstWhere'

type Recorder
	var seen as PositionArray

	static function create() returns Recorder
		return Recorder{seen: PositionArray.create(0)}
	end 'create'

	function record(position Position) returns bool
		self.seen.push(position)
		return position > 1
	end 'record'

	function firstRecorded() returns Position throws SearchError
		return try firstWhere(100, test: function(i) gives self.record(i))
	end 'firstRecorded'

	function recorded() returns Position
		return self.seen.count() as Position
	end 'recorded'
end 'Recorder'

function main() returns ExitCode
	let recorder = Recorder.create()
	_ = try recorder.firstRecorded() otherwise return 1
	if recorder.recorded() != 3 'wrong'
		return 2
	end 'wrong'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-search-through-a-closure-of-unknown-origin-keeps-its-result-droppable -->
A closure read out of a record is not known at the call, so the search is judged by what could run.
```maxon
typealias Position = int(0 to 1000)

typealias PositionTest = function(Position) returns bool

enum SearchError implements Error
	absent
end 'SearchError'

type Probe
	var test as PositionTest

	static function create(consumes test PositionTest) returns Probe
		return Probe{test: test}
	end 'create'

	function firstHit(limit Position) returns Position throws SearchError
		for i in 0 upto limit 'each'
			if self.test(i) 'hit'
				return i
			end 'hit'
		end 'each'
		throw SearchError.absent
	end 'firstHit'
end 'Probe'

function main() returns ExitCode
	let probe = Probe.create(function(i) gives i > 2)
	_ = try probe.firstHit(10) otherwise return 1
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.a-closure-handed-down-through-two-helpers-is-still-known -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
A closure literal passed to a helper that forwards it to the search is judged by its own body at the end of the chain.
The helper's own discard is left alone, because on its own the forwarded predicate is not known.
```maxon
typealias Position = int(0 to 1000)

typealias PositionTest = function(Position) returns bool

enum SearchError implements Error
	absent
end 'SearchError'

function firstWhere(limit Position, test PositionTest) returns Position throws SearchError
	for i in 0 upto limit 'each'
		if test(i) 'hit'
			return i
		end 'hit'
	end 'each'
	throw SearchError.absent
end 'firstWhere'

function anyWhere(limit Position, test PositionTest) returns bool
	_ = try firstWhere(limit, test: test) otherwise return false
	return true
end 'anyWhere'

function anyOver(threshold Position) returns bool
	return anyWhere(100, test: function(i) gives i > threshold)
end 'anyOver'

function main() returns ExitCode
	_ = anyOver(3)
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.a-closure-handed-down-through-two-helpers-is-still-known.maxon:29:2: result of pure function 'anyOver' must be used
```

<!-- test: a-registering-factory-keeps-writes-to-its-product-visible -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
A function that registers the record it creates in a module-level array and then writes it changes state the caller can see,
whatever it returns.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	var total as Integer

	static function create() returns Box
		return Box{total: 0}
	end 'create'

	function bump() returns Integer
		self.total = self.total + 1
		return self.total
	end 'bump'

	function read() returns Integer
		return self.total
	end 'read'
end 'Box'

typealias BoxArray = Array with Box

function enroll(mutates registry BoxArray) returns Box
	let box = Box.create()
	registry.push(box)
	return box
end 'enroll'

function tamper(mutates registry BoxArray) returns Integer
	let box = enroll(registry)
	return box.bump()
end 'tamper'

function main() returns ExitCode
	let registry = BoxArray.create(0)
	_ = tamper(registry)
	if (try registry.get(0) otherwise return 2).read() != 1 'wrong'
		return 1
	end 'wrong'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.a-search-through-a-with-iterator-loop-is-pure -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
The iterator a `withIterator()` loop walks is created by the loop, so moving it is not an effect of the function.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

enum SearchError implements Error
	absent
end 'SearchError'

function positionOf(values IntArray, wanted Integer) returns Integer throws SearchError
	for (iter, value) in values.enumerated() 'each'
		if value == wanted 'hit'
			return iter as Integer
		end 'hit'
	end 'each'
	throw SearchError.absent
end 'positionOf'

function contains(values IntArray, wanted Integer) returns bool
	_ = try positionOf(values, wanted: wanted) otherwise return false
	return true
end 'contains'

function main() returns ExitCode
	var values = IntArray.create(0)
	values.push(4)
	if contains(values, wanted: 4) 'found'
		return 0
	end 'found'
	return 1
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.a-search-through-a-with-iterator-loop-is-pure.maxon:20:2: result of pure function 'positionOf' must be used
```

<!-- test: a-with-iterator-loop-whose-body-writes-an-argument-keeps-its-result-droppable -->
A loop body that pushes into an array it was handed is an effect, whatever the iterator does.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function copyInto(values IntArray, mutates target IntArray) returns Integer
	var copied = 0 as Integer
	for (iter, value) in values.enumerated() 'each'
		target.push(try value + (iter as Integer) otherwise panic("out of range"))
		copied = try copied + 1 otherwise panic("out of range")
	end 'each'
	return copied
end 'copyInto'

function main() returns ExitCode
	var values = IntArray.create(0)
	values.push(4)
	values.push(5)
	var target = IntArray.create(0)
	_ = copyInto(values, target: target)
	if target.count() != 2 'wrong'
		return 1
	end 'wrong'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-with-iterator-loop-whose-body-prints-keeps-its-result-droppable -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function show(values IntArray) returns Integer
	var shown = 0 as Integer
	for (iter, value) in values.enumerated() 'each'
		print("{iter}={value}\n")
		shown = try shown + 1 otherwise panic("out of range")
	end 'each'
	return shown
end 'show'

function main() returns ExitCode
	var values = IntArray.create(0)
	values.push(7)
	_ = show(values)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0=7
```

<!-- test: error.a-with-iterator-search-stays-pure-beside-an-iterator-that-moves-records-between-its-fields -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
Another iterator type in the program that moves a record between its own fields does not make a search over an array effectful.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Slot
	export var number as Integer

	static function create(number Integer) returns Slot
		return Self{number: number}
	end 'create'
end 'Slot'

type SwapIter implements Iterator with Integer
	var front as Slot
	var back as Slot

	static function create() returns Self
		return Self{front: Slot.create(1), back: Slot.create(2)}
	end 'create'

	function current() returns Integer
		return self.front.number
	end 'current'

	function advance() throws IterationError
		self.front = self.back
		throw IterationError.exhausted
	end 'advance'
end 'SwapIter'

enum SearchError implements Error
	absent
end 'SearchError'

function positionOf(values IntArray, wanted Integer) returns Integer throws SearchError
	for (iter, value) in values.enumerated() 'each'
		if value == wanted 'hit'
			return iter as Integer
		end 'hit'
	end 'each'
	throw SearchError.absent
end 'positionOf'

function holds(values IntArray, wanted Integer) returns bool
	_ = try positionOf(values, wanted: wanted) otherwise return false
	return true
end 'holds'

function main() returns ExitCode
	var swap = SwapIter.create()
	try swap.advance() otherwise ignore
	print("{swap.current()}\n")
	var values = IntArray.create(0)
	values.push(4)
	return 0 if holds(values, wanted: 4) else 1
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.a-with-iterator-search-stays-pure-beside-an-iterator-that-moves-records-between-its-fields.maxon:46:2: result of pure function 'positionOf' must be used
```

<!-- test: error.a-search-through-a-with-iterator-loop-over-a-list-is-pure -->
<!-- skip: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone -->
<!-- positions: moved -->
A pure search through `withIterator()` over a `List`, discarded, is refused.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntList = List with Integer

enum SearchError implements Error
	absent
end 'SearchError'

function firstAbove(values IntList, floor Integer) returns Integer throws SearchError
	for (iter, value) in values.enumerated() 'each'
		if value > floor 'hit'
			// TODO: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone
			return iter.current()
		end 'hit'
	end 'each'
	throw SearchError.absent
end 'firstAbove'

function hasAbove(values IntList, floor Integer) returns bool
	_ = try firstAbove(values, floor: floor) otherwise return false
	return true
end 'hasAbove'

function main() returns ExitCode
	var values = IntList.create()
	values.append(4)
	values.append(5)
	return 0 if hasAbove(values, floor: 3) else 1
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.a-search-through-a-with-iterator-loop-over-a-list-is-pure.maxon:20:2: result of pure function 'firstAbove' must be used
```

<!-- test: error.a-search-through-a-for-loop-over-a-list-is-pure -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
The same search through a plain `for ... in` loop.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntList = List with Integer

enum SearchError implements Error
	absent
end 'SearchError'

function firstAbove(values IntList, floor Integer) returns Integer throws SearchError
	for value in values 'each'
		if value > floor 'hit'
			return value
		end 'hit'
	end 'each'
	throw SearchError.absent
end 'firstAbove'

function hasAbove(values IntList, floor Integer) returns bool
	_ = try firstAbove(values, floor: floor) otherwise return false
	return true
end 'hasAbove'

function main() returns ExitCode
	var values = IntList.create()
	values.append(4)
	values.append(5)
	return 0 if hasAbove(values, floor: 3) else 1
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.a-search-through-a-for-loop-over-a-list-is-pure.maxon:20:2: result of pure function 'firstAbove' must be used
```

<!-- test: a-with-iterator-loop-over-a-list-whose-body-prints-keeps-its-result-droppable -->
<!-- skip: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone -->
A loop body that prints is an effect of the function, whatever the iterator does.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntList = List with Integer

function show(values IntList) returns Integer
	var shown = 0 as Integer
	for (iter, value) in values.enumerated() 'each'
		// TODO: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone
		print("{iter.current()}={value}\n")
		shown = shown + 1
	end 'each'
	return shown
end 'show'

function main() returns ExitCode
	let values = IntList.create()
	values.append(4)
	_ = show(values)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4=4
```

<!-- test: a-with-iterator-loop-over-a-list-whose-body-writes-an-argument-keeps-its-result-droppable -->
<!-- skip: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone -->
A loop body that pushes into an array it was handed is an effect, whatever the container.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntList = List with Integer

typealias IntArray = Array with Integer

function copyInto(values IntList, target IntArray) returns Integer
	var copied = 0 as Integer
	for (iter, value) in values.enumerated() 'each'
		// TODO: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone
		target.push(value + iter.current())
		copied = copied + 1
	end 'each'
	return copied
end 'copyInto'

function main() returns ExitCode
	let values = IntList.create()
	values.append(4)
	values.append(5)
	let target = IntArray.create(0)
	_ = copyInto(values, target: target)
	if target.count() != 2 'wrong'
		return 1
	end 'wrong'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.a-search-through-a-with-iterator-loop-over-a-fixed-array-is-pure -->
<!-- skip: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone -->
<!-- positions: moved -->
A pure search through `withIterator()` over a `FixedArray`, discarded, is refused.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntVector = FixedArray with 3 Integer

enum SearchError implements Error
	absent
end 'SearchError'

function firstAbove(values IntVector, floor Integer) returns Integer throws SearchError
	for (iter, value) in values.enumerated() 'each'
		if value > floor 'hit'
			// TODO: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone
			return iter.current()
		end 'hit'
	end 'each'
	throw SearchError.absent
end 'firstAbove'

function hasAbove(values IntVector, floor Integer) returns bool
	_ = try firstAbove(values, floor: floor) otherwise return false
	return true
end 'hasAbove'

function main() returns ExitCode
	var values = IntVector.create()
	values.set(0, value: 4)
	values.set(1, value: 5)
	values.set(2, value: 6)
	return 0 if hasAbove(values, floor: 3) else 1
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.a-search-through-a-with-iterator-loop-over-a-fixed-array-is-pure.maxon:20:2: result of pure function 'firstAbove' must be used
```

<!-- test: error.a-search-through-a-for-loop-over-a-fixed-array-is-pure -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
The same search through a plain `for ... in` loop.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntVector = FixedArray with 3 Integer

enum SearchError implements Error
	absent
end 'SearchError'

function firstAbove(values IntVector, floor Integer) returns Integer throws SearchError
	for value in values 'each'
		if value > floor 'hit'
			return value
		end 'hit'
	end 'each'
	throw SearchError.absent
end 'firstAbove'

function hasAbove(values IntVector, floor Integer) returns bool
	_ = try firstAbove(values, floor: floor) otherwise return false
	return true
end 'hasAbove'

function main() returns ExitCode
	var values = IntVector.create()
	values.set(0, value: 4)
	values.set(1, value: 5)
	values.set(2, value: 6)
	return 0 if hasAbove(values, floor: 3) else 1
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.a-search-through-a-for-loop-over-a-fixed-array-is-pure.maxon:20:2: result of pure function 'firstAbove' must be used
```

<!-- test: a-with-iterator-loop-over-a-fixed-array-whose-body-prints-keeps-its-result-droppable -->
<!-- skip: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone -->
A loop body that prints is an effect of the function, whatever the iterator does.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntVector = FixedArray with 3 Integer

function show(values IntVector) returns Integer
	var shown = 0 as Integer
	for (iter, value) in values.enumerated() 'each'
		// TODO: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone
		print("{iter.current()}={value}\n")
		shown = shown + 1
	end 'each'
	return shown
end 'show'

function main() returns ExitCode
	let values = IntVector.create()
	values.set(0, value: 4)
	values.set(1, value: 5)
	values.set(2, value: 6)
	_ = show(values)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4=4
5=5
6=6
```

<!-- test: a-with-iterator-loop-over-a-fixed-array-whose-body-writes-an-argument-keeps-its-result-droppable -->
<!-- skip: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone -->
A loop body that pushes into an array it was handed is an effect, whatever the container.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntVector = FixedArray with 3 Integer

typealias IntArray = Array with Integer

function copyInto(values IntVector, target IntArray) returns Integer
	var copied = 0 as Integer
	for (iter, value) in values.enumerated() 'each'
		// TODO: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone
		target.push(value + iter.current())
		copied = copied + 1
	end 'each'
	return copied
end 'copyInto'

function main() returns ExitCode
	let values = IntVector.create()
	values.set(0, value: 4)
	values.set(1, value: 5)
	values.set(2, value: 6)
	let target = IntArray.create(0)
	_ = copyInto(values, target: target)
	if target.count() != 3 'wrong'
		return 1
	end 'wrong'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.a-search-through-a-with-iterator-loop-over-a-set-is-pure -->
<!-- skip: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone -->
<!-- positions: moved -->
A pure search through `withIterator()` over a `Set`, discarded, is refused.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntSet = Set with Integer

enum SearchError implements Error
	absent
end 'SearchError'

function firstAbove(values IntSet, floor Integer) returns Integer throws SearchError
	for (iter, value) in values.enumerated() 'each'
		if value > floor 'hit'
			// TODO: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone
			return iter.current()
		end 'hit'
	end 'each'
	throw SearchError.absent
end 'firstAbove'

function hasAbove(values IntSet, floor Integer) returns bool
	_ = try firstAbove(values, floor: floor) otherwise return false
	return true
end 'hasAbove'

function main() returns ExitCode
	var values = IntSet.create()
	values.insert(4)
	values.insert(5)
	return 0 if hasAbove(values, floor: 3) else 1
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.a-search-through-a-with-iterator-loop-over-a-set-is-pure.maxon:20:2: result of pure function 'firstAbove' must be used
```

<!-- test: error.a-search-through-a-for-loop-over-a-set-is-pure -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
The same search through a plain `for ... in` loop.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntSet = Set with Integer

enum SearchError implements Error
	absent
end 'SearchError'

function firstAbove(values IntSet, floor Integer) returns Integer throws SearchError
	for value in values 'each'
		if value > floor 'hit'
			return value
		end 'hit'
	end 'each'
	throw SearchError.absent
end 'firstAbove'

function hasAbove(values IntSet, floor Integer) returns bool
	_ = try firstAbove(values, floor: floor) otherwise return false
	return true
end 'hasAbove'

function main() returns ExitCode
	var values = IntSet.create()
	values.insert(4)
	values.insert(5)
	return 0 if hasAbove(values, floor: 3) else 1
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.a-search-through-a-for-loop-over-a-set-is-pure.maxon:20:2: result of pure function 'firstAbove' must be used
```

<!-- test: a-with-iterator-loop-over-a-set-whose-body-prints-keeps-its-result-droppable -->
<!-- skip: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone -->
A loop body that prints is an effect of the function, whatever the iterator does.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntSet = Set with Integer

function show(values IntSet) returns Integer
	var shown = 0 as Integer
	for (iter, value) in values.enumerated() 'each'
		// TODO: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone
		print("{iter.current()}={value}\n")
		shown = shown + 1
	end 'each'
	return shown
end 'show'

function main() returns ExitCode
	let values = IntSet.create()
	values.insert(4)
	_ = show(values)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4=4
```

<!-- test: a-with-iterator-loop-over-a-set-whose-body-writes-an-argument-keeps-its-result-droppable -->
<!-- skip: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone -->
A loop body that pushes into an array it was handed is an effect, whatever the container.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntSet = Set with Integer

typealias IntArray = Array with Integer

function copyInto(values IntSet, target IntArray) returns Integer
	var copied = 0 as Integer
	for (iter, value) in values.enumerated() 'each'
		// TODO: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone
		target.push(value + iter.current())
		copied = copied + 1
	end 'each'
	return copied
end 'copyInto'

function main() returns ExitCode
	let values = IntSet.create()
	values.insert(4)
	values.insert(5)
	let target = IntArray.create(0)
	_ = copyInto(values, target: target)
	if target.count() != 2 'wrong'
		return 1
	end 'wrong'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.a-search-through-a-with-iterator-loop-over-a-map-is-pure -->
<!-- skip: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone -->
<!-- positions: moved -->
A pure search through the entries `withIterator()` yields over a `Map`, discarded, is refused.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntMap = Map with (Integer, Integer)

enum SearchError implements Error
	absent
end 'SearchError'

function keyOf(table IntMap, wanted Integer) returns Integer throws SearchError
	for (iter, entry) in table.enumerated() 'each'
		let (key, value) = entry
		if value == wanted 'hit'
			// TODO: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone
			return key + iter.current().0
		end 'hit'
	end 'each'
	throw SearchError.absent
end 'keyOf'

function holds(table IntMap, wanted Integer) returns bool
	_ = try keyOf(table, wanted: wanted) otherwise return false
	return true
end 'holds'

function main() returns ExitCode
	var table = IntMap.create()
	table.upsert(1, value: 4)
	table.upsert(2, value: 5)
	return 0 if holds(table, wanted: 4) else 1
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.a-search-through-a-with-iterator-loop-over-a-map-is-pure.maxon:22:2: result of pure function 'keyOf' must be used
```

<!-- test: error.a-search-through-a-for-loop-over-a-map-is-pure -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
The same search through a plain `for (key, value) in` loop.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntMap = Map with (Integer, Integer)

enum SearchError implements Error
	absent
end 'SearchError'

function keyOf(table IntMap, wanted Integer) returns Integer throws SearchError
	for (key, value) in table 'each'
		if value == wanted 'hit'
			return key
		end 'hit'
	end 'each'
	throw SearchError.absent
end 'keyOf'

function holds(table IntMap, wanted Integer) returns bool
	_ = try keyOf(table, wanted: wanted) otherwise return false
	return true
end 'holds'

function main() returns ExitCode
	var table = IntMap.create()
	table.upsert(1, value: 4)
	table.upsert(2, value: 5)
	return 0 if holds(table, wanted: 4) else 1
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.a-search-through-a-for-loop-over-a-map-is-pure.maxon:20:2: result of pure function 'keyOf' must be used
```

<!-- test: a-with-iterator-loop-over-a-map-whose-body-prints-keeps-its-result-droppable -->
<!-- skip: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone -->
A loop body that prints is an effect of the function, whatever the iterator does.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntMap = Map with (Integer, Integer)

function show(table IntMap) returns Integer
	var shown = 0 as Integer
	for (iter, entry) in table.enumerated() 'each'
		let (key, value) = entry
		// TODO: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone
		print("{key}={value}/{iter.current().0}\n")
		shown = shown + 1
	end 'each'
	return shown
end 'show'

function main() returns ExitCode
	let table = IntMap.create()
	table.upsert(1, value: 4)
	_ = show(table)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1=4/1
```

<!-- test: a-with-iterator-loop-over-a-map-whose-body-writes-an-argument-keeps-its-result-droppable -->
<!-- skip: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone -->
A loop body that inserts into a map it was handed is an effect, whatever the container.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntMap = Map with (Integer, Integer)

function copyInto(table IntMap, target IntMap) returns Integer
	var copied = 0 as Integer
	for (iter, entry) in table.enumerated() 'each'
		let (key, value) = entry
		// TODO: a use of withIterator()'s iterator other than its index() is not supported in minimaxon: enumerated() binds the index alone
		target.upsert(key, value: value + iter.current().0)
		copied = copied + 1
	end 'each'
	return copied
end 'copyInto'

function main() returns ExitCode
	let table = IntMap.create()
	table.upsert(1, value: 4)
	table.upsert(2, value: 5)
	let target = IntMap.create()
	_ = copyInto(table, target: target)
	if target.count() != 2 'wrong'
		return 1
	end 'wrong'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.a-record-holding-a-cursor-over-an-argument-takes-a-write-to-the-cursor-for-free -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
A write to a cursor the function made is its own, even when the cursor reads an argument.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Cursor
	var data as IntArray
	var position as Integer

	static function over(data IntArray) returns Cursor
		return Cursor{data: data, position: 0}
	end 'over'

	function step()
		self.position = self.position + 1
	end 'step'
end 'Cursor'

type Walker
	var cursor as Cursor

	static function over(data IntArray) returns Walker
		return Walker{cursor: Cursor.over(data)}
	end 'over'

	function step()
		self.cursor.step()
	end 'step'
end 'Walker'

function walked(data IntArray) returns Integer
	var walker = Walker.over(data)
	walker.step()
	return 1
end 'walked'

function main() returns ExitCode
	var values = IntArray.create(0)
	values.push(4)
	_ = walked(values)
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.a-record-holding-a-cursor-over-an-argument-takes-a-write-to-the-cursor-for-free.maxon:39:2: result of pure function 'walked' must be used
```

<!-- test: a-record-holding-a-cursor-over-an-argument-keeps-a-write-through-the-cursor-visible -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
A write through the cursor to the argument it reads is an effect.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Cursor
	var data as IntArray

	static function over(data IntArray) returns Cursor
		return Cursor{data: data}
	end 'over'

	function wipe()
		self.data.clear()
	end 'wipe'
end 'Cursor'

type Walker
	var cursor as Cursor

	static function over(data IntArray) returns Walker
		return Walker{cursor: Cursor.over(data)}
	end 'over'

	function wipe()
		self.cursor.wipe()
	end 'wipe'
end 'Walker'

function wiped(data IntArray) returns Integer
	let walker = Walker.over(data)
	walker.wipe()
	return 1
end 'wiped'

function main() returns ExitCode
	let values = IntArray.create(0)
	values.push(4)
	_ = wiped(values)
	if values.count() != 0 'wrong'
		return 1
	end 'wrong'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-record-another-call-handed-a-foreign-record-keeps-a-write-through-it-visible -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
A record stored below a record the function made is foreign afterwards, wherever it was reached from.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var number as Integer

	static function create(number Integer) returns Box
		return Box{number: number}
	end 'create'
end 'Box'

type Child
	export var box as Box

	static function create() returns Child
		return Child{box: Box.create(0)}
	end 'create'

	function bump()
		self.box.number = self.box.number + 1
	end 'bump'
end 'Child'

type Parent
	var child as Child

	static function over(child Child) returns Parent
		return Parent{child: child}
	end 'over'

	function adopt(box Box)
		self.child.box = box
	end 'adopt'
end 'Parent'

function bumped(target Box) returns Integer
	let child = Child.create()
	let parent = Parent.over(child)
	parent.adopt(target)
	child.bump()
	return 1
end 'bumped'

function main() returns ExitCode
	let target = Box.create(5)
	_ = bumped(target)
	if target.number != 6 'wrong'
		return 1
	end 'wrong'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.a-record-no-call-handed-a-foreign-record-takes-a-write-through-it-for-free -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
The same program with the argument only read: what is stored below the record is made by the function.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var number as Integer

	static function create(number Integer) returns Box
		return Box{number: number}
	end 'create'
end 'Box'

type Child
	export var box as Box

	static function create(number Integer) returns Child
		return Child{box: Box.create(number)}
	end 'create'

	function bump()
		self.box.number = self.box.number + 1
	end 'bump'
end 'Child'

function bumped(target Box) returns Integer
	var child = Child.create(target.number)
	child.bump()
	return 1
end 'bumped'

function main() returns ExitCode
	let target = Box.create(5)
	_ = bumped(target)
	if target.number != 5 'wrong'
		return 1
	end 'wrong'
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.a-record-no-call-handed-a-foreign-record-takes-a-write-through-it-for-free.maxon:32:2: result of pure function 'bumped' must be used
```

<!-- test: a-write-two-levels-below-a-record-made-here-keeps-its-result-droppable -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
A record the function made holds an argument two levels down; a write that reaches it is an effect.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Child
	export var data as IntArray

	static function over(data IntArray) returns Child
		return Child{data: data}
	end 'over'
end 'Child'

type Parent
	var child as Child

	static function over(data IntArray) returns Parent
		return Parent{child: Child.over(data)}
	end 'over'

	function grow()
		self.child.data.push(1)
	end 'grow'
end 'Parent'

function grown(target IntArray) returns Integer
	let parent = Parent.over(target)
	parent.grow()
	return 1
end 'grown'

function main() returns ExitCode
	let values = IntArray.create(0)
	_ = grown(values)
	return 0 if values.count() == 1 else 1
end 'main'
```
```exitcode
0
```

<!-- test: a-call-two-levels-below-a-record-made-here-keeps-its-result-droppable -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
The same, reached through a call on the argument held two levels down.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Child
	export var data as IntArray

	static function over(data IntArray) returns Child
		return Child{data: data}
	end 'over'
end 'Child'

type Parent
	var child as Child

	static function over(data IntArray) returns Parent
		return Parent{child: Child.over(data)}
	end 'over'

	function shorten()
		self.child.data.truncate(1)
	end 'shorten'
end 'Parent'

function shortened(target IntArray) returns Integer
	let parent = Parent.over(target)
	parent.shorten()
	return 1
end 'shortened'

function main() returns ExitCode
	let values = IntArray.create(0)
	values.push(2)
	values.push(1)
	_ = shortened(values)
	return 0 if values.count() == 1 else 1
end 'main'
```
```exitcode
0
```

<!-- test: a-closure-calling-a-method-that-writes-two-levels-down-keeps-its-result-droppable -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
The same, reached from a closure that captured the record.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias Action = function() returns Integer mutates captures

type Child
	export var data as IntArray

	static function over(data IntArray) returns Child
		return Child{data: data}
	end 'over'
end 'Child'

type Parent
	var child as Child

	static function over(data IntArray) returns Parent
		return Parent{child: Child.over(data)}
	end 'over'

	function growCount() returns Integer
		self.child.data.push(1)
		return 1
	end 'growCount'
end 'Parent'

function run(action Action) returns Integer
	return action()
end 'run'

function grown(target IntArray) returns Integer
	let parent = Parent.over(target)
	return run(function() gives parent.growCount())
end 'grown'

function main() returns ExitCode
	let values = IntArray.create(0)
	_ = grown(values)
	return 0 if values.count() == 1 else 1
end 'main'
```
```exitcode
0
```

<!-- test: a-write-through-records-holding-records-keeps-its-result-droppable -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
The same shape over records instead of arrays.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var number as Integer

	static function create(number Integer) returns Box
		return Box{number: number}
	end 'create'
end 'Box'

type Child
	export var box as Box

	static function over(box Box) returns Child
		return Child{box: box}
	end 'over'
end 'Child'

type Parent
	var child as Child

	static function over(child Child) returns Parent
		return Parent{child: child}
	end 'over'

	function bump()
		self.child.box.number = self.child.box.number + 1
	end 'bump'
end 'Parent'

function bumped(target Box) returns Integer
	let parent = Parent.over(Child.over(target))
	parent.bump()
	return 1
end 'bumped'

function main() returns ExitCode
	let target = Box.create(5)
	_ = bumped(target)
	return 0 if target.number == 6 else 1
end 'main'
```
```exitcode
0
```

<!-- test: an-argument-adopted-through-a-chain-of-calls-keeps-its-result-droppable -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
A record that adopts an argument several calls down is no longer made of what the function made, whatever else the chain does.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Holder
	var items as IntArray

	static function make() returns Holder
		return Holder{items: IntArray.create(0)}
	end 'make'

	function adopt(fresh IntArray)
		self.items = fresh
	end 'adopt'

	function grow()
		self.items.push(1)
	end 'grow'
end 'Holder'

type Wrapper
	var items as IntArray

	static function make() returns Wrapper
		return Wrapper{items: IntArray.create(0)}
	end 'make'

	function touchChild()
		self.items.push(1)
	end 'touchChild'
end 'Wrapper'

function relay(target Holder, items IntArray)
	target.adopt(items)
end 'relay'

function hand(target Holder, items IntArray)
	let scratch = Wrapper.make()
	scratch.touchChild()
	relay(target, items: items)
end 'hand'

function grown(items IntArray) returns Integer
	let holder = Holder.make()
	hand(holder, items: items)
	holder.grow()
	return 1
end 'grown'

function main() returns ExitCode
	let values = IntArray.create(0)
	_ = grown(values)
	return 0 if values.count() == 1 else 1
end 'main'
```
```exitcode
0
```

<!-- test: a-record-adopting-an-argument-through-a-chain-keeps-a-later-write-visible -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
The same shape over records instead of arrays.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var number as Integer

	static function create(number Integer) returns Box
		return Box{number: number}
	end 'create'
end 'Box'

type Holder
	var box as Box

	static function make() returns Holder
		return Holder{box: Box.create(0)}
	end 'make'

	function adopt(fresh Box)
		self.box = fresh
	end 'adopt'

	function bumpBox()
		self.box.number = self.box.number + 1
	end 'bumpBox'
end 'Holder'

type Wrapper
	var box as Box

	static function make() returns Wrapper
		return Wrapper{box: Box.create(0)}
	end 'make'

	function touchChild()
		self.box.number = 1
	end 'touchChild'
end 'Wrapper'

function relay(target Holder, box Box)
	target.adopt(box)
end 'relay'

function hand(target Holder, box Box)
	let scratch = Wrapper.make()
	scratch.touchChild()
	relay(target, box: box)
end 'hand'

function bumped(box Box) returns Integer
	let holder = Holder.make()
	hand(holder, box: box)
	holder.bumpBox()
	return 1
end 'bumped'

function main() returns ExitCode
	let box = Box.create(5)
	_ = bumped(box)
	return 0 if box.number == 6 else 1
end 'main'
```
```exitcode
0
```

<!-- test: an-adoption-through-a-function-parameter-keeps-a-later-write-visible -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
A record handed an argument by a function the caller passed in holds that argument afterwards, so a later write reaches it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias Adopt = function(mutates Holder, mutates IntArray)

type Holder
	var items as IntArray

	static function create() returns Holder
		return Holder{items: IntArray.create(0)}
	end 'create'

	function adopt(fresh IntArray)
		self.items = fresh
	end 'adopt'

	function grow()
		self.items.push(1)
	end 'grow'
end 'Holder'

function adoptInto(mutates holder Holder, mutates items IntArray)
	holder.adopt(items)
end 'adoptInto'

function apply(holder Holder, items IntArray, action Adopt)
	action(holder, items)
end 'apply'

function made(items IntArray, action Adopt) returns Holder
	let holder = Holder.create()
	apply(holder, items: items, action: action)
	return holder
end 'made'

function grown(target IntArray) returns Integer
	let holder = made(target, action: adoptInto)
	holder.grow()
	return 1
end 'grown'

function main() returns ExitCode
	let values = IntArray.create(0)
	_ = grown(values)
	return 0 if values.count() == 1 else 1
end 'main'
```
```exitcode
0
```

<!-- test: an-adoption-through-a-function-parameter-keeps-a-later-write-visible-over-records -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
The same shape over records instead of arrays.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Adopt = function(mutates Holder, mutates Box)

type Box
	export var number as Integer

	static function create(number Integer) returns Box
		return Box{number: number}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function create() returns Holder
		return Holder{box: Box.create(0)}
	end 'create'

	function bump()
		self.box.number = self.box.number + 1
	end 'bump'
end 'Holder'

function adoptInto(mutates holder Holder, mutates box Box)
	holder.box = box
end 'adoptInto'

function apply(holder Holder, box Box, action Adopt)
	action(holder, box)
end 'apply'

function made(box Box, action Adopt) returns Holder
	let holder = Holder.create()
	apply(holder, box: box, action: action)
	return holder
end 'made'

function bumped(target Box) returns Integer
	let holder = made(target, action: adoptInto)
	holder.bump()
	return 1
end 'bumped'

function main() returns ExitCode
	let target = Box.create(5)
	_ = bumped(target)
	return 0 if target.number == 6 else 1
end 'main'
```
```exitcode
0
```

<!-- test: an-adoption-in-a-generic-method-that-stops-at-a-drop-keeps-a-later-write-visible -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
A generic method whose body, read without its type arguments, stops at the drop of a local it may not own still stores its argument.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Shelf uses T
	typealias TArray = Array with T
	var items as IntArray
	var flagged as bool

	static function create() returns Self
		return Self{items: IntArray.create(0), flagged: false}
	end 'create'

	function adopt(fresh IntArray, scratchy bool)
		if scratchy 'scratch'
			let scratch = TArray.create(0)
			if scratch.isEmpty() 'empty'
				self.flagged = true
			end 'empty'
		end 'scratch'
		self.items = fresh
	end 'adopt'

	static function filled(fresh IntArray) returns Self
		let made = Self.create()
		made.adopt(fresh, scratchy: false)
		return made
	end 'filled'

	function grow()
		self.items.push(1)
	end 'grow'
end 'Shelf'

typealias IntShelf = Shelf with Integer

function grown(target IntArray) returns Integer
	let shelf = IntShelf.filled(target)
	shelf.grow()
	return 1
end 'grown'

function main() returns ExitCode
	let values = IntArray.create(0)
	_ = grown(values)
	return 0 if values.count() == 1 else 1
end 'main'
```
```exitcode
0
```

<!-- test: moving-a-node-out-of-an-argument-chain-keeps-its-result-droppable -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
Reinserting a node moves it out of the chain it was in, which is the argument's chain, not the receiver's.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntChain = __ManagedList with Integer

function steal(source IntChain) returns Integer
	let mine = IntChain.create()
	let node = try source.head() otherwise 'empty'
		return 0
	end 'empty'
	mine.reinsertFirst(node)
	return mine.count() as Integer
end 'steal'

function main() returns ExitCode
	let chain = IntChain.create()
	_ = chain.insertLast(5)
	_ = steal(chain)
	return 0 if chain.count() == 0 else 1
end 'main'
```
```exitcode
0
```

<!-- test: moving-a-node-out-of-a-global-chain-keeps-its-result-droppable -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
The same move out of a module-level chain.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntChain = __ManagedList with Integer

function takeFromShelf(mutates shelf IntChain) returns Integer
	let mine = IntChain.create()
	let node = try shelf.head() otherwise 'empty'
		return 0
	end 'empty'
	mine.reinsertLast(node)
	return mine.count() as Integer
end 'takeFromShelf'

function main() returns ExitCode
	var shelf = IntChain.create()
	_ = shelf.insertLast(5)
	_ = takeFromShelf(shelf)
	return 0 if shelf.count() == 0 else 1
end 'main'
```
```exitcode
0
```

<!-- test: a-loop-that-reaches-a-global-through-a-co-owned-copy-keeps-its-result-droppable -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
A record the first trip made and a later trip swapped for a global is not made by the function, however many names it passes through.
```maxon
typealias Small = int(0 to 100)

type Box
	export var n as Small

	static function create(n Small) returns Box
		return Box{n: n}
	end 'create'
end 'Box'

function scribble(mutates shared Box) returns Small
	var held = Box.create(0)
	var other = Box.create(0)
	var i = 0 as Small
	while i < 3 'loop'
		let fresh = Box.create(0)
		let b = held
		let pick = fresh if i < 2 else b
		other = pick
		other.n = 7
		held = shared
		i = i + 1
	end 'loop'
	return other.n
end 'scribble'

function main() returns ExitCode
	let shared = Box.create(0)
	_ = scribble(shared)
	return 0 if shared.n == 7 else 1
end 'main'
```
```exitcode
0
```

<!-- test: error.a-static-returning-another-instance-of-its-type-is-judged-on-its-own-body -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
A static of a generic type that returns a different instance than the one it was called on is read without the called instance.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntTally = Tally with Integer

type Tally uses T
	export var weight as Integer

	static function of(seed T) returns IntTally
		return IntTally.build(1)
	end 'of'

	static function build(weight Integer) returns Self
		return Self{weight: weight}
	end 'build'
end 'Tally'

typealias WordTally = Tally with String

function weigh(seed String) returns Integer
	let tally = WordTally.of(seed)
	return tally.weight
end 'weigh'

function main() returns ExitCode
	_ = weigh("word")
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.a-static-returning-another-instance-of-its-type-is-judged-on-its-own-body.maxon:26:2: result of pure function 'weigh' must be used
```

<!-- test: moving-a-node-out-of-a-field-chain-keeps-its-result-droppable -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
The same move out of a chain a record holds, where the method that moves it is the only thing that touches the chain.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntChain = __ManagedList with Integer

type Shelf
	var chain as IntChain

	static function create() returns Shelf
		return Shelf{chain: IntChain.create()}
	end 'create'

	function stock()
		_ = self.chain.insertLast(5)
	end 'stock'

	function left() returns Integer
		return self.chain.count() as Integer
	end 'left'

	function steal() returns Integer
		let mine = IntChain.create()
		let node = try self.chain.head() otherwise 'empty'
			return 0
		end 'empty'
		mine.reinsertFirst(node)
		return mine.count() as Integer
	end 'steal'
end 'Shelf'

function main() returns ExitCode
	let shelf = Shelf.create()
	shelf.stock()
	_ = shelf.steal()
	return 0 if shelf.left() == 0 else 1
end 'main'
```
```exitcode
0
```

<!-- test: an-allocation-counter-read-keeps-its-result-droppable -->
A counter read is a read of a figure that moves, like a clock read, so its function is not pure.
```maxon
typealias Tally = int(0 to u64.max)

function allocated() returns Tally
	return HeapStats.process().allocations as Tally
end 'allocated'

function main() returns ExitCode
	let before = allocated()
	var kept = ByteArray.create(0)
	kept.push(1)
	_ = allocated()
	return 0 if allocated() > before else 1
end 'main'
```
```exitcode
0
```

<!-- test: error.a-record-holding-only-what-the-function-made-takes-a-deep-write-for-free -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
A record that holds nothing the function was handed may be written through its fields; one that holds an argument may not.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Cursor
	var data as IntArray

	static function over(data IntArray) returns Cursor
		return Cursor{data: data}
	end 'over'

	function drop()
		self.data.clear()
	end 'drop'
end 'Cursor'

function scratch() returns Integer
	var cursor = Cursor.over(IntArray.create(0))
	cursor.drop()
	return 1
end 'scratch'

function main() returns ExitCode
	_ = scratch()
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.a-record-holding-only-what-the-function-made-takes-a-deep-write-for-free.maxon:24:2: result of pure function 'scratch' must be used
```

<!-- test: a-record-holding-an-argument-keeps-a-deep-write-visible -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Cursor
	var data as IntArray

	static function over(data IntArray) returns Cursor
		return Cursor{data: data}
	end 'over'

	function drop()
		self.data.clear()
	end 'drop'
end 'Cursor'

function wipe(values IntArray) returns Integer
	let cursor = Cursor.over(values)
	cursor.drop()
	return 1
end 'wipe'

function main() returns ExitCode
	let values = IntArray.create(0)
	values.push(4)
	_ = wipe(values)
	if values.count() != 0 'wrong'
		return 1
	end 'wrong'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-record-given-an-argument-after-it-was-made-keeps-a-deep-write-visible -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Cursor
	var data as IntArray

	static function over(data IntArray) returns Cursor
		return Cursor{data: data}
	end 'over'

	function adopt(extra IntArray)
		self.data = extra
	end 'adopt'

	function drop()
		self.data.clear()
	end 'drop'
end 'Cursor'

function reset(extra IntArray) returns Integer
	let cursor = Cursor.over(IntArray.create(0))
	cursor.adopt(extra)
	cursor.drop()
	return 1
end 'reset'

function main() returns ExitCode
	let values = IntArray.create(0)
	values.push(4)
	_ = reset(values)
	if values.count() != 0 'wrong'
		return 1
	end 'wrong'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-function-whose-record-drops-a-promise-it-made-keeps-its-result-droppable -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
Dropping a record that holds a promise cancels the green thread, which is more than bookkeeping: the worker below never
runs, so the flag stays 0.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias FlagCell = SharedValue with Integer

type Holder
	var promise as IntPromise

	static function wrap(promise IntPromise) returns Holder
		return Holder{promise: promise}
	end 'wrap'
end 'Holder'

function worker(flag FlagCell) returns Integer
	Scheduler.yield()
	flag.publish(1 as Integer)
	return 1
end 'worker'

function keep(flag FlagCell) returns Integer
	let promise = async worker(flag.clone())
	let holder = Holder.wrap(promise)
	return 1
end 'keep'

function main() returns ExitCode
	let flag = FlagCell.create(0 as Integer)
	_ = keep(flag.clone())
	return flag.current() as ExitCode
end 'main'
```
```exitcode
0
```

<!-- test: a-function-whose-array-drops-a-promise-it-made-keeps-its-result-droppable -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
An array a function fills with a promise it made drops that promise, and the thread with it, when the function ends.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias PromiseArray = Array with IntPromise

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias FlagCell = SharedValue with Integer

function worker(flag FlagCell) returns Integer
	Scheduler.yield()
	flag.publish(1 as Integer)
	return 1
end 'worker'

function park(flag FlagCell) returns Integer
	let parked = PromiseArray.create(0)
	parked.push(async worker(flag.clone()))
	return 1
end 'park'

function main() returns ExitCode
	let flag = FlagCell.create(0 as Integer)
	_ = park(flag.clone())
	return flag.current() as ExitCode
end 'main'
```
```exitcode
0
```

<!-- test: a-function-that-always-panics-is-not-pure-so-its-result-is-droppable -->
A function every path of which panics has an effect, so its result is not must-use: `_ =` discards it.
```maxon
typealias Integer = int(i64.min to i64.max)

let armed = false

function refuse() returns Integer
	panic("refused")
end 'refuse'

function main() returns ExitCode
	if armed 'fire'
		_ = refuse()
	end 'fire'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.a-function-that-always-panics-dropped-from-a-statement -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
The same call as a bare statement is E3065, with the `_ =` cure.
```maxon
typealias Integer = int(i64.min to i64.max)

let armed = false

function refuse() returns Integer
	panic("refused")
end 'refuse'

function main() returns ExitCode
	if armed 'fire'
		refuse()
	end 'fire'
	return 0
end 'main'
```
```maxoncstderr
error E3065: <fragment>:12:3: result of 'refuse' is not used (use '_ = expr' to discard)
```

<!-- test: a-wrapper-around-a-function-that-always-panics-is-not-pure-so-its-result-is-droppable -->
The effect carries through callers: `relay` calls `guarded`, which calls `refuse`, and every one of them
reaches a call that never comes back, so none is pure and `_ =` discards the result.
```maxon
typealias Integer = int(i64.min to i64.max)

let armed = false

function refuse() returns Integer
	panic("refused")
end 'refuse'

function guarded() returns Integer
	return refuse()
end 'guarded'

function relay() returns Integer
	return guarded()
end 'relay'

function main() returns ExitCode
	if armed 'fire'
		_ = relay()
	end 'fire'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.a-wrapper-around-a-function-that-always-panics-dropped-from-a-statement -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
The wrapper's bare call is E3065 like the panicking function's own, with the `_ =` cure.
```maxon
typealias Integer = int(i64.min to i64.max)

let armed = false

function refuse() returns Integer
	panic("refused")
end 'refuse'

function guarded() returns Integer
	return refuse()
end 'guarded'

function relay() returns Integer
	return guarded()
end 'relay'

function main() returns ExitCode
	if armed 'fire'
		relay()
	end 'fire'
	return 0
end 'main'
```
```maxoncstderr
error E3065: <fragment>:20:3: result of 'relay' is not used (use '_ = expr' to discard)
```

<!-- test: error.a-function-that-advances-its-own-local-through-a-by-reference-argument-is-pure -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
`firstWordEnd` hands its own local `var at` to a `mutable` parameter and writes nothing it was given, so it is pure and dropping its result is E3064.
```maxon
typealias BytePosition = int(0 to 1000)

function skipSpaces(bytes ByteArray, mutates position BytePosition)
	while position < bytes.count() as BytePosition 'scan'
		let byte = try bytes.get(position as ElementIndex) otherwise return
		if byte != 32 'notASpace'
			return
		end 'notASpace'
		position = position + 1
	end 'scan'
end 'skipSpaces'

function firstWordEnd(bytes ByteArray) returns BytePosition
	var at = 0 as BytePosition
	skipSpaces(bytes, position: at)
	return at
end 'firstWordEnd'

function main() returns ExitCode
	var text = ByteArray.create(0)
	text.push(32)
	firstWordEnd(text)
	return 0
end 'main'
```
```maxoncstderr
error E3064: <fragment>:25:2: result of pure function 'firstWordEnd' must be used
```

<!-- test: error.a-static-of-a-generic-type-that-moves-a-local-cursor-is-pure -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
<!-- tier: stdlib -->
`Probe.move` is a static of a generic type that seeks the cursor it is handed, and `head` hands it a cursor it created itself, so `head` is pure and dropping its result is E3064.
```maxon
typealias Count = int(0 to 1000)

typealias Counts = Array with Count

type Probe uses Element
	typealias Cursor = __ManagedMemoryCursor with Element

	static function move(cursor Cursor, to ElementIndex)
		try cursor.seek(to) otherwise panic("seek")
	end 'move'
end 'Probe'

typealias CountProbe = Probe with Count

function head(counts Counts) returns Count
	var cursor = try counts.managed.createCursor() otherwise panic("empty")
	CountProbe.move(cursor, to: 0)
	return cursor.current()
end 'head'

function main() returns ExitCode
	var counts = Counts.create(0)
	counts.push(3)
	head(counts)
	return 0
end 'main'
```
```maxoncstderr
error E3064: <fragment>:24:2: result of pure function 'head' must be used
```

<!-- test: error.a-generic-holder-that-moves-its-own-cursor-through-a-static-is-pure -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
<!-- tier: stdlib -->
`Walker.rewind` moves the cursor it holds through a static of a generic type, and `first` builds its own `Walker`, so `first` is pure and dropping its result is E3064.
```maxon
typealias Count = int(0 to 1000)

typealias Counts = Array with Count

type Probe uses Element
	typealias Cursor = __ManagedMemoryCursor with Element

	static function move(cursor Cursor, to ElementIndex)
		try cursor.seek(to) otherwise panic("seek")
	end 'move'
end 'Probe'

type Walker uses Element
	typealias Mover = Probe with Element
	typealias Memory = __ManagedMemory with Element
	typealias Cursor = __ManagedMemoryCursor with Element
	var cursor as Cursor

	static function over(column Memory) returns Self
		return Self{cursor: try column.createCursor() otherwise panic("empty")}
	end 'over'

	function rewind()
		Mover.move(cursor, to: 0)
	end 'rewind'

	function head() returns Element
		return cursor.current()
	end 'head'
end 'Walker'

typealias CountWalker = Walker with Count

function first(counts Counts) returns Count
	var walker = CountWalker.over(counts.managed)
	walker.rewind()
	return walker.head()
end 'first'

function main() returns ExitCode
	var counts = Counts.create(0)
	counts.push(3)
	first(counts)
	return 0
end 'main'
```
```maxoncstderr
error E3064: <fragment>:44:2: result of pure function 'first' must be used
```

<!-- test: error.a-static-of-a-generic-type-that-clears-a-local-array-is-pure -->
<!-- skip: language difference: maxon's lint rules, which its spec runner compiles with, are its lint command's, and minimaxon has no lint until after the cutover (README, Where it differs from Maxon: After the cutover: `lint`) -->
<!-- positions: moved -->
`Probe.empty` clears the array it is handed, and `head` hands it an array it built itself, so `head` is pure and dropping its result is E3064 although `Probe` is generic and `empty` does not return its own instance.
```maxon
typealias Count = int(0 to 1000)

typealias Counts = Array with Count

type Probe uses Element
	typealias Items = Array with Element

	static function empty(items Items)
		items.clear()
	end 'empty'
end 'Probe'

typealias CountProbe = Probe with Count

function head() returns Count
	var items = Counts.create(0)
	items.push(3)
	CountProbe.empty(items)
	return items.count() as Count
end 'head'

function main() returns ExitCode
	head()
	return 0
end 'main'
```
```maxoncstderr
error E3064: <fragment>:23:2: result of pure function 'head' must be used
```
