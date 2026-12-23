---
feature: generic-hash-table-regalloc
status: experimental
keywords: [register-allocator, generics, witness-table, loop, spill]
category: register-allocator
---

# A constrained generic with a loop of many live values compiles and runs

## Documentation

A method of a constrained generic type, `type Tbl uses Key where Key implements Hashable and Equatable`, takes the key's
hashing and equality as parameters the author never wrote, and a method that forwards them to another method of the same
instance keeps them live across everything in between, a loop included. They count with the author's own values when the
loop's working set is larger than the registers the target has: the values spill around the calls, and the program compiles
and runs. No register shortage refuses a program.

Both cases are such a loop: a table's rehash, whose `try` call adds a value the author cannot delete, and a mixer whose
twelve accumulators, counter, key and the two forwarded parameters are live across a call on every iteration.

## Tests

<!-- test: generic-hash-table-regalloc.rehash-loop-forwards-hidden-parameters -->
<!-- tier: stdlib -->
`Tbl.grow`'s rehash loop holds more values at one operation than the target has registers: two of them are the `Hashable` and `Equatable` parameters forwarded to `insertAtSlot` inside the loop, and another is a `try` call's error flag. None is deletable by the author. `grow()` on an empty table takes the `newCapacity == 0` arm, so the loop body never executes: the subject is the allocation, and the two accessors check that the function still did its work. The table keeps a filler key, since an array of a type parameter is grown with `growFilled`, never with `resize`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Cap = int(0 to u64.max) implements ElementIndex

enum SlotState
	Empty
	Occupied
	Deleted
end 'SlotState'

type Tbl uses Key where Key implements Hashable and Equatable and Copyable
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
	let filler as Key

	static function create(filler Key) returns Self
		return Self{keys: KeyArray{}, values: ValueArray{}, states: StateArray{}, hashes: HashSlotArray{}, filler: filler.clone()}
	end 'create'

	function slots() returns Cap
		return capacity
	end 'slots'

	function entries() returns Cap
		return count
	end 'entries'

	function insertAtSlot(mutates self, slotIndex Cap, key Key, value Integer, hash HashValue)
		try keys.set(slotIndex, value: key.clone()) otherwise panic("k")
		try values.set(slotIndex, value: value) otherwise panic("v")
		try states.set(slotIndex, value: SlotState.Occupied) otherwise panic("s")
		try hashes.set(slotIndex, value: hash) otherwise panic("h")
		count = try count + 1 otherwise panic("out of range")
	end 'insertAtSlot'

	function grow(mutates self)
		let oldCapacity = capacity
		var newCapacity = try oldCapacity * 2 otherwise panic("out of range")
		if newCapacity == 0 'handle_zero'
			newCapacity = 16
		end 'handle_zero'
		var newKeys = KeyArray{}
		newKeys.growFilled(newCapacity, value: filler.clone())
		var newValues = ValueArray{}
		newValues.resize(newCapacity)
		var newStates = StateArray{}
		newStates.resize(newCapacity)
		var newHashes = HashSlotArray{}
		newHashes.resize(newCapacity)
		let oldKeys = keys.clone()
		let oldValues = values.clone()
		let oldStates = states.clone()
		let oldHashes = hashes.clone()
		keys = newKeys
		values = newValues
		states = newStates
		hashes = newHashes
		capacity = newCapacity
		count = 0
		let mask = try (newCapacity - 1) as HashValue otherwise panic("out of range")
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
	var t = T.create("")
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
The same shape with the loop actually running, so the answer is checked. Twelve accumulators, the loop counter, `key`, and both forwarded parameters are nineteen values live at once inside a loop that calls `bump` every iteration, more than the registers there are, and every one of them is live across that call. The dispatches on `key` are inside the loop deliberately: moved outside it, they are used at loop depth 0 and the program stops testing anything. `a1..a12` start at `1..12`; each gains `bump(i) + key.hash()` = `(i + 1) + h` for `i = 0,1,2`, `h` being the key's hash, so they sum to `150 + 36 * h`.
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
	let key = 5 as IntKey
	let h = key.hash() as Integer
	let sum = 150 + 36 * h
	if m.mix(key) != sum 'wrongSum'
		return 90
	end 'wrongSum'
	return 0
end 'main'
```
```exitcode
0
```
