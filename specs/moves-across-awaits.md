---
feature: moves-across-awaits
status: experimental
keywords: [await, async, ownership, move, immutable, borrowed result, send error, map key, set element, E3102, E3197]
category: semantics
---

# Moves, awaits and borrowed results

## Documentation

An awaited `async` call keeps the capability its function declares for the result: awaiting a call to a function
that returns `immutable T` yields frozen data, and a write through it is `E3197`. A value read out of a `match`
payload and handed to a parameter the callee keeps leaves its union unreadable (`E3102`). A `let` is a read-only
place, so a write through one is `E2013`, and a field borrowed from a parameter is not returned (`E3900`). A `Map`
key and a `Set` element are `immutable` slots without a spelling. A send error rethrown from a function that only
borrowed it is counted, so it is dropped once.

## Tests

<!-- test: an-awaited-async-result-keeps-the-immutable-return -->
`fetch` returns `immutable Box`, so the awaited result is frozen and a write through it is refused.

```maxon
typealias Tally = int(0 to 1024)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function fetch(frozen frozen with Box) returns frozen with Box
	return frozen.clone()
end 'fetch'

function main() returns ExitCode
	let fr = freeze(Box.create(1))
	let b = await async fetch(fr)
	b.n = 9
	print("{b.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/moves-across-awaits/an-awaited-async-result-keeps-the-immutable-return.maxon:19:2: 'b.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: an-awaited-async-result-of-an-immutable-return-is-read -->
Reading the frozen result is fine.

```maxon
typealias Tally = int(0 to 1024)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function fetch(frozen frozen with Box) returns frozen with Box
	return frozen.clone()
end 'fetch'

function main() returns ExitCode
	let fr = freeze(Box.create(1))
	let b = await async fetch(fr)
	print("{b.n}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: a-unique-payload-handed-to-a-consuming-constructor-ends-its-union -->
`Box.wrap` stores the `token` payload, which moves it out of the `var` union `slot`, so `tally(slot)` reads a union whose payload has left.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	filled(token Token, n Tally)
end 'Slot'

type Box
	export var token as Token

	static function wrap(consumes token Token) returns Self
		return Self{token: token}
	end 'wrap'

	function size() returns Tally
		return self.token.n
	end 'size'
end 'Box'

function tally(slot Slot) returns Tally
	match slot 'which'
		empty then return 0
		filled(token, n) then return try n + token.n otherwise panic("out of range")
	end 'which'
end 'tally'

function main() returns ExitCode
	var slot = Slot.empty
	slot = Slot.filled(Token.create(1), n: 2)
	match consumes slot 'which'
		empty then print("empty\n")
		filled(token, n) then print("{Box.wrap(token).size()} {n} {tally(slot)}\n")
	end 'which'
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/moves-across-awaits/a-unique-payload-handed-to-a-consuming-constructor-ends-its-union.maxon:41:68: use of moved value 'slot': its ownership moved to a 'match consumes'
```

<!-- test: error.a-let-is-not-written-through-and-a-borrowed-field-is-not-returned -->
`memo` writes a field of its `let` parameter and hands back a field it only borrows; `fill` pushes through a `let` that holds the result. A `let` and a `let` parameter are read-only places, and a borrowed field is not a value the function owns, so each of the four statements is refused.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

type Index
	export var items as TallyArray

	static function create() returns Self
		return Self{items: TallyArray.create(0)}
	end 'create'
end 'Index'

type Db
	export var cache as Index
	export var hits as Tally

	static function create() returns Self
		return Self{cache: Index.create(), hits: 0}
	end 'create'
end 'Db'

function memo(db Db) returns Index
	db.hits = try db.hits + 1 otherwise panic("out of range")
	return db.cache
end 'memo'

function fill(db Db) returns Tally
	let index = memo(db)
	index.items.push(7)
	index.items.push(8)
	return index.items.count()
end 'fill'

function main() returns ExitCode
	let db = Db.create()
	print("{fill(db)} {db.cache.items.count()} {db.hits}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:24:2: 'db.hits' cannot be changed because 'db' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E3900: <fragment>:25:12: 'db.cache' is borrowed, not owned, so it cannot be moved into the return value; use 'db.cache.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: <fragment>:30:8: 'index.items' cannot be changed because 'index' is a let; declare it with 'var'
error E2013: <fragment>:31:8: 'index.items' cannot be changed because 'index' is a let; declare it with 'var'
```

<!-- test: a-var-bound-to-a-cloned-call-result-is-written-without-changing-the-parameter -->
`memo` writes a field of its `mutates` parameter and hands back a copy of a field it only borrows; `fill` pushes through a `var` that holds the copy. The copy is the function's own value, so the pushes land in it and the parameter's own `cache` stays empty, while the write to `hits` reaches the caller.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

type Index
	export var items as TallyArray

	static function create() returns Self
		return Self{items: TallyArray.create(0)}
	end 'create'
end 'Index'

type Db
	export var cache as Index
	export var hits as Tally

	static function create() returns Self
		return Self{cache: Index.create(), hits: 0}
	end 'create'
end 'Db'

function memo(mutates db Db) returns Index
	db.hits = try db.hits + 1 otherwise panic("out of range")
	return db.cache.clone()
end 'memo'

function fill(mutates db Db) returns Tally
	var index = memo(db)
	index.items.push(7)
	index.items.push(8)
	return index.items.count()
end 'fill'

function main() returns ExitCode
	var db = Db.create()
	print("{fill(db)} {db.cache.items.count()} {db.hits}\n")
	return 0
end 'main'
```
```stdout
2 0 1
```
```exitcode
0
```

<!-- test: a-borrowed-send-error-is-rethrown-without-a-double-drop -->
`again` only borrows the send error it throws back. The send after `requestStop()` is refused with `serviceStopped`; the catcher and the original owner each drop their own reference once.
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

service Store has stopPolicy Drain
	var kept as Tally

	static function create() returns Self
		return Self{kept: 0}
	end 'create'

	export function keep(mutates self, consumes box Box)
		let n = box.n
		self.kept = try self.kept + n otherwise panic("out of range")
	end 'keep'
end 'Store'

function again(e SendError) throws SendError
	throw e
end 'again'

function main() returns ExitCode
	let h = spawn Store.create()
	let first = Box.create(1) as Box
	let second = Box.create(2) as Box
	try h.keep(first) otherwise panic("an open mailbox takes the first send")
	h.handle.requestStop()
	try h.keep(second) otherwise (e) 'refused'
		try again(e) otherwise ignore
	end 'refused'
	h.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-set-element-and-a-map-key-are-immutable-slots -->
A frozen name is stored as a `Set` element and as a `Map` key with no `immutable` spelled on the alias.

```maxon
typealias Names = Set with ByteArray

typealias Index = Map with (ByteArray, ByteArray)

type Tok
	export let value as frozen with ByteArray

	static function create(value frozen with ByteArray) returns Self
		return Self{value: value.clone()}
	end 'create'
end 'Tok'

function record(mutates names Names, tok Tok)
	names.insert(thaw(tok.value))
end 'record'

function index(mutates into Index, tok Tok)
	into.upsert(thaw(tok.value), value: thaw(tok.value.clone()))
end 'index'

function main() returns ExitCode
	var names = Names.create()
	let tok = Tok.create(freeze("abc".toByteArray()))
	record(names, tok: tok)
	var into = Index.create()
	index(into, tok: tok)
	print("{names.count()} {into.count()}\n")
	return 0
end 'main'
```
```stdout
1 1
```
```exitcode
0
```

<!-- test: a-number-read-from-a-written-parameter-may-key-a-map -->
The key is a copy of the number, so reaching it through `rec` does not make `rec` frozen.

```maxon
typealias Count64 = int(0 to u64.max)

typealias Seen = Map with (Count64, Count64)

type Rec
	export var id as Count64

	static function create() returns Self
		return Self{id: 1}
	end 'create'
end 'Rec'

function note(mutates seen Seen, rec Rec)
	seen.upsert(rec.id, value: 1)
end 'note'

function work(mutates seen Seen, mutates rec Rec) returns Count64
	rec.id = try rec.id + 1 otherwise panic("out of range")
	note(seen, rec: rec)
	return seen.count() as Count64
end 'work'

function main() returns ExitCode
	var seen = Seen.create()
	var rec = Rec.create()
	print("{work(seen, rec: rec)}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: a-field-frozen-by-its-own-slot-reaches-a-frozen-parameter-while-its-holder-is-written -->
`name` is an `immutable` field, so handing `h.corpus.name` to `takes` needs nothing of `h`, which `bump` writes.

```maxon
typealias Count64 = int(0 to u64.max)

type RecordName
	export let name as frozen with ByteArray

	static function of(name frozen with ByteArray) returns RecordName
		return Self{name: name.clone()}
	end 'of'
end 'RecordName'

function takes(name frozen with ByteArray) returns Count64
	return name.count() as Count64
end 'takes'

type Holder
	export var corpus as RecordName
	var hits as Count64

	static function create() returns Self
		return Self{corpus: RecordName.of(freeze("Array".toByteArray())), hits: 0}
	end 'create'

	function bump(mutates self)
		self.hits = try self.hits + 1 otherwise panic("out of range")
	end 'bump'

	function direct() returns Count64
		return takes(self.corpus.name)
	end 'direct'
end 'Holder'

function viaParam(r RecordName, mutates h Holder) returns Count64
	h.bump()
	return takes(r.name)
end 'viaParam'

function viaHolder(mutates h Holder) returns Count64
	h.bump()
	return h.direct()
end 'viaHolder'

function viaHolderField(mutates h Holder) returns Count64
	h.bump()
	return takes(h.corpus.name)
end 'viaHolderField'

function main() returns ExitCode
	var h = Holder.create()
	print("{viaParam(h.corpus.clone(), h: h)} {viaHolder(h)} {viaHolderField(h)}\n")
	return 0
end 'main'
```
```stdout
5 5 5
```
```exitcode
0
```

<!-- test: a-literal-construction-is-not-a-call-in-a-module-let -->
`Names from [...]` and `[...]` build data, not a call, so a module `let` may hold them.

```maxon
typealias Names = Set with String

let known = Names from ["alpha", "beta"]

let listed = [1, 2, 3]

function main() returns ExitCode
	print("{known.count()} {listed.count()}\n")
	return 0
end 'main'
```
```stdout
2 3
```
```exitcode
0
```
