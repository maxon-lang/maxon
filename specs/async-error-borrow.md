---
feature: async-error-borrow
status: stable
keywords: [async, await, promise, error, borrow, throws, E3927, E3186, E3212]
category: concurrency
---

# An async call whose error holds a borrow

## Documentation

An `async` call may start a function whose error type holds a borrow, such as a union with an iterator in a payload. The
`await` fails as the call without `async` does: the error borrows what every argument of the call lends.

- A handler that names the error holds the lenders while it runs, so changing one there is `E3186`.
- An error that would outlive a lender is `E3927`: named past the `try` that declares the lender, stored, or passed on to
  the caller.
- The promise is tied to its scope whatever its call was lent, and its variable takes no other promise (`E3212`). A
  promise bound to a variable takes no temporary that the error may borrow (`E3927`), since the await is a later statement.
- `p.cancel()` drops the error.

## Tests

<!-- test: a-handler-reads-what-an-awaited-error-borrows -->
<!-- unsupported-targets: wasm32-wasi -->
The error borrows the array that the call was lent, which lives while the handler runs and may change after it.
```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias Walk = ArrayIterator with Num

union Bad implements Error
	plain
	held(walk Walk)
end 'Bad'

function numbers(n Num) returns Nums
	return [n, 9]
end 'numbers'

function walk(items Nums) returns Walk
	return try items.createIterator() otherwise panic("no element")
end 'walk'

function check(items Nums) returns Num throws Bad
	if items.count() > 1 then throw Bad.held(walk(items))
	return 1
end 'check'

function read(e Bad) returns Num
	return match e 'm'
		plain gives 0
		held(w) gives w.current()
	end 'm'
end 'read'

function direct()
	var items = numbers(8)
	if let r = try check(items) 'ok'
		print("{r}\n")
	end 'ok' else (e) 'h'
		print("caught {read(e)} of {items.count()}\n")
	end 'h'
	items.push(1)
	print("{items.count()}\n")
end 'direct'

function atOnce()
	var items = numbers(8)
	if let r = try await async check(items) 'ok'
		print("{r}\n")
	end 'ok' else (e) 'h'
		print("caught {read(e)} of {items.count()}\n")
	end 'h'
	items.push(1)
	print("{items.count()}\n")
end 'atOnce'

function kept()
	var items = numbers(8)
	let checking = async check(items)
	if let r = try await checking 'ok'
		print("{r}\n")
	end 'ok' else (e) 'h'
		print("caught {read(e)} of {items.count()}\n")
	end 'h'
	items.push(1)
	print("{items.count()}\n")
end 'kept'

function main() returns ExitCode
	direct()
	atOnce()
	kept()
	return 0
end 'main'
```
```stdout
caught 8 of 2
3
caught 8 of 2
3
caught 8 of 2
3
```

<!-- test: an-awaited-error-may-own-values-and-borrow-from-two-lenders -->
<!-- unsupported-targets: wasm32-wasi -->
The error owns a String and an array beside what it borrows, and the result of the same function borrows too.
```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias NumView = ArrayView with Num

typealias Walk = ArrayIterator with Num

type Report
	let label as String
	let extra as Nums
	let seen as Walk

	static function make(consumes label String, consumes extra Nums, consumes seen Walk) returns Self
		return Self{label: label, extra: extra, seen: seen}
	end 'make'
end 'Report'

union Bad implements Error
	odd(report Report)
	pair(name String, left Walk, right Walk)
end 'Bad'

function numbers(n Num) returns Nums
	return [n, 9, 4]
end 'numbers'

function walk(items Nums) returns Walk
	return try items.createIterator() otherwise panic("no element")
end 'walk'

function head(items Nums, others Nums, n Num) returns NumView throws Bad
	sleep(1)
	if n == 1 then throw Bad.odd(Report.make("report {n}", extra: [n, n], seen: walk(items)))
	if n == 2 then throw Bad.pair("pair {n}", left: walk(items), right: walk(others))
	return try items.slice(0, endIndex: 2) otherwise panic("three elements")
end 'head'

function tell(e Bad)
	match e 'm'
		odd(report) then print("{report.label} {report.extra.count()} {report.seen.current()}\n")
		pair(name, left, right) then print("{name} {left.current()} {right.current()}\n")
	end 'm'
end 'tell'

function direct(items Nums, others Nums, n Num)
	let seen = try head(items, others: others, n: n) otherwise (e) 'h'
		tell(e)
		return
	end 'h'
	print("seen {seen.count()}\n")
end 'direct'

function atOnce(items Nums, others Nums, n Num)
	let seen = try await async head(items, others: others, n: n) otherwise (e) 'h'
		tell(e)
		return
	end 'h'
	print("seen {seen.count()}\n")
end 'atOnce'

function kept(items Nums, others Nums, n Num)
	let heading = async head(items, others: others, n: n)
	let seen = try await heading otherwise (e) 'h'
		tell(e)
		return
	end 'h'
	print("seen {seen.count()}\n")
end 'kept'

function main() returns ExitCode
	let items = numbers(8)
	let others = numbers(3)
	for n in 0 upto 3 'n'
		direct(items, others: others, n: n)
		atOnce(items, others: others, n: n)
		kept(items, others: others, n: n)
	end 'n'
	return 0
end 'main'
```
```stdout
seen 2
seen 2
seen 2
report 1 2 8
report 1 2 8
report 1 2 8
pair 2 8 3
pair 2 8 3
pair 2 8 3
```

<!-- test: an-awaited-error-that-borrows-what-the-caller-lent-is-passed-on -->
<!-- unsupported-targets: wasm32-wasi -->
Every lender is the caller's, so the error outlives none of them, through a `try` that passes it on or a handler that throws it again.
```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias Walk = ArrayIterator with Num

union Bad implements Error
	plain
	held(walk Walk)
end 'Bad'

function numbers(n Num) returns Nums
	return [n, 9]
end 'numbers'

function walk(items Nums) returns Walk
	return try items.createIterator() otherwise panic("no element")
end 'walk'

function check(items Nums) returns Num throws Bad
	if items.count() > 1 then throw Bad.held(walk(items))
	return 1
end 'check'

function read(e Bad) returns Num
	return match e 'm'
		plain gives 0
		held(w) gives w.current()
	end 'm'
end 'read'

function direct(items Nums) returns Num throws Bad
	return try check(items)
end 'direct'

function atOnce(items Nums) returns Num throws Bad
	return try await async check(items)
end 'atOnce'

function kept(items Nums) returns Num throws Bad
	let checking = async check(items)
	return try await checking
end 'kept'

function rethrown(items Nums) returns Num throws Bad
	let checking = async check(items)
	return try await checking otherwise (e) 'h'
		throw e
	end 'h'
end 'rethrown'

function main() returns ExitCode
	let items = numbers(8)
	try 'all'
		print("{direct(items)}\n")
	end 'all' otherwise (e) 'h'
		match e 'm'
			plain then print("plain\n")
			held(w) then print("direct {w.current()}\n")
		end 'm'
	end 'h'
	try 'all'
		print("{atOnce(items)}\n")
	end 'all' otherwise (e) 'h'
		match e 'm'
			plain then print("plain\n")
			held(w) then print("at once {w.current()}\n")
		end 'm'
	end 'h'
	try 'all'
		print("{kept(items)}\n")
	end 'all' otherwise (e) 'h'
		match e 'm'
			plain then print("plain\n")
			held(w) then print("kept {w.current()}\n")
		end 'm'
	end 'h'
	let started = async rethrown(items)
	if let n = try await started 'ok'
		print("{n}\n")
	end 'ok' else (e) 'h'
		print("rethrown {read(e)}\n")
	end 'h'
	return 0
end 'main'
```
```stdout
direct 8
at once 8
kept 8
rethrown 8
```

<!-- test: an-await-inside-a-try-block-gives-its-error-to-the-handler -->
<!-- unsupported-targets: wasm32-wasi -->
A handler that names no error may take one that borrows a temporary of the statement, as the call without `async` may. A loop starts each iteration's call over a new array.
```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias Walk = ArrayIterator with Num

union Bad implements Error
	plain
	held(walk Walk)
end 'Bad'

function numbers(n Num) returns Nums
	return [n, 9]
end 'numbers'

function walk(items Nums) returns Walk
	return try items.createIterator() otherwise panic("no element")
end 'walk'

function check(items Nums) returns Num throws Bad
	if items.count() > 1 then throw Bad.held(walk(items))
	return 1
end 'check'

function read(e Bad) returns Num
	return match e 'm'
		plain gives 0
		held(w) gives w.current()
	end 'm'
end 'read'

function atOnce()
	let items = numbers(8)
	try 'b'
		let first = try items.get(1) otherwise 0
		print("{first}\n")
		print("{await async check(items)}\n")
	end 'b' otherwise (e) 'h'
		match e 'm'
			plain then print("plain\n")
			held(w) then print("caught {w.current()}\n")
		end 'm'
	end 'h'
end 'atOnce'

function kept()
	let items = numbers(8)
	let checking = async check(items)
	try 'b'
		print("{await checking}\n")
	end 'b' otherwise (e) 'h'
		match e 'm'
			plain then print("plain\n")
			held(w) then print("caught {w.current()}\n")
		end 'm'
	end 'h'
end 'kept'

function inside()
	let items = numbers(8)
	try 'b'
		let checking = async check(items)
		print("{await checking}\n")
	end 'b' otherwise (e) 'h'
		match e 'm'
			plain then print("plain\n")
			held(w) then print("caught {w.current()}\n")
		end 'm'
	end 'h'
end 'inside'

function unnamed()
	print("{try check(numbers(3)) otherwise 5}\n")
	print("{try await async check(numbers(3)) otherwise 5}\n")
end 'unnamed'

function looped()
	var items = numbers(2)
	for i in 0 upto 3 'l'
		let checking = async check(items)
		var r = 0 as Num
		if let n = try await checking 'ok'
			r = n
		end 'ok' else (e) 'h'
			r = read(e)
		end 'h'
		print("{i} {r}\n")
		items = numbers(i)
	end 'l'
end 'looped'

function main() returns ExitCode
	atOnce()
	kept()
	inside()
	unnamed()
	looped()
	return 0
end 'main'
```
```stdout
9
caught 8
caught 8
caught 8
5
5
0 2
1 0
2 1
```

<!-- test: the-error-of-a-borrowed-result-a-mutates-argument-and-a-constant -->
<!-- unsupported-targets: wasm32-wasi -->
The function may lend its result, change what it was given, or be given nothing.
```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias Walk = ArrayIterator with Num

union Bad implements Error
	plain
	held(walk Walk)
end 'Bad'

function numbers(n Num) returns Nums
	return [n, 9]
end 'numbers'

function walk(items Nums) returns Walk
	return try items.createIterator() otherwise panic("no element")
end 'walk'

function read(e Bad) returns Num
	return match e 'm'
		plain gives 0
		held(w) gives w.current()
	end 'm'
end 'read'

function longer(a Nums, b Nums) returns borrowed Nums throws Bad
	if a.count() == b.count() then throw Bad.held(walk(b))
	if a.count() < b.count() then return b
	return a
end 'longer'

function grown(mutates items Nums) returns Num throws Bad
	items.push(7)
	throw Bad.held(walk(items))
end 'grown'

let fixed = [5, 6] as Nums

function ofFixed() returns Num throws Bad
	throw Bad.held(walk(fixed))
end 'ofFixed'

function direct(a Nums, b Nums)
	let got = try longer(a, b: b) otherwise (e) 'h'
		print("caught {read(e)}\n")
		return
	end 'h'
	print("{got.count()}\n")
end 'direct'

function atOnce(a Nums, b Nums)
	let got = try await async longer(a, b: b) otherwise (e) 'h'
		print("caught {read(e)}\n")
		return
	end 'h'
	print("{got.count()}\n")
end 'atOnce'

function kept(a Nums, b Nums)
	let comparing = async longer(a, b: b)
	let got = try await comparing otherwise (e) 'h'
		print("caught {read(e)}\n")
		return
	end 'h'
	print("{got.count()}\n")
end 'kept'

function mutated()
	var items = numbers(4)
	if let n = try await async grown(items) 'ok'
		print("{n}\n")
	end 'ok' else (e) 'h'
		print("grown {read(e)} {items.count()}\n")
	end 'h'
	let growing = async grown(items)
	if let n = try await growing 'ok'
		print("{n}\n")
	end 'ok' else (e) 'h'
		print("grown {read(e)} {items.count()}\n")
	end 'h'
	items.push(1)
	print("{items.count()}\n")
end 'mutated'

function main() returns ExitCode
	let one = numbers(1)
	let two = numbers(2)
	let three = [1, 2, 3] as Nums
	direct(one, b: two)
	atOnce(one, b: two)
	kept(one, b: two)
	direct(one, b: three)
	atOnce(one, b: three)
	kept(one, b: three)
	mutated()
	let starting = async ofFixed()
	let n = try await starting otherwise (e) 'h'
		print("fixed {read(e)}\n")
		return 0
	end 'h'
	print("{n}\n")
	return 1
end 'main'
```
```stdout
caught 2
caught 2
caught 2
3
3
3
grown 4 3
grown 4 4
5
fixed 5
```

<!-- test: a-cancel-drops-an-error-that-holds-a-borrow -->
<!-- unsupported-targets: wasm32-wasi -->
A cancel before the start runs nothing, one after it drops the error, and `requestCancel` leaves the error to the await.
```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias Walk = ArrayIterator with Num

union Bad implements Error
	plain
	held(walk Walk)
end 'Bad'

function numbers(n Num) returns Nums
	return [n, 9]
end 'numbers'

function walk(items Nums) returns Walk
	return try items.createIterator() otherwise panic("no element")
end 'walk'

function check(items Nums) returns Num throws Bad
	if items.count() > 1 then throw Bad.held(walk(items))
	return 1
end 'check'

function read(e Bad) returns Num
	return match e 'm'
		plain gives 0
		held(w) gives w.current()
	end 'm'
end 'read'

function slow(items Nums) returns Num throws Bad
	print("slow\n")
	sleep(1000)
	throw Bad.held(walk(items))
end 'slow'

function main() returns ExitCode
	var items = numbers(8)
	let unstarted = async check(items)
	unstarted.cancel()
	items.push(1)
	let running = async slow(items)
	Scheduler.yield()
	running.cancel()
	items.push(2)
	(async slow(numbers(3))).cancel()
	(async check(items)).cancel()
	let asked = async slow(items)
	asked.requestCancel()
	if let n = try await asked 'ok'
		print("{n}\n")
	end 'ok' else (e) 'h'
		print("asked {read(e)} {items.count()}\n")
	end 'h'
	return 0
end 'main'
```
```stdout
slow
slow
asked 8 4
```

<!-- test: an-awaited-error-of-a-generic-function-borrows-its-argument -->
<!-- unsupported-targets: wasm32-wasi -->
The error is an instance over the element type of the array it borrows.
```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias Names = Array with String

union Held uses T implements Error
	none_
	at(walk ArrayIterator with T)
end 'Held'

function check(items Array with T) uses T returns Num throws Held with T
	if items.count() == 1 then return 1
	throw Held.at(try items.createIterator() otherwise panic("no element"))
end 'check'

function direct(items Array with T) uses T where T implements Stringable
	let n = try check(items) otherwise (e) 'h'
		match e 'm'
			none_ then print("none\n")
			at(w) then print("{w.current()}\n")
		end 'm'
		return
	end 'h'
	print("{n}\n")
end 'direct'

function atOnce(items Array with T) uses T where T implements Stringable
	let n = try await async check(items) otherwise (e) 'h'
		match e 'm'
			none_ then print("none\n")
			at(w) then print("{w.current()}\n")
		end 'm'
		return
	end 'h'
	print("{n}\n")
end 'atOnce'

function kept(items Array with T) uses T where T implements Stringable
	let checking = async check(items)
	let n = try await checking otherwise (e) 'h'
		match e 'm'
			none_ then print("none\n")
			at(w) then print("{w.current()}\n")
		end 'm'
		return
	end 'h'
	print("{n}\n")
end 'kept'

function main() returns ExitCode
	let nums = [4, 5] as Nums
	let names = ["ann {nums.count()}", "bo"] as Names
	direct(nums)
	atOnce(nums)
	kept(nums)
	direct(names)
	atOnce(names)
	kept(names)
	return 0
end 'main'
```
```stdout
4
4
4
ann 2
ann 2
ann 2
```

<!-- test: error.a-handler-cannot-change-what-the-error-it-names-borrows -->
Each form is refused as the direct call is, and a change before the await as the change of any lent place.
```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias Walk = ArrayIterator with Num

union Bad implements Error
	plain
	held(walk Walk)
end 'Bad'

function numbers(n Num) returns Nums
	return [n, 9]
end 'numbers'

function walk(items Nums) returns Walk
	return try items.createIterator() otherwise panic("no element")
end 'walk'

function check(items Nums) returns Num throws Bad
	if items.count() > 1 then throw Bad.held(walk(items))
	return 1
end 'check'

function read(e Bad) returns Num
	return match e 'm'
		plain gives 0
		held(w) gives w.current()
	end 'm'
end 'read'

function direct()
	var items = numbers(8)
	let r = try check(items) otherwise (e) 'h'
		items = numbers(1)
		print("{read(e)}\n")
		return
	end 'h'
	print("{r}\n")
end 'direct'

function atOnce()
	var items = numbers(8)
	let r = try await async check(items) otherwise (e) 'h'
		items = numbers(1)
		print("{read(e)}\n")
		return
	end 'h'
	print("{r}\n")
end 'atOnce'

function kept()
	var items = numbers(8)
	let checking = async check(items)
	let r = try await checking otherwise (e) 'h'
		items = numbers(1)
		print("{read(e)}\n")
		return
	end 'h'
	print("{r}\n")
end 'kept'

function beforeTheAwait()
	var items = numbers(8)
	let checking = async check(items)
	items = numbers(1)
	let r = try await checking otherwise (e) 'h'
		print("{read(e)}\n")
		return
	end 'h'
	print("{r}\n")
end 'beforeTheAwait'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/async-error-borrow/error.a-handler-cannot-change-what-the-error-it-names-borrows.maxon:36:3: 'items' is borrowed by 'e', which holds a borrow of it until its scope ends, so 'items' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
error E3186: specs/async-error-borrow/error.a-handler-cannot-change-what-the-error-it-names-borrows.maxon:46:3: 'items' is borrowed by 'e', which holds a borrow of it until its scope ends, so 'items' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
error E3186: specs/async-error-borrow/error.a-handler-cannot-change-what-the-error-it-names-borrows.maxon:57:3: 'items' is borrowed by 'e', which holds a borrow of it until its scope ends, so 'items' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
error E3943: specs/async-error-borrow/error.a-handler-cannot-change-what-the-error-it-names-borrows.maxon:67:2: 'items' is lent to the coroutine of the `async` call at 66:17, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the scope of what that await gives, or bind a copy to a variable and pass the coroutine that variable
```

<!-- test: error.an-error-that-borrows-a-local-is-not-passed-on -->
The caller would have the error after the local ended.
```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias Walk = ArrayIterator with Num

union Bad implements Error
	plain
	held(walk Walk)
end 'Bad'

function numbers(n Num) returns Nums
	return [n, 9]
end 'numbers'

function walk(items Nums) returns Walk
	return try items.createIterator() otherwise panic("no element")
end 'walk'

function check(items Nums) returns Num throws Bad
	if items.count() > 1 then throw Bad.held(walk(items))
	return 1
end 'check'

function read(e Bad) returns Num
	return match e 'm'
		plain gives 0
		held(w) gives w.current()
	end 'm'
end 'read'

function direct() returns Num throws Bad
	let items = numbers(8)
	return try check(items)
end 'direct'

function atOnce() returns Num throws Bad
	let items = numbers(8)
	return try await async check(items)
end 'atOnce'

function kept() returns Num throws Bad
	let items = numbers(8)
	let checking = async check(items)
	return try await checking
end 'kept'

function rethrown() returns Num throws Bad
	let items = numbers(8)
	let checking = async check(items)
	return try await checking otherwise (e) 'h'
		throw e
	end 'h'
end 'rethrown'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/async-error-borrow/error.an-error-that-borrows-a-local-is-not-passed-on.maxon:35:13: this value borrows 'items', which ends when the function returns, so it cannot be passed on to the caller as an error: it would outlive what it borrows; make it from a parameter the caller lends, or use it where 'items' lives
error E3927: specs/async-error-borrow/error.an-error-that-borrows-a-local-is-not-passed-on.maxon:40:13: this value borrows 'items', which ends when the function returns, so it cannot be passed on to the caller as an error: it would outlive what it borrows; make it from a parameter the caller lends, or use it where 'items' lives
error E3927: specs/async-error-borrow/error.an-error-that-borrows-a-local-is-not-passed-on.maxon:46:13: this value borrows 'items', which ends when the function returns, so it cannot be passed on to the caller as an error: it would outlive what it borrows; make it from a parameter the caller lends, or use it where 'items' lives
error E3927: specs/async-error-borrow/error.an-error-that-borrows-a-local-is-not-passed-on.maxon:53:9: this value borrows 'items', which ends when the function returns, so it cannot be passed on to the caller as an error: it would outlive what it borrows; make it from a parameter the caller lends, or use it where 'items' lives
```

<!-- test: error.an-error-a-handler-names-borrows-nothing-its-try-declares -->
The handler runs once the array that the `try` declares has ended.
```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias Walk = ArrayIterator with Num

union Bad implements Error
	plain
	held(walk Walk)
end 'Bad'

function numbers(n Num) returns Nums
	return [n, 9]
end 'numbers'

function walk(items Nums) returns Walk
	return try items.createIterator() otherwise panic("no element")
end 'walk'

function check(items Nums) returns Num throws Bad
	if items.count() > 1 then throw Bad.held(walk(items))
	return 1
end 'check'

function read(e Bad) returns Num
	return match e 'm'
		plain gives 0
		held(w) gives w.current()
	end 'm'
end 'read'

function shown(e Bad)
	print("{read(e)}\n")
end 'shown'

function direct()
	try 'b'
		let items = numbers(8)
		print("{check(items)}\n")
	end 'b' otherwise (e) 'h'
		match e 'm'
			plain then print("plain\n")
			held(w) then print("{w.current()}\n")
		end 'm'
	end 'h'
end 'direct'

function atOnce()
	try 'b'
		let items = numbers(8)
		print("{await async check(items)}\n")
	end 'b' otherwise (e) 'h'
		match e 'm'
			plain then print("plain\n")
			held(w) then print("{w.current()}\n")
		end 'm'
	end 'h'
end 'atOnce'

function kept()
	try 'b'
		let items = numbers(8)
		let checking = async check(items)
		print("{await checking}\n")
	end 'b' otherwise (e) 'h'
		match e 'm'
			plain then print("plain\n")
			held(w) then print("{w.current()}\n")
		end 'm'
	end 'h'
end 'kept'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/async-error-borrow/error.an-error-a-handler-names-borrows-nothing-its-try-declares.maxon:40:11: the error of this call borrows 'items', which ends before the handler that names the error runs; declare what it borrows before the 'try', handle the failure inside the scope of 'items', or leave the error unnamed where the handler does not read it
error E3927: specs/async-error-borrow/error.an-error-a-handler-names-borrows-nothing-its-try-declares.maxon:52:11: the error of this call borrows 'items', which ends before the handler that names the error runs; declare what it borrows before the 'try', handle the failure inside the scope of 'items', or leave the error unnamed where the handler does not read it
error E3927: specs/async-error-borrow/error.an-error-a-handler-names-borrows-nothing-its-try-declares.maxon:65:11: the error of this call borrows 'items', which ends before the handler that names the error runs; declare what it borrows before the 'try', handle the failure inside the scope of 'items', or leave the error unnamed where the handler does not read it
```

<!-- test: error.an-awaited-error-is-not-stored-past-what-it-borrows -->
The variable outlives the array of the inner block.
```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias Walk = ArrayIterator with Num

union Bad implements Error
	plain
	held(walk Walk)
end 'Bad'

function numbers(n Num) returns Nums
	return [n, 9]
end 'numbers'

function walk(items Nums) returns Walk
	return try items.createIterator() otherwise panic("no element")
end 'walk'

function check(items Nums) returns Num throws Bad
	if items.count() > 1 then throw Bad.held(walk(items))
	return 1
end 'check'

function read(e Bad) returns Num
	return match e 'm'
		plain gives 0
		held(w) gives w.current()
	end 'm'
end 'read'

function direct(items Nums)
	var last = Bad.held(walk(items))
	if items.count() > 1 'inner'
		let mine = items.clone()
		if let r = try check(mine) 'ok'
			print("{r}\n")
		end 'ok' else (e) 'h'
			last = e
		end 'h'
	end 'inner'
	print("{read(last)}\n")
end 'direct'

function atOnce(items Nums)
	var last = Bad.held(walk(items))
	if items.count() > 1 'inner'
		let mine = items.clone()
		if let r = try await async check(mine) 'ok'
			print("{r}\n")
		end 'ok' else (e) 'h'
			last = e
		end 'h'
	end 'inner'
	print("{read(last)}\n")
end 'atOnce'

function kept(items Nums)
	var last = Bad.held(walk(items))
	if items.count() > 1 'inner'
		let mine = items.clone()
		let checking = async check(mine)
		if let r = try await checking 'ok'
			print("{r}\n")
		end 'ok' else (e) 'h'
			last = e
		end 'h'
	end 'inner'
	print("{read(last)}\n")
end 'kept'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/async-error-borrow/error.an-awaited-error-is-not-stored-past-what-it-borrows.maxon:40:4: this stores a value that borrows 'mine' in 'last', which does not borrow it already and could outlive it; declare a new variable with the value, in the scope of 'mine'
error E3927: specs/async-error-borrow/error.an-awaited-error-is-not-stored-past-what-it-borrows.maxon:53:4: this stores a value that borrows 'mine' in 'last', which does not borrow it already and could outlive it; declare a new variable with the value, in the scope of 'mine'
error E3927: specs/async-error-borrow/error.an-awaited-error-is-not-stored-past-what-it-borrows.maxon:67:4: this stores a value that borrows 'mine' in 'last', which does not borrow it already and could outlive it; declare a new variable with the value, in the scope of 'mine'
```

<!-- test: error.an-error-that-may-borrow-a-temporary -->
A handler that names the error is refused in the direct call and in `await async`. A promise bound to a variable is refused at its start, whatever its handler names, since its await is a later statement.
```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias Walk = ArrayIterator with Num

union Bad implements Error
	plain
	held(walk Walk)
end 'Bad'

function numbers(n Num) returns Nums
	return [n, 9]
end 'numbers'

function walk(items Nums) returns Walk
	return try items.createIterator() otherwise panic("no element")
end 'walk'

function check(items Nums) returns Num throws Bad
	if items.count() > 1 then throw Bad.held(walk(items))
	return 1
end 'check'

function read(e Bad) returns Num
	return match e 'm'
		plain gives 0
		held(w) gives w.current()
	end 'm'
end 'read'

function orDefault(items Nums = numbers(3)) returns Num throws Bad
	return try check(items)
end 'orDefault'

type Rack
	let items as Nums

	static function make(consumes items Nums) returns Self
		return Self{items: items}
	end 'make'
end 'Rack'

function direct()
	let r = try check(numbers(8)) otherwise (e) 'h'
		print("{read(e)}\n")
		return
	end 'h'
	print("{r}\n")
end 'direct'

function atOnce()
	let r = try await async check(numbers(8)) otherwise (e) 'h'
		print("{read(e)}\n")
		return
	end 'h'
	print("{r}\n")
end 'atOnce'

function kept()
	let checking = async check(numbers(8))
	let r = try await checking otherwise (e) 'h'
		print("{read(e)}\n")
		return
	end 'h'
	print("{r}\n")
end 'kept'

function keptUnnamed()
	let checking = async check(numbers(8))
	print("{try await checking otherwise 0}\n")
end 'keptUnnamed'

function keptPart()
	let checking = async check(Rack.make(numbers(8)).items)
	print("{try await checking otherwise 0}\n")
end 'keptPart'

function directDefault()
	let r = try orDefault() otherwise (e) 'h'
		print("{read(e)}\n")
		return
	end 'h'
	print("{r}\n")
end 'directDefault'

function atOnceDefault()
	let r = try await async orDefault() otherwise (e) 'h'
		print("{read(e)}\n")
		return
	end 'h'
	print("{r}\n")
end 'atOnceDefault'

function keptDefault()
	let checking = async orDefault()
	print("{try await checking otherwise 0}\n")
end 'keptDefault'

function longer(a Nums, b Nums) returns borrowed Nums throws Bad
	if a.count() == b.count() then throw Bad.held(walk(b))
	return a
end 'longer'

function keptLent(items Nums)
	let comparing = async longer(items, b: numbers(8))
	print("{try (await comparing).count() otherwise 0}\n")
end 'keptLent'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/async-error-borrow/error.an-error-that-may-borrow-a-temporary.maxon:46:14: the error of this call borrows a value that ends with the statement that makes it, or one the compiler cannot follow, which ends before the handler that names the error runs; bind what it borrows to a variable before the 'try', or leave the error unnamed where the handler does not read it
error E3927: specs/async-error-borrow/error.an-error-that-may-borrow-a-temporary.maxon:54:14: the error of this call borrows a value that ends with the statement that makes it, or one the compiler cannot follow, which ends before the handler that names the error runs; bind what it borrows to a variable before the 'try', or leave the error unnamed where the handler does not read it
error E3927: specs/async-error-borrow/error.an-error-that-may-borrow-a-temporary.maxon:62:17: 'checking' is the promise of a call whose error holds a borrow of a value that ends with this statement, or of one the compiler cannot follow here; bind what it borrows to a variable first, and start the call with that variable
error E3927: specs/async-error-borrow/error.an-error-that-may-borrow-a-temporary.maxon:71:17: 'checking' is the promise of a call whose error holds a borrow of a value that ends with this statement, or of one the compiler cannot follow here; bind what it borrows to a variable first, and start the call with that variable
error E3927: specs/async-error-borrow/error.an-error-that-may-borrow-a-temporary.maxon:76:17: 'checking' is the promise of a call whose error holds a borrow of a value that ends with this statement, or of one the compiler cannot follow here; bind what it borrows to a variable first, and start the call with that variable
error E3927: specs/async-error-borrow/error.an-error-that-may-borrow-a-temporary.maxon:81:14: the error of this call borrows a value that ends with the statement that makes it, or one the compiler cannot follow, which ends before the handler that names the error runs; bind what it borrows to a variable before the 'try', or leave the error unnamed where the handler does not read it
error E3927: specs/async-error-borrow/error.an-error-that-may-borrow-a-temporary.maxon:89:14: the error of this call borrows a value that ends with the statement that makes it, or one the compiler cannot follow, which ends before the handler that names the error runs; bind what it borrows to a variable before the 'try', or leave the error unnamed where the handler does not read it
error E3927: specs/async-error-borrow/error.an-error-that-may-borrow-a-temporary.maxon:97:17: 'checking' is the promise of a call whose error holds a borrow of a value that ends with this statement, or of one the compiler cannot follow here; bind what it borrows to a variable first, and start the call with that variable
error E3927: specs/async-error-borrow/error.an-error-that-may-borrow-a-temporary.maxon:107:18: 'comparing' is the promise of a call whose error holds a borrow of a value that ends with this statement, or of one the compiler cannot follow here; bind what it borrows to a variable first, and start the call with that variable
```

<!-- test: error.a-mutates-argument-is-the-coroutines-until-the-await-and-the-errors-after-it -->
The coroutine has the array until the await, and the error borrows it while the handler runs.
```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias Walk = ArrayIterator with Num

union Bad implements Error
	plain
	held(walk Walk)
end 'Bad'

function numbers(n Num) returns Nums
	return [n, 9]
end 'numbers'

function walk(items Nums) returns Walk
	return try items.createIterator() otherwise panic("no element")
end 'walk'

function check(items Nums) returns Num throws Bad
	if items.count() > 1 then throw Bad.held(walk(items))
	return 1
end 'check'

function read(e Bad) returns Num
	return match e 'm'
		plain gives 0
		held(w) gives w.current()
	end 'm'
end 'read'

function grown(mutates items Nums) returns Num throws Bad
	items.push(7)
	throw Bad.held(walk(items))
end 'grown'

function twice(mutates items Nums)
	let growing = async grown(items)
	print("{items.count()}\n")
	let r = try await growing otherwise (e) 'h'
		items.push(1)
		print("{read(e)}\n")
		return
	end 'h'
	print("{r}\n")
end 'twice'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/async-error-borrow/error.a-mutates-argument-is-the-coroutines-until-the-await-and-the-errors-after-it.maxon:40:10: use of moved value 'items': it is lent to the coroutine of the `async` call at 39:16 until that promise is awaited or cancelled, so await or cancel it before this use
error E3186: specs/async-error-borrow/error.a-mutates-argument-is-the-coroutines-until-the-await-and-the-errors-after-it.maxon:42:3: 'items' is borrowed by 'e', which holds a borrow of it until its scope ends, so 'items' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
```

<!-- test: error.the-promise-of-an-error-that-holds-a-borrow-stays-in-its-scope -->
The promise is tied whatever its call was lent, one that was lent nothing too, and its variable takes no other promise.
```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias Walk = ArrayIterator with Num

union Bad implements Error
	plain
	held(walk Walk)
end 'Bad'

function numbers(n Num) returns Nums
	return [n, 9]
end 'numbers'

function walk(items Nums) returns Walk
	return try items.createIterator() otherwise panic("no element")
end 'walk'

function check(items Nums) returns Num throws Bad
	if items.count() > 1 then throw Bad.held(walk(items))
	return 1
end 'check'

function read(e Bad) returns Num
	return match e 'm'
		plain gives 0
		held(w) gives w.current()
	end 'm'
end 'read'

typealias Job = Promise with (Num, Bad)

typealias Jobs = Array with Job

type Box uses T
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'
end 'Box'

let fixed = [5, 6] as Nums

function ofFixed() returns Num throws Bad
	throw Bad.held(walk(fixed))
end 'ofFixed'

function returned(items Nums) returns Job
	return async check(items)
end 'returned'

function returnedOfNothing() returns Job
	return async ofFixed()
end 'returnedOfNothing'

function returnedLater() returns Job
	let job = async ofFixed()
	return job
end 'returnedLater'

function listed() returns Jobs
	var jobs = Jobs.create(0)
	jobs.push(async ofFixed())
	return jobs
end 'listed'

function written() returns Jobs
	return [async ofFixed()]
end 'written'

function boxed()
	let box = Box.make(async ofFixed())
	print("{(try await box.item otherwise 0)}\n")
end 'boxed'

function take(consumes job Job)
	job.cancel()
end 'take'

function passed()
	take(async ofFixed())
	let job = async ofFixed()
	take(job)
end 'passed'

function again()
	var job = async ofFixed()
	print("{try await job otherwise 0}\n")
	job = async ofFixed()
	print("{try await job otherwise 0}\n")
end 'again'

function chosen(first bool)
	let job = async ofFixed() if first else async ofFixed()
	print("{try await job otherwise 0}\n")
end 'chosen'

function left()
	let job = async ofFixed()
	print("left\n")
end 'left'

function leftEarly(n Num)
	let job = async ofFixed()
	if n > 1 then return
	job.cancel()
end 'leftEarly'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3212: specs/async-error-borrow/error.the-promise-of-an-error-that-holds-a-borrow-stays-in-its-scope.maxon:52:9: the promise of this `async` call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data
error E3212: specs/async-error-borrow/error.the-promise-of-an-error-that-holds-a-borrow-stays-in-its-scope.maxon:56:9: the promise of this `async` call may fail with an error that holds a borrow, which only an await in this scope can hold to what the call was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on; to hand the promise on, start a function whose error owns what it holds
error E3212: specs/async-error-borrow/error.the-promise-of-an-error-that-holds-a-borrow-stays-in-its-scope.maxon:61:9: the promise of this `async` call may fail with an error that holds a borrow, which only an await in this scope can hold to what the call was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on; to hand the promise on, start a function whose error owns what it holds
error E3212: specs/async-error-borrow/error.the-promise-of-an-error-that-holds-a-borrow-stays-in-its-scope.maxon:66:12: the promise of this `async` call may fail with an error that holds a borrow, which only an await in this scope can hold to what the call was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on; to hand the promise on, start a function whose error owns what it holds
error E3212: specs/async-error-borrow/error.the-promise-of-an-error-that-holds-a-borrow-stays-in-its-scope.maxon:71:10: the promise of this `async` call may fail with an error that holds a borrow, which only an await in this scope can hold to what the call was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on; to hand the promise on, start a function whose error owns what it holds
error E3212: specs/async-error-borrow/error.the-promise-of-an-error-that-holds-a-borrow-stays-in-its-scope.maxon:75:21: the promise of this `async` call may fail with an error that holds a borrow, which only an await in this scope can hold to what the call was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on; to hand the promise on, start a function whose error owns what it holds
error E3212: specs/async-error-borrow/error.the-promise-of-an-error-that-holds-a-borrow-stays-in-its-scope.maxon:84:7: the promise of this `async` call may fail with an error that holds a borrow, which only an await in this scope can hold to what the call was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on; to hand the promise on, start a function whose error owns what it holds
error E3212: specs/async-error-borrow/error.the-promise-of-an-error-that-holds-a-borrow-stays-in-its-scope.maxon:86:7: the promise of this `async` call may fail with an error that holds a borrow, which only an await in this scope can hold to what the call was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on; to hand the promise on, start a function whose error owns what it holds
error E3212: specs/async-error-borrow/error.the-promise-of-an-error-that-holds-a-borrow-stays-in-its-scope.maxon:92:8: the promise of this `async` call may fail with an error that holds a borrow, which only an await in this scope can hold to what the call was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on; to hand the promise on, start a function whose error owns what it holds
error E3212: specs/async-error-borrow/error.the-promise-of-an-error-that-holds-a-borrow-stays-in-its-scope.maxon:97:12: the promise of this `async` call may fail with an error that holds a borrow, which only an await in this scope can hold to what the call was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on; to hand the promise on, start a function whose error owns what it holds
error E3212: specs/async-error-borrow/error.the-promise-of-an-error-that-holds-a-borrow-stays-in-its-scope.maxon:97:42: the promise of this `async` call may fail with an error that holds a borrow, which only an await in this scope can hold to what the call was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on; to hand the promise on, start a function whose error owns what it holds
error E3212: specs/async-error-borrow/error.the-promise-of-an-error-that-holds-a-borrow-stays-in-its-scope.maxon:102:2: this exit leaves 'job' neither awaited nor cancelled, and the `async` call at 102:12 may fail with an error that holds a borrow, which nothing else may take: `await job` or call `job.cancel()` before this exit
error E3212: specs/async-error-borrow/error.the-promise-of-an-error-that-holds-a-borrow-stays-in-its-scope.maxon:108:16: this exit leaves 'job' neither awaited nor cancelled, and the `async` call at 107:12 may fail with an error that holds a borrow, which nothing else may take: `await job` or call `job.cancel()` before this exit
```

<!-- test: error.the-promise-of-an-error-that-holds-a-borrow-fits-no-generic-error-and-no-closure -->
A type parameter of a function stands for no error that holds a borrow, inside a promise too.
```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias Walk = ArrayIterator with Num

union Bad implements Error
	plain
	held(walk Walk)
end 'Bad'

function numbers(n Num) returns Nums
	return [n, 9]
end 'numbers'

function walk(items Nums) returns Walk
	return try items.createIterator() otherwise panic("no element")
end 'walk'

function check(items Nums) returns Num throws Bad
	if items.count() > 1 then throw Bad.held(walk(items))
	return 1
end 'check'

function read(e Bad) returns Num
	return match e 'm'
		plain gives 0
		held(w) gives w.current()
	end 'm'
end 'read'

typealias Job = Promise with (Num, Bad)


let fixed = [5, 6] as Nums

function ofFixed() returns Num throws Bad
	throw Bad.held(walk(fixed))
end 'ofFixed'

function takeAny(consumes job Promise with (Num, E)) uses E where E implements Error and Droppable
	job.cancel()
end 'takeAny'

function passed()
	takeAny(async ofFixed())
end 'passed'

function captured()
	let job = async ofFixed()
	let later = function() gives job.isComplete()
	print("{later()}\n")
	job.cancel()
end 'captured'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/async-error-borrow/error.the-promise-of-an-error-that-holds-a-borrow-fits-no-generic-error-and-no-closure.maxon:47:2: 'Bad' holds a borrow, so it cannot stand for the type parameter 'E', whose code may store, return or box its values; keep the value in a local and pass it to the functions that use it, or walk the collection with 'for'
error E3141: specs/async-error-borrow/error.the-promise-of-an-error-that-holds-a-borrow-fits-no-generic-error-and-no-closure.maxon:52:31: the closure captures the promise 'job', and its body may run any number of times, so no run of it may give the promise away: await it in the function that started it, or hand the closure what it needs as a parameter
```

<!-- test: error.the-error-of-a-promise-from-elsewhere-is-not-named-or-passed-on -->
No `async` call of these functions says what the error borrows: the promise is a parameter, a field, or one that `awaitAny` chose. A handler that names no error takes it.
```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias Walk = ArrayIterator with Num

union Bad implements Error
	plain
	held(walk Walk)
end 'Bad'

function numbers(n Num) returns Nums
	return [n, 9]
end 'numbers'

function walk(items Nums) returns Walk
	return try items.createIterator() otherwise panic("no element")
end 'walk'

function check(items Nums) returns Num throws Bad
	if items.count() > 1 then throw Bad.held(walk(items))
	return 1
end 'check'

function read(e Bad) returns Num
	return match e 'm'
		plain gives 0
		held(w) gives w.current()
	end 'm'
end 'read'

typealias Job = Promise with (Num, Bad)

typealias Jobs = Array with Job

type Desk
	var job as Job
end 'Desk'

function named(consumes job Job)
	let r = try await job otherwise (e) 'h'
		print("{read(e)}\n")
		return
	end 'h'
	print("{r}\n")
end 'named'

function unnamed(consumes job Job)
	print("{try await job otherwise 0}\n")
end 'unnamed'

function passedOn(consumes job Job) returns Num throws Bad
	return try await job
end 'passedOn'

function first(consumes jobs Jobs)
	var waiting = jobs
	let ready = waiting.awaitAny()
	let job = try waiting.remove(ready) otherwise panic("a promise is ready")
	let r = try await job otherwise (e) 'h'
		print("{read(e)}\n")
		return
	end 'h'
	print("{r}\n")
end 'first'

function ofField(consumes desk Desk)
	let r = try await desk.job otherwise (e) 'h'
		print("{read(e)}\n")
		return
	end 'h'
	print("{r}\n")
end 'ofField'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/async-error-borrow/error.the-error-of-a-promise-from-elsewhere-is-not-named-or-passed-on.maxon:42:14: the error of this call borrows a value that ends with the statement that makes it, or one the compiler cannot follow, which ends before the handler that names the error runs; bind what it borrows to a variable before the 'try', or leave the error unnamed where the handler does not read it
error E3927: specs/async-error-borrow/error.the-error-of-a-promise-from-elsewhere-is-not-named-or-passed-on.maxon:54:13: this value holds a borrow that the compiler cannot follow, so it cannot be passed on to the caller as an error; make it from the parameters the caller lends
error E3927: specs/async-error-borrow/error.the-error-of-a-promise-from-elsewhere-is-not-named-or-passed-on.maxon:61:14: the error of this call borrows a value that ends with the statement that makes it, or one the compiler cannot follow, which ends before the handler that names the error runs; bind what it borrows to a variable before the 'try', or leave the error unnamed where the handler does not read it
error E3927: specs/async-error-borrow/error.the-error-of-a-promise-from-elsewhere-is-not-named-or-passed-on.maxon:69:14: the error of this call borrows a value that ends with the statement that makes it, or one the compiler cannot follow, which ends before the handler that names the error runs; bind what it borrows to a variable before the 'try', or leave the error unnamed where the handler does not read it
```
