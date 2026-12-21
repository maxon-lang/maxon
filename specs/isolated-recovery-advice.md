---
feature: isolated-recovery-advice
status: stable
keywords: [borrow, lent, bind, exchange, clone, E3900]
category: semantics
---
# E3900 names the way out for the position it refuses

## Documentation

A part of a lent record is borrowed: the caller still owns it. Moving it into a variable, or handing it to `exchange` as the value that goes into a slot, would leave two names for one value, so each is `E3900`, and the message names the ways out for that position: `.clone()` for a copy of its own or, to keep one value, passing it `mutates` to what changes it or taking it `consumes` and handing it back.

## Tests

<!-- test: error.a-part-of-a-lent-record-bound-to-a-variable-is-refused -->
`held` is a variable that would name the lent record's own cell, so it is written and returned as if it were the caller's to give: the cell is borrowed and cannot be moved into the variable.

```maxon
typealias Tally = int(0 to u64.max)

type Cell
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Cell'

type Source
	export var cell as Cell

	static function create() returns Self
		return Self{cell: Cell.create(1)}
	end 'create'
end 'Source'

function viaLocal(source Source) returns Cell
	var held = source.cell
	held.n = 3
	return held
end 'viaLocal'

function main() returns ExitCode
	let source = Source.create()
	let got = viaLocal(source)
	print("{got.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:21:20: 'source.cell' is borrowed, not owned, so it cannot be moved into variable 'held'; use 'source.cell.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-part-of-a-lent-record-is-not-the-value-of-an-exchange -->
The value an `exchange` puts into the slot is moved there, so the lent record's own cell is refused as that value: the slot and the record would name one cell.

```maxon
typealias Tally = int(0 to u64.max)

type Cell
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Cell'

type Source
	export var cell as Cell

	static function create() returns Self
		return Self{cell: Cell.create(1)}
	end 'create'
end 'Source'

type Slot
	export var held as Cell

	static function create() returns Self
		return Self{held: Cell.create(0)}
	end 'create'
end 'Slot'

function viaSwapOfAField(mutates slot Slot, source Source) returns Cell
	return exchange(slot.held, value: source.cell)
end 'viaSwapOfAField'

function main() returns ExitCode
	var slot = Slot.create()
	let source = Source.create()
	let old = viaSwapOfAField(slot, source: source)
	print("{old.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:29:43: 'source.cell' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'source.cell.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```
