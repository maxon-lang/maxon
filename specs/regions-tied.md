---
feature: regions-tied
status: experimental
keywords: [async, promise, tied, await, drain, mutates, for, iterator]
category: semantics
---

# Tied promises and the parameters that lend

## Documentation

An `async` call that is given a place to read or write produces a tied promise: it lives in a local, is awaited
unconditionally before the function returns, and is never returned, held in a field or container, captured,
sent, or passed to a parameter the callee keeps. A `mutates` parameter may be read, written and handed on to
another `mutates` parameter in the callee but never moved out or aliased. The array a `for` loop walks, or that
`.drain()` drains, is borrowed by the loop and cannot be changed in its body.

## Tests

<!-- test: a-tied-promise-returned-is-refused -->
`bump` takes the mutable `row`, so the promise `async bump(row)` is tied to this call and cannot be returned.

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

function start(mutates row Row) returns TallyPromise
	return async bump(row)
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
error E3212: specs/regions-tied/a-tied-promise-returned-is-refused.maxon:21:9: the promise of this `async` call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data
```

<!-- test: a-tied-promise-never-awaited-is-refused -->
The promise is tied to `row`, so the function must await it before it returns.

```maxon
typealias Tally = int(0 to u64.max)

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

function main() returns ExitCode
	var row = Row.create(1)
	let later = async bump(row)
	print("started\n")
	return 0
end 'main'
```
```maxoncstderr
error E3212: specs/regions-tied/a-tied-promise-never-awaited-is-refused.maxon:22:2: this exit leaves 'later' neither awaited nor cancelled, and the coroutine of the `async` call at 20:14 still holds the data it was given: `await later` or call `later.cancel()` before this exit
```

<!-- test: a-tied-promise-of-a-value-with-a-destructor-is-refused-without-advice-to-cancel-it -->
A cancel would drop the `Token` that `later` gives, which only its destructor ends, so the message names the await alone.

```maxon
typealias Tally = int(0 to u64.max)

type Token
	var id as Tally

	static function make(id Tally) returns Self
		return Self{id: id}
	end 'make'

	function close(destructs self)
		print("closed {self.id}\n")
	end 'close'
end 'Token'

function open(name String) returns Token
	print("{name}\n")
	return Token.make(1)
end 'open'

function main() returns ExitCode
	let name = "a name"
	let later = async open(name)
	print("started\n")
	return 0
end 'main'
```
```maxoncstderr
error E3212: <fragment>:25:2: this exit leaves 'later' neither awaited nor cancelled, and the coroutine of the `async` call at 23:14 still holds the data it was given: `await later` and end the value it gives before this exit
```

<!-- test: a-tied-promise-held-in-a-field-is-refused -->
A tied promise lives only in a local, so storing it in a field is refused.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyPromise = Promise with Tally

type Row
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Row'

type Pending
	var later as TallyPromise

	static function of(consumes later TallyPromise) returns Self
		return Self{later: later}
	end 'of'
end 'Pending'

function bump(mutates row Row) returns Tally
	sleep(1)
	row.n = try row.n + 1 otherwise panic("out of range")
	return row.n
end 'bump'

function main() returns ExitCode
	var row = Row.create(1)
	let held = Pending.of(async bump(row))
	return 0
end 'main'
```
```maxoncstderr
error E3212: specs/regions-tied/a-tied-promise-held-in-a-field-is-refused.maxon:30:24: the promise of this `async` call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data
```

<!-- test: a-mutates-parameter-moved-out-of-the-callee-is-refused -->
A `mutates` parameter lends the caller's variable, so the callee may not move it out into its result: the caller's variable would be left without its value.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function takeOut(mutates box Box) returns Box
	return box
end 'takeOut'

function main() returns ExitCode
	var box = Box.create(1)
	let taken = takeOut(box)
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:13:9: 'box' is borrowed, not owned, so it cannot be moved into the return value; use 'box.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-push-in-a-conditional-to-the-array-a-for-loop-walks-is-refused -->
A `for` over an array holds the array while the body runs, so a push to it inside a conditional of the body is refused.

```maxon
typealias LineArray = Array with String

function main() returns ExitCode
	var items = LineArray.create(0)
	items.push("a")
	for item in items 'each'
		if items.count() < 3 'grow'
			items.push(item.clone())
		end 'grow'
	end 'each'
	print("{items.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:9:4: 'items' is borrowed by the enclosing loop over 'items', which lends its elements while the body runs; loop over a copy: 'for x in items.clone()', or change it after the loop
```

<!-- test: a-push-to-the-array-a-drain-loop-walks-is-refused -->
`pending.drain()` moves each promise out of `pending` while the body runs, so a push to `pending` inside the body is refused.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyPromise = Promise with Tally

typealias PromiseArray = Array with TallyPromise

function tick() returns Tally
	sleep(1)
	return 1
end 'tick'

function main() returns ExitCode
	var pending = PromiseArray.create(0)
	pending.push(async tick())
	for p in pending.drain() 'drain'
		pending.push(async tick())
		let n = await p
		print("{n}\n")
	end 'drain'
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:17:3: 'pending' is drained by the enclosing loop over 'pending.drain()', which moves its elements out while the body runs, so 'pending' cannot be used here; use it after the loop
```

<!-- test: a-tied-promise-awaited-before-the-function-returns-is-accepted -->
The promise is tied to `row`, held in a local and awaited unconditionally, which is the one shape a tied promise may take.

```maxon
typealias Tally = int(0 to u64.max)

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

function main() returns ExitCode
	var row = Row.create(1)
	let later = async bump(row)
	let n = await later
	print("{n}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: a-tied-promise-passed-to-a-function-is-refused -->
A promise argument always moves, so a tied promise passed to any parameter is kept by the callee and refused.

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

function finish(consumes later TallyPromise) returns Tally
	return await later
end 'finish'

function main() returns ExitCode
	var row = Row.create(1)
	let later = async bump(row)
	let n = finish(later)
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3212: specs/regions-tied/a-tied-promise-passed-to-a-function-is-refused.maxon:27:17: the promise of this `async` call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data
```

<!-- test: a-tied-promise-captured-by-a-closure-is-refused -->
A closure that captures a tied promise would carry the coroutine out of the function, so the capture is refused.

```maxon
typealias Tally = int(0 to u64.max)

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

function main() returns ExitCode
	var row = Row.create(1)
	let later = async bump(row)
	let wait = function() gives await later
	print("{wait()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3141: specs/regions-tied/a-tied-promise-captured-by-a-closure-is-refused.maxon:21:36: the closure captures the promise 'later', and its body may run any number of times, so no run of it may give the promise away: await it in the function that started it, or hand the closure what it needs as a parameter
```

<!-- test: a-tied-promise-pushed-into-an-array-is-refused -->
A container holds its promises past the statement, so a tied promise cannot be pushed into one.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyPromise = Promise with Tally

typealias PromiseArray = Array with TallyPromise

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

function main() returns ExitCode
	var row = Row.create(1)
	var pending = PromiseArray.create(0)
	pending.push(async bump(row))
	return 0
end 'main'
```
```maxoncstderr
error E3212: specs/regions-tied/a-tied-promise-pushed-into-an-array-is-refused.maxon:25:15: the promise of this `async` call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data
```

<!-- test: a-conditional-await-of-a-tied-promise-is-refused -->
The `await` runs in one arm of an `if` only, so on the other path the function returns with the coroutine still holding `row`; the condition's read of `row` while the coroutine holds it is refused too.

```maxon
typealias Tally = int(0 to u64.max)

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

function main() returns ExitCode
	var row = Row.create(1)
	let later = async bump(row)
	if row.n > 5 'sometimes'
		let n = await later
		print("{n}\n")
	end 'sometimes'
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-tied/a-conditional-await-of-a-tied-promise-is-refused.maxon:21:5: use of moved value 'row': it is lent to the coroutine of the `async` call at 20:14 until that promise is awaited or cancelled, so await or cancel it before this use
error E3212: specs/regions-tied/a-conditional-await-of-a-tied-promise-is-refused.maxon:25:2: this exit leaves 'later' neither awaited nor cancelled, and the coroutine of the `async` call at 20:14 still holds the data it was given: `await later` or call `later.cancel()` before this exit
```

<!-- test: a-function-that-writes-the-drained-array-is-refused -->
`grow` pushes to the array `pending.drain()` is draining, so handing it the array inside the body is refused.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyPromise = Promise with Tally

typealias PromiseArray = Array with TallyPromise

function tick() returns Tally
	sleep(1)
	return 1
end 'tick'

function grow(mutates items PromiseArray)
	items.push(async tick())
end 'grow'

function main() returns ExitCode
	var pending = PromiseArray.create(0)
	pending.push(async tick())
	for p in pending.drain() 'drain'
		grow(pending)
		let n = await p
		print("{n}\n")
	end 'drain'
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:21:8: 'pending' is drained by the enclosing loop over 'pending.drain()', which moves its elements out while the body runs, so 'pending' cannot be used here; use it after the loop
```

<!-- test: clearing-the-drained-array-is-refused -->
The body clears the array `pending.drain()` is draining, which the loop does not allow.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyPromise = Promise with Tally

typealias PromiseArray = Array with TallyPromise

function tick() returns Tally
	sleep(1)
	return 1
end 'tick'

function main() returns ExitCode
	var pending = PromiseArray.create(0)
	pending.push(async tick())
	for p in pending.drain() 'drain'
		pending.clear()
		let n = await p
		print("{n}\n")
	end 'drain'
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:17:3: 'pending' is drained by the enclosing loop over 'pending.drain()', which moves its elements out while the body runs, so 'pending' cannot be used here; use it after the loop
```

<!-- test: a-mutates-parameter-bound-to-a-let-is-refused -->
A `mutates` parameter lends the caller's variable, so binding it to a second name would move it out of the caller's variable.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function alias(mutates box Box) returns Tally
	let other = box
	return other.n
end 'alias'

function main() returns ExitCode
	var box = Box.create(1)
	print("{alias(box)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:13:14: 'box' is borrowed, not owned, so it cannot be moved into variable 'other'; use 'box.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-mutates-parameter-pushed-into-an-array-is-refused -->
Pushing a `mutates` parameter into an array would move it out of the caller's variable.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

typealias BoxArray = Array with Box

function stash(mutates box Box, mutates all BoxArray)
	all.push(box)
end 'stash'

function main() returns ExitCode
	var box = Box.create(1)
	var all = BoxArray.create(0)
	stash(box, all: all)
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:15:11: 'box' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'box.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-mutates-parameter-passed-to-a-consuming-parameter-is-refused -->
`adopt` takes its parameter `consumes`, so handing it the `mutates` parameter of `relay` would move it out of the caller's variable.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function adopt(consumes box Box) returns Tally
	return box.n
end 'adopt'

function relay(mutates box Box) returns Tally
	return adopt(box)
end 'relay'

function main() returns ExitCode
	var box = Box.create(1)
	print("{relay(box)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:17:15: 'box' is borrowed, not owned, so it cannot be moved into parameter 'box'; use 'box.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-mutates-parameter-stored-in-a-field-is-refused -->
Storing a `mutates` parameter in a field would move it out of the caller's variable.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Shelf
	export var held as Box

	static function create() returns Self
		return Self{held: Box.create(0)}
	end 'create'

	function keep(mutates self, mutates box Box)
		self.held = box
	end 'keep'
end 'Shelf'

function main() returns ExitCode
	var shelf = Shelf.create()
	var box = Box.create(1)
	shelf.keep(box)
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:20:15: 'box' is borrowed, not owned, so it cannot be moved into field 'held'; use 'box.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-mutable-isolated-parameter-relayed-to-a-mutable-isolated-parameter-is-accepted -->
Passing a `mutates` parameter on to another `mutates` parameter lends it again; nothing is moved out, aliased or kept.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function peek(mutates box Box) returns Tally
	return box.n
end 'peek'

function relay(mutates box Box) returns Tally
	return peek(box)
end 'relay'

function main() returns ExitCode
	var box = Box.create(1) as Box
	print("{relay(box)}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: a-mutable-isolated-method-parameter-relayed-to-the-same-method-is-accepted -->
A method's `mutates` parameter lends the caller's variable again to the next call, including its own recursion; nothing is moved out, aliased or kept.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

type Ledger
	var floor as Tally

	static function create(floor Tally) returns Self
		return Self{floor: floor}
	end 'create'

	function record(mutates rows TallyArray, depth Tally)
		rows.push(try self.floor + depth otherwise panic("out of range"))
		if depth > 0 'deeper'
			self.record(rows, depth: depth - 1)
		end 'deeper'
	end 'record'
end 'Ledger'

function main() returns ExitCode
	let ledger = Ledger.create(10)
	var rows = TallyArray.create(0) as TallyArray
	ledger.record(rows, depth: 2)
	let frozen = freeze(rows)
	print("{frozen.count()}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: a-mutates-method-parameter-passed-to-a-consuming-method-parameter-is-refused -->
A method's `consumes` parameter takes its value, so handing it a `mutates` parameter would move it out of the caller's variable.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Desk
	var floor as Tally

	static function create(floor Tally) returns Self
		return Self{floor: floor}
	end 'create'

	function adopt(consumes box Box) returns Tally
		return try box.n + self.floor otherwise panic("out of range")
	end 'adopt'

	function relay(mutates box Box) returns Tally
		return self.adopt(box)
	end 'relay'
end 'Desk'

function main() returns ExitCode
	let desk = Desk.create(1)
	var box = Box.create(1)
	print("{desk.relay(box)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:24:21: 'box' is borrowed, not owned, so it cannot be moved into parameter 'box'; use 'box.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-read-of-the-lent-record-before-the-await-is-refused -->
The coroutine holds `row` until its promise is awaited or cancelled, so the caller's read of `row.n` between the `async` call and the `await` is refused, though one path cancels the promise and the other awaits it.

```maxon
typealias Tally = int(0 to u64.max)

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

function main() returns ExitCode
	var row = Row.create(1)
	let later = async bump(row)
	let before = row.n
	if before > 100 'tooBig'
		later.cancel()
		return 3
	end 'tooBig'
	let n = await later
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-tied/a-read-of-the-lent-record-before-the-await-is-refused.maxon:21:15: use of moved value 'row': it is lent to the coroutine of the `async` call at 20:14 until that promise is awaited or cancelled, so await or cancel it before this use
```

<!-- test: a-local-whose-last-use-is-the-async-argument-is-still-tied -->
A plain record local has no move: `row` stays readable and other names may alias it, so handing it to `async` as its last use does not untie the promise, and returning that promise is refused.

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

function start() returns TallyPromise
	var row = Row.create(1)
	return async bump(row)
end 'start'

function main() returns ExitCode
	let later = start()
	print("{await later}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3212: specs/regions-tied/a-local-whose-last-use-is-the-async-argument-is-still-tied.maxon:22:9: the promise of this `async` call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data
```

<!-- test: an-await-in-one-match-arm-does-not-drain-a-tied-promise -->
The `await` is the whole body of the `loud` arm, which opens no scope of its own, so only the control flow shows that the `quiet` path leaves the function with the coroutine still holding `row`.

```maxon
typealias Tally = int(0 to u64.max)

type Row
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Row'

union Mode
	quiet
	loud
end 'Mode'

function bump(mutates row Row) returns Tally
	sleep(1)
	row.n = try row.n + 1 otherwise panic("out of range")
	return row.n
end 'bump'

function main() returns ExitCode
	var row = Row.create(1)
	let later = async bump(row)
	let mode = Mode.loud
	match mode 'which'
		quiet then print("quiet\n")
		loud then _ = await later
	end 'which'
	return 0
end 'main'
```
```maxoncstderr
error E3212: specs/regions-tied/an-await-in-one-match-arm-does-not-drain-a-tied-promise.maxon:31:2: this exit leaves 'later' neither awaited nor cancelled, and the coroutine of the `async` call at 25:14 still holds the data it was given: `await later` or call `later.cancel()` before this exit
```

<!-- test: an-early-return-without-an-await-or-cancel-is-refused -->
The `return 0` leaves `leave` while the coroutine still holds `row`, so it must `await` or `.cancel()` the promise first.

```maxon
typealias Tally = int(0 to u64.max)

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

function leave(mutates row Row, early bool) returns Tally
	let later = async bump(row)
	if early 'leavingEarly'
		return 0
	end 'leavingEarly'
	return await later
end 'leave'

function main() returns ExitCode
	var row = Row.create(1)
	_ = leave(row, early: true)
	print("{row.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3212: specs/regions-tied/an-early-return-without-an-await-or-cancel-is-refused.maxon:21:3: this exit leaves 'later' neither awaited nor cancelled, and the coroutine of the `async` call at 19:14 still holds the data it was given: `await later` or call `later.cancel()` before this exit
```

<!-- test: a-propagating-try-between-the-async-and-the-await-is-refused -->
The failed `try` leaves `leave` with the coroutine still holding `row`, so the exit must `await` or `.cancel()` the promise first.

```maxon
typealias Tally = int(0 to u64.max)

enum Refusal implements Error
	refused
end 'Refusal'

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

function check(fail bool) returns Tally throws Refusal
	if fail 'failing'
		throw Refusal.refused
	end 'failing'
	return 1
end 'check'

function leave(mutates row Row, fail bool) returns Tally throws Refusal
	let later = async bump(row)
	let extra = try check(fail)
	return try extra + await later otherwise panic("out of range")
end 'leave'

function main() returns ExitCode
	var row = Row.create(1)
	let total = try leave(row, fail: true) otherwise 0
	print("{total} {row.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3212: specs/regions-tied/a-propagating-try-between-the-async-and-the-await-is-refused.maxon:31:18: this exit leaves 'later' neither awaited nor cancelled, and the coroutine of the `async` call at 30:14 still holds the data it was given: `await later` or call `later.cancel()` before this exit
```

<!-- test: an-early-return-cancels-the-tied-coroutine-and-waits-for-it -->
`leave` starts `bump`, lets it begin, then `.cancel()`s it before returning early. The cancel ends `bump`'s sleep and waits for it to finish, so `main`, the caller's caller, reads the completed write.

```maxon
typealias Tally = int(0 to u64.max)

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

function leave(mutates row Row, early bool) returns Tally
	let later = async bump(row)
	Scheduler.yield()
	if early 'leavingEarly'
		later.cancel()
		return 0
	end 'leavingEarly'
	return await later
end 'leave'

function main() returns ExitCode
	var row = Row.create(1)
	_ = leave(row, early: true)
	print("{row.n}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: a-throw-exit-cancels-the-tied-coroutine-and-waits-for-it -->
`leave` cancels the started coroutine before it throws, so the error reaches `main` only after `bump` finished its write.

```maxon
typealias Tally = int(0 to u64.max)

enum Refusal implements Error
	refused
end 'Refusal'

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

function leave(mutates row Row, fail bool) returns Tally throws Refusal
	let later = async bump(row)
	Scheduler.yield()
	if fail 'failing'
		later.cancel()
		throw Refusal.refused
	end 'failing'
	return await later
end 'leave'

function main() returns ExitCode
	var row = Row.create(1)
	let attempt = try leave(row, fail: true) otherwise 0
	print("{attempt} {row.n}\n")
	return 0
end 'main'
```
```stdout
0 2
```
```exitcode
0
```

<!-- test: cancelling-a-tied-coroutine-that-never-started-leaves-the-data-unwritten -->
The coroutine is queued and `later.cancel()` runs before it was ever switched in, so it never runs: the write is not made then, and not after the cancel returned either, however long the caller waits.

```maxon
typealias Tally = int(0 to u64.max)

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

function leave(mutates row Row)
	let later = async bump(row)
	later.cancel()
end 'leave'

function main() returns ExitCode
	var row = Row.create(1)
	leave(row)
	print("{row.n}\n")
	sleep(20)
	Scheduler.yield()
	print("{row.n}\n")
	return 0
end 'main'
```
```stdout
1
1
```
```exitcode
0
```

<!-- test: cancelling-a-tied-coroutine-that-yielded-waits-for-it-to-finish -->
The coroutine ran up to its own `Scheduler.yield()` and is ready again when `later.cancel()` runs. The cancel waits for it to run out, so the write is complete when the cancel returns and nothing is written afterwards.

```maxon
typealias Tally = int(0 to u64.max)

type Row
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Row'

function bump(mutates row Row) returns Tally
	Scheduler.yield()
	row.n = try row.n + 1 otherwise panic("out of range")
	return row.n
end 'bump'

function leave(mutates row Row)
	let later = async bump(row)
	Scheduler.yield()
	later.cancel()
end 'leave'

function main() returns ExitCode
	var row = Row.create(1)
	leave(row)
	print("{row.n}\n")
	sleep(20)
	Scheduler.yield()
	print("{row.n}\n")
	return 0
end 'main'
```
```stdout
2
2
```
```exitcode
0
```

<!-- test: many-tied-coroutines-cancelled-before-and-after-they-start-never-write-late -->
Alternate laps cancel the coroutine before it starts and after it ran once and yielded. After every cancel returns the counter holds exactly the writes of the laps that let it start, and a final wait adds nothing.

```maxon
typealias Tally = int(0 to u64.max)

type Row
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Row'

function bump(mutates row Row) returns Tally
	Scheduler.yield()
	row.n = try row.n + 1 otherwise panic("out of range")
	return row.n
end 'bump'

function lap(mutates row Row, started bool)
	let later = async bump(row)
	if started 'letItStart'
		Scheduler.yield()
	end 'letItStart'
	later.cancel()
end 'lap'

function main() returns ExitCode
	var row = Row.create(0)
	var expected = 0 as Tally
	var started = false
	for i in 0 upto 200 'laps'
		started = not started
		lap(row, started: started)
		if started 'wrote'
			expected = expected + 1
		end 'wrote'
		if row.n != expected 'late'
			print("late write at lap {i}: {row.n} != {expected}\n")
			return 1
		end 'late'
	end 'laps'
	sleep(20)
	Scheduler.yield()
	print("{row.n} {expected}\n")
	return 0
end 'main'
```
```stdout
100 100
```
```exitcode
0
```

<!-- test: an-async-over-a-construction-that-embeds-the-callers-mutable-local-is-tied -->
`Handler.create` stores the caller's `server`, and `main` reads `server` again after the coroutine ran, so the coroutine holds data the caller still uses: the promise is tied and may not be stored in `wakes`.

```maxon
typealias Tally = int(0 to 1024)

typealias TallyPromise = Promise with Tally

typealias TallyPromises = Array with TallyPromise

type Server
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Server'

type Handler
	var server as Server
	let port as Tally

	static function create(port Tally, server Server) returns Handler
		return Self{server: server.clone(), port: port}
	end 'create'

	static function serve(mutates handler Handler) returns Tally
		sleep(1)
		handler.server.n = try handler.server.n + 1 otherwise panic("out of range")
		return handler.server.n
	end 'serve'
end 'Handler'

function main() returns ExitCode
	var server = Server.create(1)
	var wakes = TallyPromises.create(0)
	var handler = Handler.create(3, server: server)
	wakes.push(async Handler.serve(handler))
	let ready = wakes.awaitAny()
	let woken = try wakes.remove(ready) otherwise panic("main: awaitAny answered a slot of this array")
	let n = await woken
	print("{n} {server.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3212: specs/regions-tied/an-async-over-a-construction-that-embeds-the-callers-mutable-local-is-tied.maxon:35:13: the promise of this `async` call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data
```

<!-- test: an-async-over-a-clone-given-to-a-consuming-parameter-is-untied -->
The coroutine owns a clone of the cell the caller keeps, so the promise holds nothing of the caller's data and may be stored.

```maxon
typealias Tally = int(0 to 1024)

typealias TallyPromise = Promise with Tally

typealias TallyPromises = Array with TallyPromise

type Cell
	export var value as Tally

	static function create(value Tally) returns Self
		return Self{value: value}
	end 'create'
end 'Cell'

typealias Cells = Array with Cell

function drain(consumes spoke Cell) returns Tally
	sleep(1)
	return spoke.value
end 'drain'

function main() returns ExitCode
	var cells = Cells.create(0)
	let five = 5 as Tally
	cells.push(Cell.create(five))
	var wakes = TallyPromises.create(0)
	wakes.push(async drain(cells.get(0).clone()))
	let woken = wakes.pop()
	let n = await woken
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

<!-- test: an-async-over-a-reader-built-by-a-method-of-a-field-is-untied -->
`take` is a method of `slot.child`, but the `Reader` it returns is a fresh value that the coroutine owns, so the promise holds nothing of `slot` and may be stored in `wakes`.

```maxon
typealias Tally = int(0 to 1024)

typealias TallyPromise = Promise with Tally

typealias TallyPromises = Array with TallyPromise

type Reader
	var h as Tally

	static function over(h Tally) returns Reader
		return Self{h: h}
	end 'over'

	function next() returns Tally
		return self.h
	end 'next'
end 'Reader'

type Child
	export var handle as Tally

	static function create() returns Child
		return Self{handle: 4}
	end 'create'

	function take() returns Reader
		return Reader.over(self.handle)
	end 'take'
end 'Child'

type Slot
	export var child as Child

	static function create() returns Slot
		return Self{child: Child.create()}
	end 'create'
end 'Slot'

function drain(reader Reader) returns Tally
	sleep(1)
	return reader.next()
end 'drain'

function main() returns ExitCode
	var slot = Slot.create()
	var wakes = TallyPromises.create(0)
	wakes.push(async drain(slot.child.take()))
	let woken = wakes.pop()
	let n = await woken
	print("{n}\n")
	return 0
end 'main'
```
```stdout
4
```
```exitcode
0
```

<!-- test: a-generic-callee-given-to-async-ties-its-promise -->
`work` is generic, so the call is to an instance of it, and the promise of `async work(1, row: row)` is tied to `row` as the promise of a plain callee is.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyPromise = Promise with Tally

type Row
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Row'

function work(_ T, row Row) uses T returns Tally
	sleep(1)
	return row.n
end 'work'

function start(row Row) returns TallyPromise
	return async work(1, row: row)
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
error E3212: specs/regions-tied/a-generic-callee-given-to-async-ties-its-promise.maxon:20:9: the promise of this `async` call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data
```

<!-- test: an-isolated-two-field-reader-handed-to-a-coroutine-stays-untied -->
`drain` takes the `Reader` at a `consumes` parameter, which moves it, so the coroutine holds nothing the caller can write whatever the record's layout, and the promise may be stored.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyPromise = Promise with Tally

type Reader
	export let handle as Tally
	export let tag as Tally

	static function create(handle Tally, tag Tally) returns Reader
		return Self{handle: handle, tag: tag}
	end 'create'
end 'Reader'

typealias PromiseArray = Array with TallyPromise

function drain(consumes reader Reader) returns Tally
	sleep(1)
	return try reader.handle + reader.tag otherwise panic("out of range")
end 'drain'

function dispatch(mutates drains PromiseArray)
	let reader = Reader.create(1, tag: 2)
	let drained = async drain(reader)
	drains.push(drained)
end 'dispatch'

function main() returns ExitCode
	var drains = PromiseArray.create(0)
	dispatch(drains)
	for drained in drains.drain() 'each'
		print("{await drained}\n")
	end 'each'
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: overwriting-a-tied-promise-in-a-loop-without-an-await-is-refused -->
The assignment drops the promise the loop header carries, so every overwrite of an unawaited tied promise is refused as an exit is, and the assignment of a tied promise to a variable declared before it is refused beside it.

```maxon
typealias Tally = int(0 to u64.max)

function bump(mutates n Tally, k Tally) returns Tally
	sleep(5)
	n = try n + 1 otherwise panic("out of range")
	return k
end 'bump'

function run(mutates a Tally, mutates b Tally) returns Tally
	var promise = async bump(a, k: 1)
	var lap = 0 as Tally
	while lap < 2 'laps'
		promise = async bump(b, k: 2)
		lap = try lap + 1 otherwise panic("out of range")
	end 'laps'
	let k = await promise
	return k
end 'run'

function main() returns ExitCode
	var a = 5 as Tally
	var b = 6 as Tally
	let r = run(a, b: b)
	print("{a} {b} {r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3212: <fragment>:14:3: this exit leaves 'promise' neither awaited nor cancelled, and the coroutine of the `async` call at 11:16 still holds the data it was given: `await promise` or call `promise.cancel()` before this exit
error E3212: <fragment>:14:13: the promise of this `async` call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data
```

<!-- test: a-tied-promise-reassigned-through-a-branch-is-refused -->
The assignment of a tied promise to a variable declared before it is refused, though the branch cancels the promise it replaces and the `await` after the join reads the one the branch chose.

```maxon
typealias Tally = int(0 to u64.max)

function bump(mutates n Tally, k Tally) returns Tally
	sleep(5)
	n = try n + 1 otherwise panic("out of range")
	return k
end 'bump'

function run(flag bool, mutates a Tally, mutates b Tally) returns Tally
	var promise = async bump(a, k: 1)
	if flag 'second'
		promise.cancel()
		promise = async bump(b, k: 2)
	end 'second'
	let k = await promise
	return k
end 'run'

function main() returns ExitCode
	var a = 5 as Tally
	var b = 6 as Tally
	let r = run(true, a: a, b: b)
	print("{a} {b} {r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3212: <fragment>:14:13: the promise of this `async` call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data
```

<!-- test: cancelling-the-join-of-two-tied-promises-is-refused -->
Cancelling `chosen`, the join of two promises tied to mutable data, cancels neither `first` nor `second`, so each is dropped while its coroutine still holds the data it was given.

```maxon
typealias Tally = int(0 to 1024)

type Row
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Row'

type Holder
	export var row as Row

	static function create() returns Self
		return Self{row: Row.create(0)}
	end 'create'
end 'Holder'

function bump(mutates row Row) returns Tally
	sleep(1)
	row.n = try row.n + 1 otherwise panic("out of range")
	return row.n
end 'bump'

function settle(mutates row Row, mutates spare Row, flag bool)
	let first = async bump(row)
	let second = async bump(spare)
	let chosen = first if flag else second
	chosen.cancel()
end 'settle'

function main() returns ExitCode
	var holder = Holder.create()
	var spare = Row.create(0)
	settle(holder.row, spare: spare, flag: true)
	return 0
end 'main'
```
```maxoncstderr
error E3212: specs/regions-tied/cancelling-the-join-of-two-tied-promises-is-refused.maxon:27:2: this exit leaves 'first' neither awaited nor cancelled, and the coroutine of the `async` call at 27:14 still holds the data it was given: `await first` or call `first.cancel()` before this exit
error E3212: specs/regions-tied/cancelling-the-join-of-two-tied-promises-is-refused.maxon:28:2: this exit leaves 'second' neither awaited nor cancelled, and the coroutine of the `async` call at 28:15 still holds the data it was given: `await second` or call `second.cancel()` before this exit
error E3212: specs/regions-tied/cancelling-the-join-of-two-tied-promises-is-refused.maxon:29:15: the promise of this `async` call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data
error E3212: specs/regions-tied/cancelling-the-join-of-two-tied-promises-is-refused.maxon:29:34: the promise of this `async` call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data
```
