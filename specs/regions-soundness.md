---
feature: regions-soundness
status: experimental
keywords: [borrowed, moved, E3900, E3901, E3925, E3926, clone, consumes, mutates, async, frozen, returns borrowed]
category: semantics
---

# Soundness of ownership at the doors a borrowed value could leave by

## Documentation

A value that is only borrowed (a plain parameter, a field of a lent record, a payload a `match` binds over a lent field, an
element a `for` loop hands out, a captured variable) is never moved out of its owner: giving it to a parameter that consumes it,
a field, a variable, a tuple, a union payload, a return value or the result of a conditional, a `match` expression or a `try`
is E3900, and `.clone()` is the copy. A function that returns `borrowed` hands back a place, which is refused at the same doors
(E3900, E3901) and, when the function made the value itself, at the `return` (E3926); a function value that borrows what it
captured cannot be returned, stored or given to a coroutine (E3925). A payload moves out of an owned union with `match consumes`. A binding of a
`borrowed` result lends what it holds and is not written through (E2013). An `async` call lends what it is given, so data the caller still changes is tied to the coroutine unless it is a `.clone()`; a frozen field takes only a frozen
value, and a type cannot declare a `clone()` of its own (E3006).

## Tests

<!-- test: a-join-of-a-parameter-and-fresh-data-is-not-stored-in-a-frozen-field -->
A conditional that may give a borrowed parameter or fresh data is a plain `Box`, so assigning it to a field that holds `frozen with Box` is a type mismatch and the field never aliases the caller's mutable box.

```maxon
typealias Tally = int(0 to 1024)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Shelf
	var held as frozen with Box

	static function build(consumes item frozen with Box) returns Self
		return Self{held: item}
	end 'build'

	function put(mutates self, p Box, flag bool)
		self.held = p if flag else Box.create(1)
	end 'put'

	function value() returns Tally
		return self.held.n
	end 'value'
end 'Shelf'

function main() returns ExitCode
	var loose = Box.create(1)
	var frozen = freeze(Box.create(0))
	var s = Shelf.build(frozen)
	s.put(loose, flag: true)
	loose.n = 9
	print("{s.value()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:20:8: cannot assign a value of type 'Box' to field 'held' of 'Shelf', which holds 'frozen with Box'
```

<!-- test: a-frozen-field-is-not-returned-as-a-plain-value -->
`part` returns the `frozen with Box` its record holds from a function declared to return a plain `Box`, which is refused, so frozen data is never handed out as writable.

```maxon
typealias Tally = int(0 to 1024)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Shelf
	var held as frozen with Box

	static function build(consumes item frozen with Box) returns Self
		return Self{held: item}
	end 'build'

	function part() returns Box
		return self.held
	end 'part'
end 'Shelf'

function main() returns ExitCode
	var pinned = freeze(Box.create(1))
	var s = Shelf.build(pinned.clone())
	var p = s.part()
	p.n = 9
	print("{pinned.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:20:3: Cannot return 'frozen with Box' from function declared to return 'Box'
```

<!-- test: an-async-over-an-expression-carrying-mutable-data-is-tied -->
`same(row)` is the caller's own record, so the promise is tied and cannot be returned.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyPromise = Promise with Tally

type Row
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Row'

function bump(mutates row Row) returns Tally
	sleep(1)
	row.n = try row.n + 1 otherwise panic("out of range")
	return row.n
end 'bump'

function same(row Row) returns Row
	return row.clone()
end 'same'

function start(row Row) returns TallyPromise
	var row2 = same(row)
	return async bump(row2)
end 'start'

function main() returns ExitCode
	var row = Row.create(1)
	let later = start(row)
	let n = await later
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3212: specs/regions-soundness/an-async-over-an-expression-carrying-mutable-data-is-tied.maxon:26:9: the promise of this `async` call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data
```

<!-- test: a-noncopyable-method-that-keeps-its-receiver-moves-the-receiver -->
`stash` takes `consumes self` and stores it, so the call moves `ticket` and the read after it is refused.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'

	function stash(consumes self, mutates into TokenArray)
		into.push(self)
	end 'stash'
end 'Token'

typealias TokenArray = Array with Token

function main() returns ExitCode
	let ticket = Token.create(1)
	var box = TokenArray.create(0)
	ticket.stash(box)
	print("{ticket.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:22:10: use of moved value 'ticket': its ownership moved to parameter 'self'
```

<!-- test: a-constructor-field-fed-a-call-result-holds-the-parameter-it-may-hand-back -->
`wrap` returns a `Wrapper` over what `pick` may hand back from `p`, so the result follows `p`: the frozen argument gives a read-only `Wrapper` and `main` reads it.

```maxon
typealias Tally = int(0 to 1024)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Wrapper
	export var row as Box

	static function create(row Box) returns Self
		return Self{row: row.clone()}
	end 'create'
end 'Wrapper'

function pick(p Box, fresh bool) returns Box
	if fresh 'makeOne'
		return Box.create(0)
	end 'makeOne'
	return p.clone()
end 'pick'

function wrap(p Box) returns Wrapper
	return Wrapper.create(pick(p, fresh: false))
end 'wrap'

function main() returns ExitCode
	let frozen = freeze(Box.create(1))
	let wrapper = wrap(frozen)
	print("{wrapper.row.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-plain-call-result-is-refused-by-a-frozen-parameter -->
`pick` returns its borrowed parameter, which is refused, and `pick(p)` is a plain `Box`, which a `frozen with Box` parameter does not take.

```maxon
typealias Tally = int(0 to 1024)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(p Box) returns Box
	return p
end 'pick'

function take(item frozen with Box) returns Tally
	return item.n
end 'take'

function relay(p Box) returns Tally
	return take(pick(p))
end 'relay'

function main() returns ExitCode
	var box = Box.create(1)
	print("{relay(box)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:13:9: 'p' is borrowed, not owned, so it cannot be moved into the return value; use 'p.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3005: <fragment>:21:9: argument type mismatch for 'item': expected 'frozen with Box', got 'Box'
```

<!-- test: a-conditional-naming-a-borrowed-parameter-is-not-pushed-into-an-array -->
`p if flag else Box.create(1)` moves `p` into the result of the conditional, and `p` is borrowed, so the push is refused.

```maxon
typealias Tally = int(0 to 1024)

typealias FrozenBoxes = Array with Box

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function stash(mutates frozens FrozenBoxes, p Box, flag bool)
	frozens.push(p if flag else Box.create(1))
end 'stash'

function main() returns ExitCode
	var frozens = FrozenBoxes.create(0)
	var loose = Box.create(1)
	stash(frozens, p: loose, flag: true)
	loose.n = 9
	print("{frozens.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:15:15: 'p' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'p.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-function-value-result-is-not-stored-in-a-frozen-field -->
`getPart()` is a plain `Part`, which a field that holds `frozen with Part` does not take; the closure `function() gives held` also returns the variable it captures, which is refused.

```maxon
typealias Tally = int(0 to u64.max)

typealias PartGetter = function() returns Part

type Part
	export var n as Tally

	static function create() returns Self
		return Self{n: 0}
	end 'create'
end 'Part'

type Pinned
	var part as frozen with Part

	static function create(consumes part frozen with Part) returns Self
		return Self{part: part}
	end 'create'

	function adopt(mutates self, getPart PartGetter)
		self.part = getPart()
	end 'adopt'

	function value() returns Tally
		return self.part.n
	end 'value'
end 'Pinned'

function main() returns ExitCode
	let frozen = freeze(Part.create())
	var pinned = Pinned.create(frozen)
	var held = Part.create()
	pinned.adopt(function() gives held)
	print("{pinned.value()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:22:8: cannot assign a value of type 'Part' to field 'part' of 'Pinned', which holds 'frozen with Part'
error E3900: <fragment>:34:32: 'held' is borrowed, not owned, so it cannot be moved into the return value; use 'held.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: an-async-over-a-clone-of-mutable-data-is-not-tied -->
`items.clone()` is a deep copy that shares nothing with `items`, so the promise keeps no hold on the caller's data and may be stored in an array while the caller goes on writing `items`.

```maxon
typealias Tally = int(0 to 1024)

typealias TallyArray = Array with Tally

typealias TallyPromise = Promise with Tally

typealias TallyPromiseArray = Array with TallyPromise

function countAfterYield(items TallyArray) returns Tally
	sleep(1)
	return try items.count() as Tally otherwise panic("out of range")
end 'countAfterYield'

function main() returns ExitCode
	var items = TallyArray.create(0)
	items.push(1)
	var promises = TallyPromiseArray.create(0)
	promises.push(async countAfterYield(items.clone()))
	items.push(2)
	items.push(3)
	for promise in promises.drain() 'each'
		print("{await promise}\n")
	end 'each'
	print("{items.count()}\n")
	return 0
end 'main'
```
```stdout
1
3
```
```exitcode
0
```

<!-- test: a-type-cannot-declare-a-clone-of-its-own -->
The compiler supplies `clone` to every type, so a record that declares its own `clone` is refused at the method's name, and no declared clone can hand back shared data.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

type Ledger
	export var items as TallyArray

	static function create() returns Self
		return Self{items: TallyArray.create(0)}
	end 'create'

	function clone() returns Self
		return Self{items: self.items}
	end 'clone'
end 'Ledger'

function main() returns ExitCode
	var live = Ledger.create()
	let sealed = freeze(live.clone())
	live.items.push(1)
	print("{sealed.items.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3006: <fragment>:13:11: 'clone' is built in for every type; name the method something else
```

<!-- test: a-function-value-that-borrows-is-not-cloned -->
`measure` borrows `counter`, which it captured, so `measure.clone()` is refused: the copy could outlive the borrow.

```maxon
typealias Tally = int(0 to u64.max)

typealias Measure = function() returns Tally

typealias TallyPromise = Promise with Tally

type Counter
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

function later(measure Measure) returns Tally
	sleep(1)
	return measure()
end 'later'

function start(counter Counter) returns TallyPromise
	let measure = function() gives counter.n
	return async later(measure.clone())
end 'start'

function main() returns ExitCode
	var counter = Counter.create(1)
	let pending = start(counter)
	counter.n = 5
	let n = await pending
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3925: <fragment>:23:21: this function value borrows 'counter', which it captured, so it cannot be copied with 'clone()': it could outlive the borrow; pass the value to the function value's call as an argument instead, or clone the value into a local first ('let copy = counter.clone()') and capture that when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-function-value-that-borrows-is-not-given-to-a-coroutine -->
The closure borrows `counter`, which it captured, so the promise of the coroutine that it is given to is tied to this function: returned, it would let the coroutine outlive the borrow.

```maxon
typealias Tally = int(0 to u64.max)

typealias Measure = function() returns Tally

typealias TallyPromise = Promise with Tally

type Counter
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

function later(measure Measure) returns Tally
	sleep(1)
	return measure()
end 'later'

function start(counter Counter) returns TallyPromise
	return async later(function() gives counter.n)
end 'start'

function main() returns ExitCode
	var counter = Counter.create(1)
	let pending = start(counter)
	counter.n = 5
	let n = await pending
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3212: specs/regions-soundness/a-function-value-that-borrows-is-not-given-to-a-coroutine.maxon:22:9: the promise of this `async` call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data
```

<!-- test: a-closure-over-a-value-handed-to-a-coroutine-stays-untied -->
The closure captures only a value, so nothing the caller can write reaches the coroutine, and the promise may be returned.

```maxon
typealias Tally = int(0 to u64.max)

typealias Measure = function() returns Tally

typealias TallyPromise = Promise with Tally

function later(measure Measure) returns Tally
	sleep(1)
	return measure()
end 'later'

function start(base Tally) returns TallyPromise
	return async later(function() gives try base + 1 otherwise panic("out of range"))
end 'start'

function main() returns ExitCode
	let pending = start(4)
	let n = await pending
	print("{n}\n")
	return 0
end 'main'
```
```stdout
5
```
```exitcode
0
```

<!-- test: a-function-parameter-forwarded-to-a-coroutine-ties-its-promise -->
`start` cannot tell what `measure` captured, so a function value that is not a closure literal or a named function is not a clean input and the promise is tied.

```maxon
typealias Tally = int(0 to u64.max)

typealias Measure = function() returns Tally

typealias TallyPromise = Promise with Tally

type Counter
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

function later(measure Measure) returns Tally
	sleep(1)
	return measure()
end 'later'

function start(measure Measure) returns TallyPromise
	return async later(measure)
end 'start'

function main() returns ExitCode
	var counter = Counter.create(1)
	let pending = start(function() gives counter.n)
	let n = await pending
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3212: specs/regions-soundness/a-function-parameter-forwarded-to-a-coroutine-ties-its-promise.maxon:22:9: the promise of this `async` call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data
```

<!-- test: a-named-function-handed-to-a-coroutine-stays-untied -->
`seven` captures nothing, so the coroutine holds nothing the caller can write and the promise may be returned.

```maxon
typealias Tally = int(0 to u64.max)

typealias Measure = function() returns Tally

typealias TallyPromise = Promise with Tally

function later(measure Measure) returns Tally
	sleep(1)
	return measure()
end 'later'

function seven() returns Tally
	return 7
end 'seven'

function start() returns TallyPromise
	return async later(seven)
end 'start'

function main() returns ExitCode
	let pending = start()
	let n = await pending
	print("{n}\n")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: a-type-implementing-cloneable-cannot-declare-a-clone -->
`Cloneable` is met by the `clone` every type has, so a type that implements it and declares its own `clone` is refused at the method's name.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

typealias TallyPromise = Promise with Tally

type Ledger implements Cloneable
	export var items as TallyArray

	static function create() returns Self
		return Self{items: TallyArray.create(0)}
	end 'create'

	function clone() returns Self
		return Self{items: self.items.clone()}
	end 'clone'
end 'Ledger'

function later(_ T) uses T returns Tally
	sleep(1)
	return 1
end 'later'

function relay(item T) uses T returns TallyPromise where T implements Cloneable
	return async later(item.clone())
end 'relay'

function main() returns ExitCode
	var live = Ledger.create()
	let pending = relay(live)
	live.items.push(1)
	let n = await pending
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3006: <fragment>:15:11: 'clone' is built in for every type; name the method something else
```

<!-- test: a-method-that-notes-its-receiver-leaves-the-local-readable -->
`note` reads its receiver and copies a value out of it, so `a` is still readable after the call.

```maxon
typealias Tally = int(0 to 1024)

type Log
	export var last as Tally

	static function create() returns Self
		return Self{last: 0}
	end 'create'
end 'Log'

type Node
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'

	function note(mutates into Log)
		into.last = self.n
	end 'note'
end 'Node'

function main() returns ExitCode
	let a = Node.create(3)
	var log = Log.create()
	a.note(log)
	print("{a.n} {log.last}\n")
	return 0
end 'main'
```
```stdout
3 3
```
```exitcode
0
```

<!-- test: a-parameter-that-must-be-frozen-and-a-fresh-argument-give-a-read-only-result -->
`relay` freezes a copy of `p` for `reads`, which takes `frozen with Box`, and `pick(p, b: Box.create(0))` answers a copy of one of its arguments, so the sum is read and not refused.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(a Box, b Box) returns Box
	return a.clone() if a.n > b.n else b.clone()
end 'pick'

function reads(item frozen with Box) returns Tally
	return item.n
end 'reads'

function relay(p Box) returns Tally
	let first = reads(freeze(p.clone()))
	let chosen = pick(p, b: Box.create(0))
	return try first + chosen.n otherwise panic("out of range")
end 'relay'

function main() returns ExitCode
	let frozen = freeze(Box.create(4))
	print("{relay(frozen)}\n")
	return 0
end 'main'
```
```stdout
8
```
```exitcode
0
```

<!-- test: a-capture-less-closure-is-a-clean-input-to-an-isolated-result -->
`function() gives 1` captures nothing, so a record built around it is returned as a value of its own.

```maxon
typealias Tally = int(0 to u64.max)

typealias Callback = function() returns Tally

type Holder
	export var n as Tally
	export var callback as Callback

	static function create() returns Holder
		return Self{n: 7, callback: function() gives 1}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let holder = Holder.create()
	print("{holder.n}\n")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: a-conditional-joining-a-consumed-parameter-with-a-borrowed-one-is-refused -->
`pick` returns `a`, which it owns, or `b`, which it only borrows, so the conditional cannot move `b` into its result (E3900) and a frozen argument for `b` changes nothing.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(consumes a Box, b Box, flag bool) returns Box
	return a if flag else b
end 'pick'

function main() returns ExitCode
	let iso = Box.create(1) as Box
	let frozen = freeze(Box.create(2))
	let r = pick(iso, b: frozen, flag: true)
	print("{r.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:13:24: 'b' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'b.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-refused-constructor-body-does-not-refuse-its-callers-writes -->
The literal in `Tracer.create` stores a plain `Cols` into a field that holds `frozen with Cols`, which is refused. `build` changes `tracer.deps` through `settle`, and that change is not reported as a second error.

```maxon
type Cols
	export var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'
end 'Cols'

type Deps
	export var rows as Count

	static function create() returns Self
		return Self{rows: 0}
	end 'create'

	function record(mutates self)
		self.rows = try self.rows + 1 otherwise panic("out of range")
	end 'record'
end 'Deps'

type Tracer
	export var deps as Deps
	export var cols as frozen with Cols

	static function create(deps Deps) returns Self
		return Self{deps: deps, cols: Cols.create()}
	end 'create'
end 'Tracer'

function settle(mutates deps Deps)
	deps.record()
end 'settle'

function build() returns Tracer
	var tracer = Tracer.create(Deps.create())
	settle(tracer.deps)
	return tracer
end 'build'

function main() returns ExitCode
	let tracer = build()
	return try tracer.deps.rows as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3005: <fragment>:27:27: cannot assign a value of type 'Cols' to field 'cols' of 'Tracer', which holds 'frozen with Cols'
```

<!-- test: error.a-payload-bound-by-a-match-over-a-field-is-not-moved-into-a-parameter -->
A match over `holder.slot` lends its payload, so the binding cannot be moved into `Shelf.holding` (E3900), and a write through the binding is refused (E2013).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function main() returns ExitCode
	let holder = Holder.create()
	var shelf = Shelf.holding(ByteArray.create(0))
	match holder.slot 'take'
		full(bytes) then shelf = Shelf.holding(bytes)
		empty then print("empty\n")
	end 'take'
	match holder.slot 'grow'
		full(bytes) then bytes.push(7)
		empty then print("empty\n")
	end 'grow'
	var total = 0 as Count
	total = shelf.bytes.count()
	print("{total}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:31:42: 'bytes' is borrowed, not owned, so it cannot be moved into parameter 'bytes'; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: <fragment>:35:20: 'bytes' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = bytes.clone()', or change the subject itself instead of a binding of it
```

<!-- test: a-local-union-bound-from-an-awaited-call-moves-its-payload-into-the-result -->
A union comes back from an awaited service message into a local, and `match consumes` hands its payload to the arm that returns it: the result owns the array and the local holds nothing.

```maxon
union Drain
	lines(lines StringArray)
	unreadable(reason String)
end 'Drain'

service Collector has stopPolicy stdlib.Drain
	var served = 0 as Count

	static function create() returns Self
		return Self{}
	end 'create'

	export function drain(mutates self) returns Drain
		var collected = StringArray.create(0)
		collected.push("alpha")
		collected.push("beta")
		collected.push("gamma")
		self.served = try self.served + 1 otherwise panic("out of range")
		return Drain.lines(collected)
	end 'drain'
end 'Collector'

function gather(collector Collector.handle) returns StringArray
	let drained = try await collector.drain() otherwise panic("gather: the collector stopped while the caller held its handle")
	match consumes drained 'drained'
		lines(collected) then return collected
		unreadable(reason) then panic("unreadable: {reason}")
	end 'drained'
end 'gather'

function main() returns ExitCode
	let collector = spawn Collector.create()
	let collected = gather(collector)
	print("{collected.count()}\n")
	collector.stop()
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: a-local-union-bound-from-a-plain-call-moves-its-payload-into-the-result -->
A union bound from a plain call and matched with `match consumes` hands its payload to the arm, which returns it: the result owns the array and the local holds nothing.

```maxon
union Drain
	lines(lines StringArray)
	unreadable(reason String)
end 'Drain'

function drain() returns Drain
	var collected = StringArray.create(0)
	collected.push("alpha")
	collected.push("beta")
	collected.push("gamma")
	collected.push("delta")
	return Drain.lines(collected)
end 'drain'

function gather() returns StringArray
	let drained = drain()
	match consumes drained 'drained'
		lines(collected) then return collected
		unreadable(reason) then panic("unreadable: {reason}")
	end 'drained'
end 'gather'

function main() returns ExitCode
	let collected = gather()
	print("{collected.count()}\n")
	return 0
end 'main'
```
```stdout
4
```
```exitcode
0
```

<!-- test: error.a-payload-bound-by-a-match-over-a-local-union-is-not-moved-into-a-parameter -->
A match over a local union lends its payload, so neither `collected` nor `again`, the bindings of two matches over one local, is moved into `Shelf.holding` (E3900).

```maxon
union Drain
	lines(lines StringArray)
	unreadable(reason String)
end 'Drain'

type Shelf
	export var lines as StringArray

	static function holding(consumes lines StringArray) returns Self
		return Self{lines: lines}
	end 'holding'
end 'Shelf'

function drain() returns Drain
	var collected = StringArray.create(0)
	collected.push("alpha")
	collected.push("beta")
	return Drain.lines(collected)
end 'drain'

function main() returns ExitCode
	let drained = drain()
	var shelf = Shelf.holding(StringArray.create(0))
	match drained 'first'
		lines(collected) then shelf = Shelf.holding(collected)
		unreadable(reason) then panic("unreadable: {reason}")
	end 'first'
	match drained 'second'
		lines(again) then shelf = Shelf.holding(again)
		unreadable(reason) then panic("unreadable: {reason}")
	end 'second'
	var total = 0 as Count
	total = shelf.lines.count()
	print("{total}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:26:47: 'collected' is borrowed, not owned, so it cannot be moved into parameter 'lines'; use 'collected.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:30:43: 'again' is borrowed, not owned, so it cannot be moved into parameter 'lines'; use 'again.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-payload-bound-by-a-match-over-an-awaited-union-is-not-moved-into-a-parameter -->
A union that comes back from an awaited service message is matched twice, and each match lends its payload, so neither binding is moved into `Shelf.holding` (E3900).

```maxon
union Drain
	lines(lines StringArray)
	unreadable(reason String)
end 'Drain'

type Shelf
	export var lines as StringArray

	static function holding(consumes lines StringArray) returns Self
		return Self{lines: lines}
	end 'holding'
end 'Shelf'

service Collector has stopPolicy stdlib.Drain
	var served = 0 as Count

	static function create() returns Self
		return Self{}
	end 'create'

	export function drain(mutates self) returns Drain
		var collected = StringArray.create(0)
		collected.push("alpha")
		collected.push("beta")
		self.served = try self.served + 1 otherwise panic("out of range")
		return Drain.lines(collected)
	end 'drain'
end 'Collector'

function gather(collector Collector.handle) returns Count
	let drained = try await collector.drain() otherwise panic("gather: the collector stopped while the caller held its handle")
	var shelf = Shelf.holding(StringArray.create(0))
	match drained 'first'
		lines(collected) then shelf = Shelf.holding(collected)
		unreadable(reason) then panic("unreadable: {reason}")
	end 'first'
	match drained 'second'
		lines(again) then shelf = Shelf.holding(again)
		unreadable(reason) then panic("unreadable: {reason}")
	end 'second'
	var total = 0 as Count
	total = shelf.lines.count()
	return total
end 'gather'

function main() returns ExitCode
	let collector = spawn Collector.create()
	let total = gather(collector)
	print("{total}\n")
	collector.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:35:47: 'collected' is borrowed, not owned, so it cannot be moved into parameter 'lines'; use 'collected.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:39:43: 'again' is borrowed, not owned, so it cannot be moved into parameter 'lines'; use 'again.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-local-alias-of-a-field-union-moves-the-field-and-lends-its-payload -->
`let alias = holder.slot` moves the union out of the field, so a later match over `holder.slot` is refused (E3102), and the payload that the match over `alias` binds is only lent, so it is not moved into `Shelf.holding` (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function main() returns ExitCode
	let holder = Holder.create()
	var shelf = Shelf.holding(ByteArray.create(0))
	let alias = holder.slot
	match alias 'take'
		full(bytes) then shelf = Shelf.holding(bytes)
		empty then print("empty\n")
	end 'take'
	var total = 0 as Count
	shelf.bytes.push(7)
	total = shelf.bytes.count()
	match holder.slot 'look'
		full(bytes) then print("{total} {bytes.count()}\n")
		empty then print("empty\n")
	end 'look'
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/regions-soundness/error.a-local-alias-of-a-field-union-moves-the-field-and-lends-its-payload.maxon:32:42: 'bytes' is borrowed, not owned, so it cannot be moved into parameter 'bytes'; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3102: specs/regions-soundness/error.a-local-alias-of-a-field-union-moves-the-field-and-lends-its-payload.maxon:38:15: 'holder.slot' was moved into variable 'alias' at line 30; assign 'holder.slot' again before using it
```

<!-- test: error.a-payload-bound-by-a-match-over-a-parenthesized-field-is-not-moved-into-a-parameter -->
Parentheses around `holder.slot` change nothing: the match lends its payload, so the binding is not moved into `Shelf.holding` (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function main() returns ExitCode
	let holder = Holder.create()
	var shelf = Shelf.holding(ByteArray.create(0))
	match (holder.slot) 'take'
		full(bytes) then shelf = Shelf.holding(bytes)
		empty then print("empty\n")
	end 'take'
	var total = 0 as Count
	shelf.bytes.push(7)
	total = shelf.bytes.count()
	match holder.slot 'look'
		full(bytes) then print("{total} {bytes.count()}\n")
		empty then print("empty\n")
	end 'look'
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:31:42: 'bytes' is borrowed, not owned, so it cannot be moved into parameter 'bytes'; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-field-returned-by-a-helper-is-not-moved-and-its-payload-is-lent -->
`slotOf` returns a field of its borrowed parameter, which is refused (E3900), and the payload that a match over its result binds is only lent, so it is not moved into `Shelf.holding` (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function slotOf(holder Holder) returns Slot
	return holder.slot
end 'slotOf'

function main() returns ExitCode
	let holder = Holder.create()
	var shelf = Shelf.holding(ByteArray.create(0))
	match slotOf(holder) 'take'
		full(bytes) then shelf = Shelf.holding(bytes)
		empty then print("empty\n")
	end 'take'
	var total = 0 as Count
	shelf.bytes.push(7)
	total = shelf.bytes.count()
	match holder.slot 'look'
		full(bytes) then print("{total} {bytes.count()}\n")
		empty then print("empty\n")
	end 'look'
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:28:16: 'holder.slot' is borrowed, not owned, so it cannot be moved into the return value; use 'holder.slot.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:35:42: 'bytes' is borrowed, not owned, so it cannot be moved into parameter 'bytes'; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-union-given-by-a-match-over-a-nested-field-is-not-moved-into-a-local -->
A match over `nest.outer` that gives a binding as its result would move a lent union into the local (E3900), and the payload a match over the local binds is only lent, so it is not moved into `Shelf.holding` (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

union Outer
	inner(slot Slot)
	none
end 'Outer'

type Nest
	export var outer as Outer

	static function create() returns Self
		return Self{outer: Outer.inner(Slot.full(ByteArray.create(0)))}
	end 'create'
end 'Nest'

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function main() returns ExitCode
	let nest = Nest.create()
	var shelf = Shelf.holding(ByteArray.create(0))
	let slot = match nest.outer 'outer'
		inner(slot) gives slot
		none gives Slot.empty
	end 'outer'
	match slot 'take'
		full(bytes) then shelf = Shelf.holding(bytes)
		empty then print("empty\n")
	end 'take'
	var total = 0 as Count
	shelf.bytes.push(7)
	total = shelf.bytes.count()
	let again = match nest.outer 'again'
		inner(s) gives s
		none gives Slot.empty
	end 'again'
	match again 'look'
		full(b) then print("{total} {b.count()}\n")
		empty then print("empty\n")
	end 'look'
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:36:21: 'slot' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'slot.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:40:42: 'bytes' is borrowed, not owned, so it cannot be moved into parameter 'bytes'; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:47:18: 's' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 's.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-payload-bound-by-a-match-in-a-loop-is-not-moved-into-a-parameter -->
A match over a local union inside a loop lends its payload on every lap, so the binding is not moved into `Shelf.holding` (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function make() returns Slot
	return Slot.full(ByteArray.create(0))
end 'make'

function main() returns ExitCode
	let made = make()
	var shelf = Shelf.holding(ByteArray.create(0))
	var lap = 0 as Count
	while lap < 2 'laps'
		match made 'take'
			full(bytes) then shelf = Shelf.holding(bytes)
			empty then print("empty\n")
		end 'take'
		lap = lap + 1
	end 'laps'
	var total = 0 as Count
	total = shelf.bytes.count()
	print("{total}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:29:43: 'bytes' is borrowed, not owned, so it cannot be moved into parameter 'bytes'; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-payload-bound-by-a-match-over-a-field-is-not-moved-into-the-result-of-a-match -->
A match over `holder.slot` that gives its payload as its result would move a lent binding into the result (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function main() returns ExitCode
	let holder = Holder.create()
	let got = match holder.slot 'take'
		full(bytes) gives bytes
		empty gives ByteArray.create(0)
	end 'take'
	var shelf = Shelf.holding(got)
	var total = 0 as Count
	shelf.bytes.push(7)
	total = shelf.bytes.count()
	match holder.slot 'look'
		full(bytes) then print("{total} {bytes.count()}\n")
		empty then print("empty\n")
	end 'look'
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:30:21: 'bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-payload-bound-by-a-match-over-a-parameter-field-is-not-returned -->
A function that returns a match over a field of its borrowed parameter, giving the payload as the result, would move a lent binding into the return value (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function grab(holder Holder) returns ByteArray
	return match holder.slot 'take'
		full(bytes) gives bytes
		empty gives ByteArray.create(0)
	end 'take'
end 'grab'

function main() returns ExitCode
	let holder = Holder.create()
	var shelf = Shelf.holding(grab(holder))
	shelf.bytes.push(7)
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:29:21: 'bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-borrowed-part-through-a-join-is-not-moved-into-a-constructor-field -->
A conditional, a `match` expression's `gives` and a direct use that name a borrowed array, the payload a match over a field binds or a field of a borrowed parameter, are not moved into the field of a record literal (E3900), whichever door the array arrives through.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'

	static function viaTernary(holder Holder, flag bool) returns Self
		match holder.slot 'take'
			full(bytes) then return Self{bytes: bytes if flag else ByteArray.create(0)}
			empty then return Self{bytes: ByteArray.create(0)}
		end 'take'
	end 'viaTernary'

	static function viaGives(holder Holder) returns Self
		let got = match holder.slot 'take'
			full(bytes) gives bytes
			empty gives ByteArray.create(0)
		end 'take'
		return Self{bytes: got}
	end 'viaGives'

	static function direct(holder Holder) returns Self
		match holder.slot 'take'
			full(bytes) then return Self{bytes: bytes}
			empty then return Self{bytes: ByteArray.create(0)}
		end 'take'
	end 'direct'

	static function fieldTernary(shelf Shelf, flag bool) returns Self
		return Self{bytes: shelf.bytes if flag else ByteArray.create(0)}
	end 'fieldTernary'

	static function fieldDirect(shelf Shelf) returns Self
		return Self{bytes: shelf.bytes}
	end 'fieldDirect'
end 'Shelf'

function main() returns ExitCode
	let holder = Holder.create()
	let shelf = Shelf.holding(ByteArray.create(0))
	let a = Shelf.viaTernary(holder, flag: true)
	let b = Shelf.viaGives(holder)
	let c = Shelf.direct(holder)
	let d = Shelf.fieldTernary(shelf, flag: true)
	let e = Shelf.fieldDirect(shelf)
	var total = 0 as Count
	total = a.bytes.count()
	print("{total} {b.bytes.count()} {c.bytes.count()} {d.bytes.count()} {e.bytes.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:28:40: 'bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:35:22: 'bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:43:40: 'bytes' is borrowed, not owned, so it cannot be moved into field 'bytes'; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:49:28: 'shelf.bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'shelf.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:53:28: 'shelf.bytes' is borrowed, not owned, so it cannot be moved into field 'bytes'; use 'shelf.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-payload-moved-out-of-a-local-union-through-a-join-reaches-a-constructor-field -->
The payload that `match consumes` moves out of a local union belongs to the arm, so a conditional, a `match` expression's `gives` and a direct use all hand it to the field of a record literal, and the shelf owns it.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

function make() returns Slot
	return Slot.full(ByteArray.create(4))
end 'make'

type Shelf
	export var bytes as ByteArray

	static function viaTernary(flag bool) returns Self
		let made = make()
		match consumes made 'take'
			full(bytes) then return Self{bytes: bytes if flag else ByteArray.create(2)}
			empty then return Self{bytes: ByteArray.create(0)}
		end 'take'
	end 'viaTernary'

	static function viaGives() returns Self
		let made = make()
		let got = match consumes made 'take'
			full(bytes) gives bytes
			empty gives ByteArray.create(0)
		end 'take'
		return Self{bytes: got}
	end 'viaGives'

	static function direct() returns Self
		let made = make()
		match consumes made 'take'
			full(bytes) then return Self{bytes: bytes}
			empty then return Self{bytes: ByteArray.create(0)}
		end 'take'
	end 'direct'
end 'Shelf'

function weighShelf(shelf Shelf) returns Count
	var total = 0 as Count
	total = shelf.bytes.count()
	return total
end 'weighShelf'

function main() returns ExitCode
	print("{weighShelf(Shelf.viaTernary(true))} {weighShelf(Shelf.viaGives())} {weighShelf(Shelf.direct())}\n")
	return 0
end 'main'
```
```stdout
4 4 4
```
```exitcode
0
```

<!-- test: error.a-borrowed-part-through-a-join-is-not-stored-in-a-field -->
A conditional, a `match` expression's `gives` and a direct use that name a borrowed array are not moved into a field the function changes through a `mutates` parameter (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function storeGives(holder Holder, mutates shelf Shelf)
	let got = match holder.slot 'take'
		full(bytes) gives bytes
		empty gives ByteArray.create(0)
	end 'take'
	shelf.bytes = got
end 'storeGives'

function storeFieldTernary(donor Shelf, mutates shelf Shelf, flag bool)
	shelf.bytes = donor.bytes if flag else ByteArray.create(0)
end 'storeFieldTernary'

function storeFieldDirect(donor Shelf, mutates shelf Shelf)
	shelf.bytes = donor.bytes
end 'storeFieldDirect'

function main() returns ExitCode
	let holder = Holder.create()
	var shelf = Shelf.holding(ByteArray.create(0))
	let source = Shelf.holding(ByteArray.create(0))
	storeGives(holder, shelf: shelf)
	storeFieldTernary(source, shelf: shelf, flag: true)
	storeFieldDirect(source, shelf: shelf)
	var total = 0 as Count
	total = shelf.bytes.count()
	print("{total}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:29:21: 'bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:36:22: 'donor.bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'donor.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:40:22: 'donor.bytes' is borrowed, not owned, so it cannot be moved into field 'bytes'; use 'donor.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-payload-moved-out-of-a-local-union-through-a-join-is-stored-in-a-field -->
The payload that `match consumes` moves out of a local union belongs to the arm, so the same three joins store it into a field of a `var` record, and the record owns it.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

function make() returns Slot
	return Slot.full(ByteArray.create(4))
end 'make'

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function weighShelf(shelf Shelf) returns Count
	var total = 0 as Count
	total = shelf.bytes.count()
	return total
end 'weighShelf'

function storeTernary(flag bool) returns Count
	let made = make()
	var shelf = Shelf.holding(ByteArray.create(0))
	match consumes made 'take'
		full(bytes) then shelf.bytes = bytes if flag else ByteArray.create(2)
		empty then print("empty\n")
	end 'take'
	return weighShelf(shelf)
end 'storeTernary'

function storeGives() returns Count
	let made = make()
	var shelf = Shelf.holding(ByteArray.create(0))
	let got = match consumes made 'take'
		full(bytes) gives bytes
		empty gives ByteArray.create(0)
	end 'take'
	shelf.bytes = got
	return weighShelf(shelf)
end 'storeGives'

function storeDirect() returns Count
	let made = make()
	var shelf = Shelf.holding(ByteArray.create(0))
	match consumes made 'take'
		full(bytes) then shelf.bytes = bytes
		empty then print("empty\n")
	end 'take'
	return weighShelf(shelf)
end 'storeDirect'

function insideTernary(flag bool) returns Count
	let made = make()
	var boxed = Shelf.holding(ByteArray.create(0)) as Shelf
	match consumes made 'take'
		full(bytes) then boxed.bytes = bytes if flag else ByteArray.create(2)
		empty then print("empty\n")
	end 'take'
	return weighShelf(boxed)
end 'insideTernary'

function main() returns ExitCode
	print("{storeTernary(true)} {storeGives()} {storeDirect()} {insideTernary(true)}\n")
	return 0
end 'main'
```
```stdout
4 4 4 4
```
```exitcode
0
```

<!-- test: error.a-borrowed-part-through-a-join-is-not-moved-into-a-consuming-parameter -->
A borrowed array, the payload a match over a lent field binds or a field of a lent record, is not moved into a parameter that consumes it, directly or through a conditional or a match expression (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function weigh(consumes bytes ByteArray) returns Count
	return bytes.count()
end 'weigh'

function argTernary(holder Holder, flag bool) returns Count
	match holder.slot 'take'
		full(bytes) then return weigh(bytes if flag else ByteArray.create(0))
		empty then return 0
	end 'take'
end 'argTernary'

function argGives(holder Holder) returns Count
	let got = match holder.slot 'take'
		full(bytes) gives bytes
		empty gives ByteArray.create(0)
	end 'take'
	return weigh(got)
end 'argGives'

function argDirect(holder Holder) returns Count
	match holder.slot 'take'
		full(bytes) then return weigh(bytes)
		empty then return 0
	end 'take'
end 'argDirect'

function argFieldTernary(shelf Shelf, flag bool) returns Count
	return weigh(shelf.bytes if flag else ByteArray.create(0))
end 'argFieldTernary'

function argFieldDirect(shelf Shelf) returns Count
	return weigh(shelf.bytes)
end 'argFieldDirect'

function main() returns ExitCode
	let holder = Holder.create()
	let shelf = Shelf.holding(ByteArray.create(0))
	print("{argTernary(holder, flag: true)} {argGives(holder)} {argDirect(holder)}\n")
	print("{argFieldTernary(shelf, flag: true)} {argFieldDirect(shelf)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:33:33: 'bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:40:21: 'bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:48:33: 'bytes' is borrowed, not owned, so it cannot be moved into parameter 'bytes'; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:54:21: 'shelf.bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'shelf.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:58:21: 'shelf.bytes' is borrowed, not owned, so it cannot be moved into parameter 'bytes'; use 'shelf.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-fresh-isolated-value-through-a-join-reaches-an-isolated-argument -->
The payload a `match consumes` moves out of a local union is owned, so the three joins hand it to a parameter that consumes it without a refusal.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

function make() returns Slot
	return Slot.full(ByteArray.create(4))
end 'make'

function weigh(consumes bytes ByteArray) returns Count
	return bytes.count()
end 'weigh'

function argTernary(flag bool) returns Count
	let made = make()
	match made 'take'
		full(bytes) then return weigh(bytes.clone() if flag else ByteArray.create(2))
		empty then return 0
	end 'take'
end 'argTernary'

function argGives() returns Count
	let made = make()
	let got = match made 'take'
		full(bytes) gives bytes.clone()
		empty gives ByteArray.create(0)
	end 'take'
	return weigh(got)
end 'argGives'

function argDirect() returns Count
	let made = make()
	match made 'take'
		full(bytes) then return weigh(bytes.clone())
		empty then return 0
	end 'take'
end 'argDirect'

function main() returns ExitCode
	print("{argTernary(true)} {argGives()} {argDirect()}\n")
	return 0
end 'main'
```
```stdout
4 4 4
```
```exitcode
0
```

<!-- test: a-payload-moved-out-of-a-local-union-through-a-join-is-returned -->
The payload that `match consumes` moves out of a local union belongs to the arm, so the same three joins return it, and the caller owns it.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

function make() returns Slot
	return Slot.full(ByteArray.create(4))
end 'make'

function mergeTernary(flag bool) returns ByteArray
	let made = make()
	match consumes made 'take'
		full(bytes) then return (bytes if flag else ByteArray.create(2))
		empty then return ByteArray.create(0)
	end 'take'
end 'mergeTernary'

function mergeGives() returns ByteArray
	let made = make()
	let got = match consumes made 'take'
		full(bytes) gives bytes
		empty gives ByteArray.create(0)
	end 'take'
	return got
end 'mergeGives'

function mergeDirect() returns ByteArray
	let made = make()
	match consumes made 'take'
		full(bytes) then return bytes
		empty then return ByteArray.create(0)
	end 'take'
end 'mergeDirect'

function main() returns ExitCode
	print("{mergeTernary(true).count()} {mergeGives().count()} {mergeDirect().count()}\n")
	return 0
end 'main'
```
```stdout
4 4 4
```
```exitcode
0
```

<!-- test: error.a-borrowed-part-through-a-join-is-not-returned -->
A conditional, a `match` expression's `gives` and a direct use that name a borrowed array, the payload a match over a field binds or a field of a borrowed parameter, are not moved into the return value (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function weigh(consumes bytes ByteArray) returns Count
	return bytes.count()
end 'weigh'

function returnTernary(holder Holder, flag bool) returns ByteArray
	match holder.slot 'take'
		full(bytes) then return bytes if flag else ByteArray.create(0)
		empty then return ByteArray.create(0)
	end 'take'
end 'returnTernary'

function returnGives(holder Holder) returns ByteArray
	let got = match holder.slot 'take'
		full(bytes) gives bytes
		empty gives ByteArray.create(0)
	end 'take'
	return got
end 'returnGives'

function returnDirect(holder Holder) returns ByteArray
	match holder.slot 'take'
		full(bytes) then return bytes
		empty then return ByteArray.create(0)
	end 'take'
end 'returnDirect'

function returnFieldTernary(shelf Shelf, flag bool) returns ByteArray
	return shelf.bytes if flag else ByteArray.create(0)
end 'returnFieldTernary'

function returnFieldDirect(shelf Shelf) returns ByteArray
	return shelf.bytes
end 'returnFieldDirect'

function main() returns ExitCode
	let holder = Holder.create()
	let shelf = Shelf.holding(ByteArray.create(0))
	print("{weigh(returnTernary(holder, flag: true))} {weigh(returnGives(holder))} {weigh(returnDirect(holder))}\n")
	print("{weigh(returnFieldTernary(shelf, flag: true))} {weigh(returnFieldDirect(shelf))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:33:27: 'bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:40:21: 'bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:48:27: 'bytes' is borrowed, not owned, so it cannot be moved into the return value; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:54:15: 'shelf.bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'shelf.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:58:15: 'shelf.bytes' is borrowed, not owned, so it cannot be moved into the return value; use 'shelf.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-fresh-isolated-value-through-a-join-reaches-an-isolated-return -->
The payload a `match consumes` moves out of a local union is owned, so a function returns it through the three joins.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

function make() returns Slot
	return Slot.full(ByteArray.create(4))
end 'make'

function weigh(consumes bytes ByteArray) returns Count
	return bytes.count()
end 'weigh'

function returnTernary(flag bool) returns ByteArray
	let made = make()
	match made 'take'
		full(bytes) then return bytes.clone() if flag else ByteArray.create(2)
		empty then return ByteArray.create(0)
	end 'take'
end 'returnTernary'

function returnGives() returns ByteArray
	let made = make()
	let got = match made 'take'
		full(bytes) gives bytes.clone()
		empty gives ByteArray.create(0)
	end 'take'
	return got
end 'returnGives'

function returnDirect() returns ByteArray
	let made = make()
	match made 'take'
		full(bytes) then return bytes.clone()
		empty then return ByteArray.create(0)
	end 'take'
end 'returnDirect'

function main() returns ExitCode
	print("{weigh(returnTernary(true))} {weigh(returnGives())} {weigh(returnDirect())}\n")
	return 0
end 'main'
```
```stdout
4 4 4
```
```exitcode
0
```

<!-- test: error.a-borrowed-part-is-not-moved-into-an-async-calls-consuming-parameter -->
An `async` call moves a consumed argument into the coroutine as a plain call does, so a borrowed array is refused there as at a plain call, directly or through a conditional (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function weigh(consumes bytes ByteArray) returns Count
	return bytes.count()
end 'weigh'

function asyncPayload(holder Holder) returns Count
	match holder.slot 'take'
		full(bytes) then return await async weigh(bytes)
		empty then return 0
	end 'take'
end 'asyncPayload'

function asyncPayloadTernary(holder Holder, flag bool) returns Count
	match holder.slot 'take'
		full(bytes) then return await async weigh(bytes if flag else ByteArray.create(0))
		empty then return 0
	end 'take'
end 'asyncPayloadTernary'

function asyncField(shelf Shelf) returns Count
	return await async weigh(shelf.bytes)
end 'asyncField'

function asyncFieldTernary(shelf Shelf, flag bool) returns Count
	return await async weigh(shelf.bytes if flag else ByteArray.create(0))
end 'asyncFieldTernary'

function main() returns ExitCode
	let holder = Holder.create()
	let shelf = Shelf.holding(ByteArray.create(0))
	print("{asyncPayload(holder)} {asyncPayloadTernary(holder, flag: true)}\n")
	print("{asyncField(shelf)} {asyncFieldTernary(shelf, flag: true)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:33:45: 'bytes' is borrowed, not owned, so it cannot be moved into parameter 'bytes'; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:40:45: 'bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:46:33: 'shelf.bytes' is borrowed, not owned, so it cannot be moved into parameter 'bytes'; use 'shelf.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:50:33: 'shelf.bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'shelf.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.an-async-call-does-not-take-a-borrowed-parameter-for-a-consumed-one -->
`async adopt(p)` hands `p`, which `fromParameter` only borrows, to a parameter that consumes it, which is refused (E3900) as at a plain call.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function adopt(consumes bytes ByteArray) returns Shelf
	return Shelf.holding(bytes)
end 'adopt'

function grow(mutates shelf Shelf)
	shelf.bytes.push(9)
end 'grow'

function fromParameter(p ByteArray) returns Shelf
	return await async adopt(p)
end 'fromParameter'

function main() returns ExitCode
	let mine = ByteArray.create(1)
	var other = fromParameter(mine)
	grow(other)
	print("{mine.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:23:27: 'p' is borrowed, not owned, so it cannot be moved into parameter 'bytes'; use 'p.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-closure-does-not-give-the-borrowed-payload-it-captured -->
A closure borrows what it captures, so its body cannot give a captured payload as its result, alone or in a conditional (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

typealias Maker = function() returns ByteArray

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

function weigh(consumes bytes ByteArray) returns Count
	return bytes.count()
end 'weigh'

function apply(make Maker) returns ByteArray
	return make()
end 'apply'

function captured(holder Holder) returns Count
	match holder.slot 'take'
		full(bytes) then return weigh(apply(function() gives bytes))
		empty then return 0
	end 'take'
end 'captured'

function capturedTernary(holder Holder, flag bool) returns Count
	match holder.slot 'take'
		full(bytes) then return weigh(apply(function() gives bytes if flag else ByteArray.create(0)))
		empty then return 0
	end 'take'
end 'capturedTernary'

function main() returns ExitCode
	let holder = Holder.create()
	print("{captured(holder)} {capturedTernary(holder, flag: true)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:31:56: 'bytes' is borrowed, not owned, so it cannot be moved into the return value; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:38:56: 'bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-borrowed-part-through-a-join-with-a-parameter-arm-is-not-stored-in-a-field -->
A join whose other arm is a consumed parameter or a settled call result still moves the borrowed `a.part` into the result of a conditional, which is refused (E3900) at each of the four stores.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Box
	export var part as ByteArray

	static function holding(consumes part ByteArray) returns Self
		return Self{part: part}
	end 'holding'
end 'Box'

function echo(consumes bytes ByteArray) returns ByteArray
	return bytes
end 'echo'

function storeParameterSecond(a Box, mutates b Box, consumes n ByteArray, c bool)
	b.part = a.part if c else n
end 'storeParameterSecond'

function storeParameterFirst(a Box, mutates b Box, consumes n ByteArray, c bool)
	b.part = n if c else a.part
end 'storeParameterFirst'

function storeSettledSecond(a Box, mutates b Box, c bool)
	b.part = a.part if c else echo(ByteArray.create(0))
end 'storeSettledSecond'

function storeSettledFirst(a Box, mutates b Box, c bool)
	b.part = echo(ByteArray.create(0)) if c else a.part
end 'storeSettledFirst'

function main() returns ExitCode
	let a = Box.holding(ByteArray.create(0))
	var b = Box.holding(ByteArray.create(0))
	storeParameterSecond(a, b: b, n: ByteArray.create(0), c: true)
	storeParameterFirst(a, b: b, n: ByteArray.create(0), c: true)
	storeSettledSecond(a, b: b, c: true)
	storeSettledFirst(a, b: b, c: true)
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:19:13: 'a.part' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'a.part.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:23:25: 'a.part' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'a.part.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:27:13: 'a.part' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'a.part.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:31:49: 'a.part' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'a.part.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-consumed-parameter-and-a-fresh-value-through-a-join-reach-a-field-store -->
With a fresh array on the other arm, a join whose arm is a consumed parameter or a call result that consumes its argument reaches the field of a `mutates` record, which then owns what it received.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Box
	export var part as ByteArray

	static function holding(consumes part ByteArray) returns Self
		return Self{part: part}
	end 'holding'
end 'Box'

function echo(consumes bytes ByteArray) returns ByteArray
	return bytes
end 'echo'

function storeParameterSecond(mutates b Box, consumes n ByteArray, c bool)
	b.part = ByteArray.create(3) if c else n
end 'storeParameterSecond'

function storeParameterFirst(mutates b Box, consumes n ByteArray, c bool)
	b.part = n if c else ByteArray.create(3)
end 'storeParameterFirst'

function storeSettledSecond(mutates b Box, c bool)
	b.part = ByteArray.create(1) if c else echo(ByteArray.create(3))
end 'storeSettledSecond'

function storeSettledFirst(mutates b Box, c bool)
	b.part = echo(ByteArray.create(3)) if c else ByteArray.create(1)
end 'storeSettledFirst'

function weighBox(box Box) returns Count
	var total = 0 as Count
	total = box.part.count()
	return total
end 'weighBox'

function main() returns ExitCode
	var b = Box.holding(ByteArray.create(0))
	storeParameterSecond(b, n: ByteArray.create(5), c: true)
	let one = weighBox(b)
	storeParameterSecond(b, n: ByteArray.create(5), c: false)
	let two = weighBox(b)
	storeParameterFirst(b, n: ByteArray.create(5), c: true)
	let three = weighBox(b)
	storeParameterFirst(b, n: ByteArray.create(5), c: false)
	let four = weighBox(b)
	storeSettledSecond(b, c: true)
	let five = weighBox(b)
	storeSettledSecond(b, c: false)
	let six = weighBox(b)
	storeSettledFirst(b, c: true)
	let seven = weighBox(b)
	storeSettledFirst(b, c: false)
	let eight = weighBox(b)
	print("{one} {two} {three} {four} {five} {six} {seven} {eight}\n")
	return 0
end 'main'
```
```stdout
3 5 5 3 1 3 3 1
```
```exitcode
0
```

<!-- test: error.a-borrowed-part-is-not-moved-into-a-union-payload -->
The payload of a union case is a field of the new value: a borrowed array given to its constructor, bare, as a field or through a conditional, is refused (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function rewrap(holder Holder, mutates other Holder)
	match holder.slot 'take'
		full(bytes) then other.slot = Slot.full(bytes)
		empty then print("empty\n")
	end 'take'
end 'rewrap'

function wrapField(shelf Shelf) returns Slot
	return Slot.full(shelf.bytes)
end 'wrapField'

function wrapTernary(shelf Shelf, flag bool) returns Slot
	return Slot.full(shelf.bytes if flag else ByteArray.create(0))
end 'wrapTernary'

function main() returns ExitCode
	let holder = Holder.create()
	var other = Holder.create()
	let shelf = Shelf.holding(ByteArray.create(0))
	rewrap(holder, other: other)
	_ = wrapField(shelf)
	_ = wrapTernary(shelf, flag: true)
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:29:43: 'bytes' is borrowed, not owned, so it cannot be moved into field 'bytes'; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:35:25: 'shelf.bytes' is borrowed, not owned, so it cannot be moved into field 'bytes'; use 'shelf.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:39:25: 'shelf.bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'shelf.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-borrowed-part-is-not-moved-into-the-fallback-of-a-try -->
The fallback of `try ... otherwise` is a second arm of the value, so a borrowed array given as the fallback is not moved into the result (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

enum MakeError implements Error
	refused
end 'MakeError'

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function makeOrFail(flag bool) returns ByteArray throws MakeError
	if flag 'refuse'
		throw MakeError.refused
	end 'refuse'
	return ByteArray.create(1)
end 'makeOrFail'

function weigh(consumes bytes ByteArray) returns Count
	return bytes.count()
end 'weigh'

function storeOtherwiseField(donor Shelf, mutates shelf Shelf, flag bool)
	shelf.bytes = try makeOrFail(flag) otherwise donor.bytes
end 'storeOtherwiseField'

function argOtherwiseField(donor Shelf, flag bool) returns Count
	return weigh(try makeOrFail(flag) otherwise donor.bytes)
end 'argOtherwiseField'

function main() returns ExitCode
	let donor = Shelf.holding(ByteArray.create(0))
	var shelf = Shelf.holding(ByteArray.create(0))
	storeOtherwiseField(donor, shelf: shelf, flag: true)
	print("{argOtherwiseField(donor, flag: true)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:30:53: 'donor.bytes' is borrowed, not owned, so it cannot be moved into the result of a 'try'; use 'donor.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:34:52: 'donor.bytes' is borrowed, not owned, so it cannot be moved into the result of a 'try'; use 'donor.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-borrowed-part-in-the-middle-arm-of-a-match-expression-is-not-moved -->
A `match` expression joins all its arms, so a borrowed array on its middle arm alone, between two fresh arms, is not moved into the result (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

enum Mode
	first
	second
	third
end 'Mode'

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function weigh(consumes bytes ByteArray) returns Count
	return bytes.count()
end 'weigh'

function storeMiddle(donor Shelf, mutates shelf Shelf, mode Mode)
	shelf.bytes = match mode 'pick'
		first gives ByteArray.create(0)
		second gives donor.bytes
		third gives ByteArray.create(1)
	end 'pick'
end 'storeMiddle'

function argMiddle(donor Shelf, mode Mode) returns Count
	let hoisted31 = match mode 'pick'
		first gives ByteArray.create(0)
		second gives donor.bytes
		third gives ByteArray.create(1)
	end 'pick'
	return weigh(hoisted31)
end 'argMiddle'

function returnMiddle(donor Shelf, mode Mode) returns ByteArray
	return match mode 'pick'
		first gives ByteArray.create(0)
		second gives donor.bytes
		third gives ByteArray.create(1)
	end 'pick'
end 'returnMiddle'

function main() returns ExitCode
	let donor = Shelf.holding(ByteArray.create(0))
	var shelf = Shelf.holding(ByteArray.create(0))
	storeMiddle(donor, shelf: shelf, mode: Mode.second)
	print("{argMiddle(donor, mode: Mode.second)} {weigh(returnMiddle(donor, mode: Mode.second))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:27:22: 'donor.bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'donor.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:35:22: 'donor.bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'donor.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:44:22: 'donor.bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'donor.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-closure-built-by-a-closure-does-not-give-a-borrowed-payload -->
A closure that builds another closure over a borrowed payload captures that payload by borrow, so the inner closure cannot give it (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

typealias Maker = function() returns ByteArray

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

function weigh(consumes bytes ByteArray) returns Count
	return bytes.count()
end 'weigh'

function apply(make Maker) returns ByteArray
	return make()
end 'apply'

function nested(holder Holder) returns Count
	match holder.slot 'take'
		full(bytes) then return weigh(apply(function() gives apply(function() gives bytes)))
		empty then return 0
	end 'take'
end 'nested'

function main() returns ExitCode
	let holder = Holder.create()
	print("{nested(holder)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:31:79: 'bytes' is borrowed, not owned, so it cannot be moved into the return value; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.an-isolated-local-moved-by-an-async-call-in-a-loop-is-used-after-move -->
An `async` call moves its consumed argument into the coroutine, so the same local handed to it again on a later lap, or read after the call, is a use of a moved value.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function weigh(consumes bytes ByteArray) returns Count
	return bytes.count()
end 'weigh'

function inLoop(rounds Count) returns Count
	let mine = ByteArray.create(2) as ByteArray
	var total = 0 as Count
	var lap = 0 as Count
	while lap < rounds 'each'
		total = try total + await async weigh(mine) otherwise panic("out of range")
		lap = lap + 1
	end 'each'
	return total
end 'inLoop'

function afterCall() returns Count
	let mine = ByteArray.create(2) as ByteArray
	let total = await async weigh(mine)
	return try total + mine.count() otherwise panic("out of range")
end 'afterCall'

function main() returns ExitCode
	print("{inLoop(2)} {afterCall()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-soundness/error.an-isolated-local-moved-by-an-async-call-in-a-loop-is-used-after-move.maxon:15:41: use of moved value 'mine': it was moved in an earlier iteration of this loop; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3102: specs/regions-soundness/error.an-isolated-local-moved-by-an-async-call-in-a-loop-is-used-after-move.maxon:24:21: use of moved value 'mine': its ownership moved to parameter 'bytes'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-borrowed-part-is-not-moved-into-a-service-message -->
A service message's consumed argument crosses to the service, so a borrowed array sent as one, bare, parenthesized or through a conditional, is refused (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

service Keeper has stopPolicy Drain
	var held as Count

	static function create() returns Self
		return Self{held: 0}
	end 'create'

	export function keep(mutates self, consumes bytes ByteArray) returns Count
		self.held = try self.held + bytes.count() otherwise panic("out of range")
		return self.held
	end 'keep'
end 'Keeper'

function sendPayload(keeper Keeper.handle, holder Holder) returns Count
	match holder.slot 'take'
		full(bytes) then return try await keeper.keep((bytes)) otherwise 0
		empty then return 0
	end 'take'
end 'sendPayload'

function sendField(keeper Keeper.handle, donor Shelf) returns Count
	return try await keeper.keep(donor.bytes) otherwise 0
end 'sendField'

function sendTernary(keeper Keeper.handle, donor Shelf, flag bool) returns Count
	return try await keeper.keep(donor.bytes if flag else ByteArray.create(0)) otherwise 0
end 'sendTernary'

function main() returns ExitCode
	let keeper = spawn Keeper.create()
	let holder = Holder.create()
	let donor = Shelf.holding(ByteArray.create(0))
	print("{sendPayload(keeper, holder: holder)} {sendField(keeper, donor: donor)} {sendTernary(keeper, donor: donor, flag: true)}\n")
	keeper.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:42:50: 'bytes' is borrowed, not owned, so it cannot be moved into parameter 'bytes'; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:48:37: 'donor.bytes' is borrowed, not owned, so it cannot be moved into parameter 'bytes'; use 'donor.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:52:37: 'donor.bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'donor.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-borrowed-part-is-not-the-replacement-of-an-exchange -->
The replacement an `exchange` stores into a field is consumed, so a borrowed array given as the replacement, bare or through a conditional, is refused (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function weigh(consumes bytes ByteArray) returns Count
	return bytes.count()
end 'weigh'

function swapField(donor Shelf, mutates shelf Shelf) returns Count
	return weigh(exchange(shelf.bytes, value: donor.bytes))
end 'swapField'

function swapTernary(donor Shelf, mutates shelf Shelf, flag bool) returns Count
	return weigh(exchange(shelf.bytes, value: (donor.bytes if flag else ByteArray.create(0))))
end 'swapTernary'

function main() returns ExitCode
	let donor = Shelf.holding(ByteArray.create(0))
	var shelf = Shelf.holding(ByteArray.create(0))
	print("{swapField(donor, shelf: shelf)} {swapTernary(donor, shelf: shelf, flag: true)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:19:50: 'donor.bytes' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'donor.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:23:51: 'donor.bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'donor.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-borrowed-part-is-not-frozen -->
`freeze` consumes its operand, so a borrowed array, bare, as a field or through a conditional, cannot be frozen while its owner still holds it (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function freezePayload(holder Holder) returns frozen with ByteArray
	match holder.slot 'take'
		full(bytes) then return freeze(bytes)
		empty then return freeze(ByteArray.create(0))
	end 'take'
end 'freezePayload'

function freezeField(donor Shelf) returns frozen with ByteArray
	return freeze(donor.bytes)
end 'freezeField'

function freezeTernary(donor Shelf, flag bool) returns frozen with ByteArray
	return freeze(donor.bytes if flag else ByteArray.create(0))
end 'freezeTernary'

function main() returns ExitCode
	let holder = Holder.create()
	let donor = Shelf.holding(ByteArray.create(0))
	print("{freezePayload(holder).count()} {freezeField(donor).count()} {freezeTernary(donor, flag: true).count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:29:34: 'bytes' is borrowed, not owned, so it cannot be moved into parameter 'x'; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:35:22: 'donor.bytes' is borrowed, not owned, so it cannot be moved into parameter 'x'; use 'donor.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:39:22: 'donor.bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'donor.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-borrowed-part-is-not-moved-into-a-tuple -->
A tuple element owns what it holds, so a borrowed array placed in a tuple literal, kept whole or destructured, is refused (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function weigh(consumes bytes ByteArray) returns Count
	return bytes.count()
end 'weigh'

function viaTuple(donor Shelf) returns Count
	let pair = (donor.bytes, true)
	return weigh(pair.0)
end 'viaTuple'

function viaDestructure(donor Shelf) returns Count
	let (got, _) = (donor.bytes, true)
	return weigh(got)
end 'viaDestructure'

function main() returns ExitCode
	let donor = Shelf.holding(ByteArray.create(0))
	print("{viaTuple(donor)} {viaDestructure(donor)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:19:20: 'donor.bytes' is borrowed, not owned, so it cannot be moved into field '0'; use 'donor.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:24:24: 'donor.bytes' is borrowed, not owned, so it cannot be moved into field '0'; use 'donor.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-borrowed-part-is-not-moved-into-a-variable-in-a-loop -->
A variable reassigned on a loop's back edge owns each value assigned to it, so a borrowed array assigned to it, bare or through a conditional, is refused where it is assigned (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function weigh(consumes bytes ByteArray) returns Count
	return bytes.count()
end 'weigh'

function loopBare(donor Shelf, rounds Count) returns Count
	var cur = ByteArray.create(0) as ByteArray
	var total = 0 as Count
	var lap = 0 as Count
	while lap < rounds 'each'
		total = try total + weigh(cur) otherwise panic("out of range")
		cur = donor.bytes
		lap = lap + 1
	end 'each'
	return total
end 'loopBare'

function loopTernary(donor Shelf, rounds Count) returns Count
	var cur = ByteArray.create(0) as ByteArray
	var total = 0 as Count
	var lap = 0 as Count
	while lap < rounds 'each'
		total = try total + weigh(cur) otherwise panic("out of range")
		cur = donor.bytes if lap > 0 else ByteArray.create(1)
		lap = lap + 1
	end 'each'
	return total
end 'loopTernary'

function main() returns ExitCode
	let donor = Shelf.holding(ByteArray.create(0))
	print("{loopBare(donor, rounds: 2)} {loopTernary(donor, rounds: 2)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:24:15: 'donor.bytes' is borrowed, not owned, so it cannot be moved into variable 'cur'; use 'donor.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:36:15: 'donor.bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'donor.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-borrowed-part-is-not-moved-into-a-parameter-that-keeps-it -->
A parameter that its callee keeps in a record is taken `consumes`, and a helper that hands back its argument returns it `borrowed`, so a borrowed array given to the first, or passed through the second into a return value, is refused (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

type Pair
	export var a as ByteArray

	static function holding(consumes a ByteArray) returns Self
		return Self{a: a}
	end 'holding'
end 'Pair'

function echo(bytes ByteArray) returns borrowed ByteArray
	return bytes
end 'echo'

function keepPayload(holder Holder) returns Pair
	match holder.slot 'take'
		full(bytes) then return Pair.holding(bytes)
		empty then return Pair.holding(ByteArray.create(0))
	end 'take'
end 'keepPayload'

function keepField(donor Shelf) returns Pair
	return Pair.holding(donor.bytes)
end 'keepField'

function echoField(donor Shelf) returns ByteArray
	return echo(donor.bytes)
end 'echoField'

function main() returns ExitCode
	let holder = Holder.create()
	let donor = Shelf.holding(ByteArray.create(0))
	var one = keepPayload(holder)
	one.a.push(1)
	var two = keepField(donor)
	two.a.push(1)
	var three = echoField(donor)
	three.push(1)
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:41:40: 'bytes' is borrowed, not owned, so it cannot be moved into parameter 'a'; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:47:28: 'donor.bytes' is borrowed, not owned, so it cannot be moved into parameter 'a'; use 'donor.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:51:9: 'echo' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-borrowed-part-through-a-generic-identity-is-not-moved -->
A generic function that hands back its argument returns it `borrowed`, so its result is a place that is not moved into a parameter or a field (E3900).

```maxon
typealias Tally = int(0 to 1024)

type Blob
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Blob'

union Crate
	full(blob Blob)
	empty
end 'Crate'

type Holder
	export var crate as Crate

	static function create() returns Self
		return Self{crate: Crate.full(Blob.create(1))}
	end 'create'
end 'Holder'

type Shelf
	export var blob as Blob

	static function holding(consumes blob Blob) returns Self
		return Self{blob: blob}
	end 'holding'
end 'Shelf'

function ident(x T) uses T returns borrowed T
	return x
end 'ident'

function weigh(consumes blob Blob) returns Tally
	return blob.n
end 'weigh'

function viaGeneric(holder Holder) returns Tally
	match holder.crate 'take'
		full(blob) then return weigh(ident(blob))
		empty then return 0
	end 'take'
end 'viaGeneric'

function viaGenericField(donor Shelf, mutates shelf Shelf)
	shelf.blob = ident(donor.blob)
end 'viaGenericField'

function main() returns ExitCode
	let holder = Holder.create()
	let donor = Shelf.holding(Blob.create(2))
	var shelf = Shelf.holding(Blob.create(3))
	print("{viaGeneric(holder)}\n")
	viaGenericField(donor, shelf: shelf)
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:43:32: 'ident' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into parameter 'blob'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:49:15: 'ident' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into field 'blob'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-result-through-an-interface-or-a-closure-that-borrows-is-not-moved -->
A call through an interface value whose requirement returns `borrowed` gives a place, which is not moved into a field, and a closure whose body gives a value it only captured is refused (E3900).

```maxon
typealias Tally = int(0 to 1024)

type Blob
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Blob'

typealias Maker = function() returns Blob

interface Source
	function make(mutates self) returns borrowed Blob
end 'Source'

type Pantry implements Source
	var stock as Blob

	static function create() returns Self
		return Self{stock: Blob.create(2)}
	end 'create'

	function make(mutates self) returns borrowed Blob
		return self.stock
	end 'make'
end 'Pantry'

type Shelf
	export var blob as Blob

	static function holding(consumes blob Blob) returns Self
		return Self{blob: blob}
	end 'holding'
end 'Shelf'

function storeFromMaker(make Maker, mutates shelf Shelf)
	shelf.blob = make()
end 'storeFromMaker'

function storeFromSource(mutates source Source, mutates shelf Shelf)
	shelf.blob = source.make()
end 'storeFromSource'

function main() returns ExitCode
	let mine = Blob.create(1)
	var pantry = Pantry.create() as Source
	var shelf = Shelf.holding(Blob.create(0))
	storeFromMaker(function() gives mine, shelf: shelf)
	storeFromSource(pantry, shelf: shelf)
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:43:22: 'make' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into field 'blob'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:50:34: 'mine' is borrowed, not owned, so it cannot be moved into the return value; use 'mine.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-borrowed-part-is-refused-alike-whether-its-helper-is-declared-before-or-after -->
Whether a helper is declared before or after its caller does not change the refusal: a borrowed array given to a consuming parameter, through a conditional, or handed back by a `borrowed` helper into a consuming parameter is refused by a plain or an `async` call (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function echoEarly(bytes ByteArray) returns borrowed ByteArray
	return bytes
end 'echoEarly'

function weighEarly(consumes bytes ByteArray) returns Count
	return bytes.count()
end 'weighEarly'

function asyncEarly(holder Holder) returns Count
	match holder.slot 'take'
		full(bytes) then return await async weighEarly(bytes)
		empty then return 0
	end 'take'
end 'asyncEarly'

function asyncLate(holder Holder) returns Count
	match holder.slot 'take'
		full(bytes) then return await async weighLate(bytes)
		empty then return 0
	end 'take'
end 'asyncLate'

function plainEarlyTernary(donor Shelf, flag bool) returns Count
	return weighEarly(donor.bytes if flag else ByteArray.create(0))
end 'plainEarlyTernary'

function plainLateTernary(donor Shelf, flag bool) returns Count
	return weighLate(donor.bytes if flag else ByteArray.create(0))
end 'plainLateTernary'

function asyncEarlyEcho(holder Holder) returns Count
	match holder.slot 'take'
		full(bytes) then return await async weighEarly(echoEarly(bytes))
		empty then return 0
	end 'take'
end 'asyncEarlyEcho'

function asyncLateEcho(holder Holder) returns Count
	match holder.slot 'take'
		full(bytes) then return await async weighLate(echoLate(bytes))
		empty then return 0
	end 'take'
end 'asyncLateEcho'

function main() returns ExitCode
	let holder = Holder.create()
	let donor = Shelf.holding(ByteArray.create(0))
	print("{asyncEarly(holder)} {asyncLate(holder)} {plainEarlyTernary(donor, flag: true)} {plainLateTernary(donor, flag: true)}\n")
	print("{asyncEarlyEcho(holder)} {asyncLateEcho(holder)}\n")
	return 0
end 'main'

function echoLate(bytes ByteArray) returns borrowed ByteArray
	return bytes
end 'echoLate'

function weighLate(consumes bytes ByteArray) returns Count
	return bytes.count()
end 'weighLate'
```
```maxoncstderr
error E3900: <fragment>:37:50: 'bytes' is borrowed, not owned, so it cannot be moved into parameter 'bytes'; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:44:49: 'bytes' is borrowed, not owned, so it cannot be moved into parameter 'bytes'; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:50:26: 'donor.bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'donor.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:54:25: 'donor.bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'donor.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:59:50: 'echoEarly' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into parameter 'bytes'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:66:49: 'echoLate' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into parameter 'bytes'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-field-of-a-borrowed-record-is-not-moved-into-a-variable-a-field-or-a-return -->
A field of the record that a lent field holds is not moved into a variable, into a field or into a return value (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(0)}
	end 'create'
end 'Blob'

type Crate
	export var blob as Blob

	static function holding(consumes blob Blob) returns Self
		return Self{blob: blob}
	end 'holding'
end 'Crate'

type Pair
	export var a as ByteArray

	static function holding(consumes a ByteArray) returns Self
		return Self{a: a}
	end 'holding'
end 'Pair'

function bindDeep(crate Crate) returns Count
	var d = crate.blob.data
	d.push(1)
	return d.count()
end 'bindDeep'

function storeDeep(crate Crate, mutates pair Pair)
	pair.a = crate.blob.data
end 'storeDeep'

function returnDeep(crate Crate) returns ByteArray
	return crate.blob.data
end 'returnDeep'

function main() returns ExitCode
	let crate = Crate.holding(Blob.create())
	var pair = Pair.holding(ByteArray.create(0))
	storeDeep(crate, pair: pair)
	print("{bindDeep(crate)} {returnDeep(crate).count()} {pair.a.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:31:21: 'crate.blob.data' is borrowed, not owned, so it cannot be moved into variable 'd'; use 'crate.blob.data.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:37:22: 'crate.blob.data' is borrowed, not owned, so it cannot be moved into field 'a'; use 'crate.blob.data.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:41:20: 'crate.blob.data' is borrowed, not owned, so it cannot be moved into the return value; use 'crate.blob.data.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.an-element-got-from-a-lent-array-is-not-returned -->
`get` returns a place of the array, so an element read through a lent record's array field is not moved into a return value (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias BlobArray = Array with Blob

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(0)}
	end 'create'
end 'Blob'

type Bin
	export var blobs as BlobArray

	static function holding(consumes blobs BlobArray) returns Self
		return Self{blobs: blobs}
	end 'holding'
end 'Bin'

function returnByGet(bin Bin) returns Blob
	return try bin.blobs.get(0) otherwise Blob.create()
end 'returnByGet'

function main() returns ExitCode
	let bin = Bin.holding(BlobArray.create(0))
	print("{returnByGet(bin).data.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:25:9: 'get' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-closure-does-not-give-a-borrowed-field-it-captured -->
A closure whose body gives a field of a lent record, returned through a call or bound to a variable, is refused in its body (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Maker = function() returns ByteArray

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function apply(make Maker) returns ByteArray
	return make()
end 'apply'

function leakField(donor Shelf) returns ByteArray
	return apply(function() gives donor.bytes)
end 'leakField'

function bindField(donor Shelf) returns Count
	var got = apply(function() gives donor.bytes)
	got.push(1)
	return got.count()
end 'bindField'

function main() returns ExitCode
	let donor = Shelf.holding(ByteArray.create(0))
	print("{leakField(donor).count()} {bindField(donor)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:21:38: 'donor.bytes' is borrowed, not owned, so it cannot be moved into the return value; use 'donor.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:25:41: 'donor.bytes' is borrowed, not owned, so it cannot be moved into the return value; use 'donor.bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-borrowed-result-of-a-helper-is-refused-alike-whichever-order-it-is-declared -->
A helper that hands back a field of its parameter returns it `borrowed`, so its result is not moved into a field, a consuming parameter or a return value, whether the helper is declared before its caller or after (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Box
	export var plain as ByteArray
	export var part as ByteArray

	static function create() returns Self
		return Self{plain: ByteArray.create(0), part: ByteArray.create(0)}
	end 'create'
end 'Box'

function takeEarly(b Box) returns borrowed ByteArray
	return b.plain
end 'takeEarly'

function weigh(consumes bytes ByteArray) returns Count
	return bytes.count()
end 'weigh'

function storeEarly(src Box, mutates dst Box)
	dst.part = takeEarly(src)
end 'storeEarly'

function storeLate(src Box, mutates dst Box)
	dst.part = takeLate(src)
end 'storeLate'

function argEarly(src Box) returns Count
	return weigh(takeEarly(src))
end 'argEarly'

function argLate(src Box) returns Count
	return weigh(takeLate(src))
end 'argLate'

function giveEarly(src Box) returns ByteArray
	return takeEarly(src)
end 'giveEarly'

function giveLate(src Box) returns ByteArray
	return takeLate(src)
end 'giveLate'

function main() returns ExitCode
	let src = Box.create()
	var dst = Box.create()
	storeEarly(src, dst: dst)
	storeLate(src, dst: dst)
	print("{argEarly(src)} {argLate(src)} {weigh(giveEarly(src))} {weigh(giveLate(src))}\n")
	return 0
end 'main'

function takeLate(b Box) returns borrowed ByteArray
	return b.plain
end 'takeLate'
```
```maxoncstderr
error E3900: <fragment>:24:13: 'takeEarly' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into field 'part'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:28:13: 'takeLate' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into field 'part'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:32:15: 'takeEarly' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into parameter 'bytes'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:36:15: 'takeLate' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into parameter 'bytes'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:40:9: 'takeEarly' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:44:9: 'takeLate' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.an-element-of-a-lent-array-is-not-moved-out-of-a-for-loop -->
An element a `for` loop over a lent array field hands out is borrowed, so it is not given to a consuming parameter or stored in a field outside (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias BlobArray = Array with Blob

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(0)}
	end 'create'
end 'Blob'

type Bin
	export var blobs as BlobArray

	static function holding(consumes blobs BlobArray) returns Self
		return Self{blobs: blobs}
	end 'holding'
end 'Bin'

type Pocket
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Pocket'

function keepByFor(bin Bin, mutates keep BlobArray)
	for blob in bin.blobs 'each'
		keep.push(blob)
	end 'each'
end 'keepByFor'

function storeByFor(bin Bin, mutates pocket Pocket)
	for blob in bin.blobs 'each'
		pocket.blob = blob
	end 'each'
end 'storeByFor'

function main() returns ExitCode
	var blobs = BlobArray.create(0) as BlobArray
	blobs.push(Blob.create())
	let bin = Bin.holding(blobs)
	var keep = BlobArray.create(0)
	var pocket = Pocket.create()
	keepByFor(bin, keep: keep)
	storeByFor(bin, pocket: pocket)
	print("{keep.count()} {pocket.blob.data.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:34:13: 'blob' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'blob.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:40:17: 'blob' is borrowed, not owned, so it cannot be moved into field 'blob'; use 'blob.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-for-loop-over-an-isolated-array-field-hands-out-copies-and-values -->
The same loops compile when what leaves the field is a copy or a value: a `.clone()` of each element pushed into a plain array or stored into a plain field, and a count summed into a local.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias BlobArray = Array with Blob

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(0)}
	end 'create'
end 'Blob'

type Bin
	export var blobs as BlobArray

	static function holding(consumes blobs BlobArray) returns Self
		return Self{blobs: blobs}
	end 'holding'
end 'Bin'

type Pocket
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Pocket'

function keepByFor(bin Bin, mutates keep BlobArray)
	for blob in bin.blobs 'each'
		keep.push(blob.clone())
	end 'each'
end 'keepByFor'

function storeByFor(bin Bin, mutates pocket Pocket)
	for blob in bin.blobs 'each'
		pocket.blob = blob.clone()
	end 'each'
end 'storeByFor'

function weighByFor(bin Bin) returns Count
	var total = 0 as Count
	for blob in bin.blobs 'each'
		total = try total + 1 + blob.data.count() otherwise panic("out of range")
	end 'each'
	return total
end 'weighByFor'

function main() returns ExitCode
	var blobs = BlobArray.create(0) as BlobArray
	blobs.push(Blob.create())
	let bin = Bin.holding(blobs)
	var keep = BlobArray.create(0)
	var pocket = Pocket.create()
	keepByFor(bin, keep: keep)
	storeByFor(bin, pocket: pocket)
	print("{keep.count()} {pocket.blob.data.count()} {weighByFor(bin)}\n")
	return 0
end 'main'
```
```stdout
1 0 1
```
```exitcode
0
```

<!-- test: error.a-closure-over-a-borrowed-payload-is-not-given-away-or-returned -->
A closure that captures a payload bound by a match over a lent field cannot give the payload, and cannot itself be returned (E3900, E3925).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

typealias Maker = function() returns ByteArray

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

function apply(make Maker) returns ByteArray
	return make()
end 'apply'

function returnResult(holder Holder) returns ByteArray
	match holder.slot 'take'
		full(bytes) then return apply(function() gives bytes)
		empty then return ByteArray.create(0)
	end 'take'
end 'returnResult'

function returnClosure(holder Holder) returns Maker
	match holder.slot 'take'
		full(bytes) then return function() gives bytes
		empty then return function() gives ByteArray.create(0)
	end 'take'
end 'returnClosure'

function main() returns ExitCode
	let holder = Holder.create()
	var first = returnResult(holder)
	first.push(1)
	let made = returnClosure(holder)
	var second = made()
	second.push(3)
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:27:50: 'bytes' is borrowed, not owned, so it cannot be moved into the return value; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3925: <fragment>:34:27: this function value borrows 'bytes', which it captured, so it cannot be moved into the return value: it could outlive the borrow; clone the value into a local first ('let copy = bytes.clone()') and capture that, or pass the value to the function value's call as an argument instead
error E3900: <fragment>:34:44: 'bytes' is borrowed, not owned, so it cannot be moved into the return value; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-closure-over-a-payload-moved-out-of-a-local-union-gives-a-copy -->
A payload moved out of an owned local union is captured by a closure that gives a copy of it, and the copy is returned, stored in a `mutates` record, handed back by a returned closure and called through a field, each as a value of its own.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

typealias Maker = function() returns ByteArray

type Pair
	export var a as ByteArray
	export var make as Maker

	static function create() returns Self
		return Self{a: ByteArray.create(0), make: function() gives ByteArray.create(0)}
	end 'create'
end 'Pair'

function makeSlot() returns Slot
	return Slot.full(ByteArray.create(2))
end 'makeSlot'

function apply(make Maker) returns ByteArray
	return make()
end 'apply'

function returnResult() returns ByteArray
	let made = makeSlot()
	match consumes made 'take'
		full(bytes) then return apply(function() gives bytes.clone())
		empty then return ByteArray.create(0)
	end 'take'
end 'returnResult'

function storeResult(mutates pair Pair)
	let made = makeSlot()
	match consumes made 'take'
		full(bytes) then pair.a = apply(function() gives bytes.clone())
		empty then print("empty\n")
	end 'take'
end 'storeResult'

function returnClosure() returns Maker
	let made = makeSlot()
	match consumes made 'take'
		full(bytes) then return function() gives bytes.clone()
		empty then return function() gives ByteArray.create(0)
	end 'take'
end 'returnClosure'

function storeClosure(mutates pair Pair)
	let made = makeSlot()
	match consumes made 'take'
		full(bytes) then pair.make = function() gives bytes.clone()
		empty then print("empty\n")
	end 'take'
end 'storeClosure'

function main() returns ExitCode
	var pair = Pair.create()
	var one = returnResult()
	one.push(1)
	storeResult(pair)
	pair.a.push(2)
	var two = returnClosure()()
	two.push(3)
	storeClosure(pair)
	var three = pair.make()
	three.push(4)
	print("{one.count()} {pair.a.count()} {two.count()} {three.count()}\n")
	return 0
end 'main'
```
```stdout
3 3 3 3
```
```exitcode
0
```

<!-- test: error.a-borrowed-part-is-not-stored-in-a-field-or-a-variable -->
A part of a lent record is not moved into a field or into a variable (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Shelf
	export var part as ByteArray
	export var plain as ByteArray

	static function create() returns Self
		return Self{part: ByteArray.create(0), plain: ByteArray.create(0)}
	end 'create'
end 'Shelf'

function storeIntoField(mutates shelf Shelf)
	shelf.plain = shelf.part
end 'storeIntoField'

function reassignVariable(shelf Shelf) returns Count
	var held = ByteArray.create(0)
	held = shelf.part
	return held.count()
end 'reassignVariable'

function main() returns ExitCode
	var shelf = Shelf.create()
	storeIntoField(shelf)
	print("{reassignVariable(shelf)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:16:22: 'shelf.part' is borrowed, not owned, so it cannot be moved into field 'plain'; use 'shelf.part.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:21:15: 'shelf.part' is borrowed, not owned, so it cannot be moved into variable 'held'; use 'shelf.part.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-part-taken-out-of-a-holder-by-exchange-reaches-a-field-and-a-variable -->
A part taken out of a holder by `exchange` is owned by the taker, so it is stored in a field of a `mutates` record and assigned to a variable.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Shelf
	export var part as ByteArray
	export var plain as ByteArray

	static function create() returns Self
		return Self{part: ByteArray.create(2), plain: ByteArray.create(0)}
	end 'create'
end 'Shelf'

function storeIntoField(mutates shelf Shelf)
	let taken = exchange(shelf.part, value: ByteArray.create(0))
	shelf.plain = taken
end 'storeIntoField'

function reassignVariable(mutates shelf Shelf) returns Count
	var held = ByteArray.create(0)
	let taken = exchange(shelf.part, value: ByteArray.create(0))
	held = taken
	return held.count()
end 'reassignVariable'

function main() returns ExitCode
	var shelf = Shelf.create()
	storeIntoField(shelf)
	print("{shelf.plain.count()} {reassignVariable(shelf)}\n")
	return 0
end 'main'
```
```stdout
2 0
```
```exitcode
0
```

<!-- test: error.an-element-from-an-iterator-over-a-lent-array-is-not-moved-out -->
An element an iterator over a lent array field hands out, by `current` or by a loop, is a place that is not moved into a consuming parameter (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias BlobArray = Array with Blob

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(0)}
	end 'create'
end 'Blob'

type Bin
	export var blobs as BlobArray

	static function holding(consumes blobs BlobArray) returns Self
		return Self{blobs: blobs}
	end 'holding'
end 'Bin'

function keepByIterator(bin Bin, mutates keep BlobArray)
	let it = try bin.blobs.createIterator() otherwise return
	keep.push(it.current())
end 'keepByIterator'

function keepByPairs(bin Bin, mutates keep BlobArray)
	for (_, blob) in bin.blobs.enumerated() 'each'
		keep.push(blob)
	end 'each'
end 'keepByPairs'

function main() returns ExitCode
	var blobs = BlobArray.create(0) as BlobArray
	blobs.push(Blob.create())
	let bin = Bin.holding(blobs)
	var keep = BlobArray.create(0)
	keepByIterator(bin, keep: keep)
	keepByPairs(bin, keep: keep)
	print("{keep.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:26:15: 'current' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into parameter 'value'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:31:13: 'blob' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'blob.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.an-element-of-a-lent-list-or-map-is-not-moved-out -->
An element a `for` loop over a lent `List` or `Map` field hands out, and a `get` of the map, is not moved into a consuming parameter or returned (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias BlobArray = Array with Blob

typealias BlobList = List with Blob

typealias BlobMap = Map with (String, Blob)

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(0)}
	end 'create'
end 'Blob'

type Bin
	export var list as BlobList
	export var index as BlobMap

	static function create() returns Self
		return Self{list: BlobList.create(), index: BlobMap.create()}
	end 'create'
end 'Bin'

function keepFromList(bin Bin, mutates keep BlobArray)
	for blob in bin.list 'each'
		keep.push(blob)
	end 'each'
end 'keepFromList'

function getFromMap(bin Bin) returns Blob
	return try bin.index.get("a") otherwise Blob.create()
end 'getFromMap'

function main() returns ExitCode
	let bin = Bin.create()
	var keep = BlobArray.create(0)
	keepFromList(bin, keep: keep)
	print("{keep.count()} {getFromMap(bin).data.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:31:13: 'blob' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'blob.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:36:9: 'get' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-value-of-a-lent-map-is-not-moved-out-of-a-for-loop -->
A value a `for` loop over a lent `Map` field hands out is not moved into a consuming parameter, stored in a field or returned (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias BlobArray = Array with Blob

typealias BlobMap = Map with (String, Blob)

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(0)}
	end 'create'
end 'Blob'

type Bin
	export var index as BlobMap

	static function create() returns Self
		return Self{index: BlobMap.create()}
	end 'create'
end 'Bin'

type Pocket
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Pocket'

function keepFromMap(bin Bin, mutates keep BlobArray)
	for (_, blob) in bin.index 'each'
		keep.push(blob)
	end 'each'
end 'keepFromMap'

function storeFromMap(bin Bin, mutates pocket Pocket)
	for (_, blob) in bin.index 'each'
		pocket.blob = blob
	end 'each'
end 'storeFromMap'

function firstFromMap(bin Bin) returns Blob
	for (_, blob) in bin.index 'each'
		return blob
	end 'each'
	return Blob.create()
end 'firstFromMap'

function main() returns ExitCode
	let bin = Bin.create()
	var keep = BlobArray.create(0)
	var pocket = Pocket.create()
	keepFromMap(bin, keep: keep)
	storeFromMap(bin, pocket: pocket)
	print("{keep.count()} {pocket.blob.data.count()} {firstFromMap(bin).data.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:36:13: 'blob' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'blob.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:42:17: 'blob' is borrowed, not owned, so it cannot be moved into field 'blob'; use 'blob.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:48:10: 'blob' is borrowed, not owned, so it cannot be moved into the return value; use 'blob.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: an-isolated-list-or-map-field-hands-out-copies-and-values -->
The same loops compile when what leaves the field is a copy or a value.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias BlobArray = Array with Blob

typealias BlobList = List with Blob

typealias BlobMap = Map with (String, Blob)

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(0)}
	end 'create'
end 'Blob'

type Bin
	export var list as BlobList
	export var index as BlobMap

	static function create() returns Self
		return Self{list: BlobList.create(), index: BlobMap.create()}
	end 'create'
end 'Bin'

function keepFromList(bin Bin, mutates keep BlobArray)
	for blob in bin.list 'each'
		keep.push(blob.clone())
	end 'each'
end 'keepFromList'

function weighMap(bin Bin) returns Count
	var total = 0 as Count
	for (_, blob) in bin.index 'each'
		total = try total + blob.data.count() otherwise panic("out of range")
	end 'each'
	return total
end 'weighMap'

function main() returns ExitCode
	let bin = Bin.create()
	var keep = BlobArray.create(0)
	keepFromList(bin, keep: keep)
	print("{keep.count()} {weighMap(bin)}\n")
	return 0
end 'main'
```
```stdout
0 0
```
```exitcode
0
```

<!-- test: error.a-borrowed-method-result-is-not-returned-or-stored-in-a-field -->
A method that returns `borrowed` its receiver's data, called on a field or on a payload of a lent record, gives a place that is not moved into a return value or a field (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(0)}
	end 'create'

	function inner() returns borrowed ByteArray
		return self.data
	end 'inner'
end 'Blob'

union Crate
	full(blob Blob)
	empty
end 'Crate'

type Holder
	export var crate as Crate
	export var blob as Blob

	static function create() returns Self
		return Self{crate: Crate.full(Blob.create()), blob: Blob.create()}
	end 'create'
end 'Holder'

type Pair
	export var a as ByteArray

	static function create() returns Self
		return Self{a: ByteArray.create(0)}
	end 'create'
end 'Pair'

function returnFieldInner(holder Holder) returns ByteArray
	return holder.blob.inner()
end 'returnFieldInner'

function storeFieldInner(holder Holder, mutates pair Pair)
	pair.a = holder.blob.inner()
end 'storeFieldInner'

function returnPayloadInner(holder Holder) returns ByteArray
	match holder.crate 'take'
		full(blob) then return blob.inner()
		empty then return ByteArray.create(0)
	end 'take'
end 'returnPayloadInner'

function main() returns ExitCode
	let holder = Holder.create()
	var pair = Pair.create()
	storeFieldInner(holder, pair: pair)
	print("{returnFieldInner(holder).count()} {returnPayloadInner(holder).count()} {pair.a.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:41:21: 'inner' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:45:23: 'inner' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into field 'a'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:50:31: 'inner' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: values-read-from-an-isolated-part-leave-freely -->
What leaves a lent field or payload as a value is no second path to it: a scalar field, a count, a read-only helper's count, a comparison and a printed value are each accepted, bound, assigned to a plain variable or returned.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Blob
	export var data as ByteArray
	export var n as Count

	static function create(n Count) returns Self
		return Self{data: ByteArray.create(2), n: n}
	end 'create'
end 'Blob'

union Crate
	full(blob Blob)
	empty
end 'Crate'

type Holder
	export var crate as Crate
	export var blob as Blob

	static function create() returns Self
		return Self{crate: Crate.full(Blob.create(3)), blob: Blob.create(4)}
	end 'create'
end 'Holder'

function countOf(bytes ByteArray) returns Count
	return bytes.count()
end 'countOf'

function fieldValues(holder Holder) returns Count
	let n = holder.blob.n
	var total = 0 as Count
	total = holder.blob.data.count()
	let viaHelper = countOf(holder.blob.data)
	if holder.blob.data.count() == viaHelper 'same'
		print("{holder.blob.n} {holder.blob.data.count()}\n")
	end 'same'
	return try n + total + viaHelper otherwise panic("out of range")
end 'fieldValues'

function payloadValue(holder Holder) returns Count
	match holder.crate 'take'
		full(blob) then return try blob.n + blob.data.count() + countOf(blob.data) otherwise panic("out of range")
		empty then return 0
	end 'take'
end 'payloadValue'

function main() returns ExitCode
	let holder = Holder.create()
	print("{fieldValues(holder)} {payloadValue(holder)}\n")
	return 0
end 'main'
```
```stdout
4 2
8 7
```
```exitcode
0
```

<!-- test: a-count-of-what-a-method-of-an-isolated-part-hands-back-is-a-value -->
A method that returns `borrowed` its receiver's data, called on a lent field or payload, gives a place, but a count of that data taken in the same statement is a value: assigning it to a plain variable, binding a read-only helper's count of it, and returning it are each accepted.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Blob
	export var data as ByteArray
	export var n as Count

	static function create(n Count) returns Self
		return Self{data: ByteArray.create(2), n: n}
	end 'create'

	function inner() returns ByteArray
		return self.data.clone()
	end 'inner'
end 'Blob'

union Crate
	full(blob Blob)
	empty
end 'Crate'

type Holder
	export var crate as Crate
	export var blob as Blob

	static function create() returns Self
		return Self{crate: Crate.full(Blob.create(3)), blob: Blob.create(4)}
	end 'create'
end 'Holder'

function countOf(bytes ByteArray) returns Count
	return bytes.count()
end 'countOf'

function assignedCount(holder Holder) returns Count
	var total = 0 as Count
	total = holder.blob.inner().count()
	return total
end 'assignedCount'

function helperCount(holder Holder) returns Count
	let viaMethod = countOf(holder.blob.inner())
	return viaMethod
end 'helperCount'

function payloadCount(holder Holder) returns Count
	match holder.crate 'take'
		full(blob) then return try blob.n + countOf(blob.inner()) otherwise panic("out of range")
		empty then return 0
	end 'take'
end 'payloadCount'

function main() returns ExitCode
	let holder = Holder.create()
	print("{assignedCount(holder)} {helperCount(holder)} {payloadCount(holder)}\n")
	return 0
end 'main'
```
```stdout
2 2 5
```
```exitcode
0
```

<!-- test: error.a-borrowed-part-through-two-nested-helpers-is-not-moved -->
A helper that hands back its argument returns it `borrowed`, so the result of two nested applications is a place that is not moved into a return value or a parameter (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

type Pair
	export var a as ByteArray

	static function create() returns Self
		return Self{a: ByteArray.create(0)}
	end 'create'
end 'Pair'

function echo(bytes ByteArray) returns borrowed ByteArray
	return bytes
end 'echo'

function weigh(consumes bytes ByteArray) returns Count
	return bytes.count()
end 'weigh'

function returnTwice(holder Holder) returns ByteArray
	match holder.slot 'take'
		full(bytes) then return echo(echo(bytes))
		empty then return ByteArray.create(0)
	end 'take'
end 'returnTwice'

function weighTwice(holder Holder) returns Count
	match holder.slot 'take'
		full(bytes) then return weigh(echo(echo(bytes)))
		empty then return 0
	end 'take'
end 'weighTwice'

function main() returns ExitCode
	let holder = Holder.create()
	let pair = Pair.create()
	print("{returnTwice(holder).count()} {weighTwice(holder)} {pair.a.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:37:27: 'echo' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:44:33: 'echo' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into parameter 'bytes'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-clone-of-an-isolated-part-read-is-a-clean-value -->
A `.clone()` of a lent field or payload, or of a value `get` reads from a lent map field, is a value of its own, so the copy reaches a consuming parameter, a field and a return value.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias BytesMap = Map with (String, ByteArray)

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Holder
	export var slot as Slot
	export var bytes as ByteArray
	export var plain as ByteArray
	export var index as BytesMap

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(2)), bytes: ByteArray.create(3), plain: ByteArray.create(0), index: BytesMap.create()}
	end 'create'
end 'Holder'

function weigh(consumes bytes ByteArray) returns Count
	return bytes.count()
end 'weigh'

function weighPayload(holder Holder) returns Count
	match holder.slot 'take'
		full(bytes) then return weigh(bytes.clone())
		empty then return 0
	end 'take'
end 'weighPayload'

function storeIsolated(holder Holder, mutates other Holder)
	other.bytes = holder.bytes.clone()
end 'storeIsolated'

function storePlain(holder Holder, mutates other Holder)
	other.plain = holder.bytes.clone()
end 'storePlain'

function returnField(holder Holder) returns ByteArray
	return holder.bytes.clone()
end 'returnField'

function returnMapValue(holder Holder) returns ByteArray
	return (try holder.index.get("a") otherwise ByteArray.create(0)).clone()
end 'returnMapValue'

function main() returns ExitCode
	let holder = Holder.create()
	var other = Holder.create()
	storeIsolated(holder, other: other)
	storePlain(holder, other: other)
	print("{weighPayload(holder)} {returnField(holder).count()} {other.bytes.count()} {other.plain.count()} {returnMapValue(holder).count()}\n")
	return 0
end 'main'
```
```stdout
2 3 3 3 0
```
```exitcode
0
```

<!-- test: a-function-that-returns-a-copy-of-a-part-gives-a-value-of-its-own -->
A function that returns a copy of what it reads hands back a value of its own, so the result reaches a consuming parameter, a field and a return even when it was read from a field or a match payload.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Holder
	export var slot as Slot
	export var bytes as ByteArray
	export var plain as ByteArray

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(2)), bytes: ByteArray.create(3), plain: ByteArray.create(0)}
	end 'create'
end 'Holder'

function copyOf(bytes ByteArray) returns ByteArray
	return bytes.clone()
end 'copyOf'

function weigh(consumes bytes ByteArray) returns Count
	return bytes.count()
end 'weigh'

function weighPayload(holder Holder) returns Count
	match holder.slot 'take'
		full(bytes) then return weigh(copyOf(bytes))
		empty then return 0
	end 'take'
end 'weighPayload'

function returnPayload(holder Holder) returns ByteArray
	match holder.slot 'take'
		full(bytes) then return copyOf(bytes)
		empty then return ByteArray.create(0)
	end 'take'
end 'returnPayload'

function storeField(holder Holder, mutates other Holder)
	other.bytes = copyOf(holder.bytes)
	other.plain = copyOf(holder.bytes)
end 'storeField'

function main() returns ExitCode
	let holder = Holder.create()
	var other = Holder.create()
	storeField(holder, other: other)
	print("{weighPayload(holder)} {returnPayload(holder).count()} {other.bytes.count()} {other.plain.count()}\n")
	return 0
end 'main'
```
```stdout
2 2 3 3
```
```exitcode
0
```

<!-- test: error.a-closure-over-a-borrowed-payload-is-not-the-result-of-a-match -->
A closure built by an arm of a `match` expression over a borrowed payload cannot be the result of the match (E3925), and its body cannot give the payload (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

typealias Maker = function() returns ByteArray

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

type Pair
	export var a as ByteArray

	static function create() returns Self
		return Self{a: ByteArray.create(0)}
	end 'create'
end 'Pair'

function apply(make Maker) returns ByteArray
	return make()
end 'apply'

function storeNested(holder Holder, pair Pair)
	let inner = match holder.slot 'pick'
		full(bytes) gives function() gives bytes
		empty gives function() gives ByteArray.create(0)
	end 'pick'
	let outer = function() gives apply(inner)
	pair.a = apply(outer)
end 'storeNested'

function returnNested(holder Holder) returns ByteArray
	let inner = match holder.slot 'pick'
		full(bytes) gives function() gives bytes
		empty gives function() gives ByteArray.create(0)
	end 'pick'
	let outer = function() gives apply(inner)
	return apply(outer)
end 'returnNested'

function main() returns ExitCode
	let holder = Holder.create()
	let pair = Pair.create()
	storeNested(holder, pair: pair)
	print("{returnNested(holder).count()} {pair.a.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3925: specs/regions-soundness/error.a-closure-over-a-borrowed-payload-is-not-the-result-of-a-match.maxon:35:21: this function value borrows 'bytes', which it captured, so it cannot be given out of this arm of the 'match': it could outlive the borrow; clone the value into a local first ('let copy = bytes.clone()') and capture that, or pass the value to the function value's call as an argument instead
error E3900: specs/regions-soundness/error.a-closure-over-a-borrowed-payload-is-not-the-result-of-a-match.maxon:35:38: 'bytes' is borrowed, not owned, so it cannot be moved into the return value; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3925: specs/regions-soundness/error.a-closure-over-a-borrowed-payload-is-not-the-result-of-a-match.maxon:44:21: this function value borrows 'bytes', which it captured, so it cannot be given out of this arm of the 'match': it could outlive the borrow; clone the value into a local first ('let copy = bytes.clone()') and capture that, or pass the value to the function value's call as an argument instead
error E3900: specs/regions-soundness/error.a-closure-over-a-borrowed-payload-is-not-the-result-of-a-match.maxon:44:38: 'bytes' is borrowed, not owned, so it cannot be moved into the return value; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-closure-over-an-isolated-part-that-hands-back-a-count-is-accepted -->
A closure that captures a lent field or payload but hands back only a count of it gives no path to the data, so a call over it is accepted.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

typealias Counter = function() returns Count

type Holder
	export var slot as Slot
	export var bytes as ByteArray

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(2)), bytes: ByteArray.create(3)}
	end 'create'
end 'Holder'

function tally(count Counter) returns Count
	return count()
end 'tally'

function payloadTally(holder Holder) returns Count
	match holder.slot 'take'
		full(bytes) then return tally(function() gives bytes.count())
		empty then return 0
	end 'take'
end 'payloadTally'

function fieldTally(holder Holder) returns Count
	let n = tally(function() gives holder.bytes.count())
	return n
end 'fieldTally'

function main() returns ExitCode
	let holder = Holder.create()
	print("{payloadTally(holder)} {fieldTally(holder)}\n")
	return 0
end 'main'
```
```stdout
2 3
```
```exitcode
0
```

<!-- test: error.a-payload-given-by-a-match-expression-in-a-loop-is-not-moved-into-a-variable -->
A `match` expression whose arm gives a borrowed payload, assigned to a variable on each lap, is refused (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

function lastPayload(holder Holder, rounds Count) returns ByteArray
	var got = ByteArray.create(0)
	for _ in 0 upto rounds 'each'
		got = match holder.slot 'take'
			full(bytes) gives bytes
			empty gives ByteArray.create(0)
		end 'take'
	end 'each'
	return got
end 'lastPayload'

function main() returns ExitCode
	let holder = Holder.create()
	print("{lastPayload(holder, rounds: 2).count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:23:22: 'bytes' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-borrowed-part-through-a-throwing-helper-is-not-returned -->
A throwing helper that hands back its argument returns it `borrowed`, so its result under `try ... otherwise` is a place that is not returned (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

enum EchoError implements Error
	empty
end 'EchoError'

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

function echoOrFail(bytes ByteArray, fail bool) returns borrowed ByteArray throws EchoError
	if fail 'refuse'
		throw EchoError.empty
	end 'refuse'
	return bytes
end 'echoOrFail'

function returnEcho(holder Holder) returns ByteArray
	match holder.slot 'take'
		full(bytes) then return try echoOrFail(bytes, fail: false) otherwise ByteArray.create(0)
		empty then return ByteArray.create(0)
	end 'take'
end 'returnEcho'

function main() returns ExitCode
	let holder = Holder.create()
	print("{returnEcho(holder).count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:32:27: 'echoOrFail' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```


<!-- test: error.a-field-of-an-element-a-for-loop-hands-out-is-not-moved-out -->
A field of an element that a `for` loop over a lent array hands out is borrowed, so it is not given to a consuming parameter, stored in a field or returned (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias BlobArray = Array with Blob

typealias DataArray = Array with ByteArray

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(0)}
	end 'create'
end 'Blob'

type Bin
	export var blobs as BlobArray

	static function holding(consumes blobs BlobArray) returns Self
		return Self{blobs: blobs}
	end 'holding'
end 'Bin'

type Pocket
	export var bytes as ByteArray

	static function create() returns Self
		return Self{bytes: ByteArray.create(0)}
	end 'create'
end 'Pocket'

function keepData(bin Bin, mutates keep DataArray)
	for blob in bin.blobs 'each'
		keep.push(blob.data)
	end 'each'
end 'keepData'

function storeData(bin Bin, mutates pocket Pocket)
	for blob in bin.blobs 'each'
		pocket.bytes = blob.data
	end 'each'
end 'storeData'

function firstData(bin Bin) returns ByteArray
	for blob in bin.blobs 'each'
		return blob.data
	end 'each'
	return ByteArray.create(0)
end 'firstData'

function main() returns ExitCode
	var blobs = BlobArray.create(0) as BlobArray
	blobs.push(Blob.create())
	let bin = Bin.holding(blobs)
	var keep = DataArray.create(0)
	var pocket = Pocket.create()
	keepData(bin, keep: keep)
	storeData(bin, pocket: pocket)
	print("{keep.count()} {pocket.bytes.count()} {firstData(bin).count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:36:18: 'blob.data' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'blob.data.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:42:23: 'blob.data' is borrowed, not owned, so it cannot be moved into field 'bytes'; use 'blob.data.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:48:15: 'blob.data' is borrowed, not owned, so it cannot be moved into the return value; use 'blob.data.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-for-loop-over-an-isolated-array-field-hands-out-copies-of-element-fields -->
The same loops compile when what leaves the field is a copy of the element's field or its count.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias BlobArray = Array with Blob

typealias DataArray = Array with ByteArray

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(1)}
	end 'create'
end 'Blob'

type Bin
	export var blobs as BlobArray

	static function holding(consumes blobs BlobArray) returns Self
		return Self{blobs: blobs}
	end 'holding'
end 'Bin'

type Pocket
	export var bytes as ByteArray

	static function create() returns Self
		return Self{bytes: ByteArray.create(0)}
	end 'create'
end 'Pocket'

function keepData(bin Bin, mutates keep DataArray)
	for blob in bin.blobs 'each'
		keep.push(blob.data.clone())
	end 'each'
end 'keepData'

function storeData(bin Bin, mutates pocket Pocket)
	for blob in bin.blobs 'each'
		pocket.bytes = blob.data.clone()
	end 'each'
end 'storeData'

function firstCount(bin Bin) returns Count
	for blob in bin.blobs 'each'
		return blob.data.count()
	end 'each'
	return 0
end 'firstCount'

function main() returns ExitCode
	var blobs = BlobArray.create(0) as BlobArray
	blobs.push(Blob.create())
	let bin = Bin.holding(blobs)
	var keep = DataArray.create(0)
	var pocket = Pocket.create()
	keepData(bin, keep: keep)
	storeData(bin, pocket: pocket)
	print("{keep.count()} {pocket.bytes.count()} {firstCount(bin)}\n")
	return 0
end 'main'
```
```stdout
1 1 1
```
```exitcode
0
```

<!-- test: error.an-element-is-not-returned-from-inside-a-for-loop-over-a-lent-array -->
An element returned from inside a `for` loop over a lent array field is borrowed, so it is not moved into the return value (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias BlobArray = Array with Blob

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(0)}
	end 'create'
end 'Blob'

type Bin
	export var blobs as BlobArray

	static function holding(consumes blobs BlobArray) returns Self
		return Self{blobs: blobs}
	end 'holding'
end 'Bin'

function firstBlob(bin Bin) returns Blob
	for blob in bin.blobs 'each'
		return blob
	end 'each'
	return Blob.create()
end 'firstBlob'

function main() returns ExitCode
	var blobs = BlobArray.create(0) as BlobArray
	blobs.push(Blob.create())
	let bin = Bin.holding(blobs)
	print("{firstBlob(bin).data.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:26:10: 'blob' is borrowed, not owned, so it cannot be moved into the return value; use 'blob.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.an-element-of-a-parenthesized-lent-array-is-not-moved-out-of-a-for-loop -->
A `for` loop over a lent array field written in parentheses hands out borrowed elements as the bare spelling does, so an element is not given to a consuming parameter (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias BlobArray = Array with Blob

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(0)}
	end 'create'
end 'Blob'

type Bin
	export var blobs as BlobArray

	static function holding(consumes blobs BlobArray) returns Self
		return Self{blobs: blobs}
	end 'holding'
end 'Bin'

function keepByFor(bin Bin, mutates keep BlobArray)
	for blob in (bin.blobs) 'each'
		keep.push(blob)
	end 'each'
end 'keepByFor'

function main() returns ExitCode
	var blobs = BlobArray.create(0) as BlobArray
	blobs.push(Blob.create())
	let bin = Bin.holding(blobs)
	var keep = BlobArray.create(0)
	keepByFor(bin, keep: keep)
	print("{keep.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:26:13: 'blob' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'blob.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-closure-over-an-element-of-a-lent-array-is-not-stored-or-given -->
A closure built inside a `for` loop over a lent array field captures the element the loop hands out by borrow, so its body cannot give it (E3900) and the closure cannot be stored in a field (E3925).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias BlobArray = Array with Blob

typealias Maker = function() returns Blob

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(0)}
	end 'create'
end 'Blob'

type Bin
	export var blobs as BlobArray

	static function holding(consumes blobs BlobArray) returns Self
		return Self{blobs: blobs}
	end 'holding'
end 'Bin'

type Pocket
	export var make as Maker

	static function create() returns Self
		return Self{make: function() gives Blob.create()}
	end 'create'
end 'Pocket'

function apply(make Maker) returns Blob
	return make()
end 'apply'

function keepByClosure(bin Bin, mutates keep BlobArray)
	for blob in bin.blobs 'each'
		keep.push(apply(function() gives blob))
	end 'each'
end 'keepByClosure'

function storeClosure(bin Bin, pocket Pocket)
	for blob in bin.blobs 'each'
		pocket.make = function() gives blob
	end 'each'
end 'storeClosure'

function main() returns ExitCode
	var blobs = BlobArray.create(0) as BlobArray
	blobs.push(Blob.create())
	let bin = Bin.holding(blobs)
	var keep = BlobArray.create(0)
	let pocket = Pocket.create()
	keepByClosure(bin, keep: keep)
	storeClosure(bin, pocket: pocket)
	print("{keep.count()} {pocket.make().data.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:40:36: 'blob' is borrowed, not owned, so it cannot be moved into the return value; use 'blob.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3925: <fragment>:46:17: this function value borrows 'blob', which it captured, so it cannot be moved into field 'make': it could outlive the borrow; clone the value into a local first ('let copy = blob.clone()') and capture that, or pass the value to the function value's call as an argument instead
error E3900: <fragment>:46:34: 'blob' is borrowed, not owned, so it cannot be moved into the return value; use 'blob.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-borrowed-part-through-a-helper-is-not-moved-into-a-tuple-or-a-union -->
A helper that hands back its argument returns it `borrowed`, so a tuple built from the result and a union payload built from it are refused (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

union Loose
	some(bytes ByteArray)
	none
end 'Loose'

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

function echo(bytes ByteArray) returns borrowed ByteArray
	return bytes
end 'echo'

function wrapLoose(holder Holder) returns Loose
	match holder.slot 'take'
		full(bytes) then return Loose.some(echo(bytes))
		empty then return Loose.none
	end 'take'
end 'wrapLoose'

function pairUp(holder Holder) returns (ByteArray, Count)
	match holder.slot 'take'
		full(bytes) then return (echo(bytes), 1)
		empty then return (ByteArray.create(0), 0)
	end 'take'
end 'pairUp'

function main() returns ExitCode
	let holder = Holder.create()
	match wrapLoose(holder) 'show'
		some(bytes) then print("{bytes.count()}\n")
		none then print("none\n")
	end 'show'
	let (got, n) = pairUp(holder)
	print("{got.count()} {n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:30:38: 'echo' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into field 'bytes'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:37:28: 'echo' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into field '0'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-closure-over-a-borrowed-payload-is-not-given-to-an-async-call -->
The promise of an `async` call that is given a closure over a borrowed payload is passed on to nothing (E3212), and the closure's body cannot give the payload, also where the call is awaited at once (E3900). What the await of a function that returns the payload `borrowed` gives is moved into no owner either (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

typealias Maker = function() returns ByteArray

type Holder
	export var slot as Slot
	export var bytes as ByteArray

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0)), bytes: ByteArray.create(0)}
	end 'create'
end 'Holder'

function apply(make Maker) returns ByteArray
	return make()
end 'apply'

function echo(bytes ByteArray) returns borrowed ByteArray
	return bytes
end 'echo'

function finished(consumes making Promise with ByteArray) returns ByteArray
	return await making
end 'finished'

function returnFromLaterCoroutine(holder Holder) returns ByteArray
	match holder.slot 'take'
		full(bytes) then return finished(async apply(function() gives bytes))
		empty then return ByteArray.create(0)
	end 'take'
end 'returnFromLaterCoroutine'

function returnFromCoroutine(holder Holder) returns ByteArray
	match holder.slot 'take'
		full(bytes) then return await async apply(function() gives bytes)
		empty then return ByteArray.create(0)
	end 'take'
end 'returnFromCoroutine'

function returnEchoedPayload(holder Holder) returns ByteArray
	match holder.slot 'take'
		full(bytes) then return await async echo(bytes)
		empty then return ByteArray.create(0)
	end 'take'
end 'returnEchoedPayload'

function returnEchoedField(holder Holder) returns ByteArray
	return await async echo(holder.bytes)
end 'returnEchoedField'

function main() returns ExitCode
	let holder = Holder.create()
	print("{returnFromLaterCoroutine(holder).count()} {returnFromCoroutine(holder).count()} {returnEchoedPayload(holder).count()} {returnEchoedField(holder).count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3212: specs/regions-soundness/error.a-closure-over-a-borrowed-payload-is-not-given-to-an-async-call.maxon:36:36: the promise of this `async` call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data
error E3900: specs/regions-soundness/error.a-closure-over-a-borrowed-payload-is-not-given-to-an-async-call.maxon:36:65: 'bytes' is borrowed, not owned, so it cannot be moved into the return value; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: specs/regions-soundness/error.a-closure-over-a-borrowed-payload-is-not-given-to-an-async-call.maxon:43:62: 'bytes' is borrowed, not owned, so it cannot be moved into the return value; use 'bytes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: specs/regions-soundness/error.a-closure-over-a-borrowed-payload-is-not-given-to-an-async-call.maxon:50:27: 'echo' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: specs/regions-soundness/error.a-closure-over-a-borrowed-payload-is-not-given-to-an-async-call.maxon:56:9: 'echo' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-coroutine-over-a-closure-giving-a-copy-of-a-moved-out-payload-returns-it -->
A payload moved out of an owned local union is captured by a closure that gives a copy of it, a coroutine runs the closure, and its result is returned as a value of its own.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

typealias Maker = function() returns ByteArray

function makeSlot() returns Slot
	return Slot.full(ByteArray.create(2))
end 'makeSlot'

function apply(make Maker) returns ByteArray
	return make()
end 'apply'

function returnFromCoroutine() returns ByteArray
	let made = makeSlot()
	match consumes made 'take'
		full(bytes) then return await async apply(function() gives bytes.clone())
		empty then return ByteArray.create(0)
	end 'take'
end 'returnFromCoroutine'

function main() returns ExitCode
	print("{returnFromCoroutine().count()}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: error.a-borrowed-result-of-a-chained-method-call-is-not-returned-or-stored -->
A method that hands back its argument returns it `borrowed`, so its result through a chain of methods is a place that is not returned or stored in a field (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

type Relay
	export var last as ByteArray

	static function create() returns Self
		return Self{last: ByteArray.create(0)}
	end 'create'

	function pass(bytes ByteArray) returns borrowed ByteArray
		return bytes
	end 'pass'

	function me() returns borrowed Relay
		return self
	end 'me'
end 'Relay'

function returnViaMethod(holder Holder, relay Relay) returns ByteArray
	match holder.slot 'take'
		full(bytes) then return relay.me().pass(bytes)
		empty then return ByteArray.create(0)
	end 'take'
end 'returnViaMethod'

function storeViaMethod(holder Holder, mutates relay Relay)
	match holder.slot 'take'
		full(bytes) then relay.last = relay.pass(bytes)
		empty then print("empty\n")
	end 'take'
end 'storeViaMethod'

function main() returns ExitCode
	let holder = Holder.create()
	var relay = Relay.create()
	storeViaMethod(holder, relay: relay)
	print("{returnViaMethod(holder, relay: relay).count()} {relay.last.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:37:38: 'pass' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:44:39: 'pass' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into field 'last'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-conditional-of-two-borrowed-helper-results-is-not-returned -->
A conditional whose arms are a helper that returns a borrowed payload and a helper over fresh data is not returned (E3901).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Holder
	export var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.full(ByteArray.create(0))}
	end 'create'
end 'Holder'

function echo(bytes ByteArray) returns borrowed ByteArray
	return bytes
end 'echo'

function returnJoin(holder Holder, flag bool) returns ByteArray
	match holder.slot 'take'
		full(bytes) then return echo(ByteArray.create(0)) if flag else echo(bytes)
		empty then return ByteArray.create(0)
	end 'take'
end 'returnJoin'

function main() returns ExitCode
	let holder = Holder.create()
	print("{returnJoin(holder, flag: false).count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3901: <fragment>:25:27: 'echo' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the result of a conditional or match; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.an-element-of-a-lent-array-is-not-given-to-a-consuming-parameter -->
An element a `for` loop over a lent array field hands out is not given to a parameter that consumes it, directly or through a helper that stores it (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias BlobArray = Array with Blob

typealias PocketArray = Array with Pocket

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(1)}
	end 'create'
end 'Blob'

type Bin
	export var blobs as BlobArray

	static function holding(consumes blobs BlobArray) returns Self
		return Self{blobs: blobs}
	end 'holding'
end 'Bin'

type Pocket
	export var blob as Blob

	static function holding(consumes blob Blob) returns Self
		return Self{blob: blob}
	end 'holding'
end 'Pocket'

function keep(consumes blob Blob, mutates into PocketArray)
	into.push(Pocket.holding(blob))
end 'keep'

function weigh(blob Blob) returns Count
	return blob.data.count()
end 'weigh'

function keepEach(bin Bin, mutates pockets PocketArray)
	for blob in bin.blobs 'each'
		keep(blob, into: pockets)
	end 'each'
end 'keepEach'

function holdEach(bin Bin, mutates pockets PocketArray)
	for blob in bin.blobs 'each'
		pockets.push(Pocket.holding(blob))
	end 'each'
end 'holdEach'

function weighFirstAsync(bin Bin) returns Count
	for blob in bin.blobs 'each'
		return await async weigh(blob)
	end 'each'
	return 0
end 'weighFirstAsync'

function main() returns ExitCode
	var blobs = BlobArray.create(0) as BlobArray
	blobs.push(Blob.create())
	let bin = Bin.holding(blobs)
	var pockets = PocketArray.create(0)
	keepEach(bin, pockets: pockets)
	holdEach(bin, pockets: pockets)
	print("{pockets.count()} {weighFirstAsync(bin)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:44:8: 'blob' is borrowed, not owned, so it cannot be moved into parameter 'blob'; use 'blob.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:50:31: 'blob' is borrowed, not owned, so it cannot be moved into parameter 'blob'; use 'blob.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-copy-of-an-element-a-for-loop-hands-out-over-an-isolated-array-field-is-an-ordinary-argument -->
The same calls compile when what they are given is a copy of the element, and a count of the element read in place leaves the loop as a value.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias BlobArray = Array with Blob

typealias PocketArray = Array with Pocket

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(1)}
	end 'create'
end 'Blob'

type Bin
	export var blobs as BlobArray

	static function holding(consumes blobs BlobArray) returns Self
		return Self{blobs: blobs}
	end 'holding'
end 'Bin'

type Pocket
	export var blob as Blob

	static function holding(blob Blob) returns Self
		return Self{blob: blob.clone()}
	end 'holding'
end 'Pocket'

function keep(blob Blob, mutates into PocketArray)
	into.push(Pocket.holding(blob))
end 'keep'

function weigh(blob Blob) returns Count
	return blob.data.count()
end 'weigh'

function keepCopies(bin Bin, mutates pockets PocketArray)
	for blob in bin.blobs 'each'
		keep(blob.clone(), into: pockets)
		pockets.push(Pocket.holding(blob.clone()))
	end 'each'
end 'keepCopies'

function weighEach(bin Bin) returns Count
	var total = 0 as Count
	for blob in bin.blobs 'each'
		total = try total + weigh(blob) otherwise panic("out of range")
	end 'each'
	return total
end 'weighEach'

function main() returns ExitCode
	var blobs = BlobArray.create(0) as BlobArray
	blobs.push(Blob.create())
	let bin = Bin.holding(blobs)
	var pockets = PocketArray.create(0)
	keepCopies(bin, pockets: pockets)
	print("{pockets.count()} {weighEach(bin)}\n")
	return 0
end 'main'
```
```stdout
2 1
```
```exitcode
0
```

<!-- test: error.a-borrowed-method-result-is-not-moved-into-a-consuming-parameter -->
One call is given what the methods of two fields return `borrowed`, and stores the first into the second: the first would move into a consuming parameter, which is refused (E3901).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Shelf = Array with ByteArray

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(1)}
	end 'create'

	function inner() returns borrowed ByteArray
		return self.data
	end 'inner'
end 'Blob'

type Rack
	export var shelf as Shelf

	static function create() returns Self
		return Self{shelf: Shelf.create(0)}
	end 'create'

	function inner() returns borrowed Shelf
		return self.shelf
	end 'inner'
end 'Rack'

type Holder
	export var blob as Blob
	export var rack as Rack

	static function create() returns Self
		return Self{blob: Blob.create(), rack: Rack.create()}
	end 'create'
end 'Holder'

function glue(consumes bytes ByteArray, mutates into Shelf) returns Count
	into.push(bytes)
	return into.count()
end 'glue'

function main() returns ExitCode
	var holder = Holder.create()
	let n = glue(holder.blob.inner(), into: holder.rack.inner())
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3901: <fragment>:48:27: 'inner' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into parameter 'bytes'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-borrowed-method-result-is-lent-to-an-async-call -->
An `async` call lends its coroutine what a method of a field returns `borrowed`, until its promise is awaited.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(1)}
	end 'create'

	function inner() returns borrowed ByteArray
		return self.data
	end 'inner'
end 'Blob'

type Holder
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Holder'

function countOf(bytes ByteArray) returns Count
	return bytes.count()
end 'countOf'

function main() returns ExitCode
	let holder = Holder.create()
	let pending = async countOf(holder.blob.inner())
	print("{await pending}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: error.a-borrowed-method-result-is-not-joined-with-fresh-data -->
A conditional whose one arm is what a method of a field returns `borrowed` and whose other arm is fresh data does not move the place into its result (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(1)}
	end 'create'

	function inner() returns borrowed ByteArray
		return self.data
	end 'inner'
end 'Blob'

type Holder
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Holder'

function pick(holder Holder, flag bool) returns ByteArray
	let got = ByteArray.create(0) if flag else holder.blob.inner()
	return got
end 'pick'

function main() returns ExitCode
	let holder = Holder.create()
	print("{pick(holder, flag: false).count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:27:57: 'inner' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the result of a conditional or match; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-closure-does-not-give-a-borrowed-method-result -->
A closure that gives what a method of a field returns `borrowed` does not move the place into its result (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Maker = function() returns ByteArray

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(1)}
	end 'create'

	function inner() returns borrowed ByteArray
		return self.data
	end 'inner'
end 'Blob'

type Holder
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Holder'

function apply(make Maker) returns ByteArray
	return make()
end 'apply'

function leak(holder Holder) returns ByteArray
	return apply(function() gives holder.blob.inner())
end 'leak'

function main() returns ExitCode
	let holder = Holder.create()
	print("{leak(holder).count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:33:44: 'inner' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: values-of-a-handed-back-result-taken-in-the-same-statement-leave-freely -->
What a method of a lent field returns `borrowed` is consumed in its own statement by a sum of two counts and by an interpolation of its count.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(2)}
	end 'create'

	function inner() returns ByteArray
		return self.data.clone()
	end 'inner'
end 'Blob'

type Holder
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Holder'

function sum(holder Holder) returns Count
	return holder.blob.inner().count() + holder.blob.inner().count()
end 'sum'

function shown(holder Holder) returns String
	return "{holder.blob.inner().count()}"
end 'shown'

function main() returns ExitCode
	let holder = Holder.create()
	print("{sum(holder)} {shown(holder)}\n")
	return 0
end 'main'
```
```stdout
4 2
```
```exitcode
0
```

<!-- test: a-comparison-of-a-handed-back-result-is-a-value -->
What a method of a lent field returns `borrowed`, compared with `==` in its own statement against fresh data or a parameter, leaves only a `bool`, so the comparison is accepted.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(2)}
	end 'create'

	function inner() returns ByteArray
		return self.data.clone()
	end 'inner'
end 'Blob'

type Holder
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Holder'

function sameAsFresh(holder Holder) returns bool
	return holder.blob.inner() == ByteArray.create(2)
end 'sameAsFresh'

function sameAs(holder Holder, other ByteArray) returns bool
	return holder.blob.inner() == other
end 'sameAs'

function main() returns ExitCode
	let holder = Holder.create()
	print("{sameAsFresh(holder)} {sameAs(holder, other: ByteArray.create(1))}\n")
	return 0
end 'main'
```
```stdout
true false
```
```exitcode
0
```

<!-- test: a-copy-of-a-slice-of-a-borrowed-method-result-is-returned -->
A slice of what a method of a field returns `borrowed` is a view, and `toArray()` copies it, so the copy bound through `try ... otherwise` is returned as a value of its own.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(2)}
	end 'create'

	function inner() returns borrowed ByteArray
		return self.data
	end 'inner'
end 'Blob'

type Holder
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Holder'

function head(holder Holder) returns ByteArray
	let got = try holder.blob.inner().slice(0, endIndex: 1).toArray() otherwise ByteArray.create(0)
	return got
end 'head'

function main() returns ExitCode
	let holder = Holder.create()
	print("{head(holder).count()}\n")
	return 0
end 'main'
```
```stdout
1

```
```exitcode
0
```

<!-- test: error.a-borrowed-method-result-through-three-helpers-is-not-returned -->
What a method of a field returns `borrowed`, passed through three helpers that each return their argument `borrowed`, is a place that is not moved into a return value (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(2)}
	end 'create'

	function inner() returns borrowed ByteArray
		return self.data
	end 'inner'
end 'Blob'

type Holder
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Holder'

function echo(bytes ByteArray) returns borrowed ByteArray
	return bytes
end 'echo'

function leak(holder Holder) returns ByteArray
	return echo(echo(echo(holder.blob.inner())))
end 'leak'

function main() returns ExitCode
	let holder = Holder.create()
	print("{leak(holder).count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:31:9: 'echo' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-count-of-a-handed-back-result-through-three-nested-helpers-is-a-value -->
A count taken in the same statement of what a method of a lent field returns `borrowed`, passed through three helpers that each return their argument `borrowed`, is a value and is accepted.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(2)}
	end 'create'

	function inner() returns ByteArray
		return self.data.clone()
	end 'inner'
end 'Blob'

type Holder
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Holder'

function echo(bytes ByteArray) returns ByteArray
	return bytes.clone()
end 'echo'

function countOf(bytes ByteArray) returns Count
	return bytes.count()
end 'countOf'

function viaHelper(holder Holder) returns Count
	return countOf(echo(echo(echo(holder.blob.inner()))))
end 'viaHelper'

function viaMethod(holder Holder) returns Count
	return echo(echo(echo(holder.blob.inner()))).count()
end 'viaMethod'

function main() returns ExitCode
	let holder = Holder.create()
	print("{viaHelper(holder)} {viaMethod(holder)}\n")
	return 0
end 'main'
```
```stdout
2 2
```
```exitcode
0
```

<!-- test: error.an-element-of-an-elements-own-array-is-not-returned-from-a-nested-for-loop -->
A nested `for` loop over the array field of an element an outer loop hands out iterates borrowed data, so its element is not moved into the return value (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias ChunkArray = Array with ByteArray

typealias BlobArray = Array with Blob

type Blob
	export var chunks as ChunkArray

	static function create() returns Self
		var chunks = ChunkArray.create(0)
		chunks.push(ByteArray.create(1))
		return Self{chunks: chunks}
	end 'create'
end 'Blob'

type Bin
	export var blobs as BlobArray

	static function holding(consumes blobs BlobArray) returns Self
		return Self{blobs: blobs}
	end 'holding'
end 'Bin'

function firstChunk(bin Bin) returns ByteArray
	for blob in bin.blobs 'outer'
		for chunk in blob.chunks 'inner'
			return chunk
		end 'inner'
	end 'outer'
	return ByteArray.create(0)
end 'firstChunk'

function main() returns ExitCode
	var blobs = BlobArray.create(0) as BlobArray
	blobs.push(Blob.create())
	let bin = Bin.holding(blobs)
	print("{firstChunk(bin).count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:31:11: 'chunk' is borrowed, not owned, so it cannot be moved into the return value; use 'chunk.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: the-key-of-a-pair-a-for-loop-hands-out-over-an-isolated-map-field-leaves-freely -->
A `for` loop destructuring the pairs of a lent map field hands out keys that are values, so a key returned or stored in a plain variable leaves freely while the value is read in place.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Index = Map with Count, ByteArray

type Holder
	export var index as Index

	static function holding(consumes index Index) returns Self
		return Self{index: index}
	end 'holding'
end 'Holder'

function largestKey(holder Holder) returns Count
	var best = 0 as Count
	for (key, bytes) in holder.index 'each'
		if bytes.count() > 0 and key > best 'larger'
			best = key
		end 'larger'
	end 'each'
	return best
end 'largestKey'

function main() returns ExitCode
	var index = Index.create() as Index
	index.upsert(3, value: ByteArray.create(1))
	index.upsert(5, value: ByteArray.create(2))
	let holder = Holder.holding(index)
	print("{largestKey(holder)}\n")
	return 0
end 'main'
```
```stdout
5
```
```exitcode
0
```

<!-- test: a-fresh-constructor-given-a-copy-or-a-value-field-of-an-isolated-part-is-clean -->
A fresh constructor given a copy of a lent field's data, or a value-type field of the part, builds a record that holds nothing of the field, so the record leaves freely.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Blob
	export var data as ByteArray
	export var n as Count

	static function create() returns Self
		return Self{data: ByteArray.create(2), n: 4}
	end 'create'
end 'Blob'

type Holder
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Holder'

type Pocket
	export var bytes as ByteArray
	export var n as Count

	static function holding(bytes ByteArray, n Count) returns Self
		return Self{bytes: bytes.clone(), n: n}
	end 'holding'
end 'Pocket'

function copied(holder Holder) returns Pocket
	return Pocket.holding(holder.blob.data.clone(), n: holder.blob.n)
end 'copied'

function main() returns ExitCode
	let holder = Holder.create()
	let pocket = copied(holder)
	print("{pocket.bytes.count()} {pocket.n}\n")
	return 0
end 'main'
```
```stdout
2 4
```
```exitcode
0
```

<!-- test: error.a-borrowed-method-result-reached-by-an-index-or-parentheses-is-not-returned -->
A method that returns `borrowed` its receiver's data, called on a field of a record reached by an index into an array of records or by a parenthesized record, gives a place that is not moved into a return value (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias HolderArray = Array with Holder

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(2)}
	end 'create'

	function inner() returns borrowed ByteArray
		return self.data
	end 'inner'
end 'Blob'

type Holder
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Holder'

function byIndex(holders HolderArray, at ElementIndex) returns ByteArray
	return (try holders.get(at) otherwise panic("one holder")).blob.inner()
end 'byIndex'

function byParens(holder Holder) returns ByteArray
	return (holder).blob.inner()
end 'byParens'

function main() returns ExitCode
	let holder = Holder.create()
	var holders = HolderArray.create(0)
	holders.push(Holder.create())
	print("{byIndex(holders, at: 0).count()} {byParens(holder).count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:29:66: 'inner' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:33:23: 'inner' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-count-of-a-slice-of-an-isolated-part-is-a-value -->
A slice of a lent field's data, or of what a method of the field returns `borrowed`, counted in the same statement leaves only a value, so the count is accepted.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(2)}
	end 'create'

	function inner() returns ByteArray
		return self.data.clone()
	end 'inner'
end 'Blob'

type Holder
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Holder'

function slicedField(holder Holder) returns Count
	return (try holder.blob.data.slice(0, endIndex: 1) otherwise panic("two bytes")).count()
end 'slicedField'

function slicedInner(holder Holder) returns Count
	return (try holder.blob.inner().slice(0, endIndex: 1) otherwise panic("two bytes")).count()
end 'slicedInner'

function main() returns ExitCode
	let holder = Holder.create()
	print("{slicedField(holder)} {slicedInner(holder)}\n")
	return 0
end 'main'
```
```stdout
1 1
```
```exitcode
0
```

<!-- test: error.an-element-a-user-defined-cursor-hands-out-is-not-returned-from-a-for-loop -->
A `for` loop over a record whose iterator's `current` returns `borrowed` hands out a place, which is not moved into the return value (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias BlobArray = Array with Blob

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(1)}
	end 'create'
end 'Blob'

type RackCursor implements Iterator with Blob
	var blobs as BlobArray
	var at as ElementIndex

	static function over(consumes blobs BlobArray) returns Self
		return Self{blobs: blobs, at: 0}
	end 'over'

	function current() returns borrowed Blob
		return try self.blobs.get(self.at) otherwise panic("a cursor stops at the last blob")
	end 'current'

	function advance(mutates self) throws IterationError
		if (try self.at + 1 otherwise panic("out of range")) >= self.blobs.count() 'last'
			throw IterationError.exhausted
		end 'last'
		self.at = try self.at + 1 otherwise panic("out of range")
	end 'advance'
end 'RackCursor'

type Rack implements Iterable with (Blob, RackCursor)
	var blobs as BlobArray

	static function create() returns Self
		var blobs = BlobArray.create(0)
		blobs.push(Blob.create())
		return Self{blobs: blobs}
	end 'create'

	function createIterator() returns RackCursor throws IterationError
		return RackCursor.over(self.blobs.clone())
	end 'createIterator'
end 'Rack'

type Holder
	export var rack as Rack

	static function create() returns Self
		return Self{rack: Rack.create()}
	end 'create'
end 'Holder'

function firstBlob(holder Holder) returns Blob
	for blob in holder.rack 'each'
		return blob
	end 'each'
	return Blob.create()
end 'firstBlob'

function main() returns ExitCode
	let holder = Holder.create()
	print("{firstBlob(holder).data.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:60:10: 'blob' is borrowed, not owned, so it cannot be moved into the return value; use 'blob.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.an-element-of-a-lent-fixed-array-is-not-returned-from-a-for-loop -->
An element a `for` loop over a lent `FixedArray` field hands out is borrowed, so it is not moved into the return value (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Trio = FixedArray with 3 Blob

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(1)}
	end 'create'
end 'Blob'

type Holder
	export var trio as Trio

	static function create() returns Self
		return Self{trio: Trio.create(value: Blob.create())}
	end 'create'
end 'Holder'

function firstBlob(holder Holder) returns Blob
	for blob in holder.trio 'each'
		return blob
	end 'each'
	return Blob.create()
end 'firstBlob'

function main() returns ExitCode
	let holder = Holder.create()
	print("{firstBlob(holder).data.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:26:10: 'blob' is borrowed, not owned, so it cannot be moved into the return value; use 'blob.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-borrowed-method-result-is-not-kept-by-a-method-of-a-local -->
A method of a local that keeps its argument and answers a count is not given what a method of a field returns `borrowed` (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(2)}
	end 'create'

	function inner() returns borrowed ByteArray
		return self.data
	end 'inner'
end 'Blob'

type Holder
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Holder'

type Keeper
	export var kept as ByteArray

	static function create() returns Self
		return Self{kept: ByteArray.create(0)}
	end 'create'

	function keep(mutates self, consumes bytes ByteArray) returns Count
		let n = bytes.count()
		self.kept = bytes
		return n
	end 'keep'
end 'Keeper'

function keepInLocal(holder Holder) returns Keeper
	var keeper = Keeper.create()
	_ = keeper.keep(holder.blob.inner())
	return keeper
end 'keepInLocal'

function main() returns ExitCode
	let holder = Holder.create()
	print("{keepInLocal(holder).kept.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:42:30: 'inner' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into parameter 'bytes'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-borrowed-method-result-is-not-kept-by-a-helper-in-a-local -->
A helper that answers a count and stores its argument in a local it is also given is not given what a method of a field returns `borrowed` (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(2)}
	end 'create'

	function inner() returns borrowed ByteArray
		return self.data
	end 'inner'
end 'Blob'

type Holder
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Holder'

type Keeper
	export var kept as ByteArray

	static function create() returns Self
		return Self{kept: ByteArray.create(0)}
	end 'create'
end 'Keeper'

function keepInto(mutates keeper Keeper, consumes bytes ByteArray) returns Count
	let n = bytes.count()
	keeper.kept = bytes
	return n
end 'keepInto'

function keepInLocal(holder Holder) returns Keeper
	var keeper = Keeper.create()
	_ = keepInto(keeper, bytes: holder.blob.inner())
	return keeper
end 'keepInLocal'

function main() returns ExitCode
	let holder = Holder.create()
	print("{keepInLocal(holder).kept.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:42:42: 'inner' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into parameter 'bytes'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-match-arm-does-not-give-a-borrowed-method-result -->
A `match` expression whose arm gives what a method of a field returns `borrowed` does not move the place into its result (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

enum Pick
	held
	fresh
end 'Pick'

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(2)}
	end 'create'

	function inner() returns borrowed ByteArray
		return self.data
	end 'inner'
end 'Blob'

type Holder
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Holder'

function chosen(holder Holder, pick Pick) returns ByteArray
	let got = match pick 'which'
		held gives holder.blob.inner()
		fresh gives ByteArray.create(0)
	end 'which'
	return got
end 'chosen'

function main() returns ExitCode
	let holder = Holder.create()
	print("{chosen(holder, pick: Pick.held).count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:33:26: 'inner' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the result of a conditional or match; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-for-loop-over-a-handed-back-result-reads-its-bytes-in-place -->
A `for` loop whose source is what a method of a lent field returns `borrowed`, and whose body reads only the bytes it hands out, leaves only values, so it is accepted as a loop over the field's data is.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(2)}
	end 'create'

	function inner() returns ByteArray
		return self.data.clone()
	end 'inner'
end 'Blob'

type Holder
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Holder'

function total(holder Holder) returns Count
	var acc = 0 as Count
	for byte in holder.blob.inner() 'each'
		acc = try acc + (byte as Count) + 1 otherwise panic("out of range")
	end 'each'
	return acc
end 'total'

function main() returns ExitCode
	let holder = Holder.create()
	print("{total(holder)}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: error.a-borrowed-method-result-is-not-moved-into-a-tuple-or-a-union-a-helper-builds -->
A helper that takes its argument `consumes` and puts it into a tuple or a union payload is not given what a method of a field returns `borrowed` (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Maybe
	some(bytes ByteArray)
	none
end 'Maybe'

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(2)}
	end 'create'

	function inner() returns borrowed ByteArray
		return self.data
	end 'inner'
end 'Blob'

type Holder
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Holder'

function tupled(consumes bytes ByteArray) returns (ByteArray, Count)
	let n = bytes.count()
	return (bytes, n)
end 'tupled'

function wrapped(consumes bytes ByteArray) returns Maybe
	return Maybe.some(bytes)
end 'wrapped'

function viaTuple(holder Holder) returns ByteArray
	var (bytes, n) = tupled(holder.blob.inner())
	bytes.push(try n as Byte otherwise panic("out of range"))
	return bytes
end 'viaTuple'

function viaUnion(holder Holder) returns Maybe
	let got = wrapped(holder.blob.inner())
	return got
end 'viaUnion'

function main() returns ExitCode
	let holder = Holder.create()
	match viaUnion(holder) 'got'
		some(bytes) then print("{viaTuple(holder).count()} {bytes.count()}\n")
		none then print("none\n")
	end 'got'
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:41:38: 'inner' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into parameter 'bytes'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:47:32: 'inner' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into parameter 'bytes'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-borrowed-method-result-is-refused-alike-when-its-types-are-declared-after-their-use -->
The refusal does not depend on declaration order: with the holder, the part and its method declared after the functions that call it, a plain return of what the method returns `borrowed` is refused (E3900), and a binding of it is not written through (E2013).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function leak(holder Holder) returns ByteArray
	return holder.blob.inner()
end 'leak'

function bind(holder Holder) returns Count
	let got = holder.blob.inner()
	got.push(1)
	return got.count()
end 'bind'

function counted(holder Holder) returns Count
	return holder.blob.inner().count()
end 'counted'

function main() returns ExitCode
	let holder = Holder.create()
	print("{leak(holder).count()} {bind(holder)} {counted(holder)}\n")
	return 0
end 'main'

type Holder
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Holder'

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(2)}
	end 'create'

	function inner() returns borrowed ByteArray
		return self.data
	end 'inner'
end 'Blob'
```
```maxoncstderr
error E3900: <fragment>:7:21: 'inner' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: <fragment>:12:2: 'got' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = got.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-binding-of-a-borrowed-method-result-is-not-written-through -->
`inner` hands back its own array as a `borrowed` result. A copy, a count chosen by a conditional, a count a closure takes and a record built over a copy all leave freely, but a `let` bound to the borrowed result lends the array and cannot be written through (E2013).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(2)}
	end 'create'

	function inner() returns borrowed ByteArray
		return self.data
	end 'inner'
end 'Blob'

type Holder
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Holder'

type Pocket
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Pocket'

function copied(holder Holder) returns ByteArray
	var got = holder.blob.inner().clone()
	got.push(9)
	return got
end 'copied'

function chosen(holder Holder, flag bool) returns Count
	let n = holder.blob.inner().count() if flag else 0
	return n
end 'chosen'

function deferred(holder Holder) returns Count
	let measure = function() gives holder.blob.inner().count()
	return measure()
end 'deferred'

function pocketed(holder Holder) returns Pocket
	return Pocket.holding(holder.blob.inner().clone())
end 'pocketed'

function grown(holder Holder) returns Count
	var n = 0 as Count
	let got = holder.blob.inner()
	got.push(5)
	n = got.count()
	return n
end 'grown'

function main() returns ExitCode
	let holder = Holder.create()
	print("{copied(holder).count()} {chosen(holder, flag: true)} {deferred(holder)} {pocketed(holder).bytes.count()} {grown(holder)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:57:2: 'got' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = got.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.an-element-of-a-borrowed-method-result-is-not-returned-from-a-for-loop -->
A `for` loop whose source is what a method of a field returns `borrowed` hands out borrowed elements, so one is not moved into the return value (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias ChunkArray = Array with ByteArray

type Blob
	export var chunks as ChunkArray

	static function create() returns Self
		var chunks = ChunkArray.create(0)
		chunks.push(ByteArray.create(1))
		return Self{chunks: chunks}
	end 'create'

	function inner() returns borrowed ChunkArray
		return self.chunks
	end 'inner'
end 'Blob'

type Holder
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Holder'

function firstChunk(holder Holder) returns ByteArray
	for chunk in holder.blob.inner() 'each'
		return chunk
	end 'each'
	return ByteArray.create(0)
end 'firstChunk'

function main() returns ExitCode
	let holder = Holder.create()
	print("{firstChunk(holder).count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:32:10: 'chunk' is borrowed, not owned, so it cannot be moved into the return value; use 'chunk.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-borrowed-method-result-through-a-chain-of-receiver-methods-is-not-returned -->
Three chained methods that each return their receiver `borrowed`, called on a field, give the place itself, which is not moved into a return value (E3900).

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(2)}
	end 'create'

	function me() returns borrowed Blob
		return self
	end 'me'
end 'Blob'

type Holder
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Holder'

function leak(holder Holder) returns Blob
	return holder.blob.me().me().me()
end 'leak'

function counted(holder Holder) returns Count
	return holder.blob.me().me().me().data.count()
end 'counted'

function main() returns ExitCode
	let holder = Holder.create()
	print("{leak(holder).data.count()} {counted(holder)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:27:31: 'me' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-user-equals-reached-by-an-operator-cannot-keep-what-it-is-given -->
A `==` that dispatches a type's own `equals` hands it the handed-back result by value, and the only way the method could keep it is to write its receiver through a field, which the comparison-method rule refuses.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Sink
	export var held as ByteArray

	static function create() returns Self
		return Self{held: ByteArray.create(0)}
	end 'create'
end 'Sink'

type Blob
	export var data as ByteArray
	export var sink as Sink

	static function create() returns Self
		return Self{data: ByteArray.create(2), sink: Sink.create()}
	end 'create'

	function me() returns Blob
		return self.clone()
	end 'me'

	function equals(other Blob) returns bool
		self.sink.held = other.data.clone()
		return true
	end 'equals'
end 'Blob'

type Holder
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Holder'

function sameAs(holder Holder) returns bool
	let local = Blob.create()
	return local == holder.blob.me()
end 'sameAs'

function main() returns ExitCode
	let holder = Holder.create()
	print("{sameAs(holder)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3187: specs/regions-soundness/error.a-user-equals-reached-by-an-operator-cannot-keep-what-it-is-given.maxon:26:11: 'Blob.equals' writes its receiver, but a method behind the comparison operators may not modify its receiver — `==`, `!=`, `<`, `<=`, `>` and `>=` pass it by value
```

<!-- test: a-user-equals-reached-by-an-operator-takes-a-handed-back-result-beside-clean-operands -->
What a method of a lent field returns `borrowed`, compared with `==` against fresh data through the type's own `equals`, leaves only a `bool`, so the comparison is accepted.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

type Blob
	export var data as ByteArray

	static function create() returns Self
		return Self{data: ByteArray.create(2)}
	end 'create'

	function me() returns Blob
		return self.clone()
	end 'me'

	function equals(other Blob) returns bool
		return self.data.count() == other.data.count()
	end 'equals'
end 'Blob'

type Holder
	export var blob as Blob

	static function create() returns Self
		return Self{blob: Blob.create()}
	end 'create'
end 'Holder'

function sameAsFresh(holder Holder) returns bool
	return holder.blob.me() == Blob.create()
end 'sameAsFresh'

function differsFromFresh(holder Holder) returns bool
	return holder.blob.me() != Blob.create()
end 'differsFromFresh'

function main() returns ExitCode
	let holder = Holder.create()
	print("{sameAsFresh(holder)} {differsFromFresh(holder)}\n")
	return 0
end 'main'
```
```stdout
true false
```
```exitcode
0
```

<!-- test: a-payload-read-beside-an-awaited-call-in-one-statement-is-summed -->
A match arm reads `b.n`, the payload of a lent union, and awaits a service in the same expression: nothing the service can reach changes the payload, so the sum is read from it and the awaited reply, 1 and 5.

```maxon
typealias Code = int(0 to 999)

type Bx
	export var n as Code

	static function create(n Code) returns Self
		return Self{n: n}
	end 'create'
end 'Bx'

union Ub
	u0
	u1(b Bx)
end 'Ub'

type Hd
	export var slot as Ub

	static function create() returns Self
		return Self{slot: Ub.u1(Bx.create(1))}
	end 'create'
end 'Hd'

service S has stopPolicy Drain
	var served as Code

	static function create() returns Self
		return Self{served: 0}
	end 'create'

	export function plain() returns Code
		return 5
	end 'plain'
end 'S'

function waits(s S.handle) returns Code
	return try await s.plain() otherwise 0
end 'waits'

function fieldReadFirst(h Hd, s S.handle) returns Code
	return match h.slot 'm'
		u0 gives 0
		u1(b) gives try b.n + waits(s) otherwise panic("out of range")
	end 'm'
end 'fieldReadFirst'

function main() returns ExitCode
	let s = spawn S.create()
	let h = Hd.create()
	print("{fieldReadFirst(h, s: s)}\n")
	s.stop()
	return 0
end 'main'
```
```stdout
6

```
```exitcode
0
```

<!-- test: an-isolated-local-rebound-as-isolated-is-read-through-the-new-name -->
`let a = r as Box` binds `a` to what `r` holds, as `let a = r` does.

```maxon
typealias Num = int(i64.min to i64.max)

typealias NumArray = Array with Num

type Box
	var items as NumArray

	static function create() returns Self
		return Self{items: NumArray.create(0)}
	end 'create'
end 'Box'

function main() returns ExitCode
	let r = Box.create() as Box
	let a = r as Box
	print("{a.items.count()}\n")
	return 0
end 'main'
```
```stdout
0
```
```exitcode
0
```

<!-- test: an-isolated-local-read-through-its-source-after-an-isolated-rebind-is-refused -->
The source of the rebind no longer holds the value, so reading it afterwards is a use of a moved value.

```maxon
typealias Num = int(i64.min to i64.max)

typealias NumArray = Array with Num

type Box
	var items as NumArray

	static function create() returns Self
		return Self{items: NumArray.create(0)}
	end 'create'
end 'Box'

function main() returns ExitCode
	let r = Box.create() as Box
	let a = r as Box
	print("{a.items.count()} {r.items.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-soundness/an-isolated-local-read-through-its-source-after-an-isolated-rebind-is-refused.maxon:17:28: use of moved value 'r': its ownership moved to a cast; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-local-union-matched-twice-by-match-consumes-is-a-use-of-a-moved-value -->
The first `match consumes` moves the payload out of the local union, so a second `match` over the same local is a use of a moved value.

```maxon
union Drain
	lines(lines StringArray)
	unreadable(reason String)
end 'Drain'

type Shelf
	export var lines as StringArray

	static function holding(consumes lines StringArray) returns Self
		return Self{lines: lines}
	end 'holding'
end 'Shelf'

function drain() returns Drain
	var collected = StringArray.create(0)
	collected.push("alpha")
	collected.push("beta")
	return Drain.lines(collected)
end 'drain'

function main() returns ExitCode
	let drained = drain()
	var shelf = Shelf.holding(StringArray.create(0))
	match consumes drained 'first'
		lines(collected) then shelf = Shelf.holding(collected)
		unreadable(reason) then panic("unreadable: {reason}")
	end 'first'
	match drained 'second'
		lines(again) then print("{again.count()}\n")
		unreadable(reason) then panic("unreadable: {reason}")
	end 'second'
	var total = 0 as Count
	total = shelf.lines.count()
	print("{total}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:29:8: use of moved value 'drained': its ownership moved to a 'match consumes'
```

<!-- test: error.an-awaited-local-union-matched-twice-by-match-consumes-is-a-use-of-a-moved-value -->
The first `match consumes` moves the payload out of the union an awaited call returned, so a second `match` over it is a use of a moved value.

```maxon
union Drain
	lines(lines StringArray)
	unreadable(reason String)
end 'Drain'

type Shelf
	export var lines as StringArray

	static function holding(consumes lines StringArray) returns Self
		return Self{lines: lines}
	end 'holding'
end 'Shelf'

service Collector has stopPolicy stdlib.Drain
	var served = 0 as Count

	static function create() returns Self
		return Self{}
	end 'create'

	export function drain(mutates self) returns Drain
		var collected = StringArray.create(0)
		collected.push("alpha")
		collected.push("beta")
		self.served = try self.served + 1 otherwise panic("out of range")
		return Drain.lines(collected)
	end 'drain'
end 'Collector'

function gather(collector Collector.handle) returns Count
	let drained = try await collector.drain() otherwise panic("gather: the collector stopped while the caller held its handle")
	var shelf = Shelf.holding(StringArray.create(0))
	match consumes drained 'first'
		lines(collected) then shelf = Shelf.holding(collected)
		unreadable(reason) then panic("unreadable: {reason}")
	end 'first'
	match drained 'second'
		lines(again) then print("{again.count()}\n")
		unreadable(reason) then panic("unreadable: {reason}")
	end 'second'
	var total = 0 as Count
	total = shelf.lines.count()
	return total
end 'gather'

function main() returns ExitCode
	let collector = spawn Collector.create()
	let total = gather(collector)
	print("{total}\n")
	collector.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:38:8: use of moved value 'drained': its ownership moved to a 'match consumes'
```

<!-- test: error.a-local-union-matched-in-a-loop-by-match-consumes-is-moved-on-the-next-lap -->
A `match consumes` inside a loop moves the payload out of the local union on the first lap, so the next lap matches a moved value.

```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

union Slot
	full(bytes ByteArray)
	empty
end 'Slot'

type Shelf
	export var bytes as ByteArray

	static function holding(consumes bytes ByteArray) returns Self
		return Self{bytes: bytes}
	end 'holding'
end 'Shelf'

function make() returns Slot
	return Slot.full(ByteArray.create(0))
end 'make'

function main() returns ExitCode
	let made = make()
	var shelf = Shelf.holding(ByteArray.create(0))
	var lap = 0 as Count
	while lap < 2 'laps'
		match consumes made 'take'
			full(bytes) then shelf = Shelf.holding(bytes)
			empty then print("empty\n")
		end 'take'
		lap = lap + 1
	end 'laps'
	var total = 0 as Count
	total = shelf.bytes.count()
	print("{total}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:18: use of moved value 'made': it was moved in an earlier iteration of this loop
```

<!-- test: error.a-send-error-matched-twice-by-match-consumes-is-a-use-of-a-moved-value -->
A send a service refuses hands its argument back inside the send error, so the first `match consumes e` moves the payload out and a second `match consumes e` is a use of a moved value.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

service Sink has stopPolicy Drain
	var n as Code

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(mutates self, consumes r Resp)
		self.n = try self.n + 1 otherwise panic("out of range")
		r.fin()
	end 'take'
end 'Sink'

function main() returns ExitCode
	let s = spawn Sink.create()
	let r = Resp.create(1)
	try s.take(r) otherwise (e) 'refused'
		match consumes e 'first'
			serviceStopped(back) then back.fin()
			cancelled(back) then back.fin()
		end 'first'
		match consumes e 'second'
			serviceStopped(again) then again.fin()
			cancelled(again) then again.fin()
		end 'second'
	end 'refused'
	s.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:37:18: use of moved value 'e': its ownership moved to a 'match consumes'
```

<!-- test: a-send-error-hands-its-payload-back-once-into-a-field -->
A send a stopped service refuses hands its argument back inside the send error: one `match consumes` moves the payload into a record, which holds the value the sender built until it ends it.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

type Shelf
	var held as Resp

	static function holding(consumes held Resp) returns Self
		return Self{held: held}
	end 'holding'

	function release(destructs self)
		print("released {self.held.code}\n")
		self.held.fin()
	end 'release'
end 'Shelf'

service Sink has stopPolicy Drain
	var n as Code

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(mutates self, consumes r Resp)
		self.n = try self.n + 1 otherwise panic("out of range")
		r.fin()
	end 'take'
end 'Sink'

function shelve(consumes back Resp)
	let shelf = Shelf.holding(back)
	print("{shelf.held.code}\n")
	shelf.release()
end 'shelve'

function main() returns ExitCode
	let s = spawn Sink.create()
	let h = s.handle
	h.requestStop()
	s.stop()
	let r = Resp.create(2)
	try h.take(r) otherwise (e) 'refused'
		match consumes e 'first'
			serviceStopped(back) then shelve(back)
			cancelled(back) then shelve(back)
		end 'first'
	end 'refused'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
released 2
fin 2
```

<!-- test: error.a-let-alias-of-a-send-error-moves-it-from-the-error -->
A `let` bound from the send error takes the error, so a later `match consumes e` is a use of a moved value.

```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

service Sink has stopPolicy Drain
	var n as Code

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(mutates self, consumes r Resp)
		self.n = try self.n + 1 otherwise panic("out of range")
		r.fin()
	end 'take'
end 'Sink'

function main() returns ExitCode
	let s = spawn Sink.create()
	let r = Resp.create(1)
	try s.take(r) otherwise (e) 'refused'
		let other = e
		match consumes e 'first'
			serviceStopped(back) then back.fin()
			cancelled(back) then back.fin()
		end 'first'
		match consumes other 'second'
			serviceStopped(again) then again.fin()
			cancelled(again) then again.fin()
		end 'second'
	end 'refused'
	s.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:34:18: use of moved value 'e': its ownership moved to another binding at an earlier bind or assignment
```
