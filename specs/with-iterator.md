---
feature: withIterator
status: stable
keywords: [iterator, enumerated, for-in, advance, current, createIterator, promise]
category: stdlib
---

# Walking a collection with its position, and iterators as values

## Documentation

### Overview

`for (position, element) in xs.enumerated()` walks an array and binds each element with its position. The loop binds the position alone, so a body that needs to steer the walk takes an iterator of its own from `createIterator()` and moves it with `advance()` and `retreat()`.

### Usage

```text
let arr = ["a", "b", "c"]
for (position, item) in arr.enumerated() 'loop'
    print("{position}: {item}\n")
end 'loop'
// 0: a
// 1: b
// 2: c
```

### Protocol

The `Iterator` interface is `current()` (infallible) + `advance()` (throws `IterationError.exhausted` at end). A live iterator always points at a valid element; `createIterator()` throws on an empty collection.

Iterators are first-class values. Pass a half-consumed iterator into a function and iterate with `for x in iter`: the loop resumes from wherever the iterator is positioned.

An array of promises gives its promises up one at a time: a loop over `drain()` takes each promise out of the array and owns it, so the body awaits it, cancels it or returns it.

## Tests

## Tests

<!-- test: withIterator.basic -->
```maxon
function main() returns ExitCode
	let arr = [10, 20, 30]
	for (iter, value) in arr.enumerated() 'loop'
		print("{iter}:{value}\n")
	end 'loop'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0:10
1:20
2:30
```

<!-- test: withIterator.bytes -->
Iterate over string bytes via the ByteView iterable.
```maxon
function main() returns ExitCode
	let s = "abc"
	var sum = 0 as FullRangeInt
	for b in s.bytes() 'loop'
		sum = try sum + b as FullRangeInt otherwise panic("out of range")
	end 'loop'
	print("{sum}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
294
```

<!-- test: withIterator.empty-array -->
Empty array yields zero iterations, no error.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	let arr = IntArray.create(0)
	var total = 0 as Integer
	for v in arr 'loop'
		total = try total + v otherwise panic("out of range")
	end 'loop'
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: withIterator.iterator-as-parameter -->
An iterator passed to a helper function is still iterable from its current position. The helper consumes the remaining elements.
```maxon
typealias TokenIter = ArrayIterator with String

function printRest(mutates iter TokenIter)
	for t in iter 'rest'
		print("{t}\n")
	end 'rest'
end 'printRest'

function main() returns ExitCode
	let toks = ["a", "b", "c", "d"]
	var iter = try toks.createIterator() otherwise return 9
	try iter.advance() otherwise return 9
	try iter.advance() otherwise return 9
	printRest(iter)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
c
d
```

<!-- test: withIterator.an-extension-method-over-the-iterator-element-reaches-a-created-iterator -->
An `extension Iterator` method that names `Element` reaches the iterator `createIterator()` gives, and answers the element it points at, here a copy of it.
```maxon
extension Iterator where Element implements Copyable
	function currentAgain() returns Element
		return self.current().clone()
	end 'currentAgain'
end 'Iterator'

function main() returns ExitCode
	let arr = [10, 20, 30, 40]
	var iter = try arr.createIterator() otherwise return 90
	try iter.advance() otherwise return 91
	let value = iter.currentAgain()
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
20
```

<!-- test: withIterator.awaits-every-promise-of-an-array -->
A loop over the array's `drain()` takes each promise out and owns it, so awaiting it in the body consumes the coroutine, and by the end of the loop the array drops nothing still owed an await.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyPromise = Promise with (Tally, WaitError)

typealias TallyPromiseArray = Array with TallyPromise

enum WaitError implements Error
	tooLong
end 'WaitError'

function slowTally(n Tally) returns Tally throws WaitError
	sleep(1)
	if n > 100 'big'
		throw WaitError.tooLong
	end 'big'
	return n
end 'slowTally'

function main() returns ExitCode
	var promises = TallyPromiseArray.create(0)
	promises.push(async slowTally(1))
	promises.push(async slowTally(2))
	var position = 0 as Tally
	for promise in promises.drain() 'each'
		let value = try await promise otherwise 0
		print("{position}: {value}\n")
		position = try position + 1 otherwise panic("out of range")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0: 1
1: 2
```

<!-- test: withIterator.awaits-every-service-reply-of-an-array -->
The same loop over replies to a service's throwing message, whose promise type names the handler's own error
type, `MathError`.
```maxon
typealias Tally = int(0 to u64.max)

typealias ReplyPromise = Promise with (Tally, MathError)

typealias ReplyPromiseArray = Array with ReplyPromise

enum MathError implements Error
	divideByZero
end 'MathError'

service Calc
	var calls as Tally

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function divide(mutates self, n Tally, by Tally) returns Tally throws MathError
		self.calls = try self.calls + 1 otherwise panic("out of range")
		if by == 0 'zero'
			throw MathError.divideByZero
		end 'zero'
		return n / by
	end 'divide'
end 'Calc'

function main() returns ExitCode
	let calc = spawn Calc.create()
	var replies = ReplyPromiseArray.create(0)
	replies.push(try calc.divide(10, by: 2) otherwise panic("an open mailbox with room takes the send"))
	replies.push(try calc.divide(10, by: 0) otherwise panic("an open mailbox with room takes the send"))
	var position = 0 as Tally
	for reply in replies.drain() 'each'
		let value = try await reply otherwise 0
		print("{position}: {value}\n")
		position = try position + 1 otherwise panic("out of range")
	end 'each'
	calc.handle.shutdown()
	calc.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0: 5
1: 0
```

<!-- test: withIterator.a-promise-array-it-never-awaits-is-dropped-once -->
A loop that walks an array of promises and awaits none leaves every one owned by the array, so each coroutine is
cancelled once, when the array drops, and never a second time by the loop's own element binding.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyPromise = Promise with Tally

typealias TallyPromiseArray = Array with TallyPromise

function slowTally(n Tally) returns Tally
	sleep(1)
	return n
end 'slowTally'

function main() returns ExitCode
	var promises = TallyPromiseArray.create(0)
	promises.push(async slowTally(1))
	promises.push(async slowTally(2))
	var seen = 0 as Tally
	for (position, _) in promises.enumerated() 'each'
		seen = try seen + 1 + position as Tally otherwise panic("out of range")
	end 'each'
	return try seen as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: withIterator.awaits-only-some-promises-of-an-array -->
A loop over the array's `drain()` owns each promise it takes. The body awaits the second and cancels the others, so every promise is ended once and the total is the awaited one's.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyPromise = Promise with Tally

typealias TallyPromiseArray = Array with TallyPromise

function slowTally(n Tally) returns Tally
	sleep(1)
	return n
end 'slowTally'

function main() returns ExitCode
	var promises = TallyPromiseArray.create(0)
	promises.push(async slowTally(1))
	promises.push(async slowTally(2))
	promises.push(async slowTally(4))
	var total = 0 as Tally
	var position = 0 as Tally

	for promise in promises.drain() 'each'
		if position == 1 'second'
			total = try total + (await promise) otherwise panic("out of range")
		end 'second' else 'others'
			promise.cancel()
		end 'others'

		position = try position + 1 otherwise panic("out of range")
	end 'each'

	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: withIterator.error.a-promise-of-an-enumerated-walk-is-refused-at-its-await -->
The promises of an `enumerated()` walk stay the array's, so the loop's binding only borrows one, and awaiting it, which would take it, is refused.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyPromise = Promise with Tally

typealias TallyPromiseArray = Array with TallyPromise

function slowTally(n Tally) returns Tally
	sleep(1)
	return n
end 'slowTally'

function main() returns ExitCode
	var promises = TallyPromiseArray.create(0)
	promises.push(async slowTally(1))
	promises.push(async slowTally(2))
	promises.push(async slowTally(4))
	var total = 0 as Tally

	for (position, promise) in promises.enumerated() 'each'
		if position == 1 'second'
			total = try total + (await promise) otherwise panic("out of range")
		end 'second'
	end 'each'

	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3141: specs/with-iterator/withIterator.error.a-promise-of-an-enumerated-walk-is-refused-at-its-await.maxon:22:31: 'promise' is or holds a promise the loop only lends, so it cannot be moved into an 'await': a promise has one owner, which awaits it; walk the array with 'drain()', which hands over each promise, or take them out one at a time with 'pop()'
```

<!-- test: withIterator.error.a-drain-that-breaks-before-awaiting-is-refused -->
A loop over `drain()` takes every promise out of the array, so one that ends early with `break` would drop the promises it has not reached, and is refused.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyPromise = Promise with Tally

typealias TallyPromiseArray = Array with TallyPromise

function slowTally(n Tally) returns Tally
	sleep(1)
	return n
end 'slowTally'

function main() returns ExitCode
	var promises = TallyPromiseArray.create(0)
	promises.push(async slowTally(1))
	promises.push(async slowTally(2))
	var total = 0 as Tally
	var position = 0 as Tally

	for promise in promises.drain() 'each'
		if position == 1 'second'
			break
		end 'second'

		total = try total + (await promise) otherwise panic("out of range")
		position = try position + 1 otherwise panic("out of range")
	end 'each'

	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3213: specs/with-iterator/withIterator.error.a-drain-that-breaks-before-awaiting-is-refused.maxon:22:4: a walk of 'promises.drain()' that ends early drops 'promise', which was never awaited, cancelled, stored or returned, and the promises it has not reached: `await promise` or call `promise.cancel()` before the walk ends, and walk it to its end, or take them out one at a time with 'promises.pop()', which may stop early and leaves the rest in 'promises'
```

<!-- test: withIterator.a-loop-that-breaks-before-awaiting-drops-every-promise-once -->
A loop that takes promises with `pop()` and breaks before awaiting the last leaves it in the array, which drops it once, when it ends.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyPromise = Promise with Tally

typealias TallyPromiseArray = Array with TallyPromise

function slowTally(n Tally) returns Tally
	sleep(1)
	return n
end 'slowTally'

function main() returns ExitCode
	var promises = TallyPromiseArray.create(0)
	promises.push(async slowTally(2))
	promises.push(async slowTally(1))
	var total = 0 as Tally
	var position = 0 as Tally

	while promises.count() > 0 'each'
		if position == 1 'second'
			break
		end 'second'

		let promise = promises.pop()
		total = try total + (await promise) otherwise panic("out of range")
		position = try position + 1 otherwise panic("out of range")
	end 'each'

	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: withIterator.nested-loops-over-two-promise-arrays -->
Two nested loops over the drains of two promise arrays. The outer loop awaits its promise, and the inner loop, which takes every promise of its array on the first pass, awaits the one at the matching position and cancels the others; the second pass finds the array empty.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyPromise = Promise with Tally

typealias TallyPromiseArray = Array with TallyPromise

function slowTally(n Tally) returns Tally
	sleep(1)
	return n
end 'slowTally'

function main() returns ExitCode
	var outer = TallyPromiseArray.create(0)
	outer.push(async slowTally(1))
	outer.push(async slowTally(2))
	var inner = TallyPromiseArray.create(0)
	inner.push(async slowTally(10))
	inner.push(async slowTally(20))
	var total = 0 as Tally

	for o in outer.drain() 'eachOuter'
		total = try total + (await o) otherwise panic("out of range")
		var position = 0 as Tally

		for i in inner.drain() 'eachInner'
			if position == try total - 1 otherwise panic("out of range") 'matching'
				total = try total + (await i) otherwise panic("out of range")
			end 'matching' else 'others'
				i.cancel()
			end 'others'

			position = try position + 1 otherwise panic("out of range")
		end 'eachInner'
	end 'eachOuter'

	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
13
```

<!-- test: a-static-function-named-enumerated-or-drain-is-called-by-a-for -->
`enumerated()` and `drain()` are forms of the `for` over a value. Written on a type's name each is a call of that type's static function, whose result the loop walks.
```maxon
typealias Num = int(0 to 1000)

typealias Numbers = Array with Num

type Source
	static function enumerated() returns Numbers
		return [1, 2]
	end 'enumerated'

	static function drain() returns Numbers
		return [3, 4]
	end 'drain'
end 'Source'

extension int
	static function drain() returns Numbers
		return [5]
	end 'drain'
end 'int'

function main() returns ExitCode
	for x in Source.enumerated() 'listed'
		print("{x};")
	end 'listed'
	for x in Source.drain() 'drained'
		print("{x};")
	end 'drained'
	for x in int.drain() 'primitive'
		print("{x};")
	end 'primitive'
	for (i, x) in Source.drain().enumerated() 'both'
		print("{i}:{x};")
	end 'both'
	print("\n")
	return 0
end 'main'
```
```stdout
1;2;3;4;5;0:3;1:4;
```
```exitcode
0
```
