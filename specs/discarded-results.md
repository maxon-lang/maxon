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
```maxon

typealias Integer = int(i64.min to i64.max)

function double(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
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
```maxon

typealias Integer = int(i64.min to i64.max)

function double(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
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
error E3064: specs/discarded-results/fixed-array-create-discard.maxon:7:2: result of pure function 'FixedArray.create' must be used
```

<!-- test: fixed-array-static-factory-discard -->
A static that returns `Self{}` of a `FixedArray` is pure for the same reason.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Vec3 = FixedArray with 3 Int

extension FixedArray
	static function makeOf(extra Int) returns Self
		if (try (countof(Self) as Int) + extra otherwise panic("out of range")) == 0 'never'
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
```maxon

typealias Integer = int(i64.min to i64.max)

function incrementAndGet(mutates counter Integer) returns Integer
	counter = try counter + 1 otherwise panic("out of range")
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

	function bump(mutates self) returns Integer
		self.n = try self.n + 1 otherwise panic("out of range")
		return self.n
	end 'bump'
end 'Counter'

function main() returns ExitCode
	var c = Counter.create()
	c.bump()
	return try c.n as ExitCode otherwise panic("out of range")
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
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function bump(mutates self) returns Integer
		self.n = try self.n + 1 otherwise panic("out of range")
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
		ticks = try ticks + 1 otherwise panic("out of range")
		return ticks
	end 'tick'
end 'Clock'

function main() returns ExitCode
	var ticks = 0 as Integer
	Clock.tick(ticks)
	return try ticks as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3065: specs/discarded-results/impure-static-member-statement-discarded.maxon:13:8: result of 'Clock.tick' is not used (use '_ = expr' to discard)
```

<!-- test: pure-static-member-statement-discarded -->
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

<!-- test: a-call-that-drops-a-reply-has-an-effect -->
Dropping a Reply unanswered fails the sender's await, so a call that takes one and drops it does something, and its result
may be discarded.

```maxon
typealias Tally = int(0 to 1000)

typealias TallyReply = Reply with Tally

function eat(consumes waiting TallyReply) returns Tally
	return 1
end 'eat'

service Desk has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function ask() returns Tally throws ReplyStopped
		let pending = reply.later()
		_ = eat(pending)
		return
	end 'ask'
end 'Desk'

function main() returns ExitCode
	let desk = spawn Desk.create()
	let total = try await desk.ask() otherwise 7
	print("{total}\n")
	desk.stop()
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: underscore-not-prefix-suppression -->
An unused BINDING is E3219 and has nothing to do with a discarded RESULT: the name is what went unread, not a
call's answer, and a `_` prefix does not suppress it.
```maxon

function main() returns ExitCode
	let x = 42
	return 0
end 'main'
```
```maxoncstderr
error E3219: <fragment>:4:6: unused local: 'x' is bound and nothing reads it; delete it, or use it
```

<!-- test: underscore-exact-discard -->
```maxon

function main() returns ExitCode
	_ = 42
	return 0
end 'main'
```
```maxoncstderr
error E3067: <fragment>:4:2: '_ =' of a value that already exists does nothing: it neither uses the value nor ends it, and an owned value lives on until its scope ends. Delete the line for a plain value; to end an owned one, pass it to a function that consumes it, close it if it is linear, or let its scope end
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
```maxon

typealias Integer = int(i64.min to i64.max)

function printValue(x Integer)
	print("{x}")
end 'printValue'

function computeAndPrint(x Integer) returns Integer
	printValue(x)
	return try x * 2 otherwise panic("out of range")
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
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

function main() returns ExitCode
	var arr = TallyArray.create(0)
	arr.push(1)
	_ = arr.first()
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/pure-array-read-underscore-discard.maxon:9:2: result of pure function 'Array.first' must be used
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
error E3064: specs/discarded-results/map-get-underscore-discard.maxon:9:2: result of pure function 'Map.get' must be used
```

<!-- test: set-contains-underscore-discard -->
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
error E3064: specs/discarded-results/set-contains-underscore-discard.maxon:9:2: result of pure function 'Set.contains' must be used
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
error E3064: specs/discarded-results/method-call-statement-discarded.maxon:9:6: result of pure function 'Array.count' must be used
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

⭐⭐ **`_ = <rhs>` TAKES A VALUE SOMETHING MADE, SO A DISCARD OF A VALUE THAT ALREADY EXISTS IS E3067.** The field read and
`a + b` below compute a value nothing was ever going to complain about: a field read loads a word and `a + b` adds
two. The `_` claims an exemption from a rule the statement is not under, and the whole line does nothing. Both are
E3067 at the `_`. `_ = round(1.5)` is a call of a pure function, so it is E3064, the verdict a bare `round(1.5)`
gets (see `math-intrinsic-discarded` above).

<!-- test: error.underscore-discard-of-an-intrinsic -->
```maxon
function main() returns ExitCode
	_ = round(1.5)
	return 0
end 'main'
```
```maxoncstderr
error E3064: <fragment>:3:2: result of pure function 'round' must be used
```

<!-- test: error.underscore-discard-of-a-field-read -->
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
	_ = c.count
	return 0
end 'main'
```
```maxoncstderr
error E3067: <fragment>:14:2: '_ =' of a value that already exists does nothing: it neither uses the value nor ends it, and an owned value lives on until its scope ends. Delete the line for a plain value; to end an owned one, pass it to a function that consumes it, close it if it is linear, or let its scope end
```

<!-- test: error.underscore-discard-of-an-arithmetic-expression -->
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
error E3067: <fragment>:7:2: '_ =' of a value that already exists does nothing: it neither uses the value nor ends it, and an owned value lives on until its scope ends. Delete the line for a plain value; to end an owned one, pass it to a function that consumes it, close it if it is linear, or let its scope end
```

⭐⭐ **A DISCARD OF A BARE BINDING NAME IS REFUSED TOO.** `_ = seen` names a binding without using it, so it is E3067
like `_ = c.count`, and an unused binding is E3219: the fix is to read the binding, as the case below does, or to delete
it.

<!-- test: underscore-discard-of-a-bare-binding-is-the-e3012-acknowledgement -->
```maxon
typealias Tally = int(0 to u64.max)

function main() returns ExitCode
	let seen = 3 as Tally
	if seen != 3 then return 1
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
	return try n as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/try-pure-propagating-discard.maxon:17:2: result of pure function 'parseNum' must be used
```

<!-- test: try-block-pure-discard -->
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
	return try key + 1 otherwise panic("out of range")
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
		return try key + self.base otherwise panic("out of range")
	end 'lookup'
end 'Registry'

type Holder
	var registry as Registry

	static function create(registry Registry) returns Holder
		return Holder{registry: registry.clone()}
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
	return try key + 1 otherwise panic("out of range")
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
A pure lookup in a `Map` is judged by the key type it is instantiated with. Another `Map` in the same
program keyed by a type whose `hash` has an effect must not make this one look impure.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Count = int(0 to 1000)

typealias Widths = Map with (String, Count)

type Loud implements Hashable, Equatable
	export let id as Integer

	static function create(id Integer) returns Loud
		return Loud{id: id}
	end 'create'

	function hash() returns HashValue
		print("hashed\n")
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
	var loud = LoudMap.create()
	try loud.insert(Loud.create(1), value: 2) otherwise return 2
	let registry = Registry.create()
	if registry.declares("a") 'found'
		return 1
	end 'found'
	return 0
end 'main'
```
```maxoncstderr
error E3064: <fragment>:39:3: result of pure function 'Registry.widthOf' must be used
```

<!-- test: error.filepath-keyed-map-lookup-discarded-is-refused-on-every-target -->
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
error E3064: specs/discarded-results/error.filepath-keyed-map-lookup-discarded-is-refused-on-every-target.maxon:18:3: result of pure function 'Catalog.sizeOf' must be used
```

<!-- test: error.lowering-a-string-is-pure -->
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
A function that fills an array it created and returns it has no effect beyond its result.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function squares(count Integer) returns IntArray
	var out = IntArray.create(0)
	for i in 0 upto count 'each'
		out.push(try i * i otherwise panic("out of range"))
	end 'each'
	return out
end 'squares'

function main() returns ExitCode
	_ = squares(3)
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.a-builder-writing-only-its-own-array-is-pure.maxon:15:2: result of pure function 'squares' must be used
```

<!-- test: error.a-method-writing-its-receiver-is-pure-when-the-receiver-is-the-callers-own -->
A method that writes its receiver is an effect to a caller that was handed the receiver, and none to a caller that created it.
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	var total as Integer

	static function create() returns Counter
		return Counter{total: 0}
	end 'create'

	function bump(mutates self) returns Integer
		self.total = try self.total + 1 otherwise panic("out of range")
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
	fill(values, count: 3)
	return 0
end 'main'
```
```maxoncstderr
error E3065: specs/discarded-results/error.a-function-writing-an-array-it-was-handed-is-impure.maxon:15:2: result of 'fill' is not used (use '_ = expr' to discard)
```

<!-- test: error.a-function-that-stores-a-fresh-array-into-its-argument-then-writes-it-is-refused -->
An array stored into a record the caller holds has moved into it, so the later write through the name it left is refused, E3102.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Sink
	var items as IntArray

	static function create() returns Sink
		return Sink{items: IntArray.create(0)}
	end 'create'

	function attach(mutates self, consumes extra IntArray)
		self.items = extra
	end 'attach'

	function size() returns Integer
		return self.items.count() as Integer
	end 'size'
end 'Sink'

function stash(mutates sink Sink, count Integer) returns Integer
	var extra = IntArray.create(0)
	sink.attach(extra)
	extra.push(count)
	return count
end 'stash'

function main() returns ExitCode
	var sink = Sink.create()
	_ = stash(sink, count: 4)
	if sink.size() != 1 'wrong'
		return 1
	end 'wrong'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:25:2: use of moved value 'extra': its ownership moved to parameter 'extra'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-search-over-a-pure-closure-literal-is-pure -->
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
A predicate that writes the receiver it captured writes state the caller can see.
```maxon
typealias Position = int(0 to 1000)

typealias PositionTest = function(Position) returns bool mutates captures

typealias PositionArray = Array with Position

enum SearchError implements Error
	absent
end 'SearchError'

function firstWhere(limit Position, mutates test PositionTest) returns Position throws SearchError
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

	function record(mutates self, position Position) returns bool
		self.seen.push(position)
		return position > 1
	end 'record'

	function firstRecorded(mutates self) returns Position throws SearchError
		return try firstWhere(100, test: function(i) gives self.record(i))
	end 'firstRecorded'

	function recorded() returns Position
		return try self.seen.count() as Position otherwise panic("out of range")
	end 'recorded'
end 'Recorder'

function main() returns ExitCode
	var recorder = Recorder.create()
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

<!-- test: error.a-let-whose-method-hands-a-closure-writing-its-captured-self-is-refused -->
The same program with the recorder bound by `let`: the closure writes the receiver it captured, and a `let` is a read-only place, so the call that writes through it is refused.
```maxon
typealias Position = int(0 to 1000)

typealias PositionTest = function(Position) returns bool mutates captures

typealias PositionArray = Array with Position

enum SearchError implements Error
	absent
end 'SearchError'

function firstWhere(limit Position, mutates test PositionTest) returns Position throws SearchError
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

	function record(mutates self, position Position) returns bool
		self.seen.push(position)
		return position > 1
	end 'record'

	function firstRecorded(mutates self) returns Position throws SearchError
		return try firstWhere(100, test: function(i) gives self.record(i))
	end 'firstRecorded'

	function recorded() returns Position
		return try self.seen.count() as Position otherwise panic("out of range")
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
```maxoncstderr
error E2013: <fragment>:44:10: 'recorder' cannot be changed because 'recorder' is a let; declare it with 'var'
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

<!-- test: error.a-registering-factory-does-not-write-its-product-after-registering-it -->
A function that registers the record it creates in an array and then writes it through the name it still holds: the record has moved
into the array, so the write is refused.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	var total as Integer

	static function create() returns Box
		return Box{total: 0}
	end 'create'

	function bump(mutates self) returns Integer
		self.total = try self.total + 1 otherwise panic("out of range")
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
	var box = enroll(registry)
	return box.bump()
end 'tamper'

function main() returns ExitCode
	var registry = BoxArray.create(0)
	_ = tamper(registry)
	if (try registry.get(0) otherwise return 2).read() != 1 'wrong'
		return 1
	end 'wrong'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:26:9: use of moved value 'box': its ownership moved to parameter 'value'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-search-through-a-with-iterator-loop-is-pure -->
The iterator an `enumerated()` loop walks is created by the loop, so moving it is not an effect of the function.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

enum SearchError implements Error
	absent
end 'SearchError'

function positionOf(values IntArray, wanted Integer) returns Integer throws SearchError
	for (iter, value) in values.enumerated() 'each'
		if value == wanted 'hit'
			return try iter as Integer otherwise panic("out of range")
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

	function advance(mutates self) throws IterationError
		self.front = self.back.clone()
		throw IterationError.exhausted
	end 'advance'
end 'SwapIter'

enum SearchError implements Error
	absent
end 'SearchError'

function positionOf(values IntArray, wanted Integer) returns Integer throws SearchError
	for (iter, value) in values.enumerated() 'each'
		if value == wanted 'hit'
			return try iter as Integer otherwise panic("out of range")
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

<!-- test: error.a-search-through-an-enumerated-loop-over-a-list-is-pure -->
A pure search through an `enumerated()` loop over a `List`, discarded, is refused.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntList = List with Integer

enum SearchError implements Error
	absent
end 'SearchError'

function firstAbove(values IntList, floor Integer) returns Integer throws SearchError
	for (iter, value) in values.enumerated() 'each'
		if value > floor 'hit'
			return try iter as Integer otherwise panic("out of range")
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
error E3064: <fragment>:20:2: result of pure function 'firstAbove' must be used
```

<!-- test: error.a-search-through-a-for-loop-over-a-list-is-pure -->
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

<!-- test: an-enumerated-loop-over-a-list-whose-body-prints-keeps-its-result-droppable -->
A loop body that prints is an effect of the function, whatever the iterator does.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntList = List with Integer

function show(values IntList) returns Integer
	var shown = 0 as Integer
	for (iter, value) in values.enumerated() 'each'
		print("{iter}={value}\n")
		shown = try shown + 1 otherwise panic("out of range")
	end 'each'
	return shown
end 'show'

function main() returns ExitCode
	var values = IntList.create()
	values.append(4)
	_ = show(values)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0=4
```

<!-- test: an-enumerated-loop-over-a-list-whose-body-writes-an-argument-keeps-its-result-droppable -->
A loop body that pushes into an array it was handed is an effect, whatever the container.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntList = List with Integer

typealias IntArray = Array with Integer

function copyInto(values IntList, mutates target IntArray) returns Integer
	var copied = 0 as Integer
	for (iter, value) in values.enumerated() 'each'
		let at = try iter as Integer otherwise panic("out of range")
		target.push(try value + at otherwise panic("out of range"))
		copied = try copied + 1 otherwise panic("out of range")
	end 'each'
	return copied
end 'copyInto'

function main() returns ExitCode
	var values = IntList.create()
	values.append(4)
	values.append(5)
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

<!-- test: error.a-search-through-an-enumerated-loop-over-a-fixed-array-is-pure -->
A pure search through an `enumerated()` loop over a `FixedArray`, discarded, is refused.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntVector = FixedArray with 3 Integer

enum SearchError implements Error
	absent
end 'SearchError'

function firstAbove(values IntVector, floor Integer) returns Integer throws SearchError
	for (iter, value) in values.enumerated() 'each'
		if value > floor 'hit'
			return try iter as Integer otherwise panic("out of range")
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
error E3064: <fragment>:20:2: result of pure function 'firstAbove' must be used
```

<!-- test: error.a-search-through-a-for-loop-over-a-fixed-array-is-pure -->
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

<!-- test: an-enumerated-loop-over-a-fixed-array-whose-body-prints-keeps-its-result-droppable -->
A loop body that prints is an effect of the function, whatever the iterator does.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntVector = FixedArray with 3 Integer

function show(values IntVector) returns Integer
	var shown = 0 as Integer
	for (iter, value) in values.enumerated() 'each'
		print("{iter}={value}\n")
		shown = try shown + 1 otherwise panic("out of range")
	end 'each'
	return shown
end 'show'

function main() returns ExitCode
	var values = IntVector.create()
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
0=4
1=5
2=6
```

<!-- test: an-enumerated-loop-over-a-fixed-array-whose-body-writes-an-argument-keeps-its-result-droppable -->
A loop body that pushes into an array it was handed is an effect, whatever the container.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntVector = FixedArray with 3 Integer

typealias IntArray = Array with Integer

function copyInto(values IntVector, mutates target IntArray) returns Integer
	var copied = 0 as Integer
	for (iter, value) in values.enumerated() 'each'
		let at = try iter as Integer otherwise panic("out of range")
		target.push(try value + at otherwise panic("out of range"))
		copied = try copied + 1 otherwise panic("out of range")
	end 'each'
	return copied
end 'copyInto'

function main() returns ExitCode
	var values = IntVector.create()
	values.set(0, value: 4)
	values.set(1, value: 5)
	values.set(2, value: 6)
	var target = IntArray.create(0)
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

<!-- test: error.a-search-through-an-enumerated-loop-over-a-set-is-pure -->
A pure search through an `enumerated()` loop over a `Set`, discarded, is refused.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntSet = Set with Integer

enum SearchError implements Error
	absent
end 'SearchError'

function firstAbove(values IntSet, floor Integer) returns Integer throws SearchError
	for (iter, value) in values.enumerated() 'each'
		if value > floor 'hit'
			return try iter as Integer otherwise panic("out of range")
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
error E3064: <fragment>:20:2: result of pure function 'firstAbove' must be used
```

<!-- test: error.a-search-through-a-for-loop-over-a-set-is-pure -->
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

<!-- test: an-enumerated-loop-over-a-set-whose-body-prints-keeps-its-result-droppable -->
A loop body that prints is an effect of the function, whatever the iterator does.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntSet = Set with Integer

function show(values IntSet) returns Integer
	var shown = 0 as Integer
	for (iter, value) in values.enumerated() 'each'
		print("{iter}={value}\n")
		shown = try shown + 1 otherwise panic("out of range")
	end 'each'
	return shown
end 'show'

function main() returns ExitCode
	var values = IntSet.create()
	values.insert(4)
	_ = show(values)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0=4
```

<!-- test: an-enumerated-loop-over-a-set-whose-body-writes-an-argument-keeps-its-result-droppable -->
A loop body that pushes into an array it was handed is an effect, whatever the container.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntSet = Set with Integer

typealias IntArray = Array with Integer

function copyInto(values IntSet, mutates target IntArray) returns Integer
	var copied = 0 as Integer
	for (iter, value) in values.enumerated() 'each'
		let at = try iter as Integer otherwise panic("out of range")
		target.push(try value + at otherwise panic("out of range"))
		copied = try copied + 1 otherwise panic("out of range")
	end 'each'
	return copied
end 'copyInto'

function main() returns ExitCode
	var values = IntSet.create()
	values.insert(4)
	values.insert(5)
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

<!-- test: error.a-search-through-an-enumerated-loop-over-a-map-is-pure -->
A pure search through the entries an `enumerated()` loop yields over a `Map`, discarded, is refused.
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
			let at = try iter as Integer otherwise panic("out of range")
			return try key + at otherwise panic("out of range")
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
error E3064: <fragment>:22:2: result of pure function 'keyOf' must be used
```

<!-- test: error.a-search-through-a-for-loop-over-a-map-is-pure -->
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

<!-- test: an-enumerated-loop-over-a-map-whose-body-prints-keeps-its-result-droppable -->
A loop body that prints is an effect of the function, whatever the iterator does.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntMap = Map with (Integer, Integer)

function show(table IntMap) returns Integer
	var shown = 0 as Integer
	for (iter, entry) in table.enumerated() 'each'
		let (key, value) = entry
		print("{key}={value}/{iter}\n")
		shown = try shown + 1 otherwise panic("out of range")
	end 'each'
	return shown
end 'show'

function main() returns ExitCode
	var table = IntMap.create()
	table.upsert(1, value: 4)
	_ = show(table)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1=4/0
```

<!-- test: an-enumerated-loop-over-a-map-whose-body-writes-an-argument-keeps-its-result-droppable -->
A loop body that inserts into a map it was handed is an effect, whatever the container.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntMap = Map with (Integer, Integer)

function copyInto(table IntMap, mutates target IntMap) returns Integer
	var copied = 0 as Integer
	for (iter, entry) in table.enumerated() 'each'
		let (key, value) = entry
		let at = try iter as Integer otherwise panic("out of range")
		target.upsert(key, value: try value + at otherwise panic("out of range"))
		copied = try copied + 1 otherwise panic("out of range")
	end 'each'
	return copied
end 'copyInto'

function main() returns ExitCode
	var table = IntMap.create()
	table.upsert(1, value: 4)
	table.upsert(2, value: 5)
	var target = IntMap.create()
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
A write to a cursor the function made is its own, even when the cursor reads an argument.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Cursor
	var data as IntArray
	var position as Integer

	static function over(data IntArray) returns Cursor
		return Cursor{data: data.clone(), position: 0}
	end 'over'

	function step(mutates self)
		self.position = try self.position + 1 otherwise panic("out of range")
	end 'step'
end 'Cursor'

type Walker
	var cursor as Cursor

	static function over(data IntArray) returns Walker
		return Walker{cursor: Cursor.over(data)}
	end 'over'

	function step(mutates self)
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
error E3064: specs/discarded-results/error.a-record-holding-a-cursor-over-an-argument-takes-a-write-to-the-cursor-for-free.maxon:40:2: result of pure function 'walked' must be used
```

<!-- test: error.a-record-handed-a-foreign-record-moves-it-from-the-caller -->
A record stored below a record the function made moves with it: the sibling name and the caller's name are both refused after the move, E3102.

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

	function bump(mutates self)
		self.box.number = try self.box.number + 1 otherwise panic("out of range")
	end 'bump'
end 'Child'

type Parent
	var child as Child

	static function over(consumes child Child) returns Parent
		return Parent{child: child}
	end 'over'

	function adopt(mutates self, consumes box Box)
		self.child.box = box
	end 'adopt'
end 'Parent'

function bumped(consumes target Box) returns Integer
	var child = Child.create()
	var parent = Parent.over(child)
	parent.adopt(target)
	child.bump()
	return 1
end 'bumped'

function main() returns ExitCode
	var target = Box.create(5)
	_ = bumped(target)
	if target.number != 6 'wrong'
		return 1
	end 'wrong'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:40:2: use of moved value 'child': its ownership moved to parameter 'child'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3102: <fragment>:47:5: use of moved value 'target': its ownership moved to parameter 'target'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-record-no-call-handed-a-foreign-record-takes-a-write-through-it-for-free -->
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

	function bump(mutates self)
		self.box.number = try self.box.number + 1 otherwise panic("out of range")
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

<!-- test: error.a-call-two-levels-below-a-record-made-here-moves-the-argument-from-the-caller -->
The same, reached through a call on the argument held two levels down.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Child
	export var data as IntArray

	static function over(consumes data IntArray) returns Child
		return Child{data: data}
	end 'over'
end 'Child'

type Parent
	var child as Child

	static function over(consumes data IntArray) returns Parent
		return Parent{child: Child.over(data)}
	end 'over'

	function shorten(mutates self)
		self.child.data.truncate(1)
	end 'shorten'
end 'Parent'

function shortened(consumes target IntArray) returns Integer
	var parent = Parent.over(target)
	parent.shorten()
	return 1
end 'shortened'

function main() returns ExitCode
	var values = IntArray.create(0)
	values.push(2)
	values.push(1)
	_ = shortened(values)
	return 0 if values.count() == 1 else 1
end 'main'
```
```maxoncstderr
error E3102: <fragment>:37:14: use of moved value 'values': its ownership moved to parameter 'target'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-closure-calling-a-method-that-writes-two-levels-down-moves-the-argument-from-the-caller -->
The same, reached from a closure that captured the record.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias Action = function() returns Integer mutates captures

type Child
	export var data as IntArray

	static function over(consumes data IntArray) returns Child
		return Child{data: data}
	end 'over'
end 'Child'

type Parent
	var child as Child

	static function over(consumes data IntArray) returns Parent
		return Parent{child: Child.over(data)}
	end 'over'

	function growCount(mutates self) returns Integer
		self.child.data.push(1)
		return 1
	end 'growCount'
end 'Parent'

function run(mutates action Action) returns Integer
	return action()
end 'run'

function grown(consumes target IntArray) returns Integer
	var parent = Parent.over(target)
	return run(function() gives parent.growCount())
end 'grown'

function main() returns ExitCode
	var values = IntArray.create(0)
	_ = grown(values)
	return 0 if values.count() == 1 else 1
end 'main'
```
```maxoncstderr
error E3102: <fragment>:41:14: use of moved value 'values': its ownership moved to parameter 'target'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-write-through-records-holding-records-is-pure-and-moves-the-argument -->
The same shape over records instead of arrays: the function's only effect is on what it was handed, so its discarded result is E3064 and the caller's read after the call is E3102.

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

	static function over(consumes box Box) returns Child
		return Child{box: box}
	end 'over'
end 'Child'

type Parent
	var child as Child

	static function over(consumes child Child) returns Parent
		return Parent{child: child}
	end 'over'

	function bump(mutates self)
		self.child.box.number = try self.child.box.number + 1 otherwise panic("out of range")
	end 'bump'
end 'Parent'

function bumped(consumes target Box) returns Integer
	var parent = Parent.over(Child.over(target))
	parent.bump()
	return 1
end 'bumped'

function main() returns ExitCode
	var target = Box.create(5)
	_ = bumped(target)
	return 0 if target.number == 6 else 1
end 'main'
```
```maxoncstderr
error E3064: <fragment>:40:2: result of pure function 'bumped' must be used
error E3102: <fragment>:41:14: use of moved value 'target': its ownership moved to parameter 'target'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.an-argument-adopted-through-a-chain-of-calls-is-moved-from-the-caller -->
A record that adopts an argument several calls down holds it moved: the discarded result is E3064 and the caller's read after the call is E3102.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Holder
	var items as IntArray

	static function make() returns Holder
		return Holder{items: IntArray.create(0)}
	end 'make'

	function adopt(mutates self, consumes fresh IntArray)
		self.items = fresh
	end 'adopt'

	function grow(mutates self)
		self.items.push(1)
	end 'grow'
end 'Holder'

type Wrapper
	var items as IntArray

	static function make() returns Wrapper
		return Wrapper{items: IntArray.create(0)}
	end 'make'

	function touchChild(mutates self)
		self.items.push(1)
	end 'touchChild'
end 'Wrapper'

function relay(mutates target Holder, consumes items IntArray)
	target.adopt(items)
end 'relay'

function hand(mutates target Holder, consumes items IntArray)
	var scratch = Wrapper.make()
	scratch.touchChild()
	relay(target, items: items)
end 'hand'

function grown(consumes items IntArray) returns Integer
	var holder = Holder.make()
	hand(holder, items: items)
	holder.grow()
	return 1
end 'grown'

function main() returns ExitCode
	var values = IntArray.create(0)
	_ = grown(values)
	return 0 if values.count() == 1 else 1
end 'main'
```
```maxoncstderr
error E3064: <fragment>:53:2: result of pure function 'grown' must be used
error E3102: <fragment>:54:14: use of moved value 'values': its ownership moved to parameter 'items'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-record-adopting-an-argument-through-a-chain-moves-it-from-the-caller -->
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

	function adopt(mutates self, consumes fresh Box)
		self.box = fresh
	end 'adopt'

	function bumpBox(mutates self)
		self.box.number = try self.box.number + 1 otherwise panic("out of range")
	end 'bumpBox'
end 'Holder'

type Wrapper
	var box as Box

	static function make() returns Wrapper
		return Wrapper{box: Box.create(0)}
	end 'make'

	function touchChild(mutates self)
		self.box.number = 1
	end 'touchChild'
end 'Wrapper'

function relay(mutates target Holder, consumes box Box)
	target.adopt(box)
end 'relay'

function hand(mutates target Holder, consumes box Box)
	var scratch = Wrapper.make()
	scratch.touchChild()
	relay(target, box: box)
end 'hand'

function bumped(consumes box Box) returns Integer
	var holder = Holder.make()
	hand(holder, box: box)
	holder.bumpBox()
	return 1
end 'bumped'

function main() returns ExitCode
	var box = Box.create(5)
	_ = bumped(box)
	return 0 if box.number == 6 else 1
end 'main'
```
```maxoncstderr
error E3064: <fragment>:59:2: result of pure function 'bumped' must be used
error E3102: <fragment>:60:14: use of moved value 'box': its ownership moved to parameter 'box'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.an-adoption-through-a-function-parameter-moves-the-argument-from-the-caller -->
A record handed an argument by a function the caller passed in holds it afterwards: the argument moved, so the caller's read after the call is refused, E3102.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias Adopt = function(mutates Holder, consumes IntArray)

type Holder
	var items as IntArray

	static function create() returns Holder
		return Holder{items: IntArray.create(0)}
	end 'create'

	function adopt(mutates self, consumes fresh IntArray)
		self.items = fresh
	end 'adopt'

	function grow(mutates self)
		self.items.push(1)
	end 'grow'
end 'Holder'

function adoptInto(mutates holder Holder, consumes items IntArray)
	holder.adopt(items)
end 'adoptInto'

function apply(mutates holder Holder, consumes items IntArray, action Adopt)
	action(holder, items)
end 'apply'

function made(consumes items IntArray, action Adopt) returns Holder
	var holder = Holder.create()
	apply(holder, items: items, action: action)
	return holder
end 'made'

function grown(consumes target IntArray) returns Integer
	var holder = made(target, action: adoptInto)
	holder.grow()
	return 1
end 'grown'

function main() returns ExitCode
	var values = IntArray.create(0)
	_ = grown(values)
	return 0 if values.count() == 1 else 1
end 'main'
```
```maxoncstderr
error E3102: <fragment>:47:14: use of moved value 'values': its ownership moved to parameter 'target'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.an-adoption-through-a-function-parameter-moves-the-record-from-the-caller -->
The same shape over records instead of arrays.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Adopt = function(mutates Holder, consumes Box)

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

	function bump(mutates self)
		self.box.number = try self.box.number + 1 otherwise panic("out of range")
	end 'bump'
end 'Holder'

function adoptInto(mutates holder Holder, consumes box Box)
	holder.box = box
end 'adoptInto'

function apply(mutates holder Holder, consumes box Box, action Adopt)
	action(holder, box)
end 'apply'

function made(consumes box Box, action Adopt) returns Holder
	var holder = Holder.create()
	apply(holder, box: box, action: action)
	return holder
end 'made'

function bumped(consumes target Box) returns Integer
	var holder = made(target, action: adoptInto)
	holder.bump()
	return 1
end 'bumped'

function main() returns ExitCode
	var target = Box.create(5)
	_ = bumped(target)
	return 0 if target.number == 6 else 1
end 'main'
```
```maxoncstderr
error E3102: <fragment>:49:14: use of moved value 'target': its ownership moved to parameter 'target'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.an-adoption-in-a-generic-method-is-pure-and-moves-the-argument -->
A generic method that makes a local of its type parameter's array, which needs the Droppable bound, and stores its argument: the discarded result is E3064 and the caller's read after the call is E3102.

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

	function adopt(mutates self, consumes fresh IntArray, scratchy bool) where T implements Droppable
		if scratchy 'scratch'
			let scratch = TArray.create(0)
			if scratch.isEmpty() 'empty'
				self.flagged = true
			end 'empty'
		end 'scratch'
		self.items = fresh
	end 'adopt'

	static function filled(consumes fresh IntArray) returns Self where T implements Droppable
		var made = Self.create()
		made.adopt(fresh, scratchy: false)
		return made
	end 'filled'

	function grow(mutates self)
		self.items.push(1)
	end 'grow'
end 'Shelf'

typealias IntShelf = Shelf with Integer

function grown(consumes target IntArray) returns Integer
	var shelf = IntShelf.filled(target)
	shelf.grow()
	return 1
end 'grown'

function main() returns ExitCode
	var values = IntArray.create(0)
	_ = grown(values)
	return 0 if values.count() == 1 else 1
end 'main'
```
```maxoncstderr
error E3064: <fragment>:46:2: result of pure function 'grown' must be used
error E3102: <fragment>:47:14: use of moved value 'values': its ownership moved to parameter 'target'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-loop-cannot-bind-the-borrowed-argument-to-a-variable-it-writes -->
A loop cannot reach the borrowed argument through a variable it later writes: binding the argument to `held` is refused, E3900.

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
	var shared = Box.create(0)
	_ = scribble(shared)
	return 0 if shared.n == 7 else 1
end 'main'
```
```maxoncstderr
error E3900: <fragment>:22:10: 'shared' is borrowed, not owned, so it cannot be moved into variable 'held'; use 'shared.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-static-returning-another-instance-of-its-type-is-judged-on-its-own-body -->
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
A record that holds nothing the function was handed may be written through its fields; one that holds an argument may not.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Cursor
	var data as IntArray

	static function over(data IntArray) returns Cursor
		return Cursor{data: data.clone()}
	end 'over'

	function drop(mutates self)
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
error E3064: specs/discarded-results/error.a-record-holding-only-what-the-function-made-takes-a-deep-write-for-free.maxon:25:2: result of pure function 'scratch' must be used
```

<!-- test: error.a-record-holding-an-argument-moves-it-from-the-caller -->
A record that holds an argument holds it moved: the caller's read after the call is refused, E3102.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Cursor
	var data as IntArray

	static function over(consumes data IntArray) returns Cursor
		return Cursor{data: data}
	end 'over'

	function drop(mutates self)
		self.data.clear()
	end 'drop'
end 'Cursor'

function wipe(consumes values IntArray) returns Integer
	var cursor = Cursor.over(values)
	cursor.drop()
	return 1
end 'wipe'

function main() returns ExitCode
	var values = IntArray.create(0)
	values.push(4)
	_ = wipe(values)
	if values.count() != 0 'wrong'
		return 1
	end 'wrong'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:5: use of moved value 'values': its ownership moved to parameter 'values'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-record-given-an-argument-after-it-was-made-is-pure-and-moves-the-argument -->
A record handed an argument after it was made holds it moved: the discarded result is E3064 and the caller's read after the call is E3102.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Cursor
	var data as IntArray

	static function over(consumes data IntArray) returns Cursor
		return Cursor{data: data}
	end 'over'

	function adopt(mutates self, consumes extra IntArray)
		self.data = extra
	end 'adopt'

	function drop(mutates self)
		self.data.clear()
	end 'drop'
end 'Cursor'

function reset(consumes extra IntArray) returns Integer
	var cursor = Cursor.over(IntArray.create(0))
	cursor.adopt(extra)
	cursor.drop()
	return 1
end 'reset'

function main() returns ExitCode
	var values = IntArray.create(0)
	values.push(4)
	_ = reset(values)
	if values.count() != 0 'wrong'
		return 1
	end 'wrong'
	return 0
end 'main'
```
```maxoncstderr
error E3064: <fragment>:32:2: result of pure function 'reset' must be used
error E3102: <fragment>:33:5: use of moved value 'values': its ownership moved to parameter 'extra'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-function-whose-record-drops-a-promise-it-made-keeps-its-result-droppable -->
Dropping a record that holds a promise cancels the green thread, which is more than bookkeeping: the worker below never
runs, so the flag stays 0.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

service Flag has stopPolicy Drain
	var value as Integer

	static function create() returns Self
		return Self{value: 0}
	end 'create'

	export function set(mutates self, to Integer)
		self.value = to
	end 'set'

	export function current() returns Integer
		return self.value
	end 'current'
end 'Flag'

type Holder
	var promise as IntPromise

	static function wrap(consumes promise IntPromise) returns Holder
		return Holder{promise: promise}
	end 'wrap'
end 'Holder'

function worker(flag Flag.handle) returns Integer
	Scheduler.yield()
	try flag.set(1) otherwise panic("an open mailbox with room takes the send")
	return 1
end 'worker'

function keep(flag Flag.handle) returns Integer
	let promise = async worker(flag.clone())
	_ = Holder.wrap(promise)
	return 1
end 'keep'

function main() returns ExitCode
	let flag = spawn Flag.create()
	_ = keep(flag.handle.clone())
	sleep(50)
	let seen = try await flag.current() otherwise panic("the service answers")
	flag.stop()
	return try seen as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: a-function-whose-array-drops-a-promise-it-made-keeps-its-result-droppable -->
An array a function fills with a promise it made drops that promise, and the thread with it, when the function ends.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias PromiseArray = Array with IntPromise

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (docs/DIFFERENCES.md: there is no SharedValue)
service Flag has stopPolicy Drain
	var value as Integer

	static function create() returns Self
		return Self{value: 0}
	end 'create'

	export function set(mutates self, to Integer)
		self.value = to
	end 'set'

	export function current() returns Integer
		return self.value
	end 'current'
end 'Flag'

function worker(flag Flag.handle) returns Integer
	Scheduler.yield()
	try flag.set(1) otherwise panic("an open mailbox with room takes the send")
	return 1
end 'worker'

function park(flag Flag.handle) returns Integer
	var parked = PromiseArray.create(0)
	parked.push(async worker(flag.clone()))
	return 1
end 'park'

function main() returns ExitCode
	let flag = spawn Flag.create()
	_ = park(flag.handle.clone())
	sleep(50)
	let seen = try await flag.current() otherwise panic("the service answers")
	flag.stop()
	return try seen as ExitCode otherwise panic("out of range")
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
`firstWordEnd` hands its own local `var at` to a `mutable` parameter and writes nothing it was given, so it is pure and dropping its result is E3064.
```maxon
typealias BytePosition = int(0 to 1000)

function skipSpaces(bytes ByteArray, mutates position BytePosition)
	while position < (try bytes.count() as BytePosition otherwise panic("out of range")) 'scan'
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
error E3064: specs/discarded-results/error.a-function-that-advances-its-own-local-through-a-by-reference-argument-is-pure.maxon:23:2: result of pure function 'firstWordEnd' must be used
```

<!-- test: error.a-static-of-a-generic-type-that-moves-a-local-cursor-is-pure -->
<!-- tier: stdlib -->
`Probe.move` is a static of a generic type that seeks the cursor it is handed, and `head` hands it a cursor it created itself, so `head` is pure and dropping its result is E3064.
```maxon
typealias Count = int(0 to 1000)

typealias Counts = Array with Count

type Probe uses Element
	typealias Cursor = __ManagedMemoryCursor with Element

	static function move(mutates cursor Cursor, to ElementIndex)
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
error E3064: specs/discarded-results/error.a-static-of-a-generic-type-that-moves-a-local-cursor-is-pure.maxon:25:2: result of pure function 'head' must be used
```

<!-- test: error.a-generic-holder-that-moves-its-own-cursor-through-a-static-is-pure -->
<!-- tier: stdlib -->
`Walker.rewind` moves the cursor it holds through a static of a generic type, and `first` builds its own `Walker`, so `first` is pure and dropping its result is E3064.
```maxon
typealias Count = int(0 to 1000)

typealias Counts = Array with Count

type Probe uses Element
	typealias Cursor = __ManagedMemoryCursor with Element

	static function move(mutates cursor Cursor, to ElementIndex)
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

	function rewind(mutates self)
		Mover.move(cursor, to: 0)
	end 'rewind'

	function head() returns Element where Element implements Copyable
		return cursor.current().clone()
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
`Probe.empty` clears the array it is handed, and `head` hands it an array it built itself, so `head` is pure and dropping its result is E3064 although `Probe` is generic and `empty` does not return its own instance.
```maxon
typealias Count = int(0 to 1000)

typealias Counts = Array with Count

type Probe uses Element
	typealias Items = Array with Element

	static function empty(mutates items Items) where Element implements Droppable
		items.clear()
	end 'empty'
end 'Probe'

typealias CountProbe = Probe with Count

function head() returns Count
	var items = Counts.create(0)
	items.push(3)
	CountProbe.empty(items)
	return try items.count() as Count otherwise panic("out of range")
end 'head'

function main() returns ExitCode
	head()
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/discarded-results/error.a-static-of-a-generic-type-that-clears-a-local-array-is-pure.maxon:24:2: result of pure function 'head' must be used
```

<!-- test: error.a-discard-is-judged-by-what-the-callee-does-with-every-parameter -->
A callee's verdict rests on what it does with each of its parameters, the seventieth as the first. `fillsItsOwn` writes
through a record that it made and `appliesItsOwn` calls a closure that has no effect, so both are pure (E3064);
`fillsLent` writes through what it was lent (E3065).
```maxon
typealias Count = int(0 to 1000000)

typealias Step = function(Count) returns Count

type Cell
	export var n as Count
	export var label as String

	static function make() returns Self
		return Self{n: 0, label: "cell"}
	end 'make'
end 'Cell'

function fill(p0 Count, p1 Count, p2 Count, p3 Count, p4 Count, p5 Count, p6 Count, p7 Count, p8 Count, p9 Count, p10 Count, p11 Count, p12 Count, p13 Count, p14 Count, p15 Count, p16 Count, p17 Count, p18 Count, p19 Count, p20 Count, p21 Count, p22 Count, p23 Count, p24 Count, p25 Count, p26 Count, p27 Count, p28 Count, p29 Count, p30 Count, p31 Count, p32 Count, p33 Count, p34 Count, p35 Count, p36 Count, p37 Count, p38 Count, p39 Count, p40 Count, p41 Count, p42 Count, p43 Count, p44 Count, p45 Count, p46 Count, p47 Count, p48 Count, p49 Count, p50 Count, p51 Count, p52 Count, p53 Count, p54 Count, p55 Count, p56 Count, p57 Count, p58 Count, p59 Count, p60 Count, p61 Count, p62 Count, p63 Count, p64 Count, p65 Count, p66 Count, p67 Count, p68 Count, mutates cell Cell) returns Count
	cell.n = p68
	return p0
end 'fill'

function apply(p0 Count, p1 Count, p2 Count, p3 Count, p4 Count, p5 Count, p6 Count, p7 Count, p8 Count, p9 Count, p10 Count, p11 Count, p12 Count, p13 Count, p14 Count, p15 Count, p16 Count, p17 Count, p18 Count, p19 Count, p20 Count, p21 Count, p22 Count, p23 Count, p24 Count, p25 Count, p26 Count, p27 Count, p28 Count, p29 Count, p30 Count, p31 Count, p32 Count, p33 Count, p34 Count, p35 Count, p36 Count, p37 Count, p38 Count, p39 Count, p40 Count, p41 Count, p42 Count, p43 Count, p44 Count, p45 Count, p46 Count, p47 Count, p48 Count, p49 Count, p50 Count, p51 Count, p52 Count, p53 Count, p54 Count, p55 Count, p56 Count, p57 Count, p58 Count, p59 Count, p60 Count, p61 Count, p62 Count, p63 Count, p64 Count, p65 Count, p66 Count, p67 Count, p68 Count, step Step) returns Count
	return step(p68)
end 'apply'

function fillsItsOwn() returns Count
	var cell = Cell.make()
	return fill(0, p1: 1, p2: 2, p3: 3, p4: 4, p5: 5, p6: 6, p7: 7, p8: 8, p9: 9, p10: 10, p11: 11, p12: 12, p13: 13, p14: 14, p15: 15, p16: 16, p17: 17, p18: 18, p19: 19, p20: 20, p21: 21, p22: 22, p23: 23, p24: 24, p25: 25, p26: 26, p27: 27, p28: 28, p29: 29, p30: 30, p31: 31, p32: 32, p33: 33, p34: 34, p35: 35, p36: 36, p37: 37, p38: 38, p39: 39, p40: 40, p41: 41, p42: 42, p43: 43, p44: 44, p45: 45, p46: 46, p47: 47, p48: 48, p49: 49, p50: 50, p51: 51, p52: 52, p53: 53, p54: 54, p55: 55, p56: 56, p57: 57, p58: 58, p59: 59, p60: 60, p61: 61, p62: 62, p63: 63, p64: 64, p65: 65, p66: 66, p67: 67, p68: 68, cell: cell)
end 'fillsItsOwn'

function appliesItsOwn() returns Count
	return apply(0, p1: 1, p2: 2, p3: 3, p4: 4, p5: 5, p6: 6, p7: 7, p8: 8, p9: 9, p10: 10, p11: 11, p12: 12, p13: 13, p14: 14, p15: 15, p16: 16, p17: 17, p18: 18, p19: 19, p20: 20, p21: 21, p22: 22, p23: 23, p24: 24, p25: 25, p26: 26, p27: 27, p28: 28, p29: 29, p30: 30, p31: 31, p32: 32, p33: 33, p34: 34, p35: 35, p36: 36, p37: 37, p38: 38, p39: 39, p40: 40, p41: 41, p42: 42, p43: 43, p44: 44, p45: 45, p46: 46, p47: 47, p48: 48, p49: 49, p50: 50, p51: 51, p52: 52, p53: 53, p54: 54, p55: 55, p56: 56, p57: 57, p58: 58, p59: 59, p60: 60, p61: 61, p62: 62, p63: 63, p64: 64, p65: 65, p66: 66, p67: 67, p68: 68, step: function(x Count) gives x)
end 'appliesItsOwn'

function fillsLent(mutates cell Cell) returns Count
	return fill(0, p1: 1, p2: 2, p3: 3, p4: 4, p5: 5, p6: 6, p7: 7, p8: 8, p9: 9, p10: 10, p11: 11, p12: 12, p13: 13, p14: 14, p15: 15, p16: 16, p17: 17, p18: 18, p19: 19, p20: 20, p21: 21, p22: 22, p23: 23, p24: 24, p25: 25, p26: 26, p27: 27, p28: 28, p29: 29, p30: 30, p31: 31, p32: 32, p33: 33, p34: 34, p35: 35, p36: 36, p37: 37, p38: 38, p39: 39, p40: 40, p41: 41, p42: 42, p43: 43, p44: 44, p45: 45, p46: 46, p47: 47, p48: 48, p49: 49, p50: 50, p51: 51, p52: 52, p53: 53, p54: 54, p55: 55, p56: 56, p57: 57, p58: 58, p59: 59, p60: 60, p61: 61, p62: 62, p63: 63, p64: 64, p65: 65, p66: 66, p67: 67, p68: 68, cell: cell)
end 'fillsLent'

function main() returns ExitCode
	var cell = Cell.make()
	_ = fillsItsOwn()
	_ = appliesItsOwn()
	fillsLent(cell)
	print("{cell.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3064: <fragment>:39:2: result of pure function 'fillsItsOwn' must be used
error E3064: <fragment>:40:2: result of pure function 'appliesItsOwn' must be used
error E3065: <fragment>:41:2: result of 'fillsLent' is not used (use '_ = expr' to discard)
```

<!-- test: error.a-generic-function-that-only-reads-through-another-is-e3064-in-a-generic-body -->
A generic function or method does the same at every type argument where it takes by `let` what names a type parameter,
runs nothing of one and calls only such functions at one: a set's `count`, which asks its map's, a slot's `isSome`,
which reads the case, an array's `slice`, which makes a view, and a function of the program that calls them.
```maxon
typealias Small = int(0 to 1000)

typealias Names = Set with String

typealias MaybeName = Slot with String

typealias Texts = Array with String

function isHeld(o Slot with T) uses T returns bool
	return o.isSome()
end 'isHeld'

function relay(s Set with E, o Slot with T, ts Array with T) uses E, T where E implements Hashable and Equatable
	_ = s.count()
	_ = o.isSome()
	_ = isHeld(o)
	_ = ts.slice(0, endIndex: 0)
end 'relay'

function main() returns ExitCode
	relay(Names.create(), o: MaybeName.none, ts: Texts.create(0))
	return 0
end 'main'

union Slot uses T
	some(value T)
	none

	function isSome() returns bool
		return match self 'slot'
			some(_) gives true
			none gives false
		end 'slot'
	end 'isSome'
end 'Slot'
```
```maxoncstderr
error E3064: <fragment>:15:2: result of pure function 'Set.count' must be used
error E3064: <fragment>:16:2: result of pure function 'Slot.isSome' must be used
error E3064: <fragment>:17:2: result of pure function 'isHeld' must be used
error E3064: <fragment>:18:2: result of pure function 'Array.slice' must be used
```

<!-- test: a-discard-of-a-value-that-leaves-or-reads-a-lazy-parameter-does-something -->
A discard does something where its value may leave the statement, by a `return`, a jump or a failure that a `try` passes
on or a `try` block takes, where it reads a lazy parameter, which runs the caller's argument, and where an operator, an
interpolation or a default runs a method. None of them is E3067.
```maxon
typealias Tally = int(0 to 1000)

enum Bad implements Error
	bad
end 'Bad'

type Loud implements Stringable, Equatable
	var n as Tally

	static function of() returns Self
		return Self{n: 1}
	end 'of'

	export function toString() returns String
		print("shown ")
		return "loud"
	end 'toString'

	export function equals(other Self) returns bool
		print("equals ")
		return self.n == other.n
	end 'equals'
end 'Loud'

function loud() returns Tally
	print("loud ")
	return 3
end 'loud'

function returned(n Tally, z Tally) returns Tally
	_ = try n / z otherwise return 5
	return 8
end 'returned'

function passed(n Tally, z Tally) returns Tally throws ArithmeticError
	_ = try n / z
	return 8
end 'passed'

function jumped(z Tally) returns Tally
	for i in 0 upto 3 'each'
		_ = try i / z otherwise break 'each'
		return 1
	end 'each'
	return 8
end 'jumped'

function blocked(n Tally, z Tally) returns Tally
	try 't'
		_ = n / z
		return 1
	end 't' otherwise 'o'
		return 5
	end 'o'
end 'blocked'

function armed(n Tally) returns Tally throws Bad
	_ = match n 'm'
		0 throws Bad.bad
		default gives 2
	end 'm'
	return 8
end 'armed'

function read(lazy m Tally)
	_ = m
	print("read ")
end 'read'

function main() returns ExitCode
	print("{returned(3, z: 0)} {try passed(3, z: 0) otherwise 44} {jumped(0)} {blocked(3, z: 0)} {try armed(0) otherwise 9}\n")
	read(loud())
	let a = Loud.of()
	_ = "{a}"
	_ = a == a
	print("\n")
	return 0
end 'main'
```
```stdout
5 44 8 5 9
loud read shown equals 
```

<!-- test: a-discard-in-a-generic-body-that-runs-a-type-arguments-method-is-not-judged -->
The module that judges a generic body makes instances of it at some type arguments, and another may make one whose method
prints. So a discard there of a call that runs something of a type argument is judged by none of them: a method called
through a bound, a generic function or a method of a generic type or of an extension at the body's own type parameter, and
`contains`, which compares elements. Every instance here is at a type whose methods print nothing.
```maxon
typealias Small = int(0 to 1000)

interface Told extends Equatable
	function tell() returns Small
end 'Told'

type Quiet implements Told
	static function of() returns Self
		return Self{}
	end 'of'

	export function tell() returns Small
		return 1
	end 'tell'

	export function equals(other Self) returns bool
		return other.tell() == 1
	end 'equals'
end 'Quiet'

extension Told
	function relayed() returns Small
		return self.tell()
	end 'relayed'

	function viaSelf()
		_ = self.relayed()
		self.relayed()
	end 'viaSelf'
end 'Told'

type Box uses T where T implements Told
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	function inner() returns Small
		return self.item.tell()
	end 'inner'

	function outer()
		_ = self.inner()
		self.inner()
	end 'outer'
end 'Box'

typealias QuietBox = Box with Quiet

typealias Quiets = Array with Quiet

function told(t T) uses T returns Small where T implements Told
	return t.tell()
end 'told'

function relay(t T, ts Array with T) uses T where T implements Told
	_ = told(t)
	told(t)
	_ = ts.contains(t)
end 'relay'

function main() returns ExitCode
	var ts = Quiets.create(0)
	ts.push(Quiet.of())
	relay(Quiet.of(), ts: ts)
	var box = QuietBox.make(Quiet.of())
	box.outer()
	let q = Quiet.of()
	q.viaSelf()
	print("ran\n")
	return 0
end 'main'
```
```stdout
ran
```

<!-- test: error.a-discard-in-a-generic-body-that-is-the-same-at-every-type-argument-is-e3064 -->
A call that does the same at every type argument keeps its verdict in a generic body: a generic function that does nothing
with its type parameter, an array's `count` and `isEmpty`, which read no element, and a call at written types, which its
own instance judges. `told(Loud.of())` prints, so it is not refused.
```maxon
typealias Small = int(0 to 1000)

interface Told
	function tell() returns Small
end 'Told'

type Quiet implements Told
	static function of() returns Self
		return Self{}
	end 'of'

	export function tell() returns Small
		return 1
	end 'tell'
end 'Quiet'

type Loud implements Told
	static function of() returns Self
		return Self{}
	end 'of'

	export function tell() returns Small
		print("tell\n")
		return 2
	end 'tell'
end 'Loud'

typealias Smalls = Array with Small

function told(t T) uses T returns Small where T implements Told
	return t.tell()
end 'told'

function first(t T) uses T returns Small
	return 1
end 'first'

function relay(t T, ts Array with E) uses T, E
	_ = first(t)
	_ = ts.count()
	_ = ts.isEmpty()
	_ = told(Quiet.of())
	_ = told(Loud.of())
end 'relay'

function main() returns ExitCode
	var ts = Smalls.create(0)
	ts.push(1)
	relay(Quiet.of(), ts: ts)
	return 0
end 'main'
```
```maxoncstderr
error E3064: <fragment>:40:2: result of pure function 'first' must be used
error E3064: <fragment>:41:2: result of pure function 'Array.count' must be used
error E3064: <fragment>:42:2: result of pure function 'Array.isEmpty' must be used
error E3064: <fragment>:43:2: result of pure function 'told' must be used
```
