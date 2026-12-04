---
feature: generic-hash-table-regalloc
status: experimental
keywords: [register-allocator, e5001, false-positive, generics, witness-table, forced-bracket, hall, rule-3]
category: register-allocator
---

# A constrained generic's hidden parameters must not raise E5001

## Documentation

A FALSE `E5001` is the worst bug this compiler can have, and a constrained generic body is where
the register allocator most easily produces one — because such a body holds values the author
never wrote and cannot delete.

`type Tbl uses Key where Key is Hashable and Equatable` compiles to methods carrying **hidden
parameters**: a layout descriptor for `Key`, plus one witness-table pointer per constraint. A
method that forwards them to another method of the same instance keeps them live across everything
in between — including a loop. They are then indistinguishable, to the pressure analysis, from the
author's own values, and they push the loop's working set over the pool.

That is exactly RULE 3's case (`docs/internals/register-allocation.md`): *no
compiler-introduced value may ever appear in an `E5001` blocking set*, because an agent told to
delete a value that is not in its source cannot converge. The design's answer for a dictionary
parameter is stated there too — *"under a forced bracket it simply spills around the call and
blocks nothing."*

### What would refuse it: the ranking, not the rule

`peakOutranks` places every FULL-POOL overflow above every CONFINED one, so while any op overflows
its own pool no confined rank can be the function's peak. At a full-pool peak the only relief is a
COLD split — a value idle across the whole region — and a hidden parameter forwarded to a call
*inside* the loop is not idle. `chooseVictim` returns `none`, and on the ranking alone the driver
would refuse.

But the values at that peak are **also confined**: 14 of the 16 are live across a method call in
the same loop, so the ABI allows them only the 5 callee-saved registers. Hall's condition is
violated there by nine. The program cannot compile without ~9 forced brackets — the ABI decides
that, not the allocator — and once they are emitted the full-pool peak is gone. **Refusing at the
full-pool peak would measure the loop's working set before the ABI has finished shrinking it.**

`SplitLiveRanges.confinedOverflowAtPeak` handles that: where a full-pool peak has no relievable
value, Hall is asked once at that same op, and a witness that is a PROPER SUBSET of the file's pool
names a confinement the forced bracket relieves at any loop depth. A witness equal to the whole
pool is the pigeonhole restated — the loop genuinely wants more registers than exist — and E5001
stands, byte for byte. Every committed `E5001` case is a loop with no call in it, so nothing in it
is confined and nothing there moves.

## Tests

<!-- test: generic-hash-table-regalloc.rehash-loop-forwards-hidden-parameters -->
<!-- skip: language difference: no tier grows an array of an element that has no zero value with resize, since a grown slot holds no element and an array has no empty slot below its count, where maxon's library may (README, Where it differs from Maxon: `resize` of an array whose element may have no zero value) -->
<!-- tier: stdlib -->
The reproducer, and the reason this file exists. `Tbl.grow`'s rehash loop holds 16 GPR values at
one op against a pool of 14; two of them are the `Hashable` and `Equatable` witness parameters,
forwarded to `insertAtSlot` inside the loop, and a third is a `try` call's compiler-synthetic error
flag. None is deletable by the author.

The error flag resolves to no source span at all, so an `E5001` naming it would not merely be a false
refusal — it would PANIC, in `defRangeOf`'s RULE 3 backstop.

`grow()` on an empty table takes the `newCapacity == 0` arm, so the loop body never executes: the
subject here is the ALLOCATION, and the two accessors pin that the function still did its work.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Cap = int(0 to u64.max) implements ElementIndex

enum SlotState
	Empty
	Occupied
	Deleted
end 'SlotState'

type Tbl uses Key where Key implements Hashable and Equatable
	typealias KeyArray = Array with Key
	typealias ValueArray = Array with Integer
	typealias StateArray = Array with SlotState
	typealias HashSlotArray = Array with HashValue
	var keys as KeyArray
	var values as ValueArray
	var states as StateArray
	var hashes as HashSlotArray
	var count = 0 as Cap
	var capacity = 0 as Cap

	static function create() returns Self
		return Self{keys: KeyArray{}, values: ValueArray{}, states: StateArray{}, hashes: HashSlotArray{}}
	end 'create'

	function slots() returns Cap
		return capacity
	end 'slots'

	function entries() returns Cap
		return count
	end 'entries'

	function insertAtSlot(slotIndex Cap, key Key, value Integer, hash HashValue)
		try keys.set(slotIndex, value: key) otherwise panic("k")
		try values.set(slotIndex, value: value) otherwise panic("v")
		try states.set(slotIndex, value: SlotState.Occupied) otherwise panic("s")
		try hashes.set(slotIndex, value: hash) otherwise panic("h")
		count = count + 1
	end 'insertAtSlot'

	function grow()
		let oldCapacity = capacity
		var newCapacity = oldCapacity * 2
		if newCapacity == 0 'handle_zero'
			newCapacity = 16
		end 'handle_zero'
		let newKeys = KeyArray{}
		newKeys.resize(newCapacity)
		let newValues = ValueArray{}
		newValues.resize(newCapacity)
		let newStates = StateArray{}
		newStates.resize(newCapacity)
		let newHashes = HashSlotArray{}
		newHashes.resize(newCapacity)
		let oldKeys = keys
		let oldValues = values
		let oldStates = states
		let oldHashes = hashes
		keys = newKeys
		values = newValues
		states = newStates
		hashes = newHashes
		capacity = newCapacity
		count = 0
		let mask = (newCapacity - 1) as HashValue
		for i in 0 upto oldCapacity 'rehash'
			let state = try oldStates.get(i) otherwise SlotState.Empty
			let isOccupied = match state 'so1'
				Occupied gives true
				Empty gives false
				Deleted gives false
			end 'so1'
			if isOccupied 'occupied'
				let key = try oldKeys.get(i) otherwise 'skip_key'
					continue
				end 'skip_key'
				let value = try oldValues.get(i) otherwise 'skip_val'
					continue
				end 'skip_val'
				let hash = try oldHashes.get(i) otherwise 'skip_hash'
					continue
				end 'skip_hash'
				var index = spreadHash(hash) and mask
				var currentState = try states.get(index as ElementIndex) otherwise SlotState.Empty
				var isNotEmpty = match currentState 'ns1'
					Empty gives false
					Occupied gives true
					Deleted gives true
				end 'ns1'
				while isNotEmpty 'find_slot'
					index = (index + 1) and mask
					currentState = try states.get(index as ElementIndex) otherwise SlotState.Empty
					isNotEmpty = match currentState 'ns2'
						Empty gives false
						Occupied gives true
						Deleted gives true
					end 'ns2'
				end 'find_slot'
				insertAtSlot(index as Cap, key: key, value: value, hash: hash)
			end 'occupied'
		end 'rehash'
	end 'grow'
end 'Tbl'

typealias T = Tbl with String

function main() returns ExitCode
	let t = T.create()
	t.grow()
	if t.slots() != 16 'wrongCapacity'
		return 90
	end 'wrongCapacity'
	if t.entries() != 0 'wrongCount'
		return 91
	end 'wrongCount'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: generic-hash-table-regalloc.witness-dispatch-inside-a-pressured-loop -->
The same shape with the loop actually RUNNING, so the brackets it emits are gated on an
ANSWER rather than on a compile. Twelve accumulators, the loop counter, `key`, and both witness
parameters are nineteen values live at once inside a loop that calls `bump` every iteration — five
more than the pool of 14. Every one of them is live across that
call, so all nineteen are confined to the five callee-saved registers and the forced bracket is the
placement the ABI already chose.

⚠ The witness dispatches are INSIDE the loop deliberately. Moved outside it, `key` and both
witnesses are defined and used at loop depth 0, the ordinary cold split relieves them, and the case
stops testing anything: the same program with `key.hash()` after the loop compiles
byte-identically with and without `confinedOverflowAtPeak`.

`a1..a12` start at `1..12`; each gains `bump(i) + key.hash()` = `(i + 1) + 5` for `i = 0,1,2`, i.e.
`+21`. So they end at `22..33`, summing to 330.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntKey = int(0 to u32.max)

function bump(x Integer) returns Integer
	return try x + 1 otherwise panic("out of range")
end 'bump'

type Mixer uses T where T implements Hashable and Equatable
	var base as Integer

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'

	function mix(key T) returns Integer
		var a1 = try base + 1 otherwise panic("out of range")
		var a2 = try base + 2 otherwise panic("out of range")
		var a3 = try base + 3 otherwise panic("out of range")
		var a4 = try base + 4 otherwise panic("out of range")
		var a5 = try base + 5 otherwise panic("out of range")
		var a6 = try base + 6 otherwise panic("out of range")
		var a7 = try base + 7 otherwise panic("out of range")
		var a8 = try base + 8 otherwise panic("out of range")
		var a9 = try base + 9 otherwise panic("out of range")
		var a10 = try base + 10 otherwise panic("out of range")
		var a11 = try base + 11 otherwise panic("out of range")
		var a12 = try base + 12 otherwise panic("out of range")
		var i = 0 as Integer
		while i < 3 'loop'
			let d = bump(i)
			let h = key.hash()
			var step = d
			if key.equals(key) 'sameKey'
				step = try d + (h as Integer) otherwise panic("out of range")
			end 'sameKey'
			a1 = try a1 + step otherwise panic("out of range")
			a2 = try a2 + step otherwise panic("out of range")
			a3 = try a3 + step otherwise panic("out of range")
			a4 = try a4 + step otherwise panic("out of range")
			a5 = try a5 + step otherwise panic("out of range")
			a6 = try a6 + step otherwise panic("out of range")
			a7 = try a7 + step otherwise panic("out of range")
			a8 = try a8 + step otherwise panic("out of range")
			a9 = try a9 + step otherwise panic("out of range")
			a10 = try a10 + step otherwise panic("out of range")
			a11 = try a11 + step otherwise panic("out of range")
			a12 = try a12 + step otherwise panic("out of range")
			i = i + 1
		end 'loop'
		return try a1 + a2 + a3 + a4 + a5 + a6 + a7 + a8 + a9 + a10 + a11 + a12 otherwise panic("out of range")
	end 'mix'
end 'Mixer'

typealias IntMixer = Mixer with IntKey

function main() returns ExitCode
	let m = IntMixer.create(0)
	if m.mix(5 as IntKey) != 330 'wrongSum'
		return 90
	end 'wrongSum'
	return 0
end 'main'
```
```exitcode
0
```
