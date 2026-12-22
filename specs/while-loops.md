---
feature: while-loops
status: selfhosted
keywords: [while, loop, iteration, control flow, break, continue]
category: control-flow
---

# While Loops

## Documentation

Execute a block repeatedly while a condition is true:

```maxon
while <condition> 'identifier'
	<statements>
end 'identifier'
```

Lowering — a BACKWARD-branching CFG. The current block becomes the
PREHEADER and branches unconditionally into a fresh HEADER. The header re-evaluates
the condition (a comparison, fused into `cmp`+`jcc` exactly as an `if` — see
`specs/comparison-operators.md`) and takes a two-way branch to the BODY or the
EXIT. The body ends with a BACK-EDGE branch to the header; `break` branches to the
exit, `continue` to the header. Intra-function backward `jmp`/`jcc` rel32 are patched
by `resolveBlockJumps`, the same path forward `if` jumps use.

On-the-fly SSA carries each mutable variable through the header as a **phi**
(block-arg); a loop-carried var whose update feeds only the back-edge coalesces to a
single register (no move), while a var also read inside the loop (an induction
variable) keeps a distinct register and an explicit phi-elimination move. A bare
boolean condition is accepted too. `while true` has no test: its header is the
first block of the body, and only a `break` branches to the EXIT.

## Tests

<!-- test: while-loops.zero-iterations -->
```maxon
function main() returns ExitCode
	var x = 10 as FullRangeInt
	while x < 5 'loop'
		x = x + 1
	end 'loop'
	return x
end 'main'
```
```exitcode
10
```

<!-- test: while-loops.continue -->
```maxon
function main() returns ExitCode
	var sum = 0 as FullRangeInt
	var i = 0 as FullRangeInt
	while i < 5 'loop'
		i = i + 1
		if i == 3 'skip'
			continue
		end 'skip'
		sum = try sum + i otherwise panic("out of range")
	end 'loop'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
12
```


<!-- test: while-loops.sequential-loops -->
Two loops one after another, each with its own counter. The second loop's blocks are reachable
only after the first loop's exit, so nothing from one is live in the other. `i0` counts to 3 and
`i1` counts to 3, so `3 + 3 = 6`.
```maxon
function big(n Integer) returns Integer
	var i0 = 0 as Integer
	while i0 < n 'L0'
		i0 = i0 + 1
	end 'L0'
	var i1 = 0 as Integer
	while i1 < n 'L1'
		i1 = i1 + 1
	end 'L1'
	return try i0 + i1 otherwise panic("out of range")
end 'big'

function main() returns ExitCode
	return try big(3) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
6
```

<!-- test: while-loops.sequential-loops-across-a-call -->
**A register-allocator regression test, and the reason it exists is worth stating.** Two sequential
loops, each CALLING a function and each carrying an accumulator, plus a `total` that is live ACROSS
both loops. Every loop-carried value here is live across a call, so it is forbidden all nine
caller-saved registers and can only live in one of the **five callee-saved** ones — while `total`,
which merely passes through, is not.

An allocator whose biased coloring honours a copy hint that hands a **callee-saved** register to a
value that does not need one dies on exactly this shape (`chooseRegister: no free register`): a value
that can live *nowhere else* then finds none. Five values needing the five
scarce registers is a perfect fit — it is only reachable if nothing wastes one. This is the case the
chordal-exactness argument does NOT cover: with forbidden sets the problem is LIST colouring, which is
NP-hard, so protecting the scarce class is a MITIGATION and not an exactness rule — the residue it
cannot prevent is repaired by `SplitDriver.repairAtExhaustion`. (`HallCondition.hallVerdictAt`'s
header carries that argument and is the one place it is made.)

`work(x) = x + 1`, so each loop adds `1+2+3 = 6` to its accumulator over three iterations:
`a = 1 + 6 = 7`, `b = 1 + 6 = 7`, and `total = 0 + 7 + 7 = 14`.
```maxon
function work(x Integer) returns Integer
	return try x + 1 otherwise panic("out of range")
end 'work'

function big(n Integer) returns Integer
	var total = 0 as Integer
	var a = 1 as Integer
	var i0 = 0 as Integer
	while i0 < n 'L0'
		let r = work(i0)
		a = try a + r otherwise panic("out of range")
		i0 = i0 + 1
	end 'L0'
	total = total + a
	var b = 1 as Integer
	var i1 = 0 as Integer
	while i1 < n 'L1'
		let s = work(i1)
		b = try b + s otherwise panic("out of range")
		i1 = i1 + 1
	end 'L1'
	total = try total + b otherwise panic("out of range")
	return total
end 'big'

function main() returns ExitCode
	return try big(3) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
14
```

<!-- test: while-loops.sequential-loops-dead-phis -->
**The false-`E5001` regression test.** Two sequential loops, each calling a function, each carrying
SIX accumulators — and the first loop's accumulators are DEAD by the time the second loop starts.

Unpruned, this shape is rejected outright: *"17 values must be held in registers at once inside this
loop, but only 14 registers are available"*, with the first loop's accumulators ranked first among
the values to delete — described as **"used 0 times in the loop"**, which is the tell. They are not
used in that loop. They are not used anywhere. The real working set is **9**.

The cause is in the front end, not the allocator. On-the-fly SSA must mint a loop header's phis
BEFORE it parses the body, so it mints one per mutable var IN SCOPE — and a phi for a var the loop
never touches is SELF-SUSTAINING: the back edge passes it to itself, so it *has* a use, and liveness
holds it live around the entire loop. Seven of them (six accumulators plus the first loop's counter)
inflate `maxlive` by seven, the splitter force-spills them around the second loop's call — a store AND
a reload every iteration, for values nothing reads — and past 14 the compiler would raise `E5001`
against a program that fits the machine comfortably. `pruneDeadBlockArgs` deletes them.

**A false `E5001` is the worst bug this compiler can have** (it sends an author to restructure code
that was fine, and can break an agent's convergence loop), so this test is a gate on the whole
contract, not on one loop shape.

`work(x) = x + 1`, so each loop adds `1+2+3 = 6` to each of its accumulators over three iterations.
Per loop the accumulators start at `1..6` and finish at `7..12`, summing to `21 + 36 = 57`; two
loops give `total = 114`.
```maxon
function work(x Integer) returns Integer
	return try x + 1 otherwise panic("out of range")
end 'work'

function big(n Integer) returns Integer
	var total = 0 as Integer
	var a0 = 1 as Integer
	var a1 = 2 as Integer
	var a2 = 3 as Integer
	var a3 = 4 as Integer
	var a4 = 5 as Integer
	var a5 = 6 as Integer
	var i0 = 0 as Integer
	while i0 < n 'L0'
		let r = work(i0)
		a0 = try a0 + r otherwise panic("out of range")
		a1 = try a1 + r otherwise panic("out of range")
		a2 = try a2 + r otherwise panic("out of range")
		a3 = try a3 + r otherwise panic("out of range")
		a4 = try a4 + r otherwise panic("out of range")
		a5 = try a5 + r otherwise panic("out of range")
		i0 = i0 + 1
	end 'L0'
	total = try total + a0 + a1 + a2 + a3 + a4 + a5 otherwise panic("out of range")
	var b0 = 1 as Integer
	var b1 = 2 as Integer
	var b2 = 3 as Integer
	var b3 = 4 as Integer
	var b4 = 5 as Integer
	var b5 = 6 as Integer
	var i1 = 0 as Integer
	while i1 < n 'L1'
		let s = work(i1)
		b0 = try b0 + s otherwise panic("out of range")
		b1 = try b1 + s otherwise panic("out of range")
		b2 = try b2 + s otherwise panic("out of range")
		b3 = try b3 + s otherwise panic("out of range")
		b4 = try b4 + s otherwise panic("out of range")
		b5 = try b5 + s otherwise panic("out of range")
		i1 = i1 + 1
	end 'L1'
	total = try total + b0 + b1 + b2 + b3 + b4 + b5 otherwise panic("out of range")
	return total
end 'big'

function main() returns ExitCode
	return try big(3) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
114
```


<!-- test: while-loops.break -->
```maxon
function main() returns ExitCode
	var x = 5 as FullRangeInt
	while true 'loop'
		x = try x + 2 otherwise panic("out of range")
		if x == 11 'check'
			break
		end 'check'
	end 'loop'
	return x
end 'main'
```
```exitcode
11
```


<!-- test: while-loops.basic -->
```maxon
function main() returns ExitCode
	var x = 5 as FullRangeInt
	var i = 3 as FullRangeInt
	while i > 0 'loop'
		x = try x + 2 otherwise panic("out of range")
		i = i - 1
		if i == 0 'check'
			break
		end 'check'
	end 'loop'
	return try x as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
11
```

<!-- test: while-loops.carried-var-assigned-only-inside-an-if -->
**The guard on WHEN a loop-header phi is minted, and it is a wrong-answer test, not a crash test.**

A loop carries a phi only for the mutable vars its body ASSIGNS (`Parser.parseWhileStatement` reads
them off the tokens). The tempting way to compute that set is *lazily* — mint the phi at the var's
first mention while parsing the body — and this program is why that is **unsound**.

`parseIfStatement` snapshots every mutable var's value into a local `ValueId` array *before* it parses
the then-branch. Here that snapshot is taken while `x` still has no phi, so it captures `x`'s
**pre-loop** value. A phi minted later, when `x = 2` is finally reached, is invisible to it — and the
`if`'s false edge would then carry `1` into the merge, resetting `x` on every iteration where `i != 1`.
The loop would return **1**. The snapshot lives on the parser's call stack, so nothing can retroactively
patch it; **minting eagerly, before the body is parsed, is what makes every snapshot inside it true.**

`x` becomes 2 on the iteration `i == 1` and must STAY 2 through `i == 2`.
```maxon
function main() returns ExitCode
	var x = 1 as FullRangeInt
	var i = 0 as FullRangeInt
	while i < 3 'l'
		if i == 1 'b'
			x = 2
		end 'b'
		i = i + 1
	end 'l'
	return try x as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: while-loops.loop-reads-a-var-it-never-assigns -->
**A var the loop READS but never ASSIGNS gets no phi at all — and that is correct, not a shortcut.**

Its value cannot change across iterations, so its pre-loop definition **dominates** the header and the
read binds it directly. (This is why the carried set is keyed on *assignments* rather than *mentions*:
once minting is eager, a read needs no phi to be correct.)

`limit` is 6, so the loop runs 6 times adding 6 each: `acc = 36`.
```maxon
function main() returns ExitCode
	var limit = 0 as FullRangeInt
	limit = 6
	var i = 0 as FullRangeInt
	var acc = 0 as FullRangeInt
	while i < limit 'l'
		acc = try acc + limit otherwise panic("out of range")
		i = i + 1
	end 'l'
	return try acc as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
36
```

<!-- test: while-loops.inner-declaration-shadows-a-carried-var -->
**The token scan OVER-approximates, on purpose, and this is the case that proves it is harmless.**

The inner `var t` shadows the outer one, and at token level `t =` is indistinguishable from a
reassignment — so the OUTER `t` is given a header phi it does not need. That is the safe direction: a
surplus phi is φ(preheader: v, back-edge: v), which `elimTrivialBlockArgs` folds away and biased coloring
would coalesce regardless. A MISSING phi would be a silent miscompile, so the scan is built to err this
way and never the other.

The outer `t` is never written INSIDE THE LOOP, so it must still be 100. (Its `t = 100` one line above
the loop is what keeps it a `var` at all: a `var` nothing ever assigns is E3077, and this case needs it to
be a `var` to be given the surplus phi at all.)
```maxon
function main() returns ExitCode
	var t = 0 as FullRangeInt
	t = 100
	var i = 0 as FullRangeInt
	while i < 3 'l'
		var t = 0 as FullRangeInt
		t = i + 1
		i = try i + t otherwise panic("out of range")
	end 'l'
	return t
end 'main'
```
```exitcode
100
```

<!-- test: while-loops.loop-carried-var-narrower-than-its-update -->
**A loop-carried var whose declared width differs from a value assigned into it — a wasm codegen
regression test.** `r` is seeded from an `ExitCode` value (a narrow ranged int) but is then assigned
the loop counter `i` inside the loop. int→int width changes carry NO IR conversion op (the
value just flows), so `r`'s header phi and the `i` an edge assigns it end up different WIDTHS. The
register backends never notice — every value sits in a 64-bit register — but wasm's typed locals do:
the phi-edge copy must coerce, exactly as a `return` or a call argument does. Without the coercion the
emitted core module fails validation (`type mismatch: expected i64, found i32`); the native hosts, and
this run, all return 2 (`r` follows `i` = 0,1,2, stopping when `i` reaches 3).
```maxon
function firstExit() returns ExitCode
	return 0
end 'firstExit'

function pick() returns ExitCode
	var r = firstExit()
	for i in 0 upto 3 'lp'
		r = i
	end 'lp'
	return r
end 'pick'

function main() returns ExitCode
	return pick()
end 'main'
```
```exitcode
2
```


<!-- test: nested-control -->
```maxon
function main() returns ExitCode
	var result = 0 as FullRangeInt
	var i = 0 as FullRangeInt
	while i < 3 'outer'
		var j = 0 as FullRangeInt
		while j < 3 'inner'
			if (i + j) mod 2 == 0 'even'
				result = try result + 1 otherwise panic("out of range")
			end 'even'
			j = j + 1
		end 'inner'
		i = i + 1
	end 'outer'
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: while-loops.counter-survives-a-narrow-ranged-neighbour -->
A loop counter must survive a NARROW RANGED local allocated next to it.

Each variable gets a stack slot, and the slot has to hold the widest access made to it. A local whose
type is a narrow ranged int (`SlotTally` below is `int(0 to 16)`, and the arithmetic over it stays
narrow) must not get a FOUR-byte slot while the stores and loads reaching it are EIGHT bytes wide — the
overrun would land on whatever is allocated next to it. Here that neighbour is `pass`, the loop counter:
every iteration would reset it, `pass < 2` would never go false, and the loop would run forever.

The guard turns that into a distinguishable exit code rather than a hang, so the case fails loudly
instead of timing out. `99` means the counter was corrupted; `2` is the two passes the loop owes.
```maxon
typealias SlotTally = int(0 to 16)

enum Pair
	first
	second
end 'Pair'

function liveCount(both bool) returns SlotTally
	var n = 0 as SlotTally
	for c in Pair.allCases 'walk'
		if c == Pair.first or both 'live'
			n = try n + 1 otherwise panic("out of range")
		end 'live'
	end 'walk'
	return n
end 'liveCount'

function main() returns ExitCode
	let scaled = 2 * (liveCount(false) + 1)
	let seed = 10 + scaled
	var guard = 0 as SlotTally
	var pass = 0 as SlotTally
	while pass < 2 'passes'
		var running = try seed as SlotTally otherwise panic("out of range")
		for c in Pair.allCases 'inner'
			if c == Pair.first 'one'
				running = try running + 1 otherwise panic("out of range")
			end 'one'
		end 'inner'
		// ⚠ `running` is NARROW-typed, so it takes a 4-byte store while this read is 8 bytes wide — the
		// high half is slot padding. Checking it here means that padding can never be depended on
		// SILENTLY: if it is ever non-zero this case says 98 instead of quietly computing the right
		// answer. (Measured: exactly one variable in the whole bootstrap suite has this store/load
		// width pair, and it is this one.)
		if running != 15 'paddingLeakedIn'
			return 98
		end 'paddingLeakedIn'
		guard = try guard + 1 otherwise panic("out of range")
		pass = pass + 1
		if guard > 10 'runaway'
			return 99
		end 'runaway'
	end 'passes'
	return pass
end 'main'
```
```exitcode
2
```

<!-- test: error.mismatched-while-end-label -->
A label written after `end` must repeat the loop's opening label.
```maxon
function main() returns ExitCode
	var i = 0 as FullRangeInt
	while i < 3 'count'
		i = i + 1
	end 'loop'
	return i
end 'main'
```
```maxoncstderr
error E2008: <fragment>:6:2: Mismatched end label: expected 'count', got 'loop'
```

<!-- test: while-loops.carried-value-written-more-often-than-bindings-in-scope -->
The loop assigns `total` three times and `step` once, with only two mutable bindings in scope, so there are more writes in the loop than bindings to carry. Both names are still carried round the loop and the sum reads 24.

```maxon
function main() returns ExitCode
	var total = 0 as FullRangeInt
	var step = 0 as FullRangeInt
	while step < 4 'steps'
		total = try total + 1 otherwise panic("out of range")
		total = try total + 2 otherwise panic("out of range")
		total = try total + 3 otherwise panic("out of range")
		step = step + 1
	end 'steps'
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
24
```

<!-- test: while-loops.a-match-expression-over-several-lines-in-the-condition -->
A `match` expression written over several lines inside the brackets of a `while` condition keeps its arms and its `end` on lines of their own, and the condition goes on after the bracket that closes it: the loop runs while the counter is below five and the gate the counter selects is open, so it stops at three.
```maxon
enum Gate
	open
	shut
end 'Gate'

function gate(n FullRangeInt) returns Gate
	if n < 3 then return Gate.open
	return Gate.shut
end 'gate'

function main() returns ExitCode
	var i = 0 as FullRangeInt
	while i < 5 and (match gate(i) 'm'
		open gives true
		shut gives false
	end 'm') 'trips'
		i = i + 1
	end 'trips'
	print("{i}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: while-loops.a-condition-that-is-a-match-expression-over-several-lines -->
A `while` condition that is a parenthesised `match` expression whose arms stand on lines of their own, as the whole of the condition.
```maxon
enum Gate
	open
	shut
end 'Gate'

function gate(n FullRangeInt) returns Gate
	if n < 4 then return Gate.open
	return Gate.shut
end 'gate'

function main() returns ExitCode
	var i = 0 as FullRangeInt
	while (match gate(i) 'm'
		open gives true
		shut gives false
	end 'm') 'trips'
		i = try i + 1 otherwise panic("out of range")
	end 'trips'
	print("{i}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4
```
