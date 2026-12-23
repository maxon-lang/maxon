---
feature: slot
status: experimental
keywords: [slot, cell, optional, holder, fill, take, held, noncopyable, generic]
category: collections
---

# `Cell with T` holds at most one value

## Documentation

`Cell with T` is a named place that holds one `T` or none; this spec calls it a slot. `Cell.create(name)` makes an empty
slot; `fill(item)` puts a value in, `held()` lends the value, `take()` moves it out, `replace(item)` fills it whether or
not it was full, and `clear()` empties it. `replace` and `clear` need a `T` that implements `Droppable`. `isEmpty()` and
`isFull()` answer which. `fill` on a full slot and `held` or `take` on an empty one stop the program with a panic that
names the slot and the library file, `Cell.maxon`. `T` is any type, a noncopyable one included: `fill` and `take` move
it, and `held` lends it, so a binding of the lent value reads it and cannot change it (E2013).

## Tests

## Tests

<!-- test: a-slot-is-filled-read-and-taken -->
A slot starts empty, `fill` fills it, `held` reads without emptying, and `take` moves the value out and leaves it empty.
```maxon
typealias Tally = int(0 to 1024)

type Job
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Job'

typealias JobSlot = Cell with Job

function main() returns ExitCode
	var slot = JobSlot.create("jobs")
	print("{slot.isEmpty()} {slot.isFull()}\n")
	slot.fill(Job.create(3))
	print("{slot.isEmpty()} {slot.isFull()} {slot.held().n}\n")
	let job = slot.take()
	print("{job.n} {slot.isEmpty()}\n")
	return 0
end 'main'
```
```stdout
true false
false true 3
3 true
```
```exitcode
0
```

<!-- test: replace-and-clear-empty-or-refill-a-slot -->
`replace` fills a full slot with the new value and fills an empty one, and `clear` empties a slot that is full or already empty.
```maxon
typealias Tally = int(0 to 1024)

typealias TallySlot = Cell with Tally

function main() returns ExitCode
	var slot = TallySlot.create("tally")
	slot.replace(1)
	slot.replace(2)
	print("{slot.held()}\n")
	slot.clear()
	slot.clear()
	print("{slot.isEmpty()}\n")
	return 0
end 'main'
```
```stdout
2
true
```
```exitcode
0
```

<!-- test: a-slot-holds-a-unique-value-and-moves-it-out -->
A noncopyable value is moved into the slot by `fill` and out of it by `take`.
```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias TokenSlot = Cell with Token

function main() returns ExitCode
	var slot = TokenSlot.create("tokens")
	slot.fill(Token.create(5))
	print("{slot.held().n}\n")
	let token = slot.take()
	print("{token.n} {slot.isEmpty()}\n")
	return 0
end 'main'
```
```stdout
5
5 true
```
```exitcode
0
```

<!-- test: a-slot-is-a-field-of-a-record -->
A slot is an ordinary value, so a record can hold one in a field and fill and empty it through the record.
```maxon
typealias Tally = int(0 to 1024)

typealias TallySlot = Cell with Tally

type Mailbox
	export var letter as TallySlot

	static function create() returns Self
		return Self{letter: TallySlot.create("Mailbox.letter")}
	end 'create'
end 'Mailbox'

function main() returns ExitCode
	var box = Mailbox.create()
	box.letter.fill(9)
	print("{box.letter.take()} {box.letter.isEmpty()}\n")
	return 0
end 'main'
```
```stdout
9 true
```
```exitcode
0
```

<!-- test: filling-a-full-slot-panics-naming-the-slot -->
`fill` does not replace: a second `fill` stops the program with a panic that names the slot.
```maxon
typealias Tally = int(0 to 1024)

typealias TallySlot = Cell with Tally

function main() returns ExitCode
	var slot = TallySlot.create("totals")
	slot.fill(1)
	slot.fill(2)
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at Cell.maxon:29: Cell 'totals' is already full
Stack trace:
  in (stdlib.collections.cell::Cell with Tally=int(0 to 1024)).fill
  in export::main
```

<!-- test: taking-from-an-empty-slot-panics-naming-the-slot -->
`take` on an empty slot stops the program with a panic that names the slot.
```maxon
typealias Tally = int(0 to 1024)

typealias TallySlot = Cell with Tally

function main() returns ExitCode
	var slot = TallySlot.create("totals")
	print("{slot.take()}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at Cell.maxon:51: Cell 'totals' is empty
Stack trace:
  in (stdlib.collections.cell::Cell with Tally=int(0 to 1024)).take
  in export::main
```

<!-- test: reading-an-empty-slot-panics-naming-the-slot -->
`held` on an empty slot stops the program with a panic that names the slot.
```maxon
typealias Tally = int(0 to 1024)

typealias TallySlot = Cell with Tally

function main() returns ExitCode
	let slot = TallySlot.create("totals")
	print("{slot.held()}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at Cell.maxon:46: Cell 'totals' is empty
Stack trace:
  in (stdlib.collections.cell::Cell with Tally=int(0 to 1024)).held
  in export::main
```

<!-- test: error.a-container-lends-a-noncopyable-element-it-keeps-and-a-binding-of-it-cannot-change-it -->
`Cell.held`, `List.first` and `Map.get` hand back an element the container goes on owning, so a noncopyable one is read through the call: a `let` reads it, and a `var` bound to it cannot change it (E2013), because the container still owns the one value and the token cannot be copied. `take` and `removeFirst` move the element out and the caller owns it.
```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias TokenSlot = Cell with Token

typealias TokenList = List with Token

typealias TokenMap = Map with (Tally, Token)

function fromSlot(slot TokenSlot) returns Tally
	var held = slot.held()
	held.n = 9
	return held.n
end 'fromSlot'

function fromList(list TokenList) returns Tally
	let head = try list.first() otherwise panic("empty")
	return head.n
end 'fromList'

function fromMap(map TokenMap) returns Tally
	let found = try map.get(1) otherwise panic("absent")
	return found.n
end 'fromMap'

function main() returns ExitCode
	var slot = TokenSlot.create("tokens")
	slot.fill(Token.create(5))
	var list = TokenList.create()
	list.append(Token.create(6))
	var map = TokenMap.create()
	map.upsert(1, value: Token.create(7))
	print("{slot.held().n} {fromSlot(slot)} {fromList(list)} {fromMap(map)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:20:2: 'held' borrows part of what the call it is bound to lends from and cannot be changed; 'Token' cannot be copied ('Token' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
```

<!-- test: a-unique-element-read-through-a-container-call-and-a-moved-out-one-both-run -->
`held().n` reads the slot's token in place, and `take` and `removeFirst` hand the caller the token itself, so it is bound and the container is empty afterwards.
```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias TokenSlot = Cell with Token

typealias TokenList = List with Token

function main() returns ExitCode
	var slot = TokenSlot.create("tokens")
	slot.fill(Token.create(5))
	print("{slot.held().n}\n")
	let taken = slot.take()
	print("{taken.n} {slot.isEmpty()}\n")
	var list = TokenList.create()
	list.append(Token.create(6))
	let head = try list.removeFirst() otherwise panic("empty")
	print("{head.n}\n")
	return 0
end 'main'
```
```stdout
5
5 true
6
```
```exitcode
0
```
