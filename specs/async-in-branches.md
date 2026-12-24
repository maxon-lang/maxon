---
feature: async-in-branches
status: experimental
keywords: [async, await, cancel, conditional, match, coroutine, lend]
category: concurrency
---

# `await` and `.cancel()` over a conditional or a match

## Documentation

An `await` of a conditional or of a `match` is the conditional or the `match` of the awaits: `await (X if c else Y)` means
`(await X) if c else (await Y)`, and so for the value of each `gives` arm, through any nesting and parentheses. Each branch's
call is awaited where it starts, so it may be given what a call without `async` is given. A `try` around the `await` covers
the conditional. `(X if c else Y).cancel()`, where every value is written `async ...`, is the conditional of the cancels.

A conditional of two starts that is kept, `let p = async f(a) if c else async g(b)`, is no single start: neither call may
lend.

## Tests

<!-- test: a-destructed-argument-made-in-each-branch -->
Each branch gives its call a value that has a destructor, which the call takes and ends. The doubled and tripled parentheses change nothing.
```maxon
type Conn
	var name as String

	static function open(name String) returns Self
		return Self{name: name.clone()}
	end 'open'

	function close(destructs self)
		print("close {self.name}\n")
	end 'close'
end 'Conn'

function one(consumes conn Conn) returns Count
	conn.close()
	return 1
end 'one'

function two(consumes conn Conn) returns Count
	conn.close()
	return 2
end 'two'

function plain(c bool) returns Count
	return one(Conn.open("a")) if c else two(Conn.open("b"))
end 'plain'

function started(c bool) returns Count
	return await (async one(Conn.open("a")) if c else async two(Conn.open("b")))
end 'started'

function grouped(c bool) returns Count
	return await (((async one(Conn.open("a"))) if c else (async two(Conn.open("b")))))
end 'grouped'

function main() returns ExitCode
	for c in [true, false] 'each'
		print("plain {plain(c)}\n")
		print("async {started(c)}\n")
		print("grouped {grouped(c)}\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
close a
plain 1
close a
async 1
close a
grouped 1
close b
plain 2
close b
async 2
close b
grouped 2
```

<!-- test: a-match-of-starts -->
Each arm that gives a value awaits its own call, with or without parentheses around the `match`, and an arm that panics stays as it is.
```maxon
type Conn
	var name as String

	static function open(name String) returns Self
		return Self{name: name.clone()}
	end 'open'

	function close(destructs self)
		print("close {self.name}\n")
	end 'close'
end 'Conn'

function one(consumes conn Conn) returns Count
	conn.close()
	return 1
end 'one'

function two(consumes conn Conn) returns Count
	conn.close()
	return 2
end 'two'

enum Kind
	first
	second
	third
	fourth
end 'Kind'

function plain(k Kind) returns Count
	return match k 'k'
		first gives one(Conn.open("a"))
		second or
		third gives two(Conn.open("b"))
		fourth gives panic("no such kind")
	end 'k'
end 'plain'

function started(k Kind) returns Count
	return await (match k 'k'
		first gives async one(Conn.open("a"))
		second or
		third gives async two(Conn.open("b"))
		fourth gives panic("no such kind")
	end 'k')
end 'started'

function bare(k Kind) returns Count
	return await match k 'k'
		first gives async one(Conn.open("a"))
		default panic("not the first")
	end 'k'
end 'bare'

function main() returns ExitCode
	print("plain {plain(Kind.first)} {plain(Kind.second)} {plain(Kind.third)}\n")
	print("async {started(Kind.first)} {started(Kind.second)} {started(Kind.third)}\n")
	print("bare {bare(Kind.first)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
close a
close b
close b
plain 1 2 2
close a
close b
close b
async 1 2 2
close a
bare 1
```

<!-- test: conditionals-and-matches-nested-in-each-other -->
The `await` reaches every value through any nesting, and an arm whose every value panics gives nothing to await.
```maxon
type Conn
	var name as String

	static function open(name String) returns Self
		return Self{name: name.clone()}
	end 'open'

	function close(destructs self)
		print("close {self.name}\n")
	end 'close'
end 'Conn'

function one(consumes conn Conn) returns Count
	conn.close()
	return 1
end 'one'

function two(consumes conn Conn) returns Count
	conn.close()
	return 2
end 'two'

function plain(c bool, d bool, n Count) returns Count
	return (one(Conn.open("aa")) if d else match n 'k'
		0 gives two(Conn.open("ab"))
		default panic("ab")
	end 'k') if c else (match n 'k'
		0 gives (one(Conn.open("ba")) if d else two(Conn.open("bb")))
		default gives (panic("none") if d else panic("none"))
	end 'k')
end 'plain'

function started(c bool, d bool, n Count) returns Count
	return await ((async one(Conn.open("aa")) if d else match n 'k'
		0 gives async two(Conn.open("ab"))
		default panic("ab")
	end 'k') if c else (match n 'k'
		0 gives (async one(Conn.open("ba")) if d else async two(Conn.open("bb")))
		default gives (panic("none") if d else panic("none"))
	end 'k'))
end 'started'

function main() returns ExitCode
	for c in [true, false] 'conditions'
		for d in [true, false] 'inner'
			print("plain {plain(c, d: d, n: 0)}\n")
			print("async {started(c, d: d, n: 0)}\n")
		end 'inner'
	end 'conditions'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
close aa
plain 1
close aa
async 1
close ab
plain 2
close ab
async 2
close ba
plain 1
close ba
async 1
close bb
plain 2
close bb
async 2
```

<!-- test: a-method-and-a-closure-body -->
The calls are methods, whose receiver each branch lends, and the body of a closure is an `await` of a conditional.
```maxon
type Counter
	export var n as Count

	static function make(n Count) returns Self
		return Self{n: n}
	end 'make'

	export function show(add String) returns String
		return "{self.n}{add}"
	end 'show'
end 'Counter'

typealias Pick = function(bool, Counter, Counter) returns String

function apply(f Pick, c bool, a Counter, b Counter) returns String
	return f(c, a, b)
end 'apply'

function main() returns ExitCode
	let left = Counter.make(1)
	let right = Counter.make(2)
	let tail = "-{left.n}"
	let plainly = function(c bool, a Counter, b Counter) returns String gives a.show("t") if c else b.show("b")
	let started = function(c bool, a Counter, b Counter) returns String gives await (async a.show("t") if c else async b.show("b"))
	for c in [true, false] 'each'
		print("plain {left.show("a") if c else right.show(tail)}\n")
		print("async {await (async left.show("a") if c else async right.show(tail))}\n")
		print("plain {apply(plainly, c: c, a: left, b: right)}\n")
		print("async {apply(started, c: c, a: left, b: right)}\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
plain 1a
async 1a
plain 1t
async 1t
plain 2-1
async 2-1
plain 2b
async 2b
```

<!-- test: a-call-of-another-module -->
The calls, and the values that they take, are of another module.
```maxon
// --- file: conns/conns.maxon
export type Conn
	var name as String

	export static function open(name String) returns Self
		return Self{name: name.clone()}
	end 'open'

	export function close(destructs self)
		print("close {self.name}\n")
	end 'close'
end 'Conn'

export function one(consumes conn Conn) returns Count
	conn.close()
	return 1
end 'one'

export function two(consumes conn Conn) returns Count
	conn.close()
	return 2
end 'two'

// --- file: main.maxon
function plain(c bool) returns Count
	return conns.one(conns.Conn.open("a")) if c else conns.two(conns.Conn.open("b"))
end 'plain'

function started(c bool) returns Count
	return await (async conns.one(conns.Conn.open("a")) if c else async conns.two(conns.Conn.open("b")))
end 'started'

function main() returns ExitCode
	for c in [true, false] 'each'
		print("plain {plain(c)}\n")
		print("async {started(c)}\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
close a
plain 1
close a
async 1
close b
plain 2
close b
async 2
```

<!-- test: branches-that-lend-a-string-a-view-and-the-receiver -->
A branch lends what its call without `async` borrows: a `let` String, a view and the receiver. The caller has each back after the statement.
```maxon
typealias Names = Array with String

function size(s String) returns Count
	return s.byteLength()
end 'size'

typealias View = ArrayView with String

function count(v View) returns Count
	return v.count()
end 'count'

type Holder
	export var left as String
	export var right as String

	static function make() returns Self
		return Self{left: "left {1}", right: "the right {2}"}
	end 'make'

	function leftSize() returns Count
		return self.left.byteLength()
	end 'leftSize'

	function rightSize() returns Count
		return self.right.byteLength()
	end 'rightSize'

	export function plain(c bool) returns Count
		return self.leftSize() if c else self.rightSize()
	end 'plain'

	export function started(c bool) returns Count
		return await (async self.leftSize() if c else async self.rightSize())
	end 'started'
end 'Holder'

function main() returns ExitCode
	let short = "s {1}"
	let long = "a longer string {2}"
	let names = ["a", "b", "c"] as Names
	let holder = Holder.make()
	for c in [true, false] 'each'
		print("plain {size(short) if c else size(long)}\n")
		print("async {await (async size(short) if c else async size(long))}\n")
		let two = try names.slice(0, endIndex: 2) otherwise panic("two")
		let three = try names.slice(0, endIndex: 3) otherwise panic("three")
		print("plain {count(two) if c else count(three)}\n")
		print("async {await (async count(two) if c else async count(three))}\n")
		print("plain {holder.plain(c)}\n")
		print("async {holder.started(c)}\n")
	end 'each'
	print("{short} {long} {names.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
plain 3
async 3
plain 2
async 2
plain 6
async 6
plain 17
async 17
plain 3
async 3
plain 11
async 11
s 1 a longer string 2 3
```

<!-- test: branches-that-change-a-record-and-a-byte -->
A `mutates` place is lent to the branch that runs and to no other, and the caller reads what the call left there.
```maxon
type Tally
	export var n as Count

	static function make() returns Self
		return Self{n: 0}
	end 'make'
end 'Tally'

typealias Bytes = Array with Byte

function bump(mutates t Tally, by Count) returns Count
	t.n = try t.n + by otherwise panic("out of range")
	return t.n
end 'bump'

function raise(mutates b Bytes, at Count) returns Count
	let was = try b.get(at) otherwise panic("no byte")
	try b.set(at, value: try was + 1 as Byte otherwise panic("out of range")) otherwise panic("no byte")
	return was as Count
end 'raise'

function main() returns ExitCode
	var plainLeft = Tally.make()
	var plainRight = Tally.make()
	var left = Tally.make()
	var right = Tally.make()
	var plainBytes = [10, 20] as Bytes
	var bytes = [10, 20] as Bytes
	for c in [true, false, true] 'each'
		print("plain {bump(plainLeft, by: 1) if c else bump(plainRight, by: 10)} {raise(plainBytes, at: 0) if c else raise(plainBytes, at: 1)}\n")
		let n = await (async bump(left, by: 1) if c else async bump(right, by: 10))
		let was = await (async raise(bytes, at: 0) if c else async raise(bytes, at: 1))
		print("async {n} {was}\n")
		left.n = try left.n + 100 otherwise panic("out of range")
		plainLeft.n = try plainLeft.n + 100 otherwise panic("out of range")
	end 'each'
	print("plain {plainLeft.n} {plainRight.n} {try plainBytes.get(0) otherwise 0} {try plainBytes.get(1) otherwise 0}\n")
	print("async {left.n} {right.n} {try bytes.get(0) otherwise 0} {try bytes.get(1) otherwise 0}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
plain 1 10
async 1 10
plain 10 20
async 10 20
plain 202 11
async 202 11
plain 302 10 12 21
async 302 10 12 21
```

<!-- test: try-await-where-both-branches-throw-and-where-one-does -->
A `try` around the `await` covers the conditional: both calls may fail, or one.
```maxon
enum Oops implements Error
	bad
end 'Oops'

function sure() returns Count
	return 3
end 'sure'

function risky(n Count) returns Count throws Oops
	if n > 3 then throw Oops.bad
	return n
end 'risky'

function main() returns ExitCode
	for c in [true, false] 'each'
		print("plain {try (risky(1) if c else risky(9)) otherwise 77}\n")
		print("async {try await (async risky(1) if c else async risky(9)) otherwise 77}\n")
		print("plain {try (sure() if c else risky(9)) otherwise 78}\n")
		print("async {try await (async sure() if c else async risky(9)) otherwise 78}\n")
		let n = try (await (async risky(2) if c else async risky(8))) otherwise (e) 'failed'
			match e 'e'
				bad then print("caught {c}\n")
			end 'e'
			continue 'each'
		end 'failed'
		print("block {n}\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
plain 1
async 1
plain 3
async 3
block 2
plain 77
async 77
plain 78
async 78
caught false
```

<!-- test: the-branches-join-at-an-interface-and-are-typed-by-their-place -->
What the branches give joins as the values of a conditional do: two types at an interface, and an argument or a result typed by the place it goes to.
```maxon
typealias Names = Array with String

interface Pet
	function name() returns String
end 'Pet'

type Cat implements Pet
	export var n as Count

	static function make() returns Self
		return Self{n: 1}
	end 'make'

	export function name() returns String
		return "cat {self.n}"
	end 'name'
end 'Cat'

type Dog implements Pet
	export var n as Count

	static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function name() returns String
		return "dog {self.n}"
	end 'name'
end 'Dog'

function show(p Pet) returns String
	return p.name()
end 'show'

function count(names Names) returns Count
	return names.count()
end 'count'

function empty(c bool) returns Names
	return await (async Array.create(0) if c else async Array.create(0))
end 'empty'

function main() returns ExitCode
	for c in [true, false] 'each'
		print("plain {show(Cat.make() if c else Dog.make())}\n")
		print("async {show(await (async Cat.make() if c else async Dog.make()))}\n")
		print("plain {count(Array.create(0)) if c else count(Array.create(0))}\n")
		print("async {await (async count(Array.create(0)) if c else async count(Array.create(0)))}\n")
		print("result {empty(c).count()}\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
plain cat 1
async cat 1
plain 0
async 0
result 0
plain dog 2
async dog 2
plain 0
async 0
result 0
```

<!-- test: no-value-as-a-statement -->
A conditional or a match of calls that give nothing stands alone as a statement where the `await` is written over it.
```maxon
function hop(s String)
	print("hop {s}\n")
end 'hop'

function main() returns ExitCode
	for c in [true, false] 'each'
		_ = hop("plain a") if c else hop("plain b")
		await (async hop("async a") if c else async hop("async b"))
		_ = match c 'plain'
			true gives hop("plain c")
			false gives hop("plain d")
		end 'plain'
		await (match c 'started'
			true gives async hop("async c")
			false gives async hop("async d")
		end 'started')
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hop plain a
hop async a
hop plain c
hop async c
hop plain b
hop async b
hop plain d
hop async d
```

<!-- test: a-conditional-try-of-the-awaits -->
`if try await (...)` binds the result of the branch that ran, and tests bare a conditional of calls that return nothing.
```maxon
enum Oops implements Error
	bad
end 'Oops'

function risky(n Count) returns Count throws Oops
	if n > 3 then throw Oops.bad
	return n
end 'risky'

function quiet(n Count) throws Oops
	if n > 3 then throw Oops.bad
	print("quiet {n}\n")
end 'quiet'

function main() returns ExitCode
	for c in [true, false] 'each'
		let direct = try (risky(1) if c else risky(9)) otherwise 0
		print("plain {direct}\n")
		if let n = try await (async risky(1) if c else async risky(9)) 'started'
			print("async {n}\n")
		end 'started' else (e) 'startedFailed'
			match e 'e'
				bad then print("async failed\n")
			end 'e'
		end 'startedFailed'
		if try await (async quiet(2) if c else async quiet(7)) 'bare'
			print("bare ok\n")
		end 'bare' else 'bareFailed'
			print("bare failed\n")
		end 'bareFailed'
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
plain 1
async 1
quiet 2
bare ok
plain 0
async failed
bare failed
```

<!-- test: one-arm-a-call-that-gives-a-promise-and-one-a-send -->
A branch may be anything an `await` takes: a call that gives a promise, a send, an `async` call.
```maxon
service Counter has stopPolicy Drain
	var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function total(mutates self, add Count) returns Count
		if n < 100 and add < 100 then n = add
		return n
	end 'total'
end 'Counter'

function one(s String) returns Count
	return s.byteLength()
end 'one'

function make(n Count) returns Promise with Count
	return async one("made {n}")
end 'make'

function main() returns ExitCode
	let owner = spawn Counter.create()
	let h = owner.handle
	for c in [true, false] 'each'
		print("plain {one("made 5") if c else one("literal 1")}\n")
		print("async {await (make(5) if c else async one("literal {1}"))}\n")
		let sent = try await (h.total(1) if c else h.total(2)) otherwise 77
		let direct = try (await h.total(1) if c else await h.total(2)) otherwise 77
		print("sent {sent} {direct}\n")
		let mixed = try await (h.total(3) if c else async one("four")) otherwise 77
		print("mixed {mixed}\n")
	end 'each'
	owner.stop()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
plain 6
async 6
sent 1 1
mixed 3
plain 9
async 9
sent 2 2
mixed 4
```

<!-- test: a-borrowed-result-returned-by-a-function-that-returns-borrowed -->
A function that returns `borrowed` returns what the branch that runs lends.
```maxon
type Crate
	export var name as String

	static function make(name String) returns Self
		return Self{name: name.clone()}
	end 'make'

	function label() returns borrowed String
		return self.name
	end 'label'
end 'Crate'

function plain(a Crate, b Crate, c bool) returns borrowed String
	return a.label() if c else b.label()
end 'plain'

function started(a Crate, b Crate, c bool) returns borrowed String
	return await (async a.label() if c else async b.label())
end 'started'

function main() returns ExitCode
	let a = Crate.make("first {1}")
	let b = Crate.make("second {2}")
	for c in [true, false] 'each'
		print("plain {plain(a, b: b, c: c)}\n")
		print("async {started(a, b: b, c: c)}\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
plain first 1
async first 1
plain second 2
async second 2
```

<!-- test: a-cancel-goes-into-the-branches -->
`.cancel()` of a conditional or a match of `async` calls cancels the one that started, before it runs, and drops what it was given.
```maxon
type Note
	export var text as String

	static function make(text String) returns Self
		return Self{text: text.clone()}
	end 'make'
end 'Note'

function show(s String, note Note) returns Count
	print("ran {s} {note.text}\n")
	return s.byteLength()
end 'show'

enum Kind
	first
	second
end 'Kind'

function main() returns ExitCode
	let a = "left {1}"
	for c in [true, false] 'each'
		(async show(a, note: Note.make("x {1}"))).cancel()
		(async show(a, note: Note.make("y {1}")) if c else async show("right {2}", note: Note.make("z {1}"))).cancel()
		let k = Kind.first if c else Kind.second
		(match k 'k'
			first gives async show(a, note: Note.make("m {1}"))
			second gives (async show(a, note: Note.make("n {1}")) if c else async show(a, note: Note.make("o {1}")))
		end 'k').cancel()
		(((async show(a, note: Note.make("p {1}"))) if c else (panic("never") if c else async show(a, note: Note.make("q {1}"))))).cancel()
		print("cancelled {a}\n")
		print("awaited {await (async show(a, note: Note.make("r {1}")) if c else async show("s {1}", note: Note.make("t {1}")))}\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
cancelled left 1
ran left 1 r 1
awaited 6
cancelled left 1
ran s 1 t 1
awaited 3
```

<!-- test: read-more-than-once-in-an-argument-of-a-generic-call -->
An argument of a generic call is typed again once the other argument says what it is.
```maxon
typealias Bytes = Array with Byte

function one(s String) returns Count
	return s.byteLength()
end 'one'

function pick(consumes first T, consumes other T, take bool) uses T returns T where T implements Droppable
	return first if take else other
end 'pick'

function plainIf(c bool) returns Count
	let both = pick((one("a") if c else one("bbb"), [1, 2]), other: (7, [3, 4] as Bytes), take: c)
	return both.0
end 'plainIf'

function startedIf(c bool) returns Count
	let both = pick((await (async one("a") if c else async one("bbb")), [1, 2]), other: (7, [3, 4] as Bytes), take: c)
	return both.0
end 'startedIf'

function plainMatch(c bool) returns Count
	let both = pick((match c 'k'
		true gives one("cc")
		false gives one("dddd")
	end 'k', [1, 2]), other: (7, [3, 4] as Bytes), take: c)
	return both.0
end 'plainMatch'

function startedMatch(c bool) returns Count
	let both = pick((await (match c 'k'
		true gives async one("cc")
		false gives async one("dddd")
	end 'k'), [1, 2]), other: (7, [3, 4] as Bytes), take: c)
	return both.0
end 'startedMatch'

function main() returns ExitCode
	for c in [true, false] 'each'
		print("plain {plainIf(c)} {plainMatch(c)}\n")
		print("async {startedIf(c)} {startedMatch(c)}\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
plain 1 2
async 1 2
plain 7 7
async 7 7
```

<!-- test: read-more-than-once-over-a-match-that-binds -->
The arms of an `await (match ..)` bind what their pattern names and the error that their fallback handles, and each has one
slot however often the argument that holds them is typed.
```maxon
typealias Bytes = Array with Byte

union Load
	text(s String)
	sized(n Count)
	none
end 'Load'

enum Short implements Error
	empty
end 'Short'

function one(s String) returns Count
	print("one {s}\n")
	return s.byteLength()
end 'one'

function atLeast(n Count) returns Count throws Short
	if n == 0 then throw Short.empty
	return n
end 'atLeast'

function spelled(n Count) returns Count
	return one("{n}")
end 'spelled'

function pick(consumes first T, consumes other T, take bool) uses T returns T where T implements Droppable
	return first if take else other
end 'pick'

function sum(l Load, take bool) returns Count
	let both = pick((await (match l 'l'
		text(s) gives async one(s)
		sized(n) gives async one("{n}")
		none gives async one("none")
	end 'l'), [1, 2]), other: (await (match l 'm'
		text(s) gives async one(s)
		sized(n) gives async spelled(try atLeast(n) otherwise (e) 'h'
			panic("{e.name}")
		end 'h')
		none gives async one("other")
	end 'm'), [3, 4, 5] as Bytes), take: take)
	return try both.0 * 10 + both.1.count() otherwise panic("out of range")
end 'sum'

function main() returns ExitCode
	for take in [true, false] 'each'
		print("{sum(Load.text("ab{1}"), take: take)}\n")
		print("{sum(Load.sized(1234), take: take)}\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
one ab1
one ab1
32
one 1234
one 1234
42
one ab1
one ab1
33
one 1234
one 1234
43
```

<!-- test: in-a-closure-that-a-module-level-let-holds -->
A closure that a constant holds awaits a conditional and a match.
```maxon
function one(s String) returns Count
	return s.byteLength()
end 'one'

let plainIf = function(c bool) returns Count gives one("a") if c else one("bbb")

let startedIf = function(c bool) returns Count gives await (async one("a") if c else async one("bbb"))

let plainMatch = function(c bool) returns Count gives match c 'k'
	true gives one("cc")
	false gives one("dddd")
end 'k'

let startedMatch = function(c bool) returns Count gives await (match c 'k'
	true gives async one("cc")
	false gives async one("dddd")
end 'k')

function main() returns ExitCode
	for c in [true, false] 'each'
		print("plain {plainIf(c)} {plainMatch(c)}\n")
		print("async {startedIf(c)} {startedMatch(c)}\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
plain 1 2
async 1 2
plain 3 4
async 3 4
```

<!-- test: a-branch-that-panics-ends-its-path -->
Nothing runs past a branch that panics, so what the other branches move or await is owed nothing there.
```maxon
type Conn
	var name as String

	static function open(name String) returns Self
		return Self{name: name.clone()}
	end 'open'

	function close(destructs self)
		print("close {self.name}\n")
	end 'close'
end 'Conn'

function take(consumes conn Conn) returns Count
	conn.close()
	return 1
end 'take'

function one(s String) returns Count
	return s.byteLength()
end 'one'

function pick(c bool) returns Count
	let conn = Conn.open("kept {1}")
	let n = await (async take(conn) if c else panic("no conn"))
	let q = async one("promise {3}")
	let m = await (q if c else panic("no promise"))
	let r = async one("another {4}")
	let k = match c 'k'
		true gives await r
		false gives panic("no other")
	end 'k'
	return try n + m + k otherwise panic("out of range")
end 'pick'

function main() returns ExitCode
	print("{pick(true)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
close kept 1
19
```

<!-- test: read-more-than-once-through-nesting-and-in-a-closure -->
What is typed again holds matches within matches and conditionals, and a closure whose body cancels one.
```maxon
typealias Bytes = Array with Byte

typealias Run = function(bool)

function one(s String) returns Count
	print("one {s}\n")
	return s.byteLength()
end 'one'

function pick(consumes first T, consumes other T, take bool) uses T returns T where T implements Droppable
	return first if take else other
end 'pick'

function main() returns ExitCode
	for c in [true, false] 'each'
		let d = "q{1}".byteLength() > 0
		let deep = pick((await (match c 'outer'
			true gives match d 'inner'
				true gives (async one("a") if c else async one("bb"))
				false gives async one("ccc")
			end 'inner'
			false gives (async one("dddd") if d else match c 'other'
				true gives async one("eeeee")
				false gives async one("ffffff")
			end 'other')
		end 'outer'), [1, 2]), other: (7, [3, 4] as Bytes), take: c)
		print("{deep.0}\n")
		let stop = function(b bool) gives (async one("x") if b else async one("y")).cancel()
		let runs = pick((stop, [1, 2]), other: (stop, [3, 4] as Bytes), take: c)
		let run = runs.0
		run(c)
		print("stopped\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
one a
1
stopped
one dddd
7
stopped
```

<!-- test: refused.try-await-where-neither-branch-throws -->
A `try` that can catch nothing is refused over the awaits as over the plain conditional.
```maxon
enum Oops implements Error
	bad
end 'Oops'

function sure() returns Count
	return 3
end 'sure'

function risky(n Count) returns Count throws Oops
	if n > 3 then throw Oops.bad
	return n
end 'risky'

function main() returns ExitCode
	let c = "q{1}".byteLength() > 0
	let direct = try (sure() if c else sure()) otherwise 77
	let started = try await (async sure() if c else async sure()) otherwise 77
	print("{direct} {started}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3944: specs/async-in-branches/refused.try-await-where-neither-branch-throws.maxon:17:15: 'sure() if c else sure()' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
error E3944: specs/async-in-branches/refused.try-await-where-neither-branch-throws.maxon:18:16: 'await (async sure() if c else async sure())' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
```

<!-- test: refused.an-await-of-branches-that-throw-without-try -->
Each branch that may fail is reported where it is written, the first at the `await`.
```maxon
enum Oops implements Error
	bad
end 'Oops'

function sure() returns Count
	return 3
end 'sure'

function risky(n Count) returns Count throws Oops
	if n > 3 then throw Oops.bad
	return n
end 'risky'

function main() returns ExitCode
	let c = "q{1}".byteLength() > 0
	let n = await (async risky(1) if c else async risky(9))
	let m = await match c 'k'
		true gives async risky(2)
		false gives (async sure() if c else async risky(8))
	end 'k'
	print("{n} {m}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/async-in-branches/refused.an-await-of-branches-that-throw-without-try.maxon:17:10: throwing function requires try: 'await' on a promise from a function that throws 'Oops' drops the error and leaks its payload — use 'try await'
error E3057: specs/async-in-branches/refused.an-await-of-branches-that-throw-without-try.maxon:17:42: throwing function requires try: 'await' on a promise from a function that throws 'Oops' drops the error and leaks its payload — use 'try await'
error E3057: specs/async-in-branches/refused.an-await-of-branches-that-throw-without-try.maxon:18:10: throwing function requires try: 'await' on a promise from a function that throws 'Oops' drops the error and leaks its payload — use 'try await'
error E3057: specs/async-in-branches/refused.an-await-of-branches-that-throw-without-try.maxon:20:39: throwing function requires try: 'await' on a promise from a function that throws 'Oops' drops the error and leaks its payload — use 'try await'
```

<!-- test: refused.a-bare-if-try-over-branches-that-give-a-value -->
A bare `if try` tests only calls that return nothing.
```maxon
enum Oops implements Error
	bad
end 'Oops'

function sure() returns Count
	return 3
end 'sure'

function risky(n Count) returns Count throws Oops
	if n > 3 then throw Oops.bad
	return n
end 'risky'

function main() returns ExitCode
	let c = "q{1}".byteLength() > 0
	if try await (async risky(1) if c else async risky(9)) 'bare'
		print("ok\n")
	end 'bare'
	return 0
end 'main'
```
```maxoncstderr
error E3124: specs/async-in-branches/refused.a-bare-if-try-over-branches-that-give-a-value.maxon:17:5: 'if try' discards the result of 'Promise with (Count, Oops)': only a call that returns nothing may be tested bare — bind the result with 'if let name = try ...', or discard it with 'if let _ = try ...'
```

<!-- test: refused.a-kept-promise-awaited-in-one-branch -->
A kept promise that one branch awaits is dropped on the other path.
```maxon
function one(s String) returns Count
	return s.byteLength()
end 'one'

function main() returns ExitCode
	let c = "q{1}".byteLength() > 0
	let q = async one("kept {1}")
	let n = await (async one("x") if c else q)
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3213: specs/async-in-branches/refused.a-kept-promise-awaited-in-one-branch.maxon:11:2: this drops 'q', which was never awaited, cancelled, stored or returned: `await q`, call `q.cancel()`, store it or return it
```

<!-- test: refused.two-kept-promises-one-in-each-branch -->
Each kept promise is awaited on one path only.
```maxon
function one(s String) returns Count
	return s.byteLength()
end 'one'

function main() returns ExitCode
	let c = "q{1}".byteLength() > 0
	let p = async one("left {1}")
	let q = async one("right {1}")
	print("{await (p if c else q)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3213: specs/async-in-branches/refused.two-kept-promises-one-in-each-branch.maxon:11:2: this drops 'p', which was never awaited, cancelled, stored or returned: `await p`, call `p.cancel()`, store it or return it
error E3213: specs/async-in-branches/refused.two-kept-promises-one-in-each-branch.maxon:11:2: this drops 'q', which was never awaited, cancelled, stored or returned: `await q`, call `q.cancel()`, store it or return it
```

<!-- test: refused.a-borrowed-result-as-the-plain-conditional-gives-it -->
A borrowed result is no value that a conditional can give, awaited or not.
```maxon
type Crate
	export var name as String

	static function make(name String) returns Self
		return Self{name: name.clone()}
	end 'make'

	function label() returns borrowed String
		return self.name
	end 'label'
end 'Crate'

function plain(c bool) returns String
	let a = Crate.make("first {1}")
	let b = Crate.make("second {2}")
	return a.label() if c else b.label()
end 'plain'

function started(c bool) returns String
	let a = Crate.make("first {1}")
	let b = Crate.make("second {2}")
	return await (async a.label() if c else async b.label())
end 'started'

function main() returns ExitCode
	let c = "q{1}".byteLength() > 0
	print("{plain(c)} {started(c)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3901: specs/async-in-branches/refused.a-borrowed-result-as-the-plain-conditional-gives-it.maxon:17:11: 'label' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the result of a conditional or match; copy it with '.clone()', or declare 'label' 'returns T' to give a value
error E3901: specs/async-in-branches/refused.a-borrowed-result-as-the-plain-conditional-gives-it.maxon:23:9: 'label' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the result of a conditional or match; copy it with '.clone()', or declare 'label' 'returns T' to give a value
```

<!-- test: refused.a-cancel-of-branches-given-a-value-that-is-not-droppable -->
A cancel before the start would drop what the call was given, as the cancel of a single call would.
```maxon
type Conn
	var name as String

	static function open(name String) returns Self
		return Self{name: name.clone()}
	end 'open'

	function close(destructs self)
		print("close {self.name}\n")
	end 'close'
end 'Conn'

function one(consumes conn Conn) returns Count
	conn.close()
	return 1
end 'one'

function main() returns ExitCode
	let c = "q{1}".byteLength() > 0
	(async one(Conn.open("a")) if c else async one(Conn.open("b"))).cancel()
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/async-in-branches/refused.a-cancel-of-branches-given-a-value-that-is-not-droppable.maxon:21:3: `async one(…)` gives the parameter 'conn' a 'Conn', which is not Droppable, and a cancel of the promise before the coroutine starts drops what the function was given: end the value before the call, or pass what the function needs to make it
```

<!-- test: refused.a-kept-conditional-of-starts-that-lend-is-tied -->
A conditional of two starts that is kept is no single start, so neither call may lend. Giving each branch values of its own, such as `a.clone()`, is accepted.
```maxon
function one(s String) returns Count
	return s.byteLength()
end 'one'

function main() returns ExitCode
	let a = "left {1}"
	let b = "right {2}"
	let c = a.byteLength() > 0
	let p = async one(a) if c else async one(b)
	print("{await p}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3212: specs/async-in-branches/refused.a-kept-conditional-of-starts-that-lend-is-tied.maxon:10:10: the promise of this `async` call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data
error E3212: specs/async-in-branches/refused.a-kept-conditional-of-starts-that-lend-is-tied.maxon:10:33: the promise of this `async` call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data
```

<!-- test: refused.a-branch-that-is-no-promise -->
Each branch of an awaited conditional is awaited, so each is a promise.
```maxon
function one(s String) returns Count
	return s.byteLength()
end 'one'

function main() returns ExitCode
	let c = "q{1}".byteLength() > 0
	let n = await (async one("x") if c else 5)
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/async-in-branches/refused.a-branch-that-is-no-promise.maxon:8:42: 'await' requires a promise value from 'async', got int
```

<!-- test: refused.an-await-of-branches-none-of-which-gives-a-value -->
A conditional none of whose branches gives a value is no promise.
```maxon
function main() returns ExitCode
	let c = "q{1}".byteLength() > 0
	await (panic("a") if c else panic("b"))
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/async-in-branches/refused.an-await-of-branches-none-of-which-gives-a-value.maxon:4:2: 'await' requires a promise value from 'async', got never
```

<!-- test: refused.branches-that-fail-with-two-error-types -->
A `try` takes one error type, and the one `await` written over the branches has no place for a `try` of each.
```maxon
enum Oops implements Error
	bad
end 'Oops'

enum Worse implements Error
	worst
end 'Worse'

function risky(n Count) returns Count throws Oops
	if n > 3 then throw Oops.bad
	return n
end 'risky'

function other(n Count) returns Count throws Worse
	if n > 3 then throw Worse.worst
	return n
end 'other'

function main() returns ExitCode
	let c = "q{1}".byteLength() > 0
	let n = try await (async risky(1) if c else async other(9)) otherwise 77
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3991: specs/async-in-branches/refused.branches-that-fail-with-two-error-types.maxon:22:46: 'await async risky(1)' fails with 'Oops' and 'await async other(9)' fails with 'Worse', but a 'try' handles one error type: in place of the one 'await' write an 'await' in each branch, each with a 'try' of its own
```
