---
feature: settled-results-through-merges
status: experimental
keywords: [let, result, rebind, frozen, copy, getter, module let, static let, ternary, match, E3005, E2028, E2013]
category: semantics
---

# A call result is written as the copy it is, and a frozen result is not joined with plain data

## Documentation

A call result is a value its caller owns. A function that hands back a parameter's data, a field of its receiver, a
`static let` or a module `let` hands back a copy, so the caller writes the result and the constant, the holder or the
frozen value it came from keeps its contents. That holds wherever the author carries the result: through a function or a
method that forwards it, into a `var` that is rebound, into a field of a record, into a `mutates` parameter, across a
branch or a loop beside a parameter or a plain local, and out of a map miss that falls back to a constant.

A result that is frozen has the type `frozen with T`, and a result that is plain has the type `T`. A `return`, a ternary
or a `match` that joins the two is refused (E3005, E2028), so a function declares one or the other: a getter that returns
only frozen data declares `frozen with T`, and a getter that gives the caller data to write returns a `.clone()` or a
`thaw(...)` of the frozen data. An argument handed to a parameter of type `frozen with T` is frozen data already: mutable
data is refused (E3005) rather than frozen by the call.

A `mutates captures` function value is called through a place that may change, so a `let` binding of the result of a
function that returns one is refused (E2013).

## Tests

<!-- test: a-result-handed-to-a-keeping-callee-is-writable -->
`declare` clones what it files and returns what it built; `Candidate.create` keeps `binding` in a field, so the
caller must be able to write `binding`.

```maxon
typealias Slot = int(0 to 100)

typealias InfoArray = Array with Info

typealias CandidateArray = Array with Candidate

type Info
	export let name as frozen with ByteArray
	export var kind as Slot

	static function create(name frozen with ByteArray, kind Slot) returns Info
		return Self{name: name.clone(), kind: kind}
	end 'create'
end 'Info'

type Scope
	var infos as InfoArray

	static function create() returns Scope
		return Self{infos: InfoArray.create(0, zeroed: false)}
	end 'create'

	function declare(mutates self, name frozen with ByteArray, kind Slot) returns Info
		let made = Info.create(name, kind: kind)
		self.infos.push(made.clone())
		return made
	end 'declare'
end 'Scope'

type Candidate
	export var binding as Info
	export let line as Slot

	static function create(binding Info, line Slot) returns Candidate
		return Self{binding: binding.clone(), line: line}
	end 'create'
end 'Candidate'

type Walker
	export var scope as Scope
	export var candidates as CandidateArray

	static function create() returns Walker
		return Self{scope: Scope.create(), candidates: CandidateArray.create(0, zeroed: false)}
	end 'create'

	function declareParam(mutates self, name frozen with ByteArray, kind Slot, line Slot)
		let binding = self.scope.declare(name, kind: kind)
		self.candidates.push(Candidate.create(binding, line: line))
	end 'declareParam'
end 'Walker'

function main() returns ExitCode
	var walker = Walker.create()
	walker.declareParam(freeze(b"a"), kind: 1, line: 2)
	print("{walker.candidates.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-result-the-callee-also-stored-is-writable-to-its-keeper -->
The callee files `made` itself and returns it too; the caller still keeps the result in a field.

```maxon
typealias Slot = int(0 to 100)

typealias InfoArray = Array with Info

typealias CandidateArray = Array with Candidate

type Info
	export let name as frozen with ByteArray
	export var kind as Slot

	static function create(name frozen with ByteArray, kind Slot) returns Info
		return Self{name: name.clone(), kind: kind}
	end 'create'
end 'Info'

type Scope
	var infos as InfoArray

	static function create() returns Scope
		return Self{infos: InfoArray.create(0, zeroed: false)}
	end 'create'

	function declare(mutates self, name frozen with ByteArray, kind Slot) returns Info
		let made = Info.create(name, kind: kind)
		self.infos.push(made.clone())
		return made
	end 'declare'
end 'Scope'

type Candidate
	export var binding as Info
	export let line as Slot

	static function create(binding Info, line Slot) returns Candidate
		return Self{binding: binding.clone(), line: line}
	end 'create'
end 'Candidate'

type Walker
	export var scope as Scope
	export var candidates as CandidateArray

	static function create() returns Walker
		return Self{scope: Scope.create(), candidates: CandidateArray.create(0, zeroed: false)}
	end 'create'

	function declareParam(mutates self, name frozen with ByteArray, kind Slot, line Slot)
		let binding = self.scope.declare(name, kind: kind)
		self.candidates.push(Candidate.create(binding, line: line))
	end 'declareParam'
end 'Walker'

function main() returns ExitCode
	var walker = Walker.create()
	walker.declareParam(freeze(b"a"), kind: 1, line: 2)
	print("{walker.candidates.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-binding-rebound-beside-a-consumed-parameter-is-writable-through-a-callee -->
`current` is the consumed parameter `head` on the way in and a fresh block on each pass; `append` writes it either way, and the writes of the last block stay in it.
```maxon
typealias Count = int(0 to 1000)

typealias BlockArray = Array with Block

type Block
	export let id as Count
	export let label as ByteArray
	export var hits as Count

	static function create(id Count, consumes label ByteArray) returns Block
		return Self{id: id, label: label, hits: 0}
	end 'create'

	function touch(mutates self)
		self.hits = try self.hits + 1 otherwise panic("out of range")
	end 'touch'
end 'Block'

type Module
	var blocks as BlockArray

	static function create() returns Module
		return Self{blocks: BlockArray.create(0, zeroed: false)}
	end 'create'

	function add(mutates self, label ByteArray) returns Block
		let made = Block.create(try self.blocks.count() as Count otherwise panic("out of range"), label: label.clone())
		self.blocks.push(made.clone())
		return made
	end 'add'

	function append(mutates block Block)
		block.touch()
	end 'append'
end 'Module'

type Pass
	export var module as Module

	static function create() returns Pass
		return Self{module: Module.create()}
	end 'create'

	function cascade(mutates self, consumes head Block, rounds Count) returns Count
		var current = head
		for i in 0 upto rounds 'eachRound'
			self.module.append(current)
			if i == 1 'repeat'
				self.module.append(current)
			end 'repeat' else 'advance'
				let next = self.module.add(b"next")
				current = next
			end 'advance'
		end 'eachRound'
		return current.hits
	end 'cascade'
end 'Pass'

function main() returns ExitCode
	var pass = Pass.create()
	let head = pass.module.add(b"head")
	print("{pass.cascade(head, rounds: 2)}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: a-field-is-written-through-a-binding-rebound-beside-a-consumed-parameter -->
The same rebinding, written through directly rather than handed to a callee: the last block keeps the second write.
```maxon
typealias Count = int(0 to 1000)

typealias BlockArray = Array with Block

type Block
	export let id as Count
	export let label as ByteArray
	export var hits as Count

	static function create(id Count, consumes label ByteArray) returns Block
		return Self{id: id, label: label, hits: 0}
	end 'create'

	function touch(mutates self)
		self.hits = try self.hits + 1 otherwise panic("out of range")
	end 'touch'
end 'Block'

type Module
	var blocks as BlockArray

	static function create() returns Module
		return Self{blocks: BlockArray.create(0, zeroed: false)}
	end 'create'

	function add(mutates self, label ByteArray) returns Block
		let made = Block.create(try self.blocks.count() as Count otherwise panic("out of range"), label: label.clone())
		self.blocks.push(made.clone())
		return made
	end 'add'

	function append(mutates block Block)
		block.touch()
	end 'append'
end 'Module'

type Pass
	export var module as Module

	static function create() returns Pass
		return Self{module: Module.create()}
	end 'create'

	function mark(mutates self, consumes head Block, rounds Count) returns Count
		var current = head
		for i in 0 upto rounds 'eachRound'
			current.hits = 5
			if i == 1 'repeat'
				current.hits = 6
			end 'repeat' else 'advance'
				let next = self.module.add(b"next")
				current = next
			end 'advance'
		end 'eachRound'
		return current.hits
	end 'mark'
end 'Pass'

function main() returns ExitCode
	var pass = Pass.create()
	let head = pass.module.add(b"head")
	print("{pass.mark(head, rounds: 2)}\n")
	return 0
end 'main'
```
```stdout
6
```
```exitcode
0
```

<!-- test: a-ternary-beside-a-frozen-field-read-does-not-freeze-its-holder -->
`joined.alias` is read out of a frozen field, so choosing a copy of it beside another frozen value asks nothing of `joined` itself, and a `var` holding a fresh `Join` can be handed to `step` on every pass.
```maxon
type Join
	export let alias as frozen with ByteArray

	static function create(consumes alias frozen with ByteArray) returns Self
		return Self{alias: alias}
	end 'create'
end 'Join'

function longer(left frozen with ByteArray, right frozen with ByteArray) returns frozen with ByteArray
	return left.clone() if left.count() > right.count() else right.clone()
end 'longer'

function step(joined Join, baseline frozen with ByteArray, give frozen with ByteArray) returns Join
	return Join.create(longer(baseline.clone() if joined.alias.isEmpty() else joined.alias.clone(), right: give))
end 'step'

function main() returns ExitCode
	var joined = Join.create(freeze(b"".clone()))
	let baseline = freeze(b"ab".clone())
	let give = freeze(b"abc".clone())
	for _ in 0 upto 3 'eachPass'
		joined = step(joined, baseline: baseline, give: give)
	end 'eachPass'
	print("{joined.alias.count()}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: a-ternary-of-a-parameter-and-a-constant-fits-an-immutable-result -->
```maxon
function pick(name ByteArray) returns frozen with ByteArray
	return freeze(name.clone() if name.count() > 3 else b"default")
end 'pick'

function main() returns ExitCode
	let picked = pick(b"ab")
	print("{picked.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: a-match-giving-a-frozen-parameter-and-a-constant-fits-a-frozen-result -->
`pick` gives its frozen parameter on one arm and a frozen constant on the other, and both fit the frozen result.
```maxon
function pick(name frozen with ByteArray) returns frozen with ByteArray
	return match name.count() > 3 'sel'
		true gives name.clone()
		default gives freeze(b"default".clone())
	end 'sel'
end 'pick'

function main() returns ExitCode
	let picked = pick(freeze(b"ab".clone()))
	print("{picked.count()}\n")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: error.a-frozen-result-choosing-a-parameter-or-a-constant-refuses-mutable-data -->
`pick` may hand back `name`'s data, and its result is frozen, so its parameter is `frozen with ByteArray`: the caller's mutable `live` is refused rather than frozen implicitly.
```maxon
function pick(name frozen with ByteArray, long bool) returns frozen with ByteArray
	return name.clone() if long else freeze(b"default".clone())
end 'pick'

function main() returns ExitCode
	var live = ByteArray.create(4)
	let picked = pick(live, long: true)
	live.push(1)
	print("{picked.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/settled-results-through-merges/error.a-frozen-result-choosing-a-parameter-or-a-constant-refuses-mutable-data.maxon:8:15: argument type mismatch for 'name': expected 'frozen with ByteArray', got 'ByteArray'
```

<!-- test: error.a-frozen-result-rebinding-a-parameter-in-a-loop-refuses-mutable-data -->
The same holds when the choice is a variable rebound in a loop.
```maxon
function pick(name frozen with ByteArray, rounds Count) returns frozen with ByteArray
	var chosen = name.clone()
	for _ in 0 upto rounds 'rebind'
		chosen = freeze(b"default".clone())
	end 'rebind'
	return chosen
end 'pick'

function main() returns ExitCode
	var live = ByteArray.create(4)
	let picked = pick(live, rounds: 2)
	live.push(1)
	print("{picked.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/settled-results-through-merges/error.a-frozen-result-rebinding-a-parameter-in-a-loop-refuses-mutable-data.maxon:12:15: argument type mismatch for 'name': expected 'frozen with ByteArray', got 'ByteArray'
```

<!-- test: an-immutable-result-choosing-a-parameter-accepts-frozen-data-through-a-branch-and-a-loop -->
```maxon
function pickBranch(name ByteArray, long bool) returns frozen with ByteArray
	return freeze(name.clone() if long else b"default")
end 'pickBranch'

function pickLoop(name ByteArray, rounds Count) returns frozen with ByteArray
	var chosen = name.clone()
	for _ in 0 upto rounds 'rebind'
		chosen = b"default"
	end 'rebind'
	return freeze(chosen)
end 'pickLoop'

function main() returns ExitCode
	let live = freeze(ByteArray.create(4))
	print("{pickBranch(live, long: true).count()} {pickLoop(live, rounds: 0).count()} {pickLoop(live, rounds: 2).count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 4 7
```

<!-- test: a-getter-beside-its-own-frozen-data-is-read-only-for-its-caller -->
`pick` returns a thawed copy of the frozen `shared` box on one path and a copy of the writable `own` box on the other, so its result is a plain `Box` on both paths and `total` reads it.
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	let shared as frozen with Box
	var own as Box

	static function create() returns Self
		return Self{shared: freeze(Box.create(7)), own: Box.create(1)}
	end 'create'

	function pick(flag bool) returns Box
		if flag 'sharedOne'
			return thaw(self.shared)
		end 'sharedOne'
		return self.own.clone()
	end 'pick'
end 'Holder'

function total(holder Holder) returns Tally
	let picked = holder.pick(true)
	return picked.n
end 'total'

function main() returns ExitCode
	let holder = Holder.create()
	print("{total(holder)}\n")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: error.a-getter-returning-frozen-data-beside-its-own-writable-data-is-refused -->
`pick` returns the frozen `shared` on one path and the writable `own` on the other, and declares a plain `Box`: the return of frozen data where a plain `Box` is declared is refused, so no caller holds a result that is writable on one path and frozen on another.
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	let shared as frozen with Box
	var own as Box

	static function create() returns Self
		return Self{shared: freeze(Box.create(7)), own: Box.create(1)}
	end 'create'

	function pick(flag bool) returns Box
		if flag 'sharedOne'
			return self.shared
		end 'sharedOne'
		return self.own.clone()
	end 'pick'
end 'Holder'

function bump(holder Holder)
	var picked = holder.pick(true)
	picked.n = 9
end 'bump'

function main() returns ExitCode
	let holder = Holder.create()
	bump(holder)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:22:4: Cannot return 'frozen with Box' from function declared to return 'Box'
```

<!-- test: error.a-getter-returning-only-its-own-frozen-data-must-declare-the-result-frozen -->
`pick` returns only the frozen `shared` and declares a plain `Box`, so the return is refused: the result has to be declared `frozen with Box`.
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	let shared as frozen with Box

	static function create() returns Self
		return Self{shared: freeze(Box.create(7))}
	end 'create'

	function pick() returns Box
		return self.shared
	end 'pick'
end 'Holder'

function main() returns ExitCode
	let holder = Holder.create()
	print("{holder.pick().n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:20:3: Cannot return 'frozen with Box' from function declared to return 'Box'
```

<!-- test: a-getter-beside-its-own-frozen-data-is-readable-through-a-local-var -->
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	let shared as frozen with Box
	var own as Box

	static function create() returns Self
		return Self{shared: freeze(Box.create(7)), own: Box.create(1)}
	end 'create'

	function pick(flag bool) returns Box
		if flag 'sharedOne'
			return thaw(self.shared)
		end 'sharedOne'
		return self.own.clone()
	end 'pick'
end 'Holder'

function main() returns ExitCode
	let holder = Holder.create()
	let picked = holder.pick(true)
	print("{picked.n}\n")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: a-getter-of-only-writable-data-gives-a-writable-copy-through-a-local-var -->
`mine` returns a copy of the writable `own`, so a `var` holding the result is written and the holder's own box keeps its value.
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	var own as Box

	static function create() returns Self
		return Self{own: Box.create(1)}
	end 'create'

	function mine() returns Box
		return self.own.clone()
	end 'mine'
end 'Holder'

function main() returns ExitCode
	let holder = Holder.create()
	var picked = holder.mine()
	picked.n = 9
	print("{picked.n} {holder.mine().n}\n")
	return 0
end 'main'
```
```stdout
9 1
```
```exitcode
0
```

<!-- test: error.a-ternary-of-frozen-and-writable-data-is-refused -->
A single `return` whose ternary gives frozen data on one arm and writable data on the other: the two arms have different types, so the ternary is refused.
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	let shared as frozen with Box
	var own as Box

	static function create() returns Self
		return Self{shared: freeze(Box.create(7)), own: Box.create(1)}
	end 'create'

	function pick(flag bool) returns Box
		return self.shared if flag else self.own.clone()
	end 'pick'
end 'Holder'

function bump(holder Holder)
	var picked = holder.pick(true)
	picked.n = 9
end 'bump'

function main() returns ExitCode
	let holder = Holder.create()
	bump(holder)
	return 0
end 'main'
```
```maxoncstderr
error E2028: <fragment>:21:22: ternary expression type mismatch: true branch is 'frozen with Box' but false branch is 'Box'
```

<!-- test: error.a-match-of-frozen-and-writable-data-is-refused -->
A `match` whose arms give frozen data and writable data: the arms have different types, so the match is refused.
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	let shared as frozen with Box
	var own as Box

	static function create() returns Self
		return Self{shared: freeze(Box.create(7)), own: Box.create(1)}
	end 'create'

	function pick(flag bool) returns Box
		return match flag 'sel'
			true gives self.shared
			default gives self.own.clone()
		end 'sel'
	end 'pick'
end 'Holder'

function bump(holder Holder)
	var picked = holder.pick(true)
	picked.n = 9
end 'bump'

function main() returns ExitCode
	let holder = Holder.create()
	bump(holder)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:21:10: match arms give incompatible types: 'Box' vs 'frozen with Box'
```

<!-- test: a-result-mixing-a-module-let-array-with-a-fresh-one-is-written-without-changing-the-constant -->
`get` hands back the module `let` array on one path and a fresh array on the other. The caller writes the result and the constant keeps its four elements.
```maxon
typealias Digit = int(0 to 9)

typealias Digits = Array with Digit

let Primes = Digits from [2, 3, 5, 7]

function get(fresh bool) returns Digits
	if fresh 'fresh'
		return Digits.create(0)
	end 'fresh'
	return Primes
end 'get'

function main() returns ExitCode
	var d = get(false)
	d.push(1)
	print("{d.count()} {Primes.count()}\n")
	return 0
end 'main'
```
```stdout
5 4
```
```exitcode
0
```

<!-- test: a-match-arm-giving-a-module-let-array-beside-a-fresh-one-is-written-without-changing-the-constant -->
A `match` gives the module `let` array on one arm and a fresh array on the other. The caller writes the result and the constant keeps its four elements.
```maxon
typealias Digit = int(0 to 9)

typealias Digits = Array with Digit

let Primes = Digits from [2, 3, 5, 7]

enum Which
	fixed
	live
end 'Which'

function get(which Which) returns Digits
	return match which 'which'
		fixed gives Primes
		live gives Digits.create(0)
	end 'which'
end 'get'

function main() returns ExitCode
	var d = get(Which.fixed)
	d.push(1)
	print("{d.count()} {Primes.count()}\n")
	return 0
end 'main'
```
```stdout
5 4
```
```exitcode
0
```

<!-- test: a-map-miss-falling-back-to-a-module-let-array-is-written-without-changing-the-constant -->
`pick` builds its own map; the `otherwise` fallback is the module `let` array. A miss gives a copy of the fallback, which the caller writes while the constant keeps its two elements.
```maxon
typealias Count = int(0 to 1000)

typealias Items = Array with Count

typealias ItemIndex = Map with (Count, Items)

let Empty = Items from [1, 2]

function pick(k Count) returns Items
	var index = ItemIndex.create()
	var stored = Items.create(0)
	stored.push(7)
	index.upsert(1, value: stored)
	return (try index.get(k) otherwise Empty).clone()
end 'pick'

function main() returns ExitCode
	var mine = pick(9)
	mine.push(3)
	print("{mine.count()} {Empty.count()}\n")
	return 0
end 'main'
```
```stdout
3 2
```
```exitcode
0
```

<!-- test: a-static-let-array-beside-a-fresh-one-is-written-without-changing-the-constant -->
`Table.get` hands back the `static let` array on one path and a fresh array on the other. The caller writes the result and the constant keeps its four elements.
```maxon
typealias Digit = int(0 to 9)

typealias Digits = Array with Digit

type Table
	static let Primes = Digits from [2, 3, 5, 7]

	static function get(fresh bool) returns Digits
		if fresh 'fresh'
			return Digits.create(0)
		end 'fresh'
		return Table.Primes
	end 'get'
end 'Table'

function main() returns ExitCode
	var d = Table.get(false)
	d.push(1)
	print("{d.count()} {Table.Primes.count()}\n")
	return 0
end 'main'
```
```stdout
5 4
```
```exitcode
0
```

<!-- test: a-generic-function-handing-back-a-module-let-array-beside-a-fresh-one-is-written-without-changing-the-constant -->
A generic function hands back the module `let` array on one path and a fresh array on the other. The caller writes the result and the constant keeps its four elements.
```maxon
typealias Digit = int(0 to 9)

typealias Digits = Array with Digit

let Primes = Digits from [2, 3, 5, 7]

function choose(_ T, fresh bool) uses T returns Digits
	if fresh 'fresh'
		return Digits.create(0)
	end 'fresh'
	return Primes
end 'choose'

function main() returns ExitCode
	var d = choose(1, fresh: false)
	d.push(1)
	print("{d.count()} {Primes.count()}\n")
	return 0
end 'main'
```
```stdout
5 4
```
```exitcode
0
```

<!-- test: a-function-forwarding-a-module-let-array-is-written-without-changing-the-constant -->
`outer` returns `get`'s result unchanged. The caller writes it and the constant keeps its four elements.
```maxon
typealias Digit = int(0 to 9)

typealias Digits = Array with Digit

let Primes = Digits from [2, 3, 5, 7]

function get(fresh bool) returns Digits
	if fresh 'fresh'
		return Digits.create(0)
	end 'fresh'
	return Primes
end 'get'

function outer(fresh bool) returns Digits
	return get(fresh)
end 'outer'

function main() returns ExitCode
	var d = outer(false)
	d.push(1)
	print("{d.count()} {Primes.count()}\n")
	return 0
end 'main'
```
```stdout
5 4
```
```exitcode
0
```

<!-- test: a-module-let-array-result-handed-to-a-writing-function-is-written-without-changing-the-constant -->
The result of `get` is bound to a `var` and handed to `writeIt`, which pushes to its `mutates` parameter. The constant keeps its four elements.
```maxon
typealias Digit = int(0 to 9)

typealias Digits = Array with Digit

let Primes = Digits from [2, 3, 5, 7]

function get(fresh bool) returns Digits
	return Digits.create(0) if fresh else Primes
end 'get'

function writeIt(mutates d Digits)
	d.push(1)
end 'writeIt'

function main() returns ExitCode
	var d = get(false)
	writeIt(d)
	print("{d.count()} {Primes.count()}\n")
	return 0
end 'main'
```
```stdout
5 4
```
```exitcode
0
```

<!-- test: a-module-let-array-result-bound-to-a-var-is-written-and-rebound-without-changing-the-constant -->
A ternary gives a fresh array or the module `let` array. A `var` bound to the result is written, then rebound to a fresh result. The constant keeps its four elements through both.
```maxon
typealias Digit = int(0 to 9)

typealias Digits = Array with Digit

let Primes = Digits from [2, 3, 5, 7]

function get(fresh bool) returns Digits
	return Digits.create(0) if fresh else Primes
end 'get'

function main() returns ExitCode
	var d = get(false)
	d.push(1)
	print("{d.count()} {Primes.count()}\n")
	d = get(true)
	print("{d.count()} {Primes.count()}\n")
	return 0
end 'main'
```
```stdout
5 4
0 4
```
```exitcode
0
```

<!-- test: a-module-let-array-result-stored-in-a-field-is-written-without-changing-the-constant -->
The result of `get` is moved into a field of a record, and the field is written. The constant keeps its four elements.
```maxon
typealias Digit = int(0 to 9)

typealias Digits = Array with Digit

let Primes = Digits from [2, 3, 5, 7]

type Box
	export var part as Digits

	static function holding(consumes part Digits) returns Self
		return Self{part: part}
	end 'holding'
end 'Box'

function get(fresh bool) returns Digits
	if fresh 'fresh'
		return Digits.create(0)
	end 'fresh'
	return Primes
end 'get'

function main() returns ExitCode
	var b = Box.holding(Digits.create(0))
	b.part = get(false)
	b.part.push(1)
	print("{b.part.count()} {Primes.count()}\n")
	return 0
end 'main'
```
```stdout
5 4
```
```exitcode
0
```

<!-- test: a-mixed-result-is-read-and-a-copy-of-it-is-written -->
`get` hands back the module `let` array on one path and a fresh array on the other. The result is read, a copy of it is written, and the constant keeps its four elements.
```maxon
typealias Digit = int(0 to 9)

typealias Digits = Array with Digit

let Primes = Digits from [2, 3, 5, 7]

function get(fresh bool) returns Digits
	if fresh 'fresh'
		return Digits.create(0)
	end 'fresh'
	return Primes
end 'get'

function main() returns ExitCode
	let d = get(false)
	var mine = get(false).clone()
	mine.push(1)
	print("{d.count()} {mine.count()} {Primes.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 5 4
```

<!-- test: a-call-building-its-own-array-gives-a-writable-array-that-can-be-stored-in-a-field -->
`build` takes only values and hands back an array it built, so the caller writes it and may store it in a field of a record and write it there.
```maxon
typealias Digit = int(0 to 9)

typealias Digits = Array with Digit

type Box
	export var part as Digits

	static function holding(consumes part Digits) returns Self
		return Self{part: part}
	end 'holding'
end 'Box'

function build(extra Digit) returns Digits
	var made = Digits.create(0)
	made.push(extra)
	return made
end 'build'

function main() returns ExitCode
	var d = build(4)
	d.push(5)
	var b = Box.holding(Digits.create(0))
	b.part = build(6)
	b.part.push(7)
	print("{d.count()} {b.part.count()}\n")
	return 0
end 'main'
```
```stdout
2 2
```
```exitcode
0
```

<!-- test: a-static-let-record-beside-a-fresh-one-is-written-without-changing-the-constant -->
`Box.get` hands back the `static let` record on one path and a fresh record on the other. The caller writes the result and the constant keeps its value.
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally
	static let Shared = Self{n: 7}

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'

	static function get(fresh bool) returns Self
		if fresh 'fresh'
			return Self{n: 1}
		end 'fresh'
		return Box.Shared
	end 'get'
end 'Box'

function main() returns ExitCode
	var b = Box.get(false)
	b.n = 9
	print("{b.n} {Box.Shared.n}\n")
	return 0
end 'main'
```
```stdout
9 7
```
```exitcode
0
```

<!-- test: a-method-of-a-fresh-receiver-handing-back-a-module-let-array-is-written-without-changing-the-constant -->
The receiver is a fresh value; `get` hands back the module `let` array on one path. The caller writes the result and the constant keeps its four elements.
```maxon
typealias Digit = int(0 to 9)

typealias Digits = Array with Digit

let Primes = Digits from [2, 3, 5, 7]

type Source
	var tag as Digit

	static function create() returns Self
		return Self{tag: 1}
	end 'create'

	function get(fresh bool) returns Digits
		if fresh 'fresh'
			return Digits.create(0)
		end 'fresh'
		return Primes
	end 'get'
end 'Source'

function main() returns ExitCode
	var d = Source.create().get(false)
	d.push(1)
	print("{d.count()} {Primes.count()}\n")
	return 0
end 'main'
```
```stdout
5 4
```
```exitcode
0
```

<!-- test: a-closure-built-by-a-call-keeps-its-own-state-through-a-var-rebound-to-a-fresh-one -->
`relay` returns the closure `make` builds. A `var` holding it is called twice, rebound to a fresh result, and called again: each closure counts from its own state.
```maxon
typealias Tally = int(0 to 1000)

typealias Bump = function() returns Tally mutates captures

type Total
	var n as Tally

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function bump(mutates self) returns Tally
		self.n = try self.n + 1 otherwise panic("out of range")
		return self.n
	end 'bump'
end 'Total'

function make() returns Bump
	let total = Total.create()
	return function() gives total.bump()
end 'make'

function relay() returns Bump
	return make()
end 'relay'

function main() returns ExitCode
	var h = relay()
	let first = h()
	let second = h()
	h = relay()
	let third = h()
	print("{first} {second} {third}\n")
	return 0
end 'main'
```
```stdout
1 2 1
```
```exitcode
0
```

<!-- test: error.a-result-mixing-a-module-let-closure-with-a-fresh-one-is-not-called-through-a-let -->
`pick` hands back a module `let` closure on one path and a closure `make` builds on the other. A `mutates captures` function cannot be called through a `let` binding of the result.
```maxon
typealias Tally = int(0 to 1000)

typealias Bump = function() returns Tally mutates captures

type Total
	var n as Tally

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function bump(mutates self) returns Tally
		self.n = try self.n + 1 otherwise panic("out of range")
		return self.n
	end 'bump'
end 'Total'

function make() returns Bump
	let total = Total.create()
	return function() gives total.bump()
end 'make'

let Shared = function() gives 7 as Tally

function pick(fresh bool) returns Bump
	if fresh 'fresh'
		return make()
	end 'fresh'
	return Shared
end 'pick'

function main() returns ExitCode
	let f = pick(false)
	let n = f()
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:35:10: calling 'f' changes the state its closure holds, since 'Bump' mutates captures, so it needs a place that may be changed: 'f' cannot be changed because 'f' is a let; declare it with 'var'
```

<!-- test: a-conformer-returning-a-receiver-field-through-a-frozen-holder-gives-a-copy -->
`Shelf.part` hands back a copy of a field of its receiver, and `through` passes that result along from a frozen holder. The caller writes its copy and the frozen holder's array is unchanged.
```maxon
typealias Digit = int(0 to 9)

typealias Digits = Array with Digit

interface Parted
	function part() returns Digits
end 'Parted'

type Shelf implements Parted
	var items as Digits

	static function create() returns Self
		return Self{items: Digits.create(0)}
	end 'create'

	function part() returns Digits
		return self.items.clone()
	end 'part'
end 'Shelf'

function through(h Parted) returns Digits
	return h.part()
end 'through'

function main() returns ExitCode
	let h = freeze(Shelf.create())
	var d = through(h)
	d.push(1)
	print("{d.count()} {through(h).count()}\n")
	return 0
end 'main'
```
```stdout
1 0
```
```exitcode
0
```

<!-- test: a-conformer-reached-through-an-interface-field-of-a-frozen-holder-gives-a-copy -->
The call dispatches through an interface field of a frozen holder, so the caller cannot see which conformer answers. The caller writes its copy and the frozen holder's array is unchanged.
```maxon
typealias Digit = int(0 to 9)

typealias Digits = Array with Digit

interface Parted
	function part() returns Digits
end 'Parted'

type Shelf implements Parted
	var items as Digits

	static function create() returns Self
		return Self{items: Digits.create(0)}
	end 'create'

	function part() returns Digits
		return self.items.clone()
	end 'part'
end 'Shelf'

type Cabinet
	var parted as Parted

	static function create() returns Self
		return Self{parted: Shelf.create()}
	end 'create'
end 'Cabinet'

function through(c Cabinet) returns Digits
	return c.parted.part()
end 'through'

function main() returns ExitCode
	let c = freeze(Cabinet.create())
	var d = through(c)
	d.push(1)
	print("{d.count()} {through(c).count()}\n")
	return 0
end 'main'
```
```stdout
1 0
```
```exitcode
0
```

<!-- test: a-conformer-declared-mutable-self-reached-through-a-frozen-holder-is-not-writable -->
```maxon
typealias Digit = int(0 to 9)

typealias Digits = Array with Digit

interface Parted
	function part(mutates self) returns Digits
end 'Parted'

type Shelf implements Parted
	var items as Digits

	static function create() returns Self
		return Self{items: Digits.create(0)}
	end 'create'

	function part(mutates self) returns Digits
		return self.items.clone()
	end 'part'
end 'Shelf'

type Cabinet
	var parted as Parted

	static function create() returns Self
		return Self{parted: Shelf.create()}
	end 'create'
end 'Cabinet'

function main() returns ExitCode
	let c = freeze(Cabinet.create())
	var d = c.parted.part()
	d.push(1)
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/settled-results-through-merges/a-conformer-declared-mutable-self-reached-through-a-frozen-holder-is-not-writable.maxon:32:12: 'c.parted' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```
