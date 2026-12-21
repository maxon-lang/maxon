---
feature: loop-unswitching
status: experimental
keywords: [optimizer, codegen, loop, unswitching, versioning, invariant, alias, managed-memory, licm]
category: codegen
---
# A guard the loop asks once

## Documentation

`unswitchInvariantGuards` is a Std-tier pass that runs after `loopInvariantCodeMotion`. A natural
loop whose conditional branches test values that do not change inside the loop is VERSIONED: the
preheader evaluates those conditions once, a fast copy of the loop has every such branch folded to the
arm on which the refusal is false (the arms that cannot be reached are dropped from the copy), and the
original loop stays as the slow version for the entries where a condition is false. The loads those
conditions and the copy's body read are hoisted out of the copy, so its body is call-free but for the
one arm a bound failure reaches.

### The shape it exists for

`InlineManagedPrimitives` puts three SHAPE guards in front of every inlined `set` — the buffer is
this record's (`capacity@16 ≥ 0`), it exists (`buffer@0 ≠ 0`), and nobody is viewing it (the
buffer's refcount word is 0) — and reloads `length@8` and `buffer@0` for every access. Inside a loop
none of those facts can change: an element store writes a buffer, which holds no record field;
`__managed_get` writes nothing; and `__managed_set` writes the header only through a
copy-on-write detach whose precondition is exactly that one of the three guards FAILED. So a loop
that enters with the three guards true keeps them true — the detach the guards protect against can
never fire — and every header load in the loop is invariant. The pass states the two facts it rests on
where the runtime owns them (`elementStoreCannotAliasARecordField`, `managedCalleeHeaderEffect`) and
re-derives nothing.

### What the pass refuses, and why

- **A call whose effect on a record the runtime does not describe** — `push`, `resize`, `slice`,
  `clone`, `retain`, any user call. Such a loop is left alone. The callee table is what refuses a `push`
  the inliner left a call (`ir-specs/loop-unswitching.md`, `a-loop-pushing-onto-a-record-it-just-created-stays-unversioned`);
  an expanded `push` also carries the next refusal.
- **A store that is not an element store** — an expanded `push`'s write of `length@8` is one, and its slow
  arm still calls `push` (`a-loop-that-pushes-stays-unversioned`) — or a loop-defined value read past the loop in a block no
  single exit dominates (a `break 'outer'` that carries a value out of two loops at once), or a
  loop-defined OP RESULT — a hoisted load, a computed value — read after the loop in either mode.
  The copy would need SSA the pass does not rebuild in this version; a loop whose exits carry nothing
  out may have several.
- **A loop with no invariant guard.** Nothing to version.

The slow version is not a fallback for a rare shape: a loop over a slice VIEW enters it, and the
view's first write detaches in the runtime exactly as before (`a-view-detaches-on-its-first-write`).

⚠ A green case here proves nothing on its own — the fast and slow versions compute the same thing.
The evidence is the emitted code (`--emit-ir`) of the first two cases (the guards and the header loads before
the loop, a body of bound check + store and bound check + load), which nothing in the suite pins, and the CONTROLS below, which put
every path the rewrite touches under a value the program reads back: the slow version's detach, an
out-of-bounds fallback taken inside the fast version, a loop-defined value read after the loop, a
value carried out through two loops at once, a hoisted load read after its loop, and the refusal of two names for one array. The callee table's `push` entry is pinned by the emitted code of
`ir-specs/loop-unswitching.md`, because the cases here cannot see it: an expanded `push`'s own length store
refuses its loop whatever the table says.

## Tests

<!-- test: a-store-loop-carries-its-shape-guards-outside -->
The shape the pass was opened for. In `fill`'s emitted code (`--emit-ir`) the ownership, buffer and sharing tests and
the `length@8`/`buffer@0` loads sit before the loop header; the body is the unsigned bound check and
the store.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function fill(mutates a WordArray, n Count)
	for i in 0 upto n 'each'
		try a.set(i, value: try (i * 3 + 1) as Word otherwise panic("out of range")) otherwise panic("fill: i < n = a.count()")
	end 'each'
end 'fill'

function main() returns ExitCode
	var a = WordArray.create(0)
	a.resize(5)
	fill(a, n: 5)
	var seen = 0 as Word
	for v in a 'check'
		seen = try seen + v otherwise panic("out of range")
	end 'check'
	if seen != 35 'sum'
		return 1
	end 'sum'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-read-loop-hoists-its-header-loads -->
The read mirror. `total`'s loop has no guard to version but its `__managed_get` slow arm is a call,
which kept plain LICM out; here the length and the buffer are read once before the loop and the body
is the bound check and the element load.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function total(a WordArray, n Count) returns Word
	var t = 0 as Word
	for i in 0 upto n 'sum'
		t = try t + (try a.get(i) otherwise panic("total: i < n = a.count()")) otherwise panic("out of range")
	end 'sum'
	return t
end 'total'

function main() returns ExitCode
	var a = WordArray.create(0)
	for i in 0 upto 6 'seed'
		a.push(i * i)
	end 'seed'
	if total(a, n: 6) != 55 'sum'
		return 1
	end 'sum'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-view-detaches-on-its-first-write -->
Control for the slow version. `b` is a slice of `a`, sharing its buffer, so `b`'s sharing guard is
false on entry and the loop runs the slow version: the first write detaches, `b` gets its own buffer,
and `a` is untouched. A fast version entered here would write through the sharing.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function overwrite(mutates b WordArray, n Count)
	for i in 0 upto n 'each'
		try b.set(i, value: try (100 + i) as Word otherwise panic("out of range")) otherwise panic("overwrite: i < n = b.count()")
	end 'each'
end 'overwrite'

function main() returns ExitCode
	var a = WordArray.create(0)
	for i in 0 upto 4 'seed'
		a.push(i)
	end 'seed'
	var b = try a.slice(0, endIndex: 4).toArray() otherwise panic("main: 0..4 is within a")
	overwrite(b, n: 4)
	var sumA = 0 as Word
	for v in a 'readA'
		sumA = try sumA + v otherwise panic("out of range")
	end 'readA'
	var sumB = 0 as Word
	for v in b 'readB'
		sumB = try sumB + v otherwise panic("out of range")
	end 'readB'
	if sumA != 6 'aUntouched'
		return 1
	end 'aUntouched'
	if sumB != 406 'bRewritten'
		return 2
	end 'bRewritten'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-loop-that-pushes-stays-unversioned -->
Control for the expanded `push`. The push is inlined: its fast arm writes `length@8`, which is not an
element store, and its slow arm calls `__managed_push`, whose effect is `unknown` because it may grow
the buffer. Either refuses the loop; the emitted code (`--emit-ir`) holds one copy of the loop and no
`__us_test` block. The array holds an element on entry and every iteration reads slot 0 after its push:
were the loop hoisted, the hoisted buffer would be the one a growing `push` frees, and the read would
follow a stale pointer. The callee table alone is pinned by the unexpanded shape in
`ir-specs/loop-unswitching.md`.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function grow(mutates a WordArray, n Count) returns Word
	var t = 0 as Word
	for i in 0 upto n 'each'
		a.push(try i as Word otherwise panic("out of range"))
		t = try t + (a.get(0)) otherwise panic("out of range")
	end 'each'
	return t
end 'grow'

function main() returns ExitCode
	var a = WordArray.create(0)
	a.push(7)
	if grow(a, n: 40) != 280 'sum'
		return 1
	end 'sum'
	if a.count() != 41 'count'
		return 2
	end 'count'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: an-out-of-bounds-fallback-keeps-the-fast-loop-going -->
Control for the one arm the fast version keeps. Indices past the end reach the slow arm through the
bound check; `__managed_get` and `__managed_set` write nothing on that path, the fallbacks are taken,
and the loop continues with its hoisted length and buffer still true.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function walk(mutates a WordArray, n Count) returns Word
	var t = 0 as Word
	for i in 0 upto n 'each'
		t = try t + (try a.get(i) otherwise 99) otherwise panic("out of range")
		try a.set(i, value: try (i * 2) as Word otherwise panic("out of range")) otherwise ignore
	end 'each'
	return t
end 'walk'

function main() returns ExitCode
	var a = WordArray.create(0)
	for i in 0 upto 5 'seed'
		a.push(i)
	end 'seed'
	if walk(a, n: 9) != 406 'sum'
		return 1
	end 'sum'
	var seen = 0 as Word
	for v in a 'check'
		seen = try seen + v otherwise panic("out of range")
	end 'check'
	if seen != 20 'rewritten'
		return 2
	end 'rewritten'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-loop-defined-value-is-still-live-after-the-loop -->
Control for the exit phi. `last` is assigned inside the loop and read after it, so both versions must
hand it to the exit block through one block argument.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function lastDoubled(mutates a WordArray, n Count) returns Word
	var last = -1 as Word
	for i in 0 upto n 'each'
		let v = try a.get(i) otherwise panic("lastDoubled: i < n = a.count()")
		try a.set(i, value: try v * 2 otherwise panic("out of range")) otherwise panic("lastDoubled: i < n = a.count()")
		last = try v * 2 otherwise panic("out of range")
	end 'each'
	return last
end 'lastDoubled'

function main() returns ExitCode
	var a = WordArray.create(0)
	for i in 0 upto 4 'seed'
		a.push(i + 1)
	end 'seed'
	if lastDoubled(a, n: 4) != 8 'last'
		return 1
	end 'last'
	if lastDoubled(a, n: 0) != -1 'untouched'
		return 2
	end 'untouched'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-value-carried-out-of-two-loops-is-left-alone -->
Control for the exit rule. The outer loop `push`es, so it is refused; the inner loop `set`s and is a
candidate — but `found` is assigned inside it and read only after BOTH loops, past a `break 'outer'`
that leaves the inner loop through the outer's exit, so no single exit of the inner loop dominates
its reader and the inner loop is refused too. Behaviour is pinned; the emitted code (`--emit-ir`) holds one copy, and nothing in the suite pins that.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function firstBigRow(mutates rows WordArray, width Count, limit Word) returns Word
	var found = -1 as Word
	var r = 0 as Word
	while r < limit 'outer'
		rows.push(try r * 10 otherwise panic("out of range"))
		for c in 0 upto width 'inner'
			let v = try rows.get(c) otherwise panic("firstBigRow: c < width <= rows.count()")
			try rows.set(c, value: try v + 1 otherwise panic("out of range")) otherwise panic("firstBigRow: c < width <= rows.count()")
			if v > 25 'hit'
				found = try r * 100 + (c as Word) otherwise panic("out of range")
				break 'outer'
			end 'hit'
		end 'inner'
		r = r + 1
	end 'outer'
	return found
end 'firstBigRow'

function main() returns ExitCode
	var rows = WordArray.create(0)
	for _ in 0 upto 3 'seed'
		rows.push(20)
	end 'seed'
	if firstBigRow(rows, width: 3, limit: 10) != 600 'row'
		return 1
	end 'row'
	if rows.count() != 10 'grown'
		return 2
	end 'grown'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-hoisted-load-read-after-the-loop-is-refused -->
Control for the hoist-only mode. `last` is `a.count()`, an inlined header load the pass would hoist
in place, and it is read after the loop: `elimTrivialBlockArgs` has already folded the one-edge exit
phi onto the load itself, so the reader outside the loop names the loop's own op. Hoisting it would
leave that reader with a value nothing defines on its path; the loop is refused and the program
answers 506.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function tally(a WordArray) returns Word
	var t = 0 as Word
	var last = 0 as Count
	var i = 0 as ElementIndex
	while true 'l'
		t = try t + (try a.get(i) otherwise 0) otherwise panic("out of range")
		last = a.count()
		if i >= 2 'stop'
			break
		end 'stop'
		i = i + 1
	end 'l'
	return try (last as Word) * 100 + t otherwise panic("out of range")
end 'tally'

function main() returns ExitCode
	var a = WordArray.create(0)
	a.push(1)
	a.push(2)
	a.push(3)
	a.push(4)
	a.push(5)
	if tally(a) != 506 'sum'
		return 1
	end 'sum'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.two-names-for-one-array-are-refused -->
Aliasing is refused: `a` handed to `crossWrite` as both its `mutates` array and its borrowed `b` would give the callee one array under two names, so a length or buffer read through one name could not be relied on after a write through the other (E3186).
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function crossWrite(mutates a WordArray, b WordArray, n Count) returns Word
	var t = 0 as Word
	for i in 0 upto n 'each'
		let v = try (i + 10) as Word otherwise panic("crossWrite: i + 10 fits")
		try a.set(i, value: v) otherwise panic("crossWrite: i < n")
		t = try t + (try b.get(i) otherwise panic("crossWrite: i < n")) otherwise panic("out of range")
	end 'each'
	return t
end 'crossWrite'

function main() returns ExitCode
	var a = WordArray.create(0)
	a.resize(4)
	if crossWrite(a, b: a, n: 4) != 46 'sum'
		return 1
	end 'sum'
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:19:22: 'a' and 'a' overlap, and 'a' is passed mutates, so the callee would reach one place through two names; pass separate values, or pass a copy of the borrowed one: 'a.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```
