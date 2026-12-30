---
feature: promise-must-use
status: experimental
keywords: [async, promise, await, cancel, must-use, dropped, E3213]
category: semantics
---

# A promise held in a local is awaited, cancelled, stored or returned

## Documentation

A promise held in a local variable is consumed on every path out of its scope: it is awaited, cancelled with
`.cancel()`, stored, returned or passed to a parameter that takes it. Dropping it at the end of its scope,
overwriting it, discarding it with `_ =`, or leaving the function on a path that does none of these is a
compile error. A promise inside a container or a field is cancelled when its holder is dropped.

## Tests

<!-- test: a-promise-dropped-at-the-end-of-its-scope-is-refused -->
`later` is never awaited, cancelled, stored or returned, so the end of `main` drops it.

```maxon
typealias Tally = int(0 to u64.max)

function slow() returns Tally
	Scheduler.yield()
	return 1
end 'slow'

function main() returns ExitCode
	let later = async slow()
	_ = later.isComplete()
	print("started\n")
	return 0
end 'main'
```
```maxoncstderr
error E3213: <fragment>:13:2: this drops 'later', which was never awaited, cancelled, stored or returned: `await later`, call `later.cancel()`, store it or return it
```

<!-- test: a-promise-of-a-value-with-a-destructor-is-refused-without-advice-to-cancel-it -->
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

function open() returns Token
	return Token.make(1)
end 'open'

function main() returns ExitCode
	let later = async open()
	_ = later.isComplete()
	print("started\n")
	return 0
end 'main'
```
```maxoncstderr
error E3213: <fragment>:24:2: this drops 'later', which was never awaited, cancelled, stored or returned: `await later` and end the value it gives, store it or return it
```

<!-- test: a-promise-overwritten-before-it-is-consumed-is-refused -->
Re-arming `later` drops the first promise before anything consumed it.

```maxon
typealias Tally = int(0 to u64.max)

function slow() returns Tally
	Scheduler.yield()
	return 1
end 'slow'

function main() returns ExitCode
	var later = async slow()
	later = async slow()
	_ = await later
	return 0
end 'main'
```
```maxoncstderr
error E3213: specs/promise-must-use/a-promise-overwritten-before-it-is-consumed-is-refused.maxon:11:2: this drops 'later', which was never awaited, cancelled, stored or returned: `await later`, call `later.cancel()`, store it or return it
```

<!-- test: a-discarded-promise-is-refused -->
`_ =` discards the promise at once, which is a drop.

```maxon
typealias Tally = int(0 to u64.max)

function slow() returns Tally
	Scheduler.yield()
	return 1
end 'slow'

function main() returns ExitCode
	_ = async slow()
	return 0
end 'main'
```
```maxoncstderr
error E3213: <fragment>:10:2: this drops a promise that was never awaited, cancelled, stored or returned: `await` it, call `.cancel()` on it, store it or return it
```

<!-- test: a-promise-awaited-on-one-path-only-is-refused -->
The `await` sits in one branch, so the other path reaches the end of `main` with the promise still held.

```maxon
typealias Tally = int(0 to u64.max)

function slow() returns Tally
	Scheduler.yield()
	return 1
end 'slow'

function choose() returns bool
	return false
end 'choose'

function main() returns ExitCode
	let later = async slow()
	if choose() 'maybe'
		_ = await later
	end 'maybe'
	return 0
end 'main'
```
```maxoncstderr
error E3213: specs/promise-must-use/a-promise-awaited-on-one-path-only-is-refused.maxon:18:2: this drops 'later', which was never awaited, cancelled, stored or returned: `await later`, call `later.cancel()`, store it or return it
```

<!-- test: an-early-return-before-the-await-of-a-promise-is-refused -->
The early `return 1` leaves with the promise held.

```maxon
typealias Tally = int(0 to u64.max)

function slow() returns Tally
	Scheduler.yield()
	return 1
end 'slow'

function leave(early bool) returns Tally
	let later = async slow()
	if early 'leavingEarly'
		return 1
	end 'leavingEarly'
	return await later
end 'leave'

function main() returns ExitCode
	print("{leave(true)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3213: specs/promise-must-use/an-early-return-before-the-await-of-a-promise-is-refused.maxon:12:3: this drops 'later', which was never awaited, cancelled, stored or returned: `await later`, call `later.cancel()`, store it or return it
```

<!-- test: a-promise-stored-in-a-field-is-accepted -->
Storing the promise in a record hands it to the record, which cancels it when it is dropped.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyPromise = Promise with Tally

type Pending
	var later as TallyPromise

	static function of(consumes later TallyPromise) returns Self
		return Self{later: later}
	end 'of'
end 'Pending'

function slow() returns Tally
	Scheduler.yield()
	return 1
end 'slow'

function release(consumes pending Pending)
end 'release'

function main() returns ExitCode
	let held = Pending.of(async slow())
	print("stored\n")
	release(held)
	return 0
end 'main'
```
```stdout
stored
```
```exitcode
0
```

<!-- test: a-promise-returned-is-accepted -->
Returning the promise hands it to the caller, which awaits it.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyPromise = Promise with Tally

function slow() returns Tally
	Scheduler.yield()
	return 1
end 'slow'

function start() returns TallyPromise
	return async slow()
end 'start'

function main() returns ExitCode
	let later = start()
	print("{await later}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: a-promise-cancelled-is-accepted -->
`.cancel()` consumes the promise, so the end of `main` drops nothing.

```maxon
typealias Tally = int(0 to u64.max)

function slow() returns Tally
	Scheduler.yield()
	return 1
end 'slow'

function main() returns ExitCode
	let later = async slow()
	later.cancel()
	print("cancelled\n")
	return 0
end 'main'
```
```stdout
cancelled
```
```exitcode
0
```

<!-- test: a-promise-awaited-on-every-path-is-accepted -->
Both branches consume the promise, so no path reaches an exit with it held.

```maxon
typealias Tally = int(0 to u64.max)

function slow() returns Tally
	Scheduler.yield()
	return 1
end 'slow'

function choose() returns bool
	return false
end 'choose'

function main() returns ExitCode
	let later = async slow()
	if choose() 'maybe'
		_ = await later
	end 'maybe' else 'otherwise'
		later.cancel()
	end 'otherwise'
	print("done\n")
	return 0
end 'main'
```
```stdout
done
```
```exitcode
0
```

<!-- test: a-service-reply-discarded-with-an-underscore-is-accepted -->
Sending a message and discarding its reply with `_ =` is an explicit fire-and-forget.

```maxon
service Echo has stopPolicy Drain
	var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function say(s String) returns String
		return "[{s}]"
	end 'say'
end 'Echo'

function main() returns ExitCode
	let h = spawn Echo.create()
	_ = try h.say("a") otherwise panic("a running service with room takes the send")
	print("sent\n")
	h.stop()
	return 0
end 'main'
```
```stdout
sent
```
```exitcode
0
```

<!-- test: a-service-reply-held-in-a-local-and-never-consumed-is-refused -->
Binding the reply makes it a promise in a local, so the end of `main` drops it.

```maxon
service Echo has stopPolicy Drain
	var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function say(s String) returns String
		return "[{s}]"
	end 'say'
end 'Echo'

function main() returns ExitCode
	let h = spawn Echo.create()
	let reply = try h.say("a") otherwise panic("a running service with room takes the send")
	_ = reply.isComplete()
	print("sent\n")
	return 0
end 'main'
```
```maxoncstderr
error E3213: <fragment>:19:2: this drops 'reply', which was never awaited, cancelled, stored or returned: `await reply`, call `reply.cancel()`, store it or return it
```

<!-- test: a-walk-of-a-drain-of-promises-that-ends-early-says-to-take-them-out-one-at-a-time -->
A walk of `drain()` over promises that leaves early would drop the promises it has not reached: the refusal says to walk it
to its end, or to take them out one at a time with `pop()`.

```maxon
typealias Digit = int(0 to 99)

function num(code Digit) returns Digit
	return code
end 'num'

function main() returns ExitCode
	var ns = Array.create(0) as Array with Promise with Digit
	ns.push(async num(1))
	ns.push(async num(2))
	for n in ns.drain() 'each'
		print("{await n}\n")
		break 'each'
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3213: specs/promise-must-use/a-walk-of-a-drain-of-promises-that-ends-early-says-to-take-them-out-one-at-a-time.maxon:14:3: a walk of 'ns.drain()' that ends early drops the promises it has not reached: walk it to its end, or take them out one at a time with 'ns.pop()', which may stop early and leaves the rest in 'ns'
```

<!-- test: a-break-out-of-a-drain-before-awaiting-its-element-is-one-refusal -->
A `break` out of a walk of `drain()` before the walk's variable is awaited drops the promise the variable holds and the
promises the walk has not reached. The walk's refusal names both, so the way out is refused once, not once for the walk
and once for its variable.

```maxon
typealias Digit = int(0 to 99)

function num(code Digit) returns Digit
	return code
end 'num'

function main() returns ExitCode
	var ns = Array.create(0) as Array with Promise with Digit
	ns.push(async num(1))
	ns.push(async num(2))
	let stop = Clock.nowMs() > 0
	for n in ns.drain() 'each'
		if stop then break 'each'
		print("{await n}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3213: specs/promise-must-use/a-break-out-of-a-drain-before-awaiting-its-element-is-one-refusal.maxon:14:16: a walk of 'ns.drain()' that ends early drops 'n', which was never awaited, cancelled, stored or returned, and the promises it has not reached: `await n` or call `n.cancel()` before the walk ends, and walk it to its end, or take them out one at a time with 'ns.pop()', which may stop early and leaves the rest in 'ns'
```

<!-- test: two-promises-dropped-at-one-continue-are-refused-each-under-its-own-name -->
A way out refuses each value it drops, so a `continue` that leaves two promises unawaited is refused once for each, at
the one position.

```maxon
typealias Digit = int(0 to 99)

function num(code Digit) returns Digit
	return code
end 'num'

function main() returns ExitCode
	for i in 0 upto 3 'trips'
		let p = async num(1)
		let q = async num(2)
		if i == 1 then continue 'trips'
		print("{await p}{await q}\n")
	end 'trips'
	return 0
end 'main'
```
```maxoncstderr
error E3213: specs/promise-must-use/two-promises-dropped-at-one-continue-are-refused-each-under-its-own-name.maxon:12:18: this drops 'p', which was never awaited, cancelled, stored or returned: `await p`, call `p.cancel()`, store it or return it
error E3213: specs/promise-must-use/two-promises-dropped-at-one-continue-are-refused-each-under-its-own-name.maxon:12:18: this drops 'q', which was never awaited, cancelled, stored or returned: `await q`, call `q.cancel()`, store it or return it
```

<!-- test: slots-of-promises-of-linear-values-left-at-a-return-say-to-empty-and-end-them -->
Slots of promises of values that only a destructor ends, left at a return, cannot be dropped: the refusal says to take each
promise out, await it and end its value, and then end the empty slots with `dropEmpty()`.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Digit) returns Resp
	return Resp.create(code)
end 'make'

function main() returns ExitCode
	var s = Slots.from([async make(1)])
	(await (try s.take(0) otherwise panic("the slot holds a promise"))).fin()
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/promise-must-use/slots-of-promises-of-linear-values-left-at-a-return-say-to-empty-and-end-them.maxon:23:2: 's' still holds its value at this 'return', which drops it, but 'Slots with (Promise with Resp)' cannot be dropped ('Slots with (Promise with Resp)' holds '__SlotArray with (Promise with Resp)' in its field 'places'; '__SlotArray with (Promise with Resp)' holds 'Promise with Resp' as its elements; 'Promise with Resp' holds 'Resp' as its result; 'Resp' has a destructor); take each promise out, `await` it and end the value it gives, then end the empty collection with 'dropEmpty()', or move it on
```

<!-- test: an-array-of-promises-of-holders-of-owners-left-at-its-scope-end-says-to-empty-and-end-it -->
An array of promises whose values hold owners of services, left at the end of its scope, cannot be dropped: the refusal says
to take each promise out, await it and end its value, and then end the empty array with `dropEmpty()`.

```maxon
typealias Digit = int(0 to 99)

service Quiet implements Ends has stopPolicy Drain
	var id as Digit

	static function create() returns Self
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

type Crew
	var worker as Quiet.owner

	static function make(consumes worker Quiet.owner) returns Self
		return Self{worker: worker}
	end 'make'

	function done(consumes self)
		self.worker.stop()
	end 'done'
end 'Crew'

function mk() returns Crew
	print("made crew\n")
	return Crew.make(spawn Quiet.create())
end 'mk'

function main() returns ExitCode
	if true 'in'
		var cs = Array.create(0) as Array with Promise with Crew
		cs.push(async mk())
	end 'in'
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/promise-must-use/an-array-of-promises-of-holders-of-owners-left-at-its-scope-end-says-to-empty-and-end-it.maxon:39:3: 'cs' still holds its value when its scope ends, which drops it, but 'Array with (Promise with Crew)' cannot be dropped ('Array with (Promise with Crew)' holds 'Promise with Crew' as its elements; 'Promise with Crew' holds 'Crew' as its result; 'Crew' holds 'Quiet.owner' in its field 'worker'; 'Quiet.owner' is the owner of a service, the one value that ends it); take each promise out, `await` it and end the value it gives, then end the empty collection with 'dropEmpty()', or move it on
```

<!-- test: error.an-error-that-holds-a-promise-of-a-linear-value-is-not-dropped-by-otherwise -->
An error whose payload is a promise of a value that only a destructor ends is not dropped by a handler that names no
error: the handler would cancel the promise.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias P = Promise with Resp

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

union PErr implements Error
	holding(q P)
end 'PErr'

function throwsP() returns Digit throws PErr
	throw PErr.holding(async make(1))
end 'throwsP'

function main() returns ExitCode
	_ = try throwsP() otherwise 4
	sleep(20)
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/promise-must-use/error.an-error-that-holds-a-promise-of-a-linear-value-is-not-dropped-by-otherwise.maxon:32:6: this try drops the error it catches without naming it, but 'PErr' cannot be dropped ('PErr' holds 'Promise with Resp' in the payload 'q' of its case 'holding'; 'Promise with Resp' holds 'Resp' as its result; 'Resp' has a destructor): name it, 'otherwise (e)', and end what it holds, as 'match consumes e' with an arm that ends the value
```

<!-- test: error.a-promise-argument-in-flight-is-dropped-by-a-return-in-a-later-argument -->
The first argument is a promise that nothing owns yet when the second argument returns from the function, so the return
would drop it.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

enum Plain implements Error
	bad
end 'Plain'

typealias P = Promise with Resp

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function mayFail(fails bool) returns Digit throws Plain
	if fails then throw Plain.bad
	return 3
end 'mayFail'

function take(consumes p P, n Digit)
	(await p).fin()
	print("took {n}\n")
end 'take'

function main() returns ExitCode
	take(async make(1), n: try mayFail(true) otherwise return 0)
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/promise-must-use/error.a-promise-argument-in-flight-is-dropped-by-a-return-in-a-later-argument.maxon:38:7: the 'return' at line 38 would drop this value before what takes it runs, but 'Promise with Resp' cannot be dropped ('Promise with Resp' owns a coroutine, which exactly one owner awaits); compute what can fail first, into a variable
```

<!-- test: error.a-promise-in-a-record-in-flight-is-dropped-by-a-later-field-that-throws -->
The record's promise field is built before the field that throws, and the throw would drop it.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

enum Plain implements Error
	bad
end 'Plain'

typealias P = Promise with Resp

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function mayFail(fails bool) returns Digit throws Plain
	if fails then throw Plain.bad
	return 3
end 'mayFail'

type Hold
	var p as P
	var n as Digit

	static function of(consumes p P, n Digit) returns Self
		return Self{p: p, n: n}
	end 'of'

	function finish(consumes self)
		let q = self.p
		(await q).fin()
	end 'finish'
end 'Hold'

function go() throws Plain
	let h = Hold.of(async make(1), n: try mayFail(true))
	h.finish()
end 'go'

function main() returns ExitCode
	try go() otherwise ignore
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/promise-must-use/error.a-promise-in-a-record-in-flight-is-dropped-by-a-later-field-that-throws.maxon:47:18: a failure at line 47 would drop this value before what takes it runs, but 'Promise with Resp' cannot be dropped ('Promise with Resp' owns a coroutine, which exactly one owner awaits); compute what can fail first, into a variable
```

<!-- test: error.a-promise-in-a-tuple-in-flight-is-dropped-by-a-later-element-that-throws -->
The tuple's first element is a promise that the throw of the second element would drop.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

enum Plain implements Error
	bad
end 'Plain'

typealias P = Promise with Resp

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function mayFail(fails bool) returns Digit throws Plain
	if fails then throw Plain.bad
	return 3
end 'mayFail'

function take(consumes p P, n Digit)
	(await p).fin()
	print("took {n}\n")
end 'take'

function go() throws Plain
	let (p, n) = (async make(1), try mayFail(true))
	take(p, n: n)
end 'go'

function main() returns ExitCode
	try go() otherwise ignore
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/promise-must-use/error.a-promise-in-a-tuple-in-flight-is-dropped-by-a-later-element-that-throws.maxon:38:16: a failure at line 38 would drop this value before what takes it runs, but 'Promise with Resp' cannot be dropped ('Promise with Resp' owns a coroutine, which exactly one owner awaits); compute what can fail first, into a variable
```

<!-- test: error.a-promise-in-an-array-literal-in-flight-is-dropped-by-a-later-element-that-leaves-the-loop -->
The array literal holds a promise when its second element leaves the loop, which would drop the array and the promise.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

enum Plain implements Error
	bad
end 'Plain'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function mayFail(fails bool) returns Digit throws Plain
	if fails then throw Plain.bad
	return 3
end 'mayFail'

function main() returns ExitCode
	for i in 0 upto 1 'l'
		let ps = [async make(1), async make(try mayFail(true) otherwise break 'l')]
		var q = ps
		for p in q.drain() 'd'
			(await p).fin()
		end 'd'
		q.dropEmpty()
	end 'l'
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/promise-must-use/error.a-promise-in-an-array-literal-in-flight-is-dropped-by-a-later-element-that-leaves-the-loop.maxon:32:13: the 'break' at line 32 would drop this value before what takes it runs, but 'Promise with Resp' cannot be dropped ('Promise with Resp' owns a coroutine, which exactly one owner awaits); compute what can fail first, into a variable
```

<!-- test: error.a-promise-in-flight-is-refused-whatever-its-result-is -->
A promise whose result can be dropped is refused as an argument in flight too: a promise is awaited or cancelled by
name, never dropped by a failure.

```maxon
typealias Digit = int(0 to 99)

enum Plain implements Error
	bad
end 'Plain'

typealias N = Promise with Digit

function num(code Digit) returns Digit
	print("ran {code}\n")
	return code
end 'num'

function mayFail(fails bool) returns Digit throws Plain
	if fails then throw Plain.bad
	return 3
end 'mayFail'

function takeN(consumes p N, n Digit)
	print("took {await p} {n}\n")
end 'takeN'

function go() throws Plain
	takeN(async num(1), n: try mayFail(true))
end 'go'

function main() returns ExitCode
	try go() otherwise ignore
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/promise-must-use/error.a-promise-in-flight-is-refused-whatever-its-result-is.maxon:25:8: a failure at line 25 would drop this value before what takes it runs, but 'Promise with Digit' cannot be dropped ('Promise with Digit' owns a coroutine, which exactly one owner awaits); compute what can fail first, into a variable
```

<!-- test: error.a-closure-that-takes-a-promise-and-drops-it-is-refused -->
The closure's body never awaits, cancels, stores or returns the promise it consumes.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias P = Promise with Resp

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function main() returns ExitCode
	let f = function(consumes p P) gives print("x\n")
	f(async make(1))
	sleep(10)
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3213: specs/promise-must-use/error.a-closure-that-takes-a-promise-and-drops-it-is-refused.maxon:24:39: this drops 'p', which was never awaited, cancelled, stored or returned: `await p` and end the value it gives, store it or return it
```

<!-- test: error.a-closure-that-takes-an-array-of-promises-and-drops-it-is-refused -->
The closure's return drops the array of promises of values that only a destructor ends.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias P = Promise with Resp

typealias Ps = Array with P

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function main() returns ExitCode
	let f = function(consumes p Ps) gives p.count()
	var ps = Ps.create(0)
	ps.push(async make(1))
	print("{f(ps)}\n")
	sleep(10)
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/promise-must-use/error.a-closure-that-takes-an-array-of-promises-and-drops-it-is-refused.maxon:26:40: 'p' still holds its value at this 'return', which drops it, but 'Array with (Promise with Resp)' cannot be dropped ('Array with (Promise with Resp)' holds 'Promise with Resp' as its elements; 'Promise with Resp' holds 'Resp' as its result; 'Resp' has a destructor); take each promise out, `await` it and end the value it gives, then end the empty collection with 'dropEmpty()', or move it on
```

<!-- test: error.a-closure-that-captures-an-array-of-promises-is-refused -->
A closure may not own an array of promises, whose coroutines belong to the green thread that started them, whatever they
give: here values that only a destructor ends, which is said once.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias P = Promise with Resp

typealias Ps = Array with P

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function main() returns ExitCode
	if true 'in'
		var ps = Ps.create(0)
		ps.push(async make(1))
		let f = function() gives ps.count()
		print("{f()}\n")
	end 'in'
	sleep(10)
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3141: specs/promise-must-use/error.a-closure-that-captures-an-array-of-promises-is-refused.maxon:29:28: the closure would own 'ps', and 'Array with (Promise with Resp)' holds 'Promise with Resp' as its elements: a promise's coroutine belongs to the green thread that started it, and a closure may be stored or sent anywhere while its type says nothing of what it owns. Await or cancel the promise before the closure, capture only the fields the closure reads, or pass the value to the closure's call as an argument
```

<!-- test: error.promises-chosen-by-a-conditional-expression-are-each-refused-where-the-other-is-dropped -->
Each branch of the conditional expression names a promise that the unchosen path leaves unconsumed.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function main() returns ExitCode
	let p = async make(1) if Clock.nowMs() > 0 else async make(2)
	(await p).fin()
	let q = async make(3)
	let r = async make(4)
	let s = q if Clock.nowMs() > 0 else r
	(await s).fin()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3213: specs/promise-must-use/error.promises-chosen-by-a-conditional-expression-are-each-refused-where-the-other-is-dropped.maxon:29:2: this drops 'q', which was never awaited, cancelled, stored or returned: `await q` and end the value it gives, store it or return it
error E3213: specs/promise-must-use/error.promises-chosen-by-a-conditional-expression-are-each-refused-where-the-other-is-dropped.maxon:29:2: this drops 'r', which was never awaited, cancelled, stored or returned: `await r` and end the value it gives, store it or return it
```

<!-- test: the-cancel-of-a-coroutine-that-was-given-a-promise-cancels-that-promise -->
A coroutine that owns a promise is cancelled before it awaits it: the promise's coroutine is cancelled with it and
nothing is left running.

```maxon
typealias Digit = int(0 to 99)

typealias N = Promise with Digit

function num(code Digit) returns Digit
	return code
end 'num'

function outer(consumes p N) returns Digit
	return await p
end 'outer'

function main() returns ExitCode
	let a = async num(1)
	let o = async outer(a)
	o.cancel()
	print("done\n")
	return 0
end 'main'
```
```stdout
done
```
```exitcode
0
```

<!-- test: error.an-async-call-through-a-default-argument-takes-no-holder-of-an-owner -->
The default argument gives the coroutine a record holding the owner of a service, which a cancel before the start would
drop.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

service Quiet implements Ends has stopPolicy Drain
	var id as Digit

	static function create() returns Self
		print("made owner\n")
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

type Crew
	var worker as Quiet.owner

	static function make(consumes worker Quiet.owner) returns Crew
		return Crew{worker: worker}
	end 'make'

	function done(consumes self)
		self.worker.stop()
	end 'done'
end 'Crew'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function look(consumes c Crew = Crew.make(spawn Quiet.create())) returns Digit
	c.done()
	return 1
end 'look'

function main() returns ExitCode
	let p = async look()
	p.cancel()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/promise-must-use/error.an-async-call-through-a-default-argument-takes-no-holder-of-an-owner.maxon:56:10: `async look(…)` gives the parameter 'c' a 'Crew', which is not Droppable, and a cancel of the promise before the coroutine starts drops what the function was given: end the value before the call, or pass what the function needs to make it
```

<!-- test: error.a-cancel-of-a-promise-whose-result-holds-an-array-of-values-with-a-destructor-is-refused -->
A cancel drops the record the promise gives, and the record holds an array of values that only a destructor ends.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Tree
	leaf
	node(p Promise with Tree)
end 'Tree'

type Link
	var next as Array with Promise with Link
	var r as Array with Resp

	static function create() returns Self
		return Self{next: Array.create(0), r: Array.create(0)}
	end 'create'
end 'Link'

function link() returns Link
	var l = Link.create()
	l.r.push(Resp.create(1))
	return l
end 'link'

function leaf() returns Tree
	return Tree.leaf
end 'leaf'

function main() returns ExitCode
	let t = async leaf()
	t.cancel()
	let u = async link()
	u.cancel()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/promise-must-use/error.a-cancel-of-a-promise-whose-result-holds-an-array-of-values-with-a-destructor-is-refused.maxon:44:4: the type argument 'Link' for 'T' must be Droppable, but 'Link' holds 'Array with Resp' in its field 'r'; 'Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor: `await` the promise and end the value it gives
```

<!-- test: a-promise-of-a-recursive-union-that-holds-a-promise-of-itself-is-cancelled-and-awaited -->
A union that holds a promise of itself can be dropped, so its promise is cancelled in one coroutine and awaited in
another.

```maxon
union Tree
	leaf
	node(p Promise with Tree)
end 'Tree'

function leaf() returns Tree
	return Tree.leaf
end 'leaf'

function grow() returns Tree
	return Tree.node(async leaf())
end 'grow'

function main() returns ExitCode
	let t = async grow()
	sleep(5)
	t.cancel()
	let u = async grow()
	_ = await u
	print("done\n")
	return 0
end 'main'
```
```stdout
done
```
```exitcode
0
```

<!-- test: error.a-cancel-of-a-promise-of-two-types-that-hold-each-other-is-refused-through-the-cycle -->
The cycle of two types that hold arrays of each other's promises reaches an array of values with a destructor, and the
refusal follows it.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

type A
	var b as Array with Promise with B
	var r as Array with Resp

	static function create() returns Self
		return Self{b: Array.create(0), r: Array.create(0)}
	end 'create'
end 'A'

type B
	var a as Array with Promise with A

	static function create() returns Self
		return Self{a: Array.create(0)}
	end 'create'
end 'B'

function mb() returns B
	return B.create()
end 'mb'

function main() returns ExitCode
	let t = async mb()
	t.cancel()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/promise-must-use/error.a-cancel-of-a-promise-of-two-types-that-hold-each-other-is-refused-through-the-cycle.maxon:39:4: the type argument 'B' for 'T' must be Droppable, but 'B' holds 'Array with (Promise with A)' in its field 'a'; 'Array with (Promise with A)' holds 'Promise with A' as its elements; 'Promise with A' holds 'A' as its result; 'A' holds 'Array with Resp' in its field 'r'; 'Array with Resp' holds 'Resp' as its elements; 'Resp' has a destructor: `await` the promise and end the value it gives
```

<!-- test: error.a-for-mutates-loop-that-overwrites-a-promise-is-refused -->
The assignment in the loop body drops the promise that the element held.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias P = Promise with Resp

typealias Ps = Array with P

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function main() returns ExitCode
	var ps = Ps.create(0)
	ps.push(async make(1))
	sleep(5)
	for mutates p in ps 'l'
		p = async make(2)
	end 'l'
	(await ps.pop()).fin()
	ps.dropEmpty()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3213: specs/promise-must-use/error.a-for-mutates-loop-that-overwrites-a-promise-is-refused.maxon:30:3: this drops 'p', which was never awaited, cancelled, stored or returned: `await p` and end the value it gives, store it or return it
```

<!-- test: error.a-mutates-parameter-that-is-given-a-new-promise-is-refused -->
Assigning a promise over the one a `mutates` parameter holds drops the old one.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias P = Promise with Resp

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function re(mutates p P)
	p = async make(2)
end 're'

function main() returns ExitCode
	var p = async make(1)
	sleep(5)
	re(p)
	(await p).fin()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3213: specs/promise-must-use/error.a-mutates-parameter-that-is-given-a-new-promise-is-refused.maxon:24:2: this drops 'p', which was never awaited, cancelled, stored or returned: `await p` and end the value it gives, store it or return it
```

<!-- test: error.a-promise-bound-by-a-match-cannot-be-overwritten -->
A binding of a `match` is read-only, and writing a new promise over it would drop the one the union holds.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias P = Promise with Resp

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

union U
	some(p P)
	none
end 'U'

function main() returns ExitCode
	var u = U.some(async make(1))
	sleep(5)
	match u 'm'
		some(p) then p = async make(2)
		none then break 'm'
	end 'm'
	match consumes u 'n'
		some(p) then (await p).fin()
		none then break 'n'
	end 'n'
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/promise-must-use/error.a-promise-bound-by-a-match-cannot-be-overwritten.maxon:32:16: 'p' is a let and cannot be reassigned
error E3213: specs/promise-must-use/error.a-promise-bound-by-a-match-cannot-be-overwritten.maxon:32:16: this drops 'p', which was never awaited, cancelled, stored or returned: `await p` and end the value it gives, store it or return it
```

<!-- test: error.a-tuple-assignment-that-drops-an-array-of-promises-is-refused -->
The tuple assignment replaces an array that still holds a promise of a value that only a destructor ends.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias P = Promise with Resp

typealias Ps = Array with P

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function main() returns ExitCode
	var ps = Ps.create(0)
	var n = 0 as Digit
	ps.push(async make(1))
	sleep(5)
	(ps, n) = (Ps.create(0), 1 as Digit)
	print("{n}\n")
	ps.dropEmpty()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/promise-must-use/error.a-tuple-assignment-that-drops-an-array-of-promises-is-refused.maxon:30:3: this assignment drops the value that 'ps' holds, but 'Array with (Promise with Resp)' cannot be dropped ('Array with (Promise with Resp)' holds 'Promise with Resp' as its elements; 'Promise with Resp' holds 'Resp' as its result; 'Resp' has a destructor); take each promise out, `await` it and end the value it gives, then end the empty collection with 'dropEmpty()', or move it on
```

<!-- test: error.a-local-written-twice-drops-the-first-promise -->
The second assignment to a local drops the promise the first one stored, though the local is then returned.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias P = Promise with Resp

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function giveP() returns P
	var p = async make(1)
	p = async make(2)
	return p
end 'giveP'

function main() returns ExitCode
	let p = giveP()
	(await p).fin()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3213: specs/promise-must-use/error.a-local-written-twice-drops-the-first-promise.maxon:25:2: this drops 'p', which was never awaited, cancelled, stored or returned: `await p` and end the value it gives, store it or return it
```

<!-- test: error.a-promise-overwritten-by-each-lap-of-a-loop-is-refused -->
Each lap's assignment drops the promise of the lap before.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias P = Promise with Resp

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function main() returns ExitCode
	var p as P
	for i in 0 upto 2 'l'
		p = async make(1)
	end 'l'
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3213: specs/promise-must-use/error.a-promise-overwritten-by-each-lap-of-a-loop-is-refused.maxon:24:2: this drops 'p', which was never awaited, cancelled, stored or returned: `await p` and end the value it gives, store it or return it
```

<!-- test: error.exchange-puts-an-array-of-promises-where-the-old-one-is-dropped -->
`exchange` as a statement gives back the array it replaces, which is dropped with its promise.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias P = Promise with Resp

typealias Ps = Array with P

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function main() returns ExitCode
	var ps = Ps.create(0)
	ps.push(async make(1))
	exchange(ps, value: Ps.create(0))
	ps.dropEmpty()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/promise-must-use/error.exchange-puts-an-array-of-promises-where-the-old-one-is-dropped.maxon:28:2: this value is dropped when the statement ends, because nothing takes it, but 'Array with (Promise with Resp)' cannot be dropped ('Array with (Promise with Resp)' holds 'Promise with Resp' as its elements; 'Promise with Resp' holds 'Resp' as its result; 'Resp' has a destructor); take each promise out, `await` it and end the value it gives, then end the empty collection with 'dropEmpty()', or move it on
```

<!-- test: error.a-promise-consumed-only-in-the-right-side-of-a-short-circuit-is-refused -->
The `and` runs its right side only when the left is true, so the promise the right side consumes may be dropped.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias P = Promise with Resp

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function tk(consumes p P) returns bool
	(await p).fin()
	return true
end 'tk'

function main() returns ExitCode
	let p = async make(1)
	if Clock.nowMs() < 0 and tk(p) then print("yes\n")
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3213: specs/promise-must-use/error.a-promise-consumed-only-in-the-right-side-of-a-short-circuit-is-refused.maxon:32:2: this drops 'p', which was never awaited, cancelled, stored or returned: `await p` and end the value it gives, store it or return it
```

<!-- test: error.an-array-literal-of-promises-that-nothing-takes-is-refused -->
The literal is only counted, so its promise is dropped at the end of the statement.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function main() returns ExitCode
	let x = [async make(1)].count()
	print("{x}\n")
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/promise-must-use/error.an-array-literal-of-promises-that-nothing-takes-is-refused.maxon:22:10: this value is dropped when the statement ends, because nothing takes it, but 'Array with (Promise with Resp)' cannot be dropped ('Array with (Promise with Resp)' holds 'Promise with Resp' as its elements; 'Promise with Resp' holds 'Resp' as its result; 'Resp' has a destructor); take each promise out, `await` it and end the value it gives, then end the empty collection with 'dropEmpty()', or move it on
```

<!-- test: error.the-set-of-an-element-with-a-promise-of-a-linear-value-is-refused -->
`set` drops the element it replaces, which is a promise of a value that only a destructor ends.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function main() returns ExitCode
	var ps = [async make(1)]
	ps.set(0, value: async make(2))
	(await ps.pop()).fin()
	ps.dropEmpty()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/promise-must-use/error.the-set-of-an-element-with-a-promise-of-a-linear-value-is-refused.maxon:23:5: the type argument 'Promise with Resp' for 'Element' must be Droppable, but 'Promise with Resp' holds 'Resp' as its result; 'Resp' has a destructor: take each promise out, `await` it and end the value it gives, then end the empty collection with 'dropEmpty()'
```

<!-- test: error.an-option-of-a-promise-assigned-over-or-left-at-a-return-is-refused -->
The assignment of `Slot.none` drops the promise the slot holds, and so does the return.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias P = Promise with Resp

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function main() returns ExitCode
	var o = Slot.some(async make(1)) as Slot with P
	let x = o.isSome()
	o = Slot.none
	print("{x}\n")
	print("done\n")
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
error E3919: specs/promise-must-use/error.an-option-of-a-promise-assigned-over-or-left-at-a-return-is-refused.maxon:26:2: this assignment drops the value that 'o' holds, but 'Slot with (Promise with Resp)' cannot be dropped ('Slot with (Promise with Resp)' holds 'Promise with Resp' in the payload 'value' of its case 'some'; 'Promise with Resp' holds 'Resp' as its result; 'Resp' has a destructor); `await` the promise and end the value it gives, or move it on
error E3919: specs/promise-must-use/error.an-option-of-a-promise-assigned-over-or-left-at-a-return-is-refused.maxon:29:2: 'o' still holds its value at this 'return', which drops it, but 'Slot with (Promise with Resp)' cannot be dropped ('Slot with (Promise with Resp)' holds 'Promise with Resp' in the payload 'value' of its case 'some'; 'Promise with Resp' holds 'Resp' as its result; 'Resp' has a destructor); `await` the promise and end the value it gives, or move it on
```

<!-- test: an-array-of-promises-walked-by-drain-needs-no-drop-empty -->
A drain takes every promise out and awaits it, and the empty array it leaves is dropped without a call.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias P = Promise with Resp

typealias Ps = Array with P

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function main() returns ExitCode
	var ps = Ps.create(0)
	ps.push(async make(1))
	for p in ps.drain() 'd'
		(await p).fin()
	end 'd'
	print("done\n")
	return 0
end 'main'
```
```stdout
made 1
fin 1
done
```
```exitcode
0
```

<!-- test: slots-of-promises-taken-twice-give-the-second-take-an-error -->
After a take the slot is empty, so a second take of it throws and the slots are ended with `dropEmpty()`.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function main() returns ExitCode
	var s = Slots.from([async make(1)])
	(await (try s.take(0) otherwise panic("x"))).fin()
	let q = try s.take(0) otherwise (e) 'no'
		print("empty\n")
		s.dropEmpty()
		return 0
	end 'no'
	(await q).fin()
	s.dropEmpty()
	print("done\n")
	return 0
end 'main'
```
```stdout
made 1
fin 1
empty
```
```exitcode
0
```

<!-- test: a-tied-promise-awaited-on-every-path-out-is-accepted -->
The advice of the refusal applied: the promise that borrows the array is awaited before each exit.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function look(d Array with Digit) returns Resp
	return make(1)
end 'look'

function main() returns ExitCode
	var d = Array.create(0) as Array with Digit
	d.push(1)
	let p = async look(d)
	if d.count() > 5 'x'
		(await p).fin()
		return 1
	end 'x'
	(await p).fin()
	print("done\n")
	return 0
end 'main'
```
```stdout
made 1
fin 1
done
```
```exitcode
0
```

<!-- test: a-list-of-promises-of-linear-values-is-taken-from-and-ended -->
The only promise is taken from the list, awaited and its value ended, and the empty list is ended with `dropEmpty()`.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

typealias P = Promise with Resp

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

function main() returns ExitCode
	var l = List.create() as List with P
	l.append(async make(1))
	(await (try l.removeFirst() otherwise panic("x"))).fin()
	l.dropEmpty()
	print("done\n")
	return 0
end 'main'
```
```stdout
made 1
fin 1
done
```
```exitcode
0
```

<!-- test: a-cancelled-canceller-leaves-the-coroutine-it-waited-for-to-run-on -->
A coroutine that cancels others and awaits one is itself cancelled while it waits, and the one it awaits still ends.

```maxon
typealias Digit = int(0 to 99)

function slow(n Digit) returns Digit
	for i in 0 upto 5 's'
		sleep(600000)
		Scheduler.yield()
	end 's'
	return n
end 'slow'

function mid()
	let a = async slow(1)
	let b = async slow(2)
	Scheduler.yield()
	a.cancel()
	let c = async slow(3)
	c.cancel()
	print("{await b}\n")
end 'mid'

function main() returns ExitCode
	let m = async mid()
	Scheduler.yield()
	sleep(5)
	m.cancel()
	print("done\n")
	return 0
end 'main'
```
```stdout
2
done
```
```exitcode
0
```

<!-- test: coroutines-cancelled-inside-services-end-every-promise-they-held -->
Three services each start and cancel fifty coroutines that await values with a destructor and a string, and every one is
ended.

```maxon
typealias Digit = int(0 to 99)

service Quiet implements Ends has stopPolicy Drain
	var id as Digit

	static function create() returns Self
		print("made owner\n")
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

service W has stopPolicy Drain
	var n as Digit

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function go(h Quiet.handle) returns Digit
		for i in 0 upto 90 'l'
			let o = async outer3(i as Digit, h: h)
			if i mod 2 == 0 then Scheduler.yield()
			if i mod 7 == 0 then sleep(1)
			o.cancel()
		end 'l'
		return self.n
	end 'go'
end 'W'

type Resq
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self) returns Digit
		return self.code
	end 'fin'
end 'Resq'

function inner3(n Digit) returns Resq
	sleep(60000)
	return Resq.create(n)
end 'inner3'

function str3(n Digit) returns String
	return "value {n} long enough to be allocated on the heap"
end 'str3'

function outer3(n Digit, h Quiet.handle)
	sleep(60000)
	if (await async inner3(n)).fin() != n then panic("bad")
	if await async str3(n) != "value {n} long enough to be allocated on the heap" then panic("bad s")

end 'outer3'

function main() returns ExitCode
	let q = spawn Quiet.create()
	let a = spawn W.create()
	let b = spawn W.create()
	let c = spawn W.create()
	let h = q.handle
	let x = try a.go(h.clone()) otherwise panic("s")
	let y = try b.go(h.clone()) otherwise panic("s")
	let z = try c.go(h.clone()) otherwise panic("s")
	print("{await x} {await y} {await z}\n")
	a.stop()
	b.stop()
	c.stop()
	q.stop()
	print("done\n")
	return 0
end 'main'
```
```stdout
made owner
3 3 3
fin owner
done
```
```exitcode
0
```

<!-- test: a-racer-cancelled-while-it-waits-for-the-first-of-two-promises-ends-both -->
A coroutine cancelled while in `awaitAny` over promises of linear values leaves none of them behind, at any point of its
start.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
	end 'fin'
end 'Resp'

typealias P = Promise with Resp

typealias Ps = Array with P

function make(code Digit) returns Resp
	return Resp.create(code)
end 'make'

function child(n Digit) returns Resp
	for i in 0 upto 50 'l'
		sleep(1000)
		Scheduler.yield()
	end 'l'
	return make(n)
end 'child'

function racer() returns Digit
	var ps = Ps.create(0)
	ps.push(async child(1))
	ps.push(async child(2))
	let i = ps.awaitAny()
	(await (try ps.remove(i) otherwise panic("i"))).fin()
	for p in ps.drain() 'd'
		(await p).fin()
	end 'd'
	ps.dropEmpty()
	return 1
end 'racer'

function main() returns ExitCode
	let r = async racer()
	sleep(5)
	r.cancel()
	let r2 = async racer()
	r2.cancel()
	let r3 = async racer()
	Scheduler.yield()
	r3.cancel()
	print("done\n")
	return 0
end 'main'
```
```stdout
done
```
```exitcode
0
```

<!-- test: a-parent-cancelled-while-it-holds-promises-cancels-each-child -->
The array of promises a parent holds is dropped when the parent is cancelled, and each child is cancelled with it.

```maxon
typealias Digit = int(0 to 99)

typealias N = Promise with Digit

typealias Ns = Array with N

function child(n Digit) returns Digit
	sleep(60000)
	return n
end 'child'

function parent()
	var ns = Ns.create(0)
	ns.push(async child(1))
	ns.push(async child(2))
	Scheduler.yield()
	ns.push(async child(3))
end 'parent'

function main() returns ExitCode
	let p = async parent()
	sleep(2)
	p.cancel()
	let q = async parent()
	Scheduler.yield()
	q.cancel()
	print("done\n")
	return 0
end 'main'
```
```stdout
done
```
```exitcode
0
```

<!-- test: an-array-of-many-promises-dropped-at-the-end-of-main-cancels-them-all -->
Forty coroutines that sleep are left in an array when `main` ends, and the drop cancels each.

```maxon
typealias Digit = int(0 to 99)

typealias N = Promise with Digit

typealias Ns = Array with N

function child(n Digit) returns Digit
	sleep(60000)
	return n
end 'child'

function main() returns ExitCode
	var ns = Ns.create(0)
	for i in 0 upto 40 'l'
		ns.push(async child(1))
	end 'l'
	print("{ns.count()}\n")
	print("done\n")
	return 0
end 'main'
```
```stdout
40
done
```
```exitcode
0
```

<!-- test: a-cancelled-coroutine-awaits-a-promise-whose-function-throws-an-error-with-a-destructor -->
The error the awaited function throws holds a value that only a destructor ends, and the cancelled coroutine ends it.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

union Back implements Error
	refused(r Resp)
end 'Back'

function bad(n Digit) returns Digit throws Back
	print("made {n}\n")
	if n > 0 then throw Back.refused(Resp.create(n))
	return n
end 'bad'

function parent()
	sleep(60000)
	_ = try await async bad(3) otherwise (e) 'h'
		match consumes e 'm'
			refused(r) then r.fin()
		end 'm'
		return
	end 'h'
end 'parent'

function main() returns ExitCode
	let p = async parent()
	Scheduler.yield()
	p.cancel()
	print("done\n")
	return 0
end 'main'
```
```stdout
made 3
fin 3
done
```
```exitcode
0
```

<!-- test: a-coroutine-given-many-arguments-is-cancelled-before-and-after-it-starts -->
Nine arguments, a third of them strings, are carried to the coroutine and dropped by a cancel before the start.

```maxon
typealias Digit = int(0 to 99)

typealias Big = Array with String

function many(a Digit, b Digit, consumes c String, d Digit, consumes e String, f Digit, consumes g String, h Digit, consumes i Big) returns (String, Big)
	return ("{a}{b}{c}{d}{e}{f}{g}{h}", i)
end 'many'

function parent()
	sleep(60000)
	let (s, big) = await async many(1, b: 2, c: "ccccccccccccccccccccccccccccccc", d: 4, e: "eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee", f: 6, g: "ggggggggggggggggggggggggg", h: 8, i: ["x", "y"])
	print("{s} {big.count()}\n")
end 'parent'

function main() returns ExitCode
	let p = async parent()
	Scheduler.yield()
	p.cancel()
	let q = async many(1, b: 2, c: "ccccccccccccccccccccccccccccccc", d: 4, e: "eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee", f: 6, g: "ggggggggggggggggggggggggg", h: 8, i: ["x", "y"])
	q.cancel()
	print("done\n")
	return 0
end 'main'
```
```stdout
12ccccccccccccccccccccccccccccccc4eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee6ggggggggggggggggggggggggg8 2
done
```
```exitcode
0
```

<!-- test: a-tree-of-coroutines-cancelled-at-every-moment-ends-each-value-it-made -->
Each of twelve outer coroutines is cancelled at another moment of its life, and every value that only a destructor ends
is ended once.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
	end 'fin'
end 'Resp'

typealias P = Promise with Resp

typealias Ps = Array with P

function make(code Digit) returns Resp
	return Resp.create(code)
end 'make'

function inner(n Digit) returns Resp
	sleep(600000)
	return make(n)
end 'inner'

function mid(n Digit) returns Resp
	sleep(600000)
	let a = async inner(n)
	let b = async inner(50)
	(await b).fin()
	return await a
end 'mid'

function outer(n Digit)
	sleep(600000)
	var ps = Ps.create(0)
	ps.push(async mid(n))
	ps.push(async mid(60))
	while not ps.isEmpty() 'w'
		let i = ps.awaitAny()
		(await (try ps.remove(i) otherwise panic("i"))).fin()
	end 'w'
	ps.dropEmpty()
end 'outer'

function main() returns ExitCode
	for i in 0 upto 12 'l'
		let o = async outer(1)
		if i mod 2 == 0 then Scheduler.yield()
		if i mod 3 == 0 then sleep(1)
		o.cancel()
	end 'l'
	print("done\n")
	return 0
end 'main'
```
```stdout
done
```
```exitcode
0
```

<!-- test: error.a-promise-dropped-by-a-method-of-an-extension-is-refused -->
A program's extension of `Promise` that takes the promise and ends it without awaiting or cancelling drops it.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function make(code Digit) returns Resp
	print("made {code}\n")
	return Resp.create(code)
end 'make'

extension Promise
	function lose(consumes self)
		print("lost\n")
	end 'lose'
end 'Promise'

function main() returns ExitCode
	let p = async make(1)
	p.lose()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3213: specs/promise-must-use/error.a-promise-dropped-by-a-method-of-an-extension-is-refused.maxon:22:11: this drops 'self', which was never awaited, cancelled, stored or returned: `await self` and end the value it gives, store it or return it
```

<!-- test: error.a-promise-of-an-owner-matched-and-discarded-is-refused -->
The `_` of the arm discards the promise of a coroutine that gives the owner of a service.

```maxon
typealias Digit = int(0 to 99)

service Quiet implements Ends has stopPolicy Drain
	var id as Digit

	static function create() returns Self
		print("made owner\n")
		return Self{id: 1}
	end 'create'

	export function ping()
		print("ping\n")
	end 'ping'

	function finish(consumes self)
		print("fin owner\n")
	end 'finish'
end 'Quiet'

union Got
	one(p Promise with Quiet.owner)
	none
end 'Got'

function boss() returns Quiet.owner
	return spawn Quiet.create()
end 'boss'

function main() returns ExitCode
	let g = Got.one(async boss())
	match consumes g 'g'
		one(_) then print("one\n")
		none then print("none\n")
	end 'g'
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3213: specs/promise-must-use/error.a-promise-of-an-owner-matched-and-discarded-is-refused.maxon:33:3: this drops 'p', which was never awaited, cancelled, stored or returned: `await p` and end the value it gives, store it or return it
```

<!-- test: error.a-cancel-of-the-reply-of-a-message-that-gives-a-value-with-a-destructor-is-refused -->
A reply is a promise: cancelling the reply of a message would drop the value that only a destructor ends.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

service Maker has stopPolicy Drain
	var n as Digit

	static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function give() returns Resp
		return Resp.create(self.n)
	end 'give'
end 'Maker'

function main() returns ExitCode
	let m = spawn Maker.create()
	let p = m.give()
	p.cancel()
	m.stop()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/promise-must-use/error.a-cancel-of-the-reply-of-a-message-that-gives-a-value-with-a-destructor-is-refused.maxon:31:4: the type argument 'Resp' for 'T' must be Droppable, but 'Resp' has a destructor: `await` the promise and end the value it gives
```

<!-- test: error.clearing-an-array-of-replies-that-give-values-with-a-destructor-is-refused -->
The replies of two messages kept in an array are dropped by `clear`, which cancels each.

```maxon
typealias Digit = int(0 to 99)

type Resp
	var code as Digit

	static function create(code Digit) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

service Maker has stopPolicy Drain
	var n as Digit

	static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function give() returns Resp
		return Resp.create(self.n)
	end 'give'
end 'Maker'

function main() returns ExitCode
	let m = spawn Maker.create()
	var ps = Array.create(0) as Array with Promise with Resp
	ps.push(m.give())
	ps.clear()
	ps.dropEmpty()
	m.stop()
	print("done\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/promise-must-use/error.clearing-an-array-of-replies-that-give-values-with-a-destructor-is-refused.maxon:32:5: the type argument 'Promise with Resp' for 'Element' must be Droppable, but 'Promise with Resp' holds 'Resp' as its result; 'Resp' has a destructor: take each promise out, `await` it and end the value it gives, then end the empty collection with 'dropEmpty()'
```
