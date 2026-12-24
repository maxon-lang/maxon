---
feature: regions-async-lend
status: experimental
keywords: [async, by-reference, lent, promise, cancel, coroutine, mutates parameter]
category: semantics
---

# A variable passed by reference, or a value passed to a `let` parameter, to `async` is lent until its promise is drained

## Documentation

A variable handed to a `mutates` parameter of an `async` callee is the coroutine's to write: the coroutine receives the
caller's own cell, and the write is visible once the promise is awaited or cancelled. Until then the variable is lent to
the coroutine like a move that ends at the drain, and the caller may neither read, write nor pass it. A read of it in the
statement that starts the coroutine is a value taken before the coroutine begins. A tied promise is awaited or cancelled
before its function returns, and `.cancel()` waits for the coroutine to finish.

A value of a noncopyable type passed to a `let` parameter of an `async` callee is lent to the coroutine to be read until
the promise is awaited or cancelled: the caller may read it meanwhile, changing or moving it is E3943, and after the drain
it is the caller's again. A value passed to a `consumes` parameter is moved instead: the coroutine owns it, and the
caller's binding is gone.

## Tests

<!-- test: the-coroutine-writes-the-callers-variable-and-the-await-shows-it -->
`bump` writes its `mutable` parameter, which is the caller's own `n`: after the await `n` is 6.

```maxon
typealias Tally = int(0 to u64.max)

function bump(mutates n Tally, k Tally) returns Tally
	sleep(1)
	n = try n + 1 otherwise panic("out of range")
	return k
end 'bump'

function main() returns ExitCode
	var n = 5 as Tally
	let promise = async bump(n, k: 1)
	let k = await promise
	print("{n} {k}\n")
	return 0
end 'main'
```
```stdout
6 1
```
```exitcode
0
```

<!-- test: the-coroutine-writes-a-string-variable-and-the-await-shows-it -->
A `String` variable is the coroutine's cell as well.

```maxon
typealias Tally = int(0 to u64.max)

function shout(mutates text String) returns Tally
	sleep(1)
	text = "replaced"
	return 1
end 'shout'

function main() returns ExitCode
	var label = "original"
	let promise = async shout(label)
	let k = await promise
	print("{label} {k}\n")
	return 0
end 'main'
```
```stdout
replaced 1
```
```exitcode
0
```

<!-- test: cancelling-the-promise-waits-and-the-write-is-visible -->
`.cancel()` of a tied promise waits for the coroutine to stop, so the caller's variable holds the write.

```maxon
typealias Tally = int(0 to u64.max)

function bump(mutates n Tally, k Tally) returns Tally
	sleep(1)
	n = try n + 1 otherwise panic("out of range")
	return k
end 'bump'

function main() returns ExitCode
	var n = 5 as Tally
	let promise = async bump(n, k: 1)
	Scheduler.yield()
	promise.cancel()
	print("{n}\n")
	return 0
end 'main'
```
```stdout
6
```
```exitcode
0
```

<!-- test: cancelling-a-coroutine-that-never-started-leaves-the-variable-alone -->
A coroutine cancelled before it starts never runs, so the variable keeps its value.

```maxon
typealias Tally = int(0 to u64.max)

function bump(mutates n Tally, k Tally) returns Tally
	sleep(1)
	n = try n + 1 otherwise panic("out of range")
	return k
end 'bump'

function main() returns ExitCode
	var n = 5 as Tally
	let promise = async bump(n, k: 1)
	promise.cancel()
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

<!-- test: a-field-of-a-local-handed-by-reference-is-written-by-the-coroutine -->
The by-reference argument is the field cell `holder.f`.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'
end 'Holder'

function shout(mutates text String) returns Tally
	sleep(1)
	text = "replaced"
	return 1
end 'shout'

function main() returns ExitCode
	var holder = Holder.create()
	let promise = async shout(holder.f)
	let k = await promise
	print("{holder.f} {k}\n")
	return 0
end 'main'
```
```stdout
replaced 1
```
```exitcode
0
```

<!-- test: each-lap-lends-the-variable-until-its-own-await -->
The variable is lent for one lap and free again after its await, so three laps count to eight.

```maxon
typealias Tally = int(0 to u64.max)

function bump(mutates n Tally, k Tally) returns Tally
	sleep(1)
	n = try n + 1 otherwise panic("out of range")
	return k
end 'bump'

function main() returns ExitCode
	var n = 5 as Tally
	var lap = 0 as Tally
	while lap < 3 'laps'
		let promise = async bump(n, k: 1)
		let k = await promise
		lap = try lap + k otherwise panic("out of range")
	end 'laps'
	print("{n}\n")
	return 0
end 'main'
```
```stdout
8
```
```exitcode
0
```

<!-- test: a-read-between-the-async-and-the-await-is-refused -->
The variable is lent to the coroutine until `promise` is awaited, so reading it before is refused.

```maxon
typealias Tally = int(0 to u64.max)

function bump(mutates n Tally, k Tally) returns Tally
	sleep(1)
	n = try n + 1 otherwise panic("out of range")
	return k
end 'bump'

function main() returns ExitCode
	var n = 5 as Tally
	let promise = async bump(n, k: 1)
	print("{n}\n")
	let k = await promise
	print("{k}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-async-lend/a-read-between-the-async-and-the-await-is-refused.maxon:13:10: use of moved value 'n': it is lent to the coroutine of the `async` call at 12:16 until that promise is awaited or cancelled, so await or cancel it before this use
```

<!-- test: a-write-between-the-async-and-the-await-is-refused -->
Assigning the lent variable before the await is refused.

```maxon
typealias Tally = int(0 to u64.max)

function bump(mutates n Tally, k Tally) returns Tally
	sleep(1)
	n = try n + 1 otherwise panic("out of range")
	return k
end 'bump'

function main() returns ExitCode
	var n = 5 as Tally
	let promise = async bump(n, k: 1)
	n = 7
	let k = await promise
	print("{k}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-async-lend/a-write-between-the-async-and-the-await-is-refused.maxon:13:2: use of moved value 'n': it is lent to the coroutine of the `async` call at 12:16 until that promise is awaited or cancelled, so await or cancel it before this use
```

<!-- test: passing-the-lent-variable-before-the-await-is-refused -->
Handing the lent variable to another call before the await is refused.

```maxon
typealias Tally = int(0 to u64.max)

function bump(mutates n Tally, k Tally) returns Tally
	sleep(1)
	n = try n + 1 otherwise panic("out of range")
	return k
end 'bump'

function twice(n Tally) returns Tally
	return try n * 2 otherwise panic("out of range")
end 'twice'

function main() returns ExitCode
	var n = 5 as Tally
	let promise = async bump(n, k: 1)
	let doubled = twice(n)
	let k = await promise
	print("{k} {doubled}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-async-lend/passing-the-lent-variable-before-the-await-is-refused.maxon:17:22: use of moved value 'n': it is lent to the coroutine of the `async` call at 16:16 until that promise is awaited or cancelled, so await or cancel it before this use
```

<!-- test: a-sibling-field-of-the-lent-local-is-refused-before-the-await -->
The lend is per variable: reading `holder.g` while `holder.f` is lent is refused.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String
	export var g as String

	static function create() returns Self
		return Self{f: "original", g: "other"}
	end 'create'
end 'Holder'

function shout(mutates text String) returns Tally
	sleep(1)
	text = "replaced"
	return 1
end 'shout'

function main() returns ExitCode
	var holder = Holder.create()
	let promise = async shout(holder.f)
	print("{holder.g}\n")
	let k = await promise
	print("{k}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-async-lend/a-sibling-field-of-the-lent-local-is-refused-before-the-await.maxon:22:10: use of moved value 'holder': it is lent to the coroutine of the `async` call at 21:16 until that promise is awaited or cancelled, so await or cancel it before this use
```

<!-- test: a-read-after-the-cancel-is-accepted -->
The lend ends at the cancel.

```maxon
typealias Tally = int(0 to u64.max)

function bump(mutates n Tally, k Tally) returns Tally
	sleep(1)
	n = try n + 1 otherwise panic("out of range")
	return k
end 'bump'

function main() returns ExitCode
	var n = 5 as Tally
	let promise = async bump(n, k: 1)
	Scheduler.yield()
	promise.cancel()
	n = try n + 10 otherwise panic("out of range")
	print("{n}\n")
	return 0
end 'main'
```
```stdout
16
```
```exitcode
0
```

<!-- test: a-read-in-the-statement-that-starts-the-coroutine-is-a-value-taken-before-it-runs -->
A read of the lent variable in the statement that starts the coroutine is a value of its own, taken before the coroutine begins: `k` is 5 plus 1, and the coroutine's write, which the await shows, does not reach it.

```maxon
typealias Tally = int(0 to u64.max)

function bump(mutates n Tally, k Tally) returns Tally
	sleep(1)
	n = try n + 10 otherwise panic("out of range")
	return k
end 'bump'

function main() returns ExitCode
	var n = 5 as Tally
	let promise = async bump(n, k: n + 1)
	let k = await promise
	print("{n} {k}\n")
	return 0
end 'main'
```
```stdout
15 6
```
```exitcode
0
```

<!-- test: a-literal-at-a-by-reference-position-of-an-async-call-is-refused -->
A by-reference position takes a variable, not a literal.

```maxon
typealias Tally = int(0 to u64.max)

function bump(mutates n Tally, k Tally) returns Tally
	sleep(1)
	n = try n + 1 otherwise panic("out of range")
	return k
end 'bump'

function main() returns ExitCode
	let promise = async bump(5, k: 1)
	let k = await promise
	print("{k}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/regions-async-lend/a-literal-at-a-by-reference-position-of-an-async-call-is-refused.maxon:11:22: cannot pass a literal to a function that writes parameter 'n'; pass a `var`
```

<!-- test: a-loop-that-reassigns-the-lent-holder-is-refused -->
The lend belongs to the variable, not to the value it holds at the moment: a loop that assigns `holder` would free the record whose field cell the coroutine still holds, so the assignment is refused.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String

	static function create() returns Self
		return Self{f: "original"}
	end 'create'
end 'Holder'

function shout(mutates text String) returns Tally
	sleep(1)
	text = "replaced"
	return 1
end 'shout'

function main() returns ExitCode
	var holder = Holder.create()
	let promise = async shout(holder.f)
	var lap = 0 as Tally
	while lap < 2 'laps'
		holder = Holder.create()
		lap = lap + 1
	end 'laps'
	let k = await promise
	print("{holder.f} {k}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-async-lend/a-loop-that-reassigns-the-lent-holder-is-refused.maxon:23:3: use of moved value 'holder': it is lent to the coroutine of the `async` call at 20:16 until that promise is awaited or cancelled, so await or cancel it before this use
```

<!-- test: a-read-in-a-loop-that-reassigns-the-lent-holder-is-refused -->
Inside a loop that assigns the lent variable, a read before the assignment is refused, and so is the assignment.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String

	static function create() returns Self
		return Self{f: "original"}
	end 'create'
end 'Holder'

function shout(mutates text String) returns Tally
	sleep(1)
	text = "replaced"
	return 1
end 'shout'

function main() returns ExitCode
	var holder = Holder.create()
	let promise = async shout(holder.f)
	var lap = 0 as Tally
	while lap < 2 'laps'
		print("{holder.f}\n")
		holder = Holder.create()
		lap = lap + 1
	end 'laps'
	let k = await promise
	print("{k}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-async-lend/a-read-in-a-loop-that-reassigns-the-lent-holder-is-refused.maxon:23:11: use of moved value 'holder': it is lent to the coroutine of the `async` call at 20:16 until that promise is awaited or cancelled, so await or cancel it before this use
error E3102: specs/regions-async-lend/a-read-in-a-loop-that-reassigns-the-lent-holder-is-refused.maxon:24:3: use of moved value 'holder': it is lent to the coroutine of the `async` call at 20:16 until that promise is awaited or cancelled, so await or cancel it before this use
```

<!-- test: a-holder-reassigned-after-its-await-in-a-loop-is-accepted -->
Each lap awaits its own promise, which ends the lend, so the holder may be replaced afterwards.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String

	static function create() returns Self
		return Self{f: "original"}
	end 'create'
end 'Holder'

function shout(mutates text String) returns Tally
	sleep(1)
	text = "replaced"
	return 1
end 'shout'

function main() returns ExitCode
	var holder = Holder.create()
	var lap = 0 as Tally
	while lap < 2 'laps'
		let promise = async shout(holder.f)
		let k = await promise
		print("{holder.f}\n")
		holder = Holder.create()
		lap = try lap + k otherwise panic("out of range")
	end 'laps'
	print("{holder.f}\n")
	return 0
end 'main'
```
```stdout
replaced
replaced
original
```
```exitcode
0
```

<!-- test: a-shadow-of-the-lent-holder-in-an-inner-scope-is-accepted -->
An inner `holder` is another variable: only the outer one is lent.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String

	static function create() returns Self
		return Self{f: "original"}
	end 'create'
end 'Holder'

function shout(mutates text String) returns Tally
	sleep(1)
	text = "replaced"
	return 1
end 'shout'

function main() returns ExitCode
	var holder = Holder.create()
	let promise = async shout(holder.f)
	var lap = 0 as Tally
	while lap < 1 'laps'
		let holder = Holder.create()
		print("{holder.f}\n")
		lap = lap + 1
	end 'laps'
	let k = await promise
	print("{holder.f} {k}\n")
	return 0
end 'main'
```
```stdout
original
replaced 1
```
```exitcode
0
```

<!-- test: the-lent-holder-is-refused-again-when-its-shadow-ends -->
The outer `holder` comes back at the end of the inner scope, still lent.

```maxon
typealias Tally = int(0 to u64.max)

type Holder
	export var f as String

	static function create() returns Self
		return Self{f: "original"}
	end 'create'
end 'Holder'

function shout(mutates text String) returns Tally
	sleep(1)
	text = "replaced"
	return 1
end 'shout'

function main() returns ExitCode
	var holder = Holder.create()
	let promise = async shout(holder.f)
	var lap = 0 as Tally
	while lap < 1 'laps'
		let holder = Holder.create()
		print("{holder.f}\n")
		lap = lap + 1
	end 'laps'
	print("{holder.f}\n")
	let k = await promise
	print("{k}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-async-lend/the-lent-holder-is-refused-again-when-its-shadow-ends.maxon:27:10: use of moved value 'holder': it is lent to the coroutine of the `async` call at 20:16 until that promise is awaited or cancelled, so await or cancel it before this use
```

<!-- test: a-lent-variable-reassigned-in-a-try-body-is-refused -->
A `try` body is no exception to the lend: the assignment is refused before the await.

```maxon
typealias Tally = int(0 to u64.max)

enum Failure implements Error
	broke
end 'Failure'

function check(k Tally) throws Failure
	if k > 100 'tooBig'
		throw Failure.broke
	end 'tooBig'
end 'check'

function bump(mutates n Tally, k Tally) returns Tally
	sleep(1)
	n = try n + 1 otherwise panic("out of range")
	return k
end 'bump'

function main() returns ExitCode
	var n = 5 as Tally
	let promise = async bump(n, k: 1)
	try 'work'
		check(1)
		n = 7
	end 'work' otherwise (e) 'handler'
		match e 'which'
			broke then print("broke\n")
		end 'which'
	end 'handler'
	let k = await promise
	print("{k}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-async-lend/a-lent-variable-reassigned-in-a-try-body-is-refused.maxon:25:3: use of moved value 'n': it is lent to the coroutine of the `async` call at 22:16 until that promise is awaited or cancelled, so await or cancel it before this use
```

<!-- test: a-unique-local-handed-to-async-is-usable-after-the-await -->
`token` is lent to the coroutine of `inspect` until `promise` is awaited, and it is the caller's again afterwards: the read after the await sees the same `Token` that the coroutine read.

```maxon
typealias Tally = int(0 to u64.max)

type Token is noncopyable
	var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'

	function peek() returns Tally
		return self.n
	end 'peek'
end 'Token'

function inspect(token Token) returns Tally
	sleep(1)
	return try token.peek() + 1 otherwise panic("out of range")
end 'inspect'

function main() returns ExitCode
	let token = Token.create(5)
	let promise = async inspect(token)
	let answer = await promise
	print("{answer} {token.peek()}\n")
	return 0
end 'main'
```
```stdout
6 5
```
```exitcode
0
```

<!-- test: a-noncopyable-parameter-read-between-the-async-and-the-await-is-accepted -->
A parameter of a noncopyable type handed to `async` is lent to the coroutine to be read, as a local is: `over` may read `token` between the `async` and the await, and the coroutine and `over` both see 5, so the sum is 6 plus 5.

```maxon
typealias Tally = int(0 to u64.max)

type Token is noncopyable
	var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'

	function peek() returns Tally
		return self.n
	end 'peek'
end 'Token'

function inspect(token Token) returns Tally
	sleep(1)
	return try token.peek() + 1 otherwise panic("out of range")
end 'inspect'

function over(token Token) returns Tally
	let promise = async inspect(token)
	let before = token.peek()
	let answer = await promise
	return try answer + before otherwise panic("out of range")
end 'over'

function main() returns ExitCode
	let token = Token.create(5)
	print("{over(token)}\n")
	return 0
end 'main'
```
```stdout
11
```
```exitcode
0
```

<!-- test: closing-a-noncopyable-local-before-the-await-is-refused -->
`close()` changes `token`, which the coroutine reads until its promise is awaited, so it is refused: nothing can change a value under the coroutine that reads it.

```maxon
typealias Tally = int(0 to u64.max)

type Token is noncopyable
	var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'

	function peek() returns Tally
		return self.n
	end 'peek'

	function close(mutates self)
		self.n = 0
	end 'close'
end 'Token'

function inspect(token Token) returns Tally
	sleep(1)
	return try token.peek() + 1 otherwise panic("out of range")
end 'inspect'

function main() returns ExitCode
	var token = Token.create(5)
	let promise = async inspect(token)
	token.close()
	let answer = await promise
	print("{answer}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3943: specs/regions-async-lend/closing-a-noncopyable-local-before-the-await-is-refused.maxon:28:2: 'token' is lent to the coroutine of the `async` call at 27:16, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the await
```

<!-- test: error.a-change-of-what-a-lent-promise-reads-names-a-copy-a-variable-holds -->
What the await of `pick` gives lies in what `pick` was given, so a copy that the statement makes would end too soon (E3927): the fix names one that a variable holds.

```maxon
typealias Num = int(0 to 1000)

typealias Nums = Array with Num

function pick(x Nums) returns borrowed Nums
	sleep(1)
	return x
end 'pick'

function main() returns ExitCode
	var n = Nums from [1, 2]
	let copy = n.clone()
	let p = async pick(n)
	n.push(3)
	print("{(await p).count()} {copy.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3943: <fragment>:15:2: 'n' is lent to the coroutine of the `async` call at 14:10, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the last use of what that await gives, or bind a copy to a variable and pass the coroutine that variable
```

<!-- test: error.a-place-a-function-value-reads-is-changed-by-no-coroutine-and-the-fix-names-a-copy-a-variable-holds -->
`read` could run while a coroutine that outlives its statement changes what it reads. A `mutates` parameter takes no copy that is made in the call (E2013), and what `renamed` lends from one would end with the statement (E3927), so the fix names a copy that a variable holds. The coroutine that its statement awaits ends before `read` can run.

```maxon
type Jar
	export var name as String

	static function make(n Count) returns Self
		return Self{name: "jar {n}"}
	end 'make'
end 'Jar'

type Tree
	var j as Jar

	static function make() returns Self
		return Self{j: Jar.make(1)}
	end 'make'

	function jar() returns borrowed Jar
		return self.j
	end 'jar'
end 'Tree'

function renamed(mutates j Jar) returns borrowed Jar
	sleep(1)
	j.name = "renamed {1}"
	return j
end 'renamed'

function rename(mutates j Jar) returns Count
	sleep(1)
	j.name = "again {1}"
	return 5
end 'rename'

function use(mutates t Tree)
	let read = function() gives "{t.jar().name}"
	let p = async renamed(t.jar())
	let n = await async rename(t.jar())
	print("{(await p).name} {n} {read()}\n")
end 'use'

function main() returns ExitCode
	var t = Tree.make()
	use(t)
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:36:26: 't' is borrowed by 'read', a function value that lives while the coroutine of this `async` call has it, and could reach it then; bind a copy to a variable and pass the coroutine that variable, or end the function value's scope first
```

<!-- test: a-unique-parameter-is-usable-and-closable-after-the-await -->
Once `promise` is awaited the lend has ended: `over` reads `token` and closes it, and `after` is the value the coroutine saw, so the sum is 11.

```maxon
typealias Tally = int(0 to u64.max)

type Token is noncopyable
	var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'

	function peek() returns Tally
		return self.n
	end 'peek'

	function close(mutates self)
		self.n = 0
	end 'close'
end 'Token'

function inspect(token Token) returns Tally
	sleep(1)
	return try token.peek() + 1 otherwise panic("out of range")
end 'inspect'

function over(mutates token Token) returns Tally
	let promise = async inspect(token)
	let answer = await promise
	let after = token.peek()
	token.close()
	return try answer + after otherwise panic("out of range")
end 'over'

function main() returns ExitCode
	var token = Token.create(5)
	print("{over(token)}\n")
	return 0
end 'main'
```
```stdout
11
```
```exitcode
0
```

<!-- test: a-unique-isolated-value-moves-into-an-async-isolated-parameter-and-is-released-once -->
An `isolated` parameter of an `async` callee takes the unique region by move, so the coroutine holds the one reference and the run ends with nothing left allocated.

```maxon
typealias Tally = int(0 to u64.max)

type Token is noncopyable
	var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'

	function peek() returns Tally
		return self.n
	end 'peek'
end 'Token'

function inspect(consumes token Token) returns Tally
	sleep(1)
	return try token.peek() + 1 otherwise panic("out of range")
end 'inspect'

function main() returns ExitCode
	let token = Token.create(5) as Token
	let promise = async inspect(token)
	let answer = await promise
	print("{answer}\n")
	return 0
end 'main'
```
```stdout
6
```
```exitcode
0
```

<!-- test: a-unique-isolated-value-moved-into-an-async-call-pushed-into-an-array-is-released-once -->
The promise of the same call is pushed into an array and awaited in a loop.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyPromise = Promise with Tally

typealias TallyPromises = Array with TallyPromise

type Token is noncopyable
	var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'

	function peek() returns Tally
		return self.n
	end 'peek'
end 'Token'

function inspect(consumes token Token) returns Tally
	sleep(1)
	return try token.peek() + 1 otherwise panic("out of range")
end 'inspect'

function main() returns ExitCode
	var inFlight = TallyPromises.create(0)
	let token = Token.create(5) as Token
	inFlight.push(async inspect(token))
	for promise in inFlight.drain() 'eachPromise'
		let answer = await promise
		print("{answer}\n")
	end 'eachPromise'
	return 0
end 'main'
```
```stdout
6
```
```exitcode
0
```
