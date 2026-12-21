---
feature: unsigned-bounds-guard
status: experimental
keywords: [optimizer, codegen, bounds, index, unsigned, guard, array, negative]
category: codegen
---
# One unsigned compare is the whole bounds guard

## Documentation

A bounds test asks two questions — *"is the index below zero?"* and *"is it at or above the
length?"* — and the IR's `bounds index, length else failure` asks both as ONE unsigned compare, at every array read and
write, and in the entries of the buffer surface (`get`, `set`, `remove` and `swap`).

Asked SIGNED they would be two compares and an `or`. Asked UNSIGNED they are ONE, because a negative index reinterpreted
as unsigned is larger than any non-negative length: on x64 it is `cmp` and `jae`, the standard bounds-check idiom,
and every other target compares the same two words as unsigned. What lets the compiler say it is the signedness a
compare carries.

### ⛔⛔ THE PRECONDITION IS `length >= 0`, AND IT IS THE WHOLE CORRECTNESS ARGUMENT

For a NEGATIVE limit the two readings are OPPOSITE rather than merely different. Signed, every index
is `>= length`, so the guard refuses EVERYTHING. Unsigned, the limit reads as enormous, so the guard
ADMITS everything — an out-of-bounds heap read or write with no diagnostic at all. So a length is never negative: every
writer of a length publishes a non-negative one, and the two that take the number from the user refuse a negative one first.

### ⛔⛔ A NEGATIVE INDEX IS A HUGE ONE

**This row's subject is an index that a signed reading calls negative arriving at the guard.** `ElementIndex` is
`int(0 to u64.max)`, so a negative `Int` is no index: a constant `-1` is `E3005` at compile time, and a computed one
fails at the cast to `ElementIndex` before any access is made (`a-runtime-negative-index-is-refused`). What a
negative wraps to is an index, though: `-1` is `u64.max` and `i64.min` is `2^63`, and those reach the guard of
`get`, `set`, `remove` and `swap` on the buffer surface (`.managed`) as plain arguments. That is why every case below
that needs one is written on it, and why those cases compile as library-tier sources (`<!-- tier: stdlib -->`).

⚠ **A negative and its wrapped pattern meet DIFFERENT doors, and that difference is itself pinned**, by
`a-negative-cannot-reach-the-array-door-and-its-wrapped-pattern-is-refused-at-the-buffer`: one program holding both,
so nothing can quietly move one to match the other.

### The closed-end twin moves with it, and its overflow guard survives

A POSITION BETWEEN elements is bounded by `[0, length]`, because
one-past-the-end is a legal place to stand. A window
end such as `slice`'s is such a position: `stop == length` is legal and `stop == length + 1` is not.

### ⛔ WHAT THE SIGNED READING WOULD ADMIT

Read signed, an index with the top bit set is negative, and a negative limit or an overflowed window end reads as far
below the length: the guard admits what it should refuse. The cases below that hold such an index
(`an-index-with-the-sign-bit-set-is-refused`, `the-two-extreme-indices-are-refused`,
`an-empty-container-refuses-every-index`, the buffer half of
`a-negative-cannot-reach-the-array-door-and-its-wrapped-pattern-is-refused-at-the-buffer`, and
`a-byte-strided-element-is-guarded-the-same-way`) are the ones that notice. The two that hold only in-range indices,
`the-last-element-is-in-and-the-length-is-not` and `one-past-the-end-is-a-legal-slice-window-and-one-more-is-not`,
are the ones on which both readings agree.

## Tests

<!-- test: an-index-with-the-sign-bit-set-is-refused -->
<!-- tier: stdlib -->
⭐ **THE CONTROL FOR THE WHOLE ROW.** The unsigned rewrite is only equivalent because the index a negative number
wraps to sits ABOVE the length: `-1` is `u64.max` and `-2` is `u64.max - 1` as an `ElementIndex`. Write the
compare signed and those read as negative, the guard admits them, and `buffer + index·8` addresses the word BEFORE
the buffer. All FOUR entries through the one guard are checked — `get`, `set`, `remove` and `swap` — and the array
is read back afterwards, through the `Array` surface at non-negative indices, so an admitted write is a wrong
answer rather than a silent pass.

⚠ **Written on the BUFFER surface because that is where an index of that size is a plain argument** — see the ⛔⛔
section above. `a.count()` and `a.get(0)` read the SAME record the buffer members wrote through, so "nothing was
touched" is still checked against the array the program actually holds.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(10)
	a.push(20)
	a.push(30)
	// ⚠ The `otherwise` value is NOT 0. An admitted out-of-bounds read returns whatever word sits
	// before the buffer, and 0 is a value it could plausibly hold — a fallback the read can collide
	// with is a case that would pass under the very rewrite it exists to refuse.
	if (try a.managed.get(18446744073709551615) otherwise -5) != -5 'wrappedGet'
		return 1
	end 'wrappedGet'
	if (try a.managed.remove(18446744073709551615) otherwise -5) != -5 'wrappedRemove'
		return 2
	end 'wrappedRemove'
	try a.managed.swap(18446744073709551615, 0) otherwise 'wrappedSwap'
		try a.managed.set(18446744073709551615, value: 99) otherwise 'wrappedSet'
			if (try a.managed.get(18446744073709551614) otherwise -5) != -5 'wrappedGetAgain'
				return 3
			end 'wrappedGetAgain'
			// Nothing above may have touched the array.
			if a.count() != 3 'countUnchanged'
				return 4
			end 'countUnchanged'
			if a.get(0) != 10 'firstUnchanged'
				return 5
			end 'firstUnchanged'
			if a.get(2) != 30 'lastUnchanged'
				return 6
			end 'lastUnchanged'
			return 0
		end 'wrappedSet'
		// The `set` was supposed to throw.
		return 7
	end 'wrappedSwap'
	// The `swap` was supposed to throw.
	return 8
end 'main'
```
```exitcode
0
```

<!-- test: a-runtime-negative-index-is-refused -->
<!-- tier: stdlib -->
⭐⭐ **THE SECOND CONTROL: THE NEGATIVE THAT IS COMPUTED.** A negative `Int` derived from `count()` is no
`ElementIndex`: the cast fails into the `otherwise`, so no negative reaches the guard, while the in-range read and the
index at the length still go through it. Every access is negative by a different amount, and the array is read back so
an admitted one is a wrong answer.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function readAt(a IntArray, i Int) returns Int
	return try a.managed.get(try i as ElementIndex otherwise return -7) otherwise -7
end 'readAt'

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(11)
	a.push(22)
	a.push(33)
	let n = a.count() as Int
	if readAt(a, i: -n) != -7 'minusCount'
		return 1
	end 'minusCount'
	if readAt(a, i: -n - 1) != -7 'belowThat'
		return 2
	end 'belowThat'
	if readAt(a, i: 1 - n) != -7 'minusTwo'
		return 3
	end 'minusTwo'
	if readAt(a, i: n - 1) != 33 'lastStillReadable'
		return 4
	end 'lastStillReadable'
	if readAt(a, i: n) != -7 'atLength'
		return 5
	end 'atLength'
	if a.count() != 3 'countUnchanged'
		return 6
	end 'countUnchanged'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: the-two-extreme-indices-are-refused -->
<!-- tier: stdlib -->
`i64.max` and `2^63` — the two ends of the index space that a signed reading treats most differently from the
unsigned one. `i64.max` is enormous under BOTH readings; `2^63` is `i64.min` as a signed word, the most negative
value, and above every length a buffer can have. Both must be refused, and both are held in a `let` so nothing
writes them in the access itself.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(1)
	a.push(2)
	let top = 9223372036854775807
	let bottom = 9223372036854775808
	if (try a.managed.get(top) otherwise -5) != -5 'topGet'
		return 1
	end 'topGet'
	if (try a.managed.get(bottom) otherwise -5) != -5 'bottomGet'
		return 2
	end 'bottomGet'
	if (try a.managed.remove(bottom) otherwise -5) != -5 'bottomRemove'
		return 3
	end 'bottomRemove'
	if a.count() != 2 'countUnchanged'
		return 4
	end 'countUnchanged'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: an-empty-container-refuses-every-index -->
<!-- tier: stdlib -->
`length == 0` is the edge where the unsigned compare has nothing to admit: `index >=u 0` is TRUE for
every index there is, including 0 itself. Read through a container that has been filled and then
cleared as well as one that was never filled, because `clear` publishes the 0 through a different
writer than `create` does.

⚠ **`managed.get` is bounded by the LENGTH, not the capacity** — the cleared container keeps the
capacity its two pushes bought, so if the buffer read were capacity-bounded this case would admit
index 0 and go red for a reason that has nothing to do with signedness.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function probe(a IntArray) returns Int
	var hits = 0 as Int
	if (try a.managed.get(0) otherwise -1) != -1 'zero'
		hits = hits + 1
	end 'zero'
	if (try a.managed.get(1) otherwise -1) != -1 'one'
		hits = hits + 1
	end 'one'
	if (try a.managed.get(18446744073709551615) otherwise -1) != -1 'wrapped'
		hits = hits + 1
	end 'wrapped'
	return hits
end 'probe'

function main() returns ExitCode
	var fresh = IntArray.create(0)
	if probe(fresh) != 0 'freshAdmittedSomething'
		return 1
	end 'freshAdmittedSomething'
	var emptied = IntArray.create(0)
	emptied.push(7)
	emptied.push(8)
	emptied.clear()
	if emptied.count() != 0 'clearedCount'
		return 2
	end 'clearedCount'
	if probe(emptied) != 0 'clearedAdmittedSomething'
		return 3
	end 'clearedAdmittedSomething'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: the-last-element-is-in-and-the-length-is-not -->
The half-open end itself: `length - 1` is the last legal index, `length` is the first illegal one and
`length + 1` is past it. `jae` is what puts the boundary exactly there — `ja` would admit `length`,
which is the mistake the closed-end twin below exists to make deliberately.

⚠ This one stays on the `Array` surface, and it is the case that says why the others could not: every
index in it is NON-NEGATIVE, so `ElementIndex`'s lower bound has nothing to refuse and the access
reaches the bounds guard exactly as it always did. The surface a case is written on is decided by
whether it needs a negative, not by preference.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var a = IntArray.create(0)
	for i in 0 upto 5 'seed'
		a.push(i * 10)
	end 'seed'
	let n = a.count()
	if (try a.get(n - 1) otherwise -1) != 40 'lastIn'
		return 1
	end 'lastIn'
	if (try a.get(n) otherwise -1) != -1 'lengthOut'
		return 2
	end 'lengthOut'
	if (try a.get(n + 1) otherwise -1) != -1 'pastLengthOut'
		return 3
	end 'pastLengthOut'
	// The same three through the WRITE entry, which shares the guard.
	try a.set(n - 1, value: 44) otherwise 'lastInWrite'
		return 4
	end 'lastInWrite'
	try a.set(n, value: 55) otherwise 'lengthOutWrite'
		if (try a.get(n - 1) otherwise -1) != 44 'writeLanded'
			return 5
		end 'writeLanded'
		if a.count() != 5 'countUnchanged'
			return 6
		end 'countUnchanged'
		return 0
	end 'lengthOutWrite'
	// The out-of-range `set` was supposed to throw.
	return 7
end 'main'
```
```exitcode
0
```

<!-- test: a-negative-cannot-reach-the-array-door-and-its-wrapped-pattern-is-refused-at-the-buffer -->
<!-- tier: stdlib -->
⭐⭐ **THE TWO WAYS TO MEET A NEGATIVE, IN ONE PROGRAM.** A negative `Int` is no index: the cast to `ElementIndex`
fails into its `try`, so the array door is never reached with it. The pattern a negative wraps to, `u64.max`, IS an
`ElementIndex`, and it is refused by the buffer's guard as a catchable `indexOutOfBounds`. Both halves are in one
`main` so that moving either toward the other reddens this case rather than quietly rewriting what the row means.

⚠ Both indices are laundered through a call so neither is a foldable constant: written as a literal the negative is
`E3005` at COMPILE time and this case would have no runtime behaviour to pin at all.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function launder(n Int) returns Int
	return n
end 'launder'

function launderIndex(n ElementIndex) returns ElementIndex
	return n
end 'launderIndex'

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(10)
	a.push(20)
	a.push(30)
	// The wrapped pattern at the BUFFER: caught, and the program keeps running.
	if (try a.managed.get(launderIndex(18446744073709551615)) otherwise -5) != -5 'bufferThrows'
		return 1
	end 'bufferThrows'
	if a.count() != 3 'countUnchanged'
		return 2
	end 'countUnchanged'
	// The negative itself: the cast fails, so no index is ever made.
	let index = try launder(-1) as ElementIndex otherwise return 99
	let value = try a.get(index) otherwise return 98
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
99
```

<!-- test: one-past-the-end-is-a-legal-slice-window-and-one-more-is-not -->
<!-- tier: stdlib -->
The CLOSED-end twin: a window end is a POSITION BETWEEN elements, so `stop == length` is legal — a window may reach the
length exactly — and `stop == length + 1` is not. `slice`'s window end reaches the guard that says so.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var a = IntArray.create(0)
	for _ in 0 upto 4 'seed'
		a.push(0)
	end 'seed'
	// stop == length: the window reaches the end exactly, and applies.
	let whole = try a.managed.slice(0, 4) otherwise 'wholeErr'
		return 1
	end 'wholeErr'
	if whole.length() != 4 'wholeShort'
		return 2
	end 'wholeShort'
	// stop == length + 1: one element past, refused.
	_ = try a.managed.slice(1, 5) otherwise 'pastEnd'
		if a.count() != 4 'countUnchanged'
			return 3
		end 'countUnchanged'
		return 0
	end 'pastEnd'
	// The past-the-end window was supposed to throw.
	return 4
end 'main'
```
```exitcode
0
```

<!-- test: a-send-window-whose-end-wraps-is-refused-and-sends-nothing -->
<!-- tier: stdlib -->
A window of bytes is a start and a count, and its end is `start + count`. For two unsigned operands that sum can wrap past `u64.max` into a small number that lies inside the buffer, so the test is `start <= length and count <= length - start`, which has no sum. `__ManagedSocket.sendFrom` takes a window of a byte buffer: the window `(1, u64.max)` of a three-byte buffer would end at 0 if the sum were taken, and is refused with `bufferOutOfBounds` before any byte is sent. The next window `(1, 2)` is inside the buffer and is sent, and the peer reads exactly those two bytes, so the refused window sent nothing.
```maxon
function windowRefused(mutates client __ManagedSocket, bytes __ManagedMemory with Byte, offset BytePos, count BytePos) returns bool
	try client.sendFrom(bytes, offset: offset, count: count) otherwise (e) 'refused'
		match e 'why'
			bufferOutOfBounds then return true
			default panic("not a window refusal")
		end 'why'
	end 'refused'
	return false
end 'windowRefused'

function main() returns ExitCode
	let loopback = "127.0.0.1".toByteArray()
	var listener = try __ManagedSocket.bindListener(loopback.managed, port: 0) otherwise panic("bind")
	let port = try listener.boundPort() otherwise panic("port")
	var client = try __ManagedSocket.tcpConnect(loopback.managed, port: port) otherwise panic("connect")
	var peer = try listener.accept() otherwise panic("accept")
	let bytes = "abc".toByteArray()

	print("wrapping window refused: {windowRefused(client, bytes: bytes.managed, offset: 1, count: u64.max)}\n")
	print("inner window refused: {windowRefused(client, bytes: bytes.managed, offset: 1, count: 2)}\n")

	var arrived = ByteArray.create(0)
	arrived.reserve(16)
	let got = try peer.recv(arrived.managed, most: 16) otherwise panic("recv")
	print("peer read {got}\n")

	try client.close() otherwise ignore
	try peer.close() otherwise ignore
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
wrapping window refused: true
inner window refused: false
peer read 2
```
```exitcode
0
```


<!-- test: a-byte-strided-element-is-guarded-the-same-way -->
<!-- tier: stdlib -->
The other single-op arm. A `ByteArray` and every String element are read at a stride of one byte, where an `Array` of
words strides eight: a rewrite that reached only the word stride would leave every byte element with the signed guard.

**What this case pins is the STRIDE — that the byte arm has a guard of this family at all — not a
mnemonic.**
```maxon
typealias Byte = int(0 to 255)

typealias Bytes = Array with Byte

function main() returns ExitCode
	var b = Bytes.create(0)
	b.push(1)
	b.push(2)
	b.push(3)
	if (try b.managed.get(18446744073709551615) otherwise 200) != 200 'wrapped'
		return 1
	end 'wrapped'
	if (try b.managed.get(3) otherwise 200) != 200 'atLength'
		return 2
	end 'atLength'
	if (try b.managed.get(2) otherwise 200) != 3 'lastIn'
		return 3
	end 'lastIn'
	try b.managed.set(18446744073709551615, value: 9) otherwise 'wrappedSet'
		if b.get(0) != 1 'firstUnchanged'
			return 4
		end 'firstUnchanged'
		return 0
	end 'wrappedSet'
	// The wrapped `set` was supposed to throw.
	return 5
end 'main'
```
```exitcode
0
```
