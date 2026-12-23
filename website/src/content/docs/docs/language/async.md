---
title: Async & Concurrency
description: Coroutines, awaiting results, overlapping waits, and cancellation.
sidebar:
  order: 13
---

Maxon has three concurrency tools:

- **`async` / `await`** start a **coroutine** on the current green thread. Coroutines overlap *waiting*, for a timer, a
  socket or a child process, without creating threads.
- **`parallel`** is a loop whose iterations run at once on the processors, for work that only computes.
- **`service`** declares state that handles one message at a time, on a green thread of its own, in parallel with
  other services. `spawn` starts one, and other code talks to it through messages.

All three run on the runtime's scheduler, which maps green threads onto a pool of OS threads. There are no locks,
atomics or shared mutable cells in user code. A value belongs to one thread at a time; it reaches another only as the
argument or reply of a message, which moves it, as what a parallel loop's iterations read, which lends it until the
loop ends, or as a [frozen value](#frozen-values--freeze-share-and-thaw), which any number of threads read at once.

## Starting a Coroutine

`async` before a call starts the callee as a coroutine and returns a **promise**:

```maxon
typealias Score = int(0 to 1000)

function slowDouble(n Score, delay Milliseconds) returns Score
	sleep(delay)
	print("finished {n} after {delay} ms\n")
	return try n * 2 otherwise 0
end 'slowDouble'

function main() returns ExitCode
	let a = async slowDouble(10, delay: 60)
	let b = async slowDouble(20, delay: 20)
	let ra = await a
	let rb = await b
	print("sum={ra + rb}\n")
	return 0
end 'main'
```

It prints `finished 20 after 20 ms`, `finished 10 after 60 ms`, then `sum=60`. Both coroutines start before either is awaited, so their sleeps overlap and the program takes about 60 ms, not 80.
The caller goes on after `async`; a coroutine runs once its caller waits, and the coroutines of one green thread never
run at once.

- `sleep(milliseconds)` parks the current green thread; it takes a `Milliseconds` value.
- `async` applies to a direct call of a function or a static function. A method of a value, a closure, a function
  value, a built-in of the raw surface (`__Builtins.*`) and a function that returns a float are **E2015**; a call may
  pass any number of arguments. A built-in the library declares (`File.readText`, `Subprocess.run`, ...) may be
  started like any function.
- `async` may start any function, one that never waits too: a coroutine that only computes simply runs when its caller
  waits. To spread computation over the processors, use a [parallel loop](#the-parallel-loop--parallel) or services.

**What the coroutine takes of its caller.** An async call lends, instead of copying:

- a scalar is copied, and a value passed to a `consumes` parameter moves into the coroutine;
- a place passed to a `let` parameter is lent to the coroutine to read until the promise is awaited: a variable or a
  field, an element of a collection, or what a method lends. The caller may read it meanwhile, but changing what it lies
  in (the collection, or the method's receiver), moving it or passing it `mutates` is **E3943**. An element of a value the
  statement makes is no place to lend: bind the value to a local first;
- a temporary passed to a `let` parameter, and a managed default the statement fills in for one, belong to the coroutine,
  which drops them when the function has returned, or at a cancel before it started. Where the function returns a place
  `borrowed` or a result that holds a borrow, what that result may lie in or borrow stays the statement's, as in the call
  without `async`;
- an argument that holds a borrow, such as a view of an array, lends what it borrows, as a place is lent: the array's
  local is the coroutine's to read until the await. A view of a value the statement makes is **E3927**: bind it to a local
  first;
- where the statement awaits the coroutine it starts, as in `await async head(makeBytes().slice(0, endIndex: 4))`, what the
  statement makes lasts until the statement ends, so an argument may lie in it or borrow it, as in the call without `async`;
- a local `var` or a `mutates` parameter, or a field of one, passed to a `mutates` parameter is lent to the coroutine to
  change until the await: any use of it before then is **E3102**. Anything else passed by reference (an element, a
  field of `self`, a capture) is **E2015**, and a variable that a live function value borrows is **E3186**, both also where
  the statement awaits the coroutine it starts;
- a promise is taken only by a `consumes` parameter (**E3141** at a `let` one).

```maxon
typealias Count = int(0 to 1000)

typealias Counts = Array with Count

function fill(mutates xs Counts)
	sleep(1)
	xs.push(4)
end 'fill'

function main() returns ExitCode
	var xs = Counts.create(0)
	let filling = async fill(xs)
	await filling
	print("{xs.count()}\n")
	return 0
end 'main'
```

A read of `xs` between the `async` and the `await` would be **E3102** (``use of moved value 'xs': it is lent to the
coroutine of the `async` call at 12:16 until that promise is awaited or cancelled``).

## Awaiting Results

`await promise` returns the coroutine's result. If it has finished, `await` returns at once; otherwise the awaiting
green thread **parks** and the scheduler runs other work until the result is ready. A coroutine that returns nothing
is awaited as a statement: `await p`. `await` of what is not a promise is **E3005**.

A promise is consumed exactly once. Awaiting it again, or using it after `.cancel()`, is **E3142**; awaiting inside a
loop a promise that was started outside the loop is **E3100**. `p.isComplete()` asks whether the coroutine has
finished, without waiting and without consuming the promise, and `p.requestCancel()` asks it to end early and consumes
nothing either ([Cancellation and Dropped Promises](#cancellation-and-dropped-promises)).

**A borrowed result.** The await of a function that `returns borrowed T` gives the place that the call without `async`
gives, with the same lenders, the same life and the same errors: a change of what lends it while it is still read is
**E3186**, and moving it into an owner is **E3900** or **E3901**.

```maxon
typealias Level = int(0 to 100)

typealias Levels = Array with Level

function higher(a Levels, b Levels) returns borrowed Levels
	sleep(1)
	if a.count() < b.count() then return b
	return a
end 'higher'

function main() returns ExitCode
	let day = Levels from [3, 4]
	var night = Levels from [1]
	let comparing = async higher(day, b: night)
	let longest = await comparing
	print("{longest.count()}\n")
	night.push(2)
	return 0
end 'main'
```

A `night.push(2)` before the `print` is **E3186**, and one before the `await` **E3943**. The promise of such a call never
leaves the function that started it, whatever the call was given: returning it, storing it, passing it on, or giving its
variable another promise is **E3212**. Bound to a variable, it lends from nothing that its statement makes: `let p = async
higher(day, b: makeLevels())` is **E3927**, as `let got = higher(day, b: makeLevels())` is, while `(await async higher(day,
b: makeLevels())).count()` reads the place before the statement ends.

**A result that holds a borrow.** A function started with `async` may give a value that holds a borrow: a view such as a
slice, a record or tuple that holds one, or an iterator. The await gives the value to the awaiter, which owns and drops
it, and it borrows what the result of the call without `async` would, with the same errors: changing a lender while the
result is in scope is **E3186**, and letting the result outlive a lender is **E3927**. A function that `returns borrowed`
a view follows the same rules. Until the await, the lenders are lent to the coroutine (**E3943**, or **E3102** for a
`mutates` argument). The promise is tied to its scope (**E3212**), whatever the call was given, and its variable takes no
other promise. In `(await async f(makeLevels())).count()` a temporary argument lives to the end of the statement, as in
the call without `async`; binding a promise over a temporary, or over an omitted managed default, that the result may
borrow is **E3927**. A promise whose error type holds a borrow is refused.

```maxon
typealias Level = int(0 to 100)

typealias Levels = Array with Level

typealias LevelView = ArrayView with Level

function firstTwo(levels Levels) returns LevelView
	sleep(1)
	return try levels.slice(0, endIndex: 2) otherwise panic("fewer than two levels")
end 'firstTwo'

function main() returns ExitCode
	var day = Levels from [3, 4, 5]
	if day.count() > 0 'read'
		let taking = async firstTwo(day)
		let early = await taking
		print("{early.count()}\n")
	end 'read'
	day.push(6)
	return 0
end 'main'
```

Without the block around `taking` and `early`, the `day.push(6)` is **E3186**:

```maxon error
typealias Level = int(0 to 100)

typealias Levels = Array with Level

typealias LevelView = ArrayView with Level

function firstTwo(levels Levels) returns LevelView
	sleep(1)
	return try levels.slice(0, endIndex: 2) otherwise panic("fewer than two levels")
end 'firstTwo'

function main() returns ExitCode
	var day = Levels from [3, 4, 5]
	let taking = async firstTwo(day)
	let early = await taking
	day.push(6) // E3186: early holds a borrow of day
	print("{early.count()}\n")
	return 0
end 'main'
```

## Throwing Async Functions

A promise from a throwing function is awaited with `try await`, which accepts every `otherwise` form a synchronous
`try` does:

```maxon
enum FetchError implements Error
	notFound
end 'FetchError'

function lookup(key String) returns String throws FetchError
	sleep(5)
	if key == "missing" then throw FetchError.notFound
	return "value-of-{key}"
end 'lookup'

function main() returns ExitCode
	let good = async lookup("x")
	let bad = async lookup("missing")
	let g = try await good otherwise "none"
	let m = try await bad otherwise (e) 'failed'
		match e 'why'
			notFound then print("lookup failed: notFound\n")
		end 'why'
		return 0
	end 'failed'
	print("{g} {m}\n")
	return 1
end 'main'
```

A plain `await` on a throwing promise is **E3057**, unless a [`try` block](/docs/language/error-handling/#try-blocks) or a
[`test` body](/docs/language/testing/#uncaught-errors-in-tests) handles it. The promise of a function that returns `T` is a `Promise with T`;
of one that also throws `E`, a `Promise with (T, E)`.

## Tied and Must-Use Promises

**A promise in a local is linear.** It is never copied and never dropped there: on every path out of its scope it is
awaited, cancelled with `.cancel()`, returned, or passed to a `consumes` parameter. Dropping it at the end of its
scope, overwriting it, or leaving on a path that does none of these is **E3213** (a failure that ends a test aside:
[Uncaught Errors in Tests](/docs/language/testing/#uncaught-errors-in-tests)):

```text
error E3213: this drops 'later', which was never awaited, cancelled, stored or returned: `await later`, call `later.cancel()`, store it or return it
```

Where the promise's result or error cannot be dropped, as a value with a destructor cannot, the message names the await
alone, since the cancel is refused.

A closure does not own a promise: one that captures a promise, or a local that holds one at any depth, is **E3141**, and so is
one in generic code, at each instance whose type argument makes what it captures hold one. A coroutine belongs to the green
thread that started it, and a closure may be stored or sent anywhere while its type says nothing of what it owns. Copy the
fields the closure reads into locals before it, or pass the value to its call as an argument. A closure that only borrows the
value, as it does a parameter of the function it is written in, may read it:

```maxon error
type Job
	export var result as Promise with Count
	export var name as String
end 'Job'

function namer(consumes job Job) returns function() returns String
	return function() gives job.name.clone() // E3141: the closure would own job, and job.result with it
end 'namer'
```

**A promise whose call lent anything is tied** to what it borrows, and so is the promise of a borrowed place or of a
result that holds a borrow, whatever its call was given. It is bound by the declaration of a local, and it
is awaited or cancelled there, on every way out of the function, an early `return`, a `throw` and a propagating `try`
included (a failure that ends a test aside: [Uncaught Errors in Tests](/docs/language/testing/#uncaught-errors-in-tests)). Returning it, storing it, passing it on, assigning it to a variable declared before it, or leaving it
unawaited is **E3212**:

```text
error E3212: this exit leaves 'p' neither awaited nor cancelled, and the coroutine of the `async` call at 12:10 still holds the data it was given: `await p` or call `p.cancel()` before this exit
```

So every coroutine ends before the frames that lent it anything do. A call that lends nothing, one given only scalars
and values it consumes, gives an untied promise, which may be returned and stored, unless its result is a borrowed
place or holds a borrow. A view, such as a slice, given to a `let` parameter ties the promise whatever it borrows, a constant too,
since its words lie in the function that starts the coroutine: give the coroutine an array of its own, `.toArray()`, to hand the
promise on.

## Promises in Collections and Fields

A promise can be held by an array, a map, a record, a tuple or a union's payload when its type is named (`Promise with
T`, `Promise with (T, E)`). Its holder owns the coroutine: dropping the holder cancels every promise it holds, and a
store into a promise field drops what the field held, so each needs promises whose result and error can be dropped
(**E3919**, or **E3017** where a type parameter's `Droppable` bound asks it). A record, a tuple or a union that holds
other promises is taken apart, and each promise awaited and its value ended. An array, a `List`, a `SlotMap` or a
`Slots` of them is emptied in the same way and then ended with `dropEmpty()`. A `Map` takes only values that can be
dropped (**E3017**). A promise leaves an array only by a call that removes it: `pop`,
`remove(at)`, `swapRemove(at)` or `drain()`. A read such as `get(i)`, `first()` or the variable of a `for` lends the
element, so awaiting it is **E3901**, whose message names those calls. `Slots with T`, a library collection, keeps
promises at stable indices and gives one back with `take(at)`.

```maxon
typealias Tag = int(0 to 100)

typealias TagPromises = Array with Promise with Tag

function nap(delay Milliseconds, tag Tag) returns Tag
	sleep(delay)
	return tag
end 'nap'

function main() returns ExitCode
	var naps = TagPromises.create(0)
	naps.push(async nap(200, tag: 1))
	naps.push(async nap(20, tag: 2))
	naps.push(async nap(100, tag: 3))
	let first = naps.awaitAny()
	print("first finished: index {first}\n")
	var sum = 0 as Tag
	for p in naps.drain() 'each'
		sum = try sum + await p otherwise sum
	end 'each'
	print("sum of tags={sum}\n")
	return 0
end 'main'
```

Output: `first finished: index 1`, then `sum of tags=6`. `promises.awaitAny()` parks until any promise of the array has
finished and returns its index. It consumes none of them. Each promise can have only one waiter, so `Array.awaitAny`
and `Slots.awaitAny` take `mutates self`. Use `var` for a local collection, as with `naps` above, or `mutates` for a
parameter or receiver. An array with no promise in any slot, one that is empty or whose
every slot a take has emptied, has nothing to wait for: `awaitAny` of it panics at once with `awaitAny of an array that holds no
promise to wait for (empty, or every promise taken); push a promise or do not wait`, so check `count()` first.

A value that holds a promise is not put in an interface value (**E3919**), and never leaves the green thread that started
its coroutine: no message is given it (**E3217**), no closure owns it (**E3141**), and the body of a `parallel` loop does not
read it from around the loop (**E3963**). A coroutine that `async` starts runs on that same green thread, so it may be given
such a value or lent one. Only the owner of a promise awaits or cancels it, but a borrow, such as one through a closure that a
parallel loop calls, may ask it `isComplete()` and `requestCancel()`.

## Cancellation and Dropped Promises

`promise.cancel()` consumes a promise as `await` does, and waits for the coroutine if it has started. Dropping a
promise held in a container or a field cancels it the same way. Dropping a value cancels every promise it holds, at any
depth, before it waits for any, so no coroutine that has not started starts: the promises of a record in a record, of a
union's payload and of the elements of a collection. The drop ends once every one of those coroutines has ended, and what each gave is dropped. Promises that such a result
holds are cancelled once that result is dropped, after its coroutine has ended.

A cancel takes nothing from the coroutine, so it is only for a promise whose result and error can be dropped. Where one has
a destructor, holds a value that has one, or is the owner of a service, the cancel is **E3017**, since `cancel()` bounds
the result and the error `Droppable`; the drop of such a promise in a local is **E3213** whatever it gives, and its drop
as a part of what holds it and a discarded reply (`_ = try h.message()`) are **E3919**: await the promise and end the
value it gives. To stop its work early first, ask with `requestCancel()`, below. For the same reason `cancel()` meets a requirement of an interface only for a conformance whose `where`
gives those bounds (`extension Promise implements Stops where T implements Droppable, E implements Droppable`), else
**E3016**: a call through the interface would cancel a promise of any result.

- A coroutine that has **not started** never runs, and what it was given to own is dropped.
- A coroutine that has **already started** is not torn down where it stands. It is marked, and its waits end early: a
  `sleep` it is in or makes ends at once after a yield, and so does a wait on the event queue, such as a socket or pipe
  read or write, an accept, or a wait for a child's exit, which then fails as a cancelled operation. A task's send that
  is parked for backpressure (see Backpressure) stops waiting for room and fails with `SendError.cancelled`, its
  arguments given back where its kind gives them back; a later send of the coroutine that would park fails so too, so a
  cancelled coroutine never waits for room. A coroutine of a message, a factory or a `finish` never parks at a send, so
  a cancel fails none of its sends. A send that nothing slows is still queued, so the coroutine may end a
  linear value it holds by sending it. A run of a child process that collects its output (`MxSubprocess.run`,
  `Subprocess.run`, `runChildFedAfterLine`), and a `StreamingSubprocess.wait`, ends its wait and fails with `ioFailed`: the cancel ends the wait, not the child, which runs on
  with what it started, its output read by nobody, until it exits by itself or the program ends. The wait ends at once,
  or, where an end of the child's process tree is in progress (at its exit, at the run's deadline or by a `RunEnd`),
  once that end is made. A cancelled run leaves its child to neither its deadline nor its `RunEnd`, so where the child
  must not outlive the run, end it with the `RunEnd` before the cancel or in place of it;
  `Process.endDescendants()` ends it after the cancel. A call that
  blocks its OS thread instead (a regular file's read or write, standard input or output) is not interrupted; the
  cancel waits for it to return. The coroutine runs on to the end of its own code, so a linear value it holds is still
  ended by that code.
- The cancel reaches the coroutines the cancelled one waits on. When it is parked in an `await` or an `awaitAny`, or
  enters one after the cancel, each coroutine it waits on there is cancelled too, and so on down the chain: their waits
  end early and they run to the end of their own code, one that had not started included, since the `await` still takes
  what it gives. The `await` returns that coroutine's result, and the `awaitAny`
  gives the index of one that finished, as each does without a cancel. A coroutine that must finish whatever happens is
  awaited outside the coroutine that may be cancelled. A service's message runs on whatever cancels its reply's awaiter.
- The cancel reaches the iterations of a parallel loop the coroutine runs, on every processor, as it reaches the coroutine's own
  code: a `sleep` or a wait on the event queue in one ends early, an `await` or an `awaitAny` in one cancels what it waits on, a
  send that would park for backpressure (in a task's loop) fails with `SendError.cancelled`, and `Scheduler.quiesce()` returns
  at once with the count as it stands. The cancel skips no iteration, and the loop returns, or throws what an iteration
  throws, as any loop does. A loop whose iterations must wait whatever happens runs outside the coroutine that may be cancelled, where nothing cancels it: a coroutine that the cancelled one awaits, or
  that an iteration awaits, is cancelled with it.
- The cancel then drops what the coroutine returned, a value or an error.

`promise.requestCancel()` asks the coroutine to end early and keeps the promise: it neither waits nor consumes it, and the
`await` it still owes gives what the function gave, a result or an error. A cancel ends the promise and drops that outcome,
so it needs one that can be dropped; a request drops nothing, so a promise of any result and error takes it. The coroutine
is marked as a cancel marks it, with all that is said above of its waits, its sends, the coroutines it waits on and its
parallel loops, except that a function that has not started still runs, its waits ending at once. What the call was lent
stays lent until the `await`. A second request, or one to work that has finished, does nothing. A message a service is
called with runs on, so a request to its reply changes nothing.

```maxon
typealias Port = int(0 to 65535)

type Session
	let port as Port

	static function open(port Port) returns Self
		sleep(60000)
		print("opened {port}\n")
		return Self{port: port}
	end 'open'

	function close(destructs self)
		print("closed {self.port}\n")
	end 'close'
end 'Session'

function main() returns ExitCode
	let opening = async Session.open(80)
	opening.requestCancel()
	let session = await opening
	session.close()
	return 0
end 'main'
```

Output: `opened 80`, then `closed 80`. The request ends the sleep. A `Session` has a destructor, so `opening.cancel()`
would be **E3017**, and the `await` gives the session to be closed.

## Yielding

`Scheduler.yield()` gives other runnable work a turn and then continues: first the coroutines of its own green thread
that are waiting to run, else other runnable green threads. It never blocks and uses no timer (unlike `sleep(0)`).
Use it in a loop that polls; use `await` or `sleep` to actually wait.

## The Parallel Loop — `parallel`

`parallel` is a `for` whose iterations run at once on the processors. It has three spellings:

- `parallel i in a upto b` (or `to`) runs the body for each integer of the range;
- `parallel x in xs` over an `Array` lends each iteration its own element to change; where the function may change
  `xs`, assigning `x` stores into the array;
- `parallel (i, x) in xs.enumerated()` adds the index of each element.

There is no loop that collects values, so results are written into the elements of a preallocated array:

```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

function main() returns ExitCode
	let base = 3 as Num
	var squares = Nums.filled(6, value: 0)
	parallel (i, sq) in squares.enumerated() 'squares'
		sq = try (i as Num) * (i as Num) + base otherwise 0
	end 'squares'
	parallel x in squares 'halve'
		x = x / 2
	end 'halve'
	var total = 0 as Num
	for x in squares 'sum'
		total = try total + x otherwise total
	end 'sum'
	print("{total}\n")
	return 0
end 'main'
```

Output: `35`. The checker proves the body safe from the borrow rules, with no run-time check:

- It reads what is around it, and changes or moves only its own element and what it declares (**E3962**, which says
  to write each iteration's result into its element and combine them after the loop). It does not name the array
  whose elements it lends.
- What it reads from around it must be able to cross between threads: a promise or an OS handle is **E3963**, and so
  is an array of them walked by the loop. The error of a failure that leaves the body crosses back where a handler
  that names it or the function's caller takes it, so one whose type may hold either, or the owner of a service, is **E3963** too: handle it in the
  body. It may borrow what outlives the loop, as any error may (**E3927**). Under a `try` block whose handler names no error, or in a test, each iteration drops its own error before its locals
  end, so that error may borrow them and may hold a promise. Generic code is checked at each instance.
- The loop throws the error of one iteration and drops those of the others, so an error that leaves the body to such a
  handler or to the caller must be one that can be dropped: one that holds a value with a destructor is **E3919** at the
  loop. End it in the body with a handler of its own, or throw one that can be dropped. An error over a type parameter
  needs a `Droppable` bound there.
- In a test the iteration that fails drops its own error, so the error of a failure that no handler catches must be one
  that can be dropped (**E3919** at the loop): a lock it holds would stay held, and the other iterations could wait for it
  for good. The error's type decides, whatever case is thrown.
- `continue` of the loop ends one iteration; `break`, a jump to a loop around it, and `return` are **E3961**. To stop
  the loop, throw: a body that throws makes the loop throw the error of the lowest index that failed. Every iteration
  below that index runs, and one past it may run too. The processors take the indices in chunks of consecutive ones: a
  chunk ends at its first iteration that throws, a chunk that has begun otherwise runs to its end, and a chunk that has
  not begun and lies past a failed index is not run. With one processor, or `@workers 1`, the loop is one chunk, so no
  iteration past the failed one runs. The body fails with one error type or several as any code there does: with several
  under a `try` block whose handler names no error, or in a test, which fails with the error of the lowest index.
- It walks a range of integers or an `Array`; anything else (a String's characters, `drain()`, a type with the
  iteration protocol) is **E3960**.
- It may await, sleep, send to a service and nest another parallel loop. A cancel of the coroutine that runs the loop
  reaches every iteration, on whichever processor it runs, and the iterations of a loop nested in one: every wait in it that a
  cancel ends (a `sleep`, a wait on the event queue, an `await` or `awaitAny`, a send that would park for backpressure,
  `Scheduler.quiesce()`) ends as the coroutine's own does (see [Cancellation and Dropped
  Promises](#cancellation-and-dropped-promises)). The cancel skips no iteration, and the loop returns, or throws what an
  iteration throws, as any loop does.

`@workers n`, on the line above the loop, caps how many of its chunks run at once, the caller's among them. `n` is a
`WorkerCount`, a count from 1, which `Scheduler.processorCount()` returns, so `@workers Scheduler.processorCount()`
needs no conversion. A loop of 0 or 1 indices, or one run with one processor, runs on the caller and allocates
nothing. The first spelling, `parallel for`, is gone: `for` after `parallel` is a syntax error.

## Services — `spawn`

A **service** is declared with `service`, which takes the body of a `type`: fields, static functions and methods.
Its `export` and `public` instance methods are its **messages**. `spawn T.factory(args)` starts it: the static
factory builds the state, and each message runs on the service's own green thread, one at a time, in the order the
sends were made.

```maxon
typealias Count = int(0 to 1000000)

service Calc
	var count as Count

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function bump(mutates self, by Count)
		self.count = try self.count + by otherwise self.count
	end 'bump'

	export function total() returns Count
		return self.count
	end 'total'
end 'Calc'

function main() returns ExitCode
	let calc = spawn Calc.create()
	try calc.bump(3) otherwise ignore
	try calc.bump(4) otherwise ignore
	let n = try await calc.total() otherwise 0
	print("total={n}\n")
	calc.handle.shutdown()
	calc.wait()
	return 0
end 'main'
```

Output: `total=7`.

- **`spawn` starts a `service` alone.** A spawn of a type declared with `type` is **E3134**, whose fix declares it
  `service`; so is a spawn whose target is not a static factory returning the type. A factory that cannot throw runs as the service's first message, and the spawn returns
  at once; one that throws runs where the spawn is, and the spawn fails with its error (`try spawn ...`). `spawn` is
  a contextual keyword, still usable as a name; `service` and `parallel` are reserved words.
- **Every service has a message union**, `Calc.Message`, with a case for each of its messages: code writes its cases
  (`Calc.Message.bump(3)`) and reads a case's `name`, and a `@policy` function takes the messages
  as values of it. A generic service's is `Box.Message with Small`, or `SmallBox.Message` through a typealias of an instance,
  from any module. The one service without it declares a member `Message` of its own and has no message that names a
  policy.
- **The rules of a service are checked at its declaration**, in its own module, whether or not anything spawns it.
- **The compiler declares the types `T.handle` and `T.owner` for every service `T`.** A `static let`, `static function`
  or nested `typealias` named `handle` or `owner` in the service or an extension of it is a duplicate declaration
  (**E3006**). Fields, instance methods and messages can use either name because they are reached through a value.
- **A generic service** (`service Box uses T`) is one service per instance; its handle is spelled through a
  typealias, `typealias SmallBox = Box.handle with Small`. Every type the compiler makes for it is named at an instance
  the same way, the type arguments after the member being the service's: `Box.request with Small`,
  `Box.take.sendError with Small`, `Box.work.awaitError with Small`. Inside the service the member written bare is at
  the service's own parameters; outside it, bare, it is **E2056**. The [`unionCases`](/docs/language/enums-unions/#union-cases-discriminant-as-an-enum)
  of one of these unions takes no type argument and is written bare anywhere.
- **A generic service never loses a value that cannot be dropped.** A parameter such as `Crate with T`, built from a type
  parameter that nothing says is droppable, gives its message a send error of its own, the same union at every instance:
  `Box.take.sendError with Token` gives the crate back, and at a type argument that can be dropped `otherwise ignore` is legal.
  What a message may not do with a value that cannot be dropped is judged at the instance: a `let` parameter (**E3966**), a
  policy other than `Keep` (**E3967**) and `StopsNow` (**E3969**) at the spawn, a post (**E3968**) and an interface handle
  (**E3177**) at the instance of the handle. A message whose own `where` the instance does not meet is none of it; where
  that `where` asks an interface only another module sees the type argument conform to, its send is judged too. A message with a policy or of a service that implements `StopsNow` fails its send
  with `SendError` or `SendBusyError`, since it runs only where its arguments can be dropped. `where T implements Droppable`
  on a message keeps it off every instance at a type with a destructor, and its send fails with `SendError`.
- **A message may take these types too**, of its own service as of another. The request union holds what the messages take, so
  a message takes a request of its own service in a container, `consumes earlier Array with Store.request`, or directly
  where another message makes a request without one. Where no request can be made without another first, as where the one
  message takes `earlier Store.request`, it is **E4014** at the parameter. A message that takes the error of its own send
  is **E4014** too, since each case of that error holds the message's arguments: take the parts of the error, or a union of
  your own with a case that holds none of it. A message of a generic service that takes one of these types over a larger
  type argument than its own, `Array with (Box.request with (Box.handle with T))`, is **E3184**.
- **Inside a message**, `self.handle` is a handle to the service itself, `self.stop()` stops it after the queued
  messages, and `reply.later()` defers the reply ([Deferred Replies](#deferred-replies--reply)). A `type` has none of
  these (**E3222**).
- **What a message, a factory or a `finish` runs in a coroutine or a parallel loop works for its service**, however
  deeply the two are nested, as a direct call does: `self.handle` and `self.stop()` there are the service's,
  `underLoad()` gives its load, a send does not park for backpressure, and the service's own end waits for a service
  that an owner's `shutdown()` or `stopNow()` or a one-shot ends there.
- **They act on the service whose state they are called on**, which is the one that runs, since
  [a state stays with its service](#a-services-state). Only a throwing factory makes a state with no service: in the methods
  that it calls on one, and in those that its caller calls on one that it threw, `self.handle` panics, and `self.stop()` and
  `self.stopNow()` do nothing.

### A Service's State

A value of a service's type is a **state** of the service. The service that a spawn starts runs on the one that its factory
returned, and nothing else has it: other code reaches it by messages, through a handle. A factory may make others while it
works, which end with it.

```maxon
typealias Count = int(0 to 1000)

service Tally
	var count as Count

	static function create(first Count) returns Self
		var made = Self{count: 0}
		made.add(first)
		return made
	end 'create'

	function add(mutates self, n Count)
		self.count = try self.count + n otherwise self.count
	end 'add'

	export function total() returns Count
		return self.count
	end 'total'
end 'Tally'

function main() returns ExitCode
	let tally = spawn Tally.create(4)
	let n = try await tally.total() otherwise 0
	print("total={n}\n")
	tally.handle.shutdown()
	tally.wait()
	return 0
end 'main'
```

Output: `total=4`.

- **Only a factory makes one.** The record literal of a service's type is written in the body of a factory that returns
  that very type, and a factory is called by a `spawn` alone. A literal anywhere else, in a static function that returns
  something else, in a closure or in a `static let`, is **E3972**, and so is any other call of a factory. A factory of
  `Box` that returns a `Box with Number` returns another type than its own, so it makes no state. A factory is no
  function value either (**E2078**): a closure that spawns it is one, `function(n Count) gives spawn Tally.create(n)`.
- **It is never copied.** `clone()` of a state is **E3918**, and a service's type is no `Copyable` type argument
  (**E3017**).
- **It never leaves its service.** A state is no parameter of a message or a factory and no reply (**E3217**), no error of
  a message (**E3140**), no error that leaves a `parallel` loop (**E3963**), no frozen value (**E3171**) and no interface
  value (**E3217**), and no closure owns one (**E3141**). A closure that only reads `self` is legal, and a helper of every
  type that implements `Named` takes a state at a type parameter, `uses T where T implements Named`.
- **No state holds a state**, of its own service or of another: a field of a service whose type is or holds one is
  **E3972**. A service that needs another holds its handle, or the owner that a spawn gives.

Within the service a state is lent as any value is: a message calls its methods, passes it to a `let` or `mutates`
parameter, and reads it in its coroutines and its `parallel` loops. What two services share, or a program uses with no
service, goes in a `type`.

### Owners and Handles

`spawn` gives the service's **owner**, a `T.owner`, and the owner ends the service. It is linear, like an open file:

- It is never copied: `clone()` of it is **E3918**, whose fix writes `o.handle`.
- It is never dropped. The scope that holds it ends it on every path out with `o.shutdown()` (the queued messages run,
  then the service ends), `o.stopNow()`, or `o.wait()` (waits until the service has ended however it ends), or moves it
  on, else **E3919**. A bare `spawn W.f()` statement leaves its owner unended and is **E3919** too.
- `o.shutdown()` consumes it, so a send through `o` after it is **E3102**. Send before the shutdown, or, where the
  code may wait, write `o.handle.shutdown()` and end with `o.wait()`; `maxon fix --choices` writes the `.handle`.
- `maxon fix` writes a missing end by who runs the function. One that a message, a factory or a `finish` is or runs, or a
  method meeting a requirement of an interface that `requires service`, may not wait ([Holders Never Wait](#holders-never-wait)),
  so it gets `o.shutdown()`, even when a task calls it too, which then does not wait for that service. Any other gets
  `o.handle.shutdown()` and `o.wait()`. A call from another module is not seen: the function has the ends of a task, and
  the message of the other module that calls it is **E3221**.
- `_ = spawn W.f()` is a **one-shot**: the service is shut down once it has run what it was sent.
- It does not cross to another thread, and a closure does not capture it. It may be held by a local, a field, an
  element, a union's payload and a service's state, and returned. A state that holds owners implements `Ends` and
  ends them in its `finish` (below).

`o.handle` gives a **handle**, `T.handle`: one word that holds nothing and keeps nothing alive. Handles are copied
freely, cross in messages and may be kept anywhere, a service's state included, even its own handle. Where a
`T.handle` is expected, an owner lends one and stays where it is (`report(counter)` below). A send through a handle
of a service that has ended fails with `serviceStopped`. `h.stopped()` gives a promise that completes when the service
has ended, `h.notifyStopped(message)` posts a message to another service then, and `h.isStopRequested()` says whether
it was asked to stop ([Stopping a Service](#stopping-a-service)).

**The process exits when `main` returns**, as a Go program does. A service still running, a queued message, a timer or
a green thread is cut off where it is, and its `finish` does not run. A value that cannot be dropped, such as an open
file, is not ended when one of them holds it, a queued message included: the system closes files and sockets, but no
destructor runs, so a commit or a flush that one would have done is not done. So `main` ends its services and waits for them,
`x.handle.shutdown()` then `x.wait()`, and awaits its promises before it returns. A service's own end waits for the
services it ended as their owner, in a message, a factory or a `finish` or in a coroutine or a parallel loop of one, so
where one of them never ends, neither does it.

### Messages and Replies

- **Every send is a throwing call**, written `try h.message(...)` with an `otherwise`, propagated, or inside a
  block-form `try`; a send without `try` where nothing catches is **E3057**. It fails, with `SendError`, as
  `serviceStopped` once the service has stopped, and as `cancelled` where a cancelled coroutine's send would park for
  backpressure (see Cancellation and Dropped Promises). A message that takes a value that cannot be dropped (a `TcpClient`, a `Timer`) fails instead with an
  error of its own, `Sink.take.sendError`, whose cases `serviceStopped` and `cancelled` each hold the arguments, in the order of the
  parameters, so the sender gets them back: `try h.take(file) otherwise (e)` ends them with `match consumes e`, and dropping
  the error is **E3919**. A function that propagates it names it, `throws Sink.take.sendError` (`lib.Sink.take.sendError`
  from another module); naming one of a kind that takes nothing that cannot be dropped is **E3011**. Where that kind's send
  fails with `SendError`, `maxon fix` writes `SendError` over the whole name, unless the bare name there is another
  declaration's or a module's, a comment stands inside the name, the name is all that a `typealias` names, or the
  annotation before the message declares no policy. A mailbox has no
  capacity: a send never fails because the service is busy, though backpressure may slow it (below).
- **Replies.** A message that returns or throws replies. `try await h.total() otherwise 0` sends and awaits; `let p =
  try h.total()` sends and keeps the reply as a promise (`Promise with T`, or `Promise with (T, E)` for a message that
  throws), awaited later. A reply's promise is never tied. A replying message sent as a statement is **E3190**: await
  it, keep it, or drop it on purpose with `_ = try h.total() ...`.
- **The error of an await.** An await fails with what the message's handler throws, unless the reply may fail with more:
  a message whose policy sheds it fails `busy`, and one of a service that implements `StopsNow` fails `serviceStopped`.
  Its await then fails with an enum the compiler makes, `Worker.work.awaitError` (`lib.Worker.work.awaitError` from
  another module): the handler's cases, then `busy`, then `serviceStopped`. It is named wherever a type is written,
  `Array with Promise with (Count, Worker.work.awaitError)`, and its cases are values, `Worker.work.awaitError.busy`.
  Naming it for a message whose await fails with what its handler throws alone, that has no reply, or of an interface,
  is **E3011**, with the reason; a handler whose await's error would begin with itself, through the await errors the
  handlers throw, is **E3091**.
- **Only messages are sent.** A call through a handle of a method that is not `export` or `public`, or of a static,
  is **E3136**. A message is as visible as its service and no more (**E3167**).
- **A service may not declare a method that a built-in one hides** (**E3973**): `wait`, `shutdown` or `stopNow`, the
  ends of its owner, or a message named `stopped`, `notifyStopped`, `post`, `mostQueued` or `isStopRequested`, a method
  of every handle. A method that is no message may have those last five names.
- **An extension adds no message, factory or `finish` of a service, and no service or policy interface.** An `extension` of a `service` may not declare an
  `export` or `public` instance method with no type parameters of its own (a message), a static function that returns the
  service (a factory) or a method named `finish`; and no extension of any type says it implements an interface of the
  library's `services` module (`Ends`, `StopsNow`, `OverloadPolicy`, `CoalescingPolicy`, `SheddingPolicy`) or one that
  extends one, or adds a method that meets a requirement of one its declaration implements, as a policy's `admit` or
  `shed`; nor does an extension of such an interface add a method that meets one of its requirements, as
  `extension Ends` with a `finish` (**E3994**): declare them in the type itself, in each type that implements the
  interface. A requirement of such an interface is met by the type's declaration alone: one whose declaration lacks it is
  **E3016**, whatever an extension adds.
- **Backpressure is the runtime's.** A service that falls more than a turn (64 messages) behind slows its senders: a
  task (`main`, and the coroutines and parallel loops it runs) parks at the send, and a sending service is held after its
  handler until the receiver catches up. A send that a message, a factory or a `finish` makes in a coroutine or a parallel
  loop is its service's: it does not park. A service's sends to itself never slow it. No program chooses a number. A
  cancel of a parked coroutine ends its wait (see Cancellation and Dropped Promises), and a shutdown or a stop of the
  receiver lets every sender it slowed go.
- **Overload policies.** A message may name what becomes of its work while its service is behind with `@policy T` on
  the line above it: `Keep` (the default: senders are slowed), `Refuse` (a message with a reply fails with `busy`),
  `DropNewest`, `DropOldest`, `Latest` (only the newest message of the kind waits), and `PerClientFair`, all from the
  library's `services` module, or a program's own type that implements `OverloadPolicy`.

```maxon fragment
	@policy Latest
	export function set(mutates self, value Level)
		self.level = value
	end 'set'
```

### Stopping a Service

- `o.shutdown()`, `h.shutdown()` or `self.stop()` in a message closes the mailbox and lets the queued messages run, so
  a reply always comes. Later sends fail with `serviceStopped`. A sender that backpressure slowed is let go: a task
  waiting at its send goes on, its message queued with the others, and a sending service held after its handler runs
  its next message.
- `o.stopNow()`, `h.stopNow()` or `self.stopNow()` ends the service at once, only for a service that implements the
  library's `StopsNow`, or through the handle of an interface that extends it (**E3952** otherwise). The queued messages
  are not handled, and the awaits of their replies fail with `serviceStopped`.
- **A state that ends with its service** implements `Ends`, `function finish(consumes self)`, which the service is
  given once it has stopped, after the queued messages have run. A state that holds a value that cannot be dropped, an
  open file, a socket or an owner, must implement it (**E3956**), and its `finish` ends each such field. Only a service
  implements `Ends`: a `type`, `enum` or `union` that does, or that implements an interface extending it, is **E3998**, as
  nothing would call its `finish`. A value of another type that has something to end declares a
  [destructor](/docs/language/ownership-and-borrowing/#destructors). A type parameter may be bounded by `Ends`, and a service lends its state to it; no value of
  the interface `Ends` is ever made, since a state stays with its service.
- Nothing else ends a service: no drop of a handle ends one.
- `h.isStopRequested()` returns a `bool`: whether the service was asked to stop. Every handle (`T.handle`, `I.handle`)
  and the owner have it, and `self.handle.isStopRequested()` asks a message about its own service. It is `false` while
  the service runs, idle or overloaded, and `true` once `shutdown()`, `self.stop()` or `stopNow()` was called on it, and
  in every later state, through a handle kept after the service ended too. `true` is final; `false` may be out of date
  at once. `true` does not say that the service has ended, which `h.stopped()` tells: queued messages may still run. A
  caller that sees `true` also sees what came before the stop.

`isStopRequested()` never waits, so a message, a factory or a `finish` may call it. A long message stops itself with
it, as Go code does on `ctx.Err()`:

```maxon
typealias Count = int(0 to 1000000)

service Crawler
	var pages as Count

	static function create() returns Self
		return Self{pages: 0}
	end 'create'

	export function crawl(mutates self)
		while not self.handle.isStopRequested() 'pages'
			self.pages = try self.pages + 1 otherwise self.pages
		end 'pages'
		print("crawl stopped\n")
	end 'crawl'
end 'Crawler'

function main() returns ExitCode
	let crawler = spawn Crawler.create()
	try crawler.handle.crawl() otherwise ignore
	crawler.handle.shutdown()
	crawler.wait()
	return 0
end 'main'
```

Output: `crawl stopped`.

A message that loops until a stop holds its service, so whoever is to ask for the stop must be able to run. A task that
sends the service more messages may be slowed at a send by backpressure, and then never reaches its `shutdown()`: ask for
the stop from a party that sends the service nothing more. A coroutine that loops so without a yield keeps its parent and
its siblings from running: where one of them asks for the stop, the loop calls `Scheduler.yield()`.

### What Crosses a Message

A message's parameters, its reply, its errors and the factory's parameters must be able to cross between threads:
scalars, floats, `String`, enums, values that own their parts and hold only what crosses, frozen values, handles and
interface values. A parameter is `let` or `consumes`; either way the argument **moves** into the service, and reading
the sender's variable afterwards is **E3102**. These are **E3217** (**E3140** for an error that cannot cross back):

- a `mutates` or `sets` parameter: nothing is lent to a service, which runs after the sender's frame may be gone;
- a promise, or anything that holds one: a coroutine belongs to the green thread that started it;
- a function value, which a message could call only by waiting on what the check cannot see;
- the contents of a frozen value, which are lent;
- the [state of a service](#a-services-state), or anything that holds one;
- a value bound to its thread, such as a `MachinePin`.

```maxon error
typealias Count = int(0 to 1000)

typealias Counts = Array with Count

service Sink
	static function create() returns Self
		return Self{}
	end 'create'

	export function take(mutates xs Counts) // error E3217
		xs.push(1)
	end 'take'
end 'Sink'
```

A service's state holds no promise (**E3216**): a message or the factory awaits or cancels the coroutines it starts
before it returns. Text printed by `main` and by a service may interleave in any order; sequence it through awaited
replies when order matters.

## Interface Handles

A service may implement an interface, and `I.handle` is a handle to any service whose type implements `I`. A call of
a requirement of `I` through it is a send of the service's message of that name.

```maxon
typealias Count = int(0 to 1000000)

interface Tally
	function add(mutates self, by Count)
	function total() returns Count
end 'Tally'

service Counter implements Tally
	var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function add(mutates self, by Count)
		self.n = try self.n + by otherwise self.n
	end 'add'

	export function total() returns Count
		return self.n
	end 'total'
end 'Counter'

function report(t Tally.handle) returns Count
	try t.add(5) otherwise ignore
	return try await t.total() otherwise 0
end 'report'

function main() returns ExitCode
	let counter = spawn Counter.create()
	print("total={report(counter)}\n")
	counter.handle.shutdown()
	counter.wait()
	return 0
end 'main'
```

Output: `total=5`.

- A `T.handle` becomes an `I.handle` wherever one is expected, or by `h as I.handle`; an owner lends one. An
  interface handle becomes no other handle (**E3005**).
- Each requirement must be declared by the service as an `export` message (**E3136**), whose parameters, reply and
  errors are the requirement's (**E3177**). A message with a reply whose policy may refuse it, or of a service that
  implements `StopsNow`, is sent through the type's own handle.
- `shutdown()`, `stopped()`, `isStopRequested()`, `notifyStopped(m)` and `clone()` work through an interface handle; `stopNow()` works
  through the handle of an interface that is or extends `StopsNow`, and is **E3952** through any other.
- A requirement that takes a value that cannot be dropped has an error of its own, `Taker.take.sendError` (an interface
  that extends `Taker` names the same one): a send through `Taker.handle` fails with it, its case `serviceStopped`
  holding the arguments, whichever service is behind the handle. A requirement that takes its value through an associated
  type or `Self` has none, so a message that takes a value that cannot be dropped through such a binding is sent through
  the service's own handle (**E3177**).

## Holders Never Wait

A message or a factory holds its service until it returns, so it never waits on another party: were it to wait for a
reply, two services could each wait for the other for ever. A message or a factory that may wait is **E3221**:

```text
error E3221: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'askPeer', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

The message names the function that waits where the holder only calls it. These wait on another party: an `await` of a
message's reply, `o.wait()`, `h.stopped()`, `Scheduler.quiesce()`, the spawn of a factory that
throws, a call through a function value or an interface whose target the check cannot see, and a call of a function
that does any of these, whether the program writes the call or a form of the language makes it: a `for` calls the
iterated value's `createIterator`, `current` and `advance`, an interpolation `"{x}"` calls `x.toString()`, a comparison
(`==`, `!=`, `<`, ...) calls `equals` or `compare`, and `Type from value` calls the type's init. An `await` of a coroutine the message started itself is allowed when the coroutine waits on
no other party. `awaitAny` is judged by its promises' origins, as `await` is: over the replies of messages it sends or
the coroutines it started that wait on another party it is refused, and over coroutines it started itself that wait on
no other party it is allowed. A closure written as the argument of a call (`sortBy`, `map`, `filter`) is checked as the caller's
code, so a message may call those. An interface declared `interface Route requires service` holds its implementers'
methods to a message's rules, so a message may call through it. Sleeping and file, socket and process I/O hold the
service for as long as they take. `main`, a test body and the coroutines they start hold no service and may wait.

Code that is stored runs where it is read: the default of a parameter or of a field that is left out, the value of a
constant, and the raw value of a case that is a record or a function. A message or a factory that runs one whose code waits
is **E3221** as if it had written the code, and a method held to these rules by its interface is **E3210**:
`Kinds.one.rawValue` where the record's field default awaits a reply is refused. Read it outside the message and pass the
message what it holds.

**The continuation pattern.** A message that needs another service's answer sends the request with what the answer
needs, its own handle (`self.handle`) or a `Reply`, and returns; the answer arrives as a message of its own.

## Deferred Replies — `Reply`

`let pending = reply.later()`, the whole initializer of a `let` at the top level of a message's body, takes the
message's reply as a `Reply with T`. The message returns with no value, and the sender's `await` stays pending until
some message calls `pending.answer(value)`, which consumes the `Reply` and never waits:

```maxon
typealias Tally = int(0 to 1000000)

typealias TallyReply = Reply with Tally

service Clerk
	var served as Tally

	static function create() returns Self
		return Self{served: 0}
	end 'create'

	export function look(mutates self, consumes waiting TallyReply)
		self.served = try self.served + 1 otherwise self.served
		waiting.answer(try self.served * 21 otherwise 0)
	end 'look'
end 'Clerk'

service Desk
	let clerk as Clerk.handle

	static function create(consumes clerk Clerk.handle) returns Self
		return Self{clerk: clerk}
	end 'create'

	export function ask() returns Tally throws ReplyStopped
		let pending = reply.later()
		try self.clerk.look(pending) otherwise ignore
		return
	end 'ask'
end 'Desk'

function main() returns ExitCode
	let clerk = spawn Clerk.create()
	let desk = spawn Desk.create(clerk.handle)
	let total = try await desk.ask() otherwise 0
	print("{total}\n")
	desk.handle.shutdown()
	desk.wait()
	clerk.handle.shutdown()
	clerk.wait()
	return 0
end 'main'
```

Output: `21`. Neither message waits: `Desk.ask` returns as soon as it has sent, and the answer reaches `main` from the
`Clerk`.

- A `Reply` is never copied and moves like any owned value, so it is answered at most once. It may be kept in a
  service's state, a container or a message argument.
- A message that defers declares `throws ReplyStopped`. A `Reply` dropped unanswered, alone or with what holds it,
  fails the sender's `await` with `ReplyStopped.serviceStopped`.
- `reply.later()` anywhere else (inside an `if`, a loop or a closure, twice in one message, in a message that does not
  reply, in a `type`) is **E3222**.
- A parameter, a local, a field, a constant or a type named `reply` takes the name: `reply.later()` then calls its
  `later` and defers nothing.

## Frozen Values — `freeze`, `share` and `thaw`

A frozen value is an immutable value that any number of threads hold at once:

| Written | Means |
|---|---|
| `freeze(x)` | consumes `x` and gives a `frozen with T` |
| `share(f)` | another owner of the frozen value `f` |
| `thaw(f)` | an owned, mutable deep copy of what `f` holds |

```maxon
typealias Count = int(0 to i64.max)

typealias Counts = Array with Count

service Reader
	static function create() returns Self
		return Self{}
	end 'create'

	export function size(rows frozen with Counts) returns Count
		return rows.count()
	end 'size'
end 'Reader'

function main() returns ExitCode
	var primes = Counts.create(0)
	primes.push(2)
	primes.push(3)
	let shared = freeze(primes)
	let reader = spawn Reader.create()
	let n = try await reader.size(share(shared)) otherwise 0
	var mine = thaw(shared)
	mine.push(5)
	print("{n} shared, {mine.count()} in my copy\n")
	reader.handle.shutdown()
	reader.wait()
	return 0
end 'main'
```

Output: `2 shared, 3 in my copy`.

- Reading a field, calling a method that reads its receiver, matching, interpolating and passing the frozen value to a
  `let` parameter of the type it holds all see the contents. A write through it, a `mutates` argument, or a method
  that takes `mutates self` or `consumes self` is **E3197**, whose fix calls it on `thaw(...)`; taking a part out of it
  is **E3901**. Its elements lie inside it too: a `for mutates` over it is **E3197** at the collection, and so is a
  change through the variable of any loop over it, or of a loop over one of its elements, and a change of what a method
  such as `get` lends from it. A match binding marked `mutates` over its contents is **E3197** too.
- `frozen with T` and `T` are different types: one where the other is wanted is **E3005**, whose fix writes
  `freeze(...)` or `thaw(...)`.
- `freeze` of a plain value, which is copied freely, is **E3910**. What a frozen value holds must cross between
  threads (**E3171**). `clone()` of a frozen value is a `share`, never a new value.
- A frozen value has one count, however many objects it holds, and nothing can be added to it, so frozen values never
  form a cycle. A string literal and a constant are immortal and uncounted.

## Shared State Without Locks

Maxon has no lock, no `acquire` block, no program-wide registry (`default`, `Key.current()`) and no `SharedValue` cell.
State that threads share lives in a service, and changing it is a message:

- States that share an invariant are one service, whose message changes them together: a `Bank` that owns its
  accounts, with `transfer` a message.
- A program creates its services and passes their handles, explicitly, to whatever needs them.
- A setting that changes lives in one service. A reader that needs it on a hot path keeps its own copy, refreshed by a
  message (the `Latest` policy fits).
- Data that many threads only read is a frozen value.

## I/O and Waiting

Operations that wait **park** their green thread instead of blocking an OS thread: `sleep`, `await`, socket operations
(`TcpClient.connect`, `send`, `readSome`, `TcpListener.accept`) and waiting on a child process. A parked green thread
holds no processor, so a server waiting in `accept()` costs nothing while idle. File and directory operations run as
blocking calls, during which the runtime hands the processor to another OS thread; they are started with `async` like
any other function (`try await` for the throwing ones such as `File.readText`). A service is told of a timer, a
socket's readiness or a process's end by a posted message (`Timer.notifyAfter`, `self.handle.post(...)`), so an idle
service holds no green thread. The [standard library reference](/docs/stdlib/) documents the file, network and
process APIs.

A failed operation reports the reason its own call into the operating system gave, even when its green thread ran on
another OS thread between that call and the report.

## The Scheduler

- **Green threads.** Every green thread has a fixed stack with a guard page; a stack never moves. A recursion past it
  stops the program with `panic: stack overflow`.
- **Services.** An idle service holds its state and a few words, and no green thread or stack: each message takes a
  green thread from its processor's pool only while it runs.
- **Parallelism.** By default the scheduler runs one processor for each processor available to the process (its
  affinity mask, and on Linux its control group's CPU quota). `MAXON_MAX_PROCS=N` sets the count exactly.
  `MAXON_AFFINITY=I`, a testing aid on Windows and Linux, runs the whole process on logical processor `I` alone.
  `Scheduler.processorCount()` answers the resolved count, a `WorkerCount`. Services and parallel loops use the
  processors at once; a program's coroutines stay on the green thread that started them.
- **Preemption.** A green thread that has run for 10 ms is stopped and moved behind the other runnable work, so a
  CPU-bound loop cannot starve the rest of the program. It can be stopped at any instruction of user and library code;
  the runtime's own code always runs uninterrupted. `MAXON_PREEMPT=off` disables preemption; `on`, or unset, is the
  default, and any other value makes the program exit at start-up with `fatal error: runtime abort 116 (schedulerPreemptSwitchUnreadable)` and code 2.
- **Coroutines of one green thread switch only where they wait**: at `await`, `sleep`, `Scheduler.yield()`, I/O, and a
  send that parks for backpressure.

The [CLI reference](/docs/cli/) lists the environment variables a compiled program reads.

## Exit Codes

The scheduler ends a program for each of these with a `fatal error:` line on stderr and exit code 2, as every fatal ending of
the runtime does.

| Line on stderr | Cause |
|----------------|-------|
| `fatal error: all green threads are asleep - deadlock!`, then a blank line and a line for each green thread that waits, naming what it waits for (`main awaits a reply of Keeper.later`) | deadlock: `main` has not returned, no thread can run, no timer is set, and a thread waits or a message is queued |
| `fatal error: runtime abort 116 (schedulerPreemptSwitchUnreadable)` | `MAXON_PREEMPT` holds a value other than `on` or `off` |
| `fatal error: runtime abort 123 (schedulerQuiesceWaiterTaken)` | a second green thread waits in `Scheduler.quiesce()` while one already does |

A program built with `--count-allocations` exits with 99 when `main` left a service's message or a green thread live,
as it does for a leak. A green thread that runs as `main` returns goes on until it finishes or parks first, and one in a blocking
call (a read of standard input, a file operation, a wait for a file's lock) goes on from it, so such a program ends only once the
call has returned. While such a call lasts, events and timers still wake the other green threads. A message still queued as
`main` returns never starts, and the program exits with 99, so a call that waits for such a message keeps the program from ending. Exit code 2 with `fatal error: <reason>` on stderr is a broken runtime invariant: a bug in the
compiler or its runtime, worth reporting with the program that produced it. Exit code 2 with
`fatal error: cannot open standard fds` is the start-up check described under [Entry Point](/docs/language/overview/#entry-point). Exit code 2 with
`fatal error: runtime: out of memory` is the system refusing the runtime the address space or the memory it asked for, as Go's runtime
throws it, and a program asking for one block of more than 2^48 bytes (an array's room, a `ByteArray.create(n)`), which no
system gives, gets it at once, in `maxon interp` as in an executable. On Linux and
macOS, SIGQUIT ends a program that runs the scheduler with exit code 2, after the dump of its runtime's state on stderr,
unless the program watches `quit`; on Windows the event `Local\maxon-dump-<pid>` does (the [CLI reference](/docs/cli/)
describes the dump).

## Targets

Green threads, `async`, `awaitAny`, parallel loops and services run on every native target (`x64-windows`, `x64-linux`, `arm64-linux`, `arm64-macos`). The `wasm32-wasi`
target is one thread with no scheduler: a program that starts a green thread, an `async` call, a `parallel` loop, a `spawn` or a message send, or that uses a service or the scheduler's queries,
is refused at compile time with `E3104`, naming the runtime entry the construct lowers to, and `sleep` blocks the whole program. It reads and writes what WASI's component
interfaces give it (standard output and error, the arguments and the environment, the clocks and random numbers) and ends with its exit code.
