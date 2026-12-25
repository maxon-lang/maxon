---
feature: regions-unique
status: experimental
keywords: [noncopyable, is noncopyable, move, clone, E3102, E3900, E3918]
category: semantics
---

# `type X is noncopyable`

## Documentation

A type declared `is noncopyable`, spelled after its name, is never cloned or aliased: `let b = a` moves it, so
reading `a` afterwards is E3102, and `clone()` is refused (E3918). A type with a noncopyable field is
noncopyable too, with no declaration, and gets no generated `clone()`. A value that is only borrowed (a plain
parameter, a loop's element, a match binding) cannot be moved out (E3900), a `cond`, a `match` expression or a
`try` that names noncopyable locals moves them, and `freeze` moves the value it freezes. The standard library's
`Promise` is noncopyable.

## Tests

<!-- test: unique-let-moves -->
`let second = first` moves the noncopyable ticket, so the read of `first` that follows is a use of a moved value.

```maxon
typealias Serial = int(0 to u64.max)

type Ticket is noncopyable
	export var serial as Serial

	static function create(serial Serial) returns Self
		return Self{serial: serial}
	end 'create'
end 'Ticket'

function main() returns ExitCode
	var first = Ticket.create(7)
	first.serial = 8
	let second = first
	let again = first.serial
	print("{second.serial} {again}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:16:14: use of moved value 'first': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: noncopyable-clone-refused -->
A noncopyable value has one owner, so `clone()` of it is refused.

```maxon
typealias Serial = int(0 to u64.max)

type Ticket is noncopyable
	export var serial as Serial

	static function create(serial Serial) returns Self
		return Self{serial: serial}
	end 'create'
end 'Ticket'

function main() returns ExitCode
	let ticket = Ticket.create(7)
	let copy = ticket.clone()
	print("{copy.serial}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3918: <fragment>:14:20: a value of 'Ticket' cannot be copied: 'Ticket' is declared 'is noncopyable'; remove 'is noncopyable' from 'Ticket' if its values can be copied, or move the value instead of copying it
```

<!-- test: holder-of-noncopyable-is-noncopyable -->
`Wallet` declares nothing, but its field holds a noncopyable `Ticket`, so `Wallet` is noncopyable too and cannot be cloned.

```maxon
typealias Serial = int(0 to u64.max)

type Ticket is noncopyable
	export var serial as Serial

	static function create(serial Serial) returns Self
		return Self{serial: serial}
	end 'create'
end 'Ticket'

type Wallet
	var ticket as Ticket

	static function create(serial Serial) returns Self
		return Self{ticket: Ticket.create(serial)}
	end 'create'

	function serial() returns Serial
		return self.ticket.serial
	end 'serial'
end 'Wallet'

function main() returns ExitCode
	let wallet = Wallet.create(7)
	let copy = wallet.clone()
	print("{copy.serial()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3918: <fragment>:26:20: a value of 'Wallet' cannot be copied: 'Wallet' holds 'Ticket' in its field 'ticket'; 'Ticket' is declared 'is noncopyable'; remove 'is noncopyable' from 'Ticket' if its values can be copied, or move the value instead of copying it
```


<!-- test: a-noncopyable-union-kept-by-a-call-while-its-match-binding-is-read-is-refused -->
The `filled` arm lends `slot` to its `token` binding, so handing `slot` to `keep`, which keeps it, is refused whatever the call reads of `token`.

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

typealias SlotArray = Array with Slot

function keep(consumes slot Slot, k Tally) returns Tally
	var kept = SlotArray.create(0)
	kept.push(slot)
	return k
end 'keep'

function main() returns ExitCode
	let slot = Slot.filled(Token.create(1), n: 2)
	match slot 'which'
		empty then print("empty\n")
		filled(token, n) then print("{keep(slot, k: token.n)} {n}\n")
	end 'which'
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:29:38: 'slot' is borrowed by a binding of an enclosing match on 'slot'; 'Slot' cannot be copied ('Slot' holds 'Token' in the payload 'token' of its case 'filled'; 'Token' is declared 'is noncopyable'), so change it after the match
```

<!-- test: a-match-binding-read-after-its-subject-is-moved-is-refused -->
The `filled` arm lends `slot` to its `token` binding, so handing `slot` to `keep`, which keeps it, is refused whatever the call reads of the payload binding `n`.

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

typealias SlotArray = Array with Slot

function keep(consumes slot Slot) returns Tally
	var kept = SlotArray.create(0)
	kept.push(slot)
	return 1
end 'keep'

function main() returns ExitCode
	let slot = Slot.filled(Token.create(1), n: 2)
	match slot 'which'
		empty then print("empty\n")
		filled(token, n) then print("{keep(slot)} {n} {token.n}\n")
	end 'which'
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:29:38: 'slot' is borrowed by a binding of an enclosing match on 'slot'; 'Slot' cannot be copied ('Slot' holds 'Token' in the payload 'token' of its case 'filled'; 'Token' is declared 'is noncopyable'), so change it after the match
```

<!-- test: a-unique-local-kept-by-a-call-is-refused-when-read-afterwards -->
`keep` stores its argument, which moves `ticket`, so reading it afterwards is a use of a moved value.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias TokenArray = Array with Token

function keep(consumes token Token) returns Tally
	var kept = TokenArray.create(0)
	kept.push(token)
	return 1
end 'keep'

function main() returns ExitCode
	let ticket = Token.create(1)
	let moved = keep(ticket)
	print("{moved} {ticket.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-unique-local-kept-by-a-call-is-refused-when-read-afterwards.maxon:23:18: use of moved value 'ticket': its ownership moved to parameter 'token'
```

<!-- test: a-unique-parameter-kept-by-a-call-is-refused-when-read-afterwards -->
A parameter is moved by a keeping call like any other name.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias TokenArray = Array with Token

function keep(consumes token Token) returns Tally
	var kept = TokenArray.create(0)
	kept.push(token)
	return 1
end 'keep'

function forward(consumes token Token) returns Tally
	let moved = keep(token)
	return try moved + token.n otherwise panic("out of range")
end 'forward'

function main() returns ExitCode
	let ticket = Token.create(1)
	print("{forward(ticket)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-unique-parameter-kept-by-a-call-is-refused-when-read-afterwards.maxon:22:21: use of moved value 'token': its ownership moved to parameter 'token'
```

<!-- test: a-noncopyable-parameter-pushed-twice-is-refused -->
A parameter the function itself keeps is moved by the first `push`, so the second reads a moved value.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias TokenArray = Array with Token

function keepTwice(consumes token Token, mutates shelf TokenArray)
	shelf.push(token)
	shelf.push(token)
end 'keepTwice'

function main() returns ExitCode
	var shelf = TokenArray.create(0)
	keepTwice(Token.create(1), shelf: shelf)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:16:13: use of moved value 'token': its ownership moved to parameter 'value'
```

<!-- test: a-unique-parameter-bound-to-a-second-name-twice-is-refused -->
`let first = token` moves a noncopyable parameter exactly as it moves a local, so `let second = token` reads a moved value.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

function rebind(consumes token Token) returns Tally
	let first = token
	let second = token
	return 1
end 'rebind'

function main() returns ExitCode
	let total = rebind(Token.create(1))
	print("{total}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:14:15: use of moved value 'token': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: a-lent-unique-parameter-rebound-reads-through-the-new-name -->
`let b = a` hands a lent noncopyable parameter to `b`, so `b` is the live name and reading it is legal.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function rebind(consumes a Tk)
	let b = a
	print("{b.n}\n")
end 'rebind'

function main() returns ExitCode
	rebind(Tk.create(7))
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: a-lent-unique-parameter-rebound-is-pushed-through-the-new-name -->
The new name of a rebound noncopyable parameter can be handed on, which moves it once more.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

typealias TkArray = Array with Tk

function rebind(consumes a Tk, mutates shelf TkArray)
	let b = a
	shelf.push(b)
end 'rebind'

function main() returns ExitCode
	var shelf = TkArray.create(0)
	rebind(Tk.create(7), shelf: shelf)
	print("{shelf.count()}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: a-lent-unique-parameter-read-after-its-rebind-is-refused -->
The new name is live, and the parameter it was taken from is not.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function rebind(consumes a Tk)
	let b = a
	print("{b.n} {a.n}\n")
end 'rebind'

function main() returns ExitCode
	rebind(Tk.create(7))
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:14:16: use of moved value 'a': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: a-lent-unique-parameter-rebound-twice-reads-through-the-last-name -->
Each rebind hands the value on, so the last name is the live one.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function rebind(consumes a Tk)
	let b = a
	let c = b
	print("{c.n}\n")
end 'rebind'

function main() returns ExitCode
	rebind(Tk.create(7))
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: a-unique-parameter-handed-to-a-mutable-parameter-stays-readable -->
Handing a noncopyable parameter to a `mutates` parameter lends it for the call, so the parameter is read again afterwards, including in the handler of the `try` that made the call.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'

	function peek() returns Tally
		return self.n
	end 'peek'
end 'Token'

enum Fault implements Error
	broken
end 'Fault'

interface Handler
	function handle(mutates token Token) throws Fault
end 'Handler'

type Quiet implements Handler
	static function create() returns Self
		return Self{}
	end 'create'

	function handle(mutates token Token) throws Fault
		print("{token.peek()}\n")
	end 'handle'
end 'Quiet'

function report(token Token, fault Fault) returns Tally
	print("{fault.name}\n")
	return token.peek()
end 'report'

function dispatch(mutates token Token, handler Handler) returns Tally
	try handler.handle(token) otherwise (fault) 'threw'
		return report(token, fault: fault)
	end 'threw'
	return token.peek()
end 'dispatch'

function main() returns ExitCode
	let quiet = Quiet.create()
	var token = Token.create(3)
	let total = dispatch(token, handler: quiet)
	print("{total}\n")
	return 0
end 'main'
```
```stdout
3
3
```

<!-- test: a-unique-local-kept-by-a-call-in-a-loop-is-refused-on-the-next-lap -->
The second lap hands `ticket` over again after the first lap moved it.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias TokenArray = Array with Token

function keep(consumes token Token) returns Tally
	var kept = TokenArray.create(0)
	kept.push(token)
	return 1
end 'keep'

function main() returns ExitCode
	let ticket = Token.create(1)
	var lap = 0 as Tally
	while lap < 2 'laps'
		let moved = keep(ticket)
		print("{moved}\n")
		lap = lap + 1
	end 'laps'
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-unique-local-kept-by-a-call-in-a-loop-is-refused-on-the-next-lap.maxon:24:20: use of moved value 'ticket': it was moved in an earlier iteration of this loop
```

<!-- test: a-let-unique-handed-to-a-keeping-parameter-moves -->
A `let` noncopyable handed to a keeping parameter moves into the call, and nothing reads it afterwards.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias TokenArray = Array with Token

function keep(consumes token Token) returns Tally
	var kept = TokenArray.create(0)
	kept.push(token)
	return 1
end 'keep'

function main() returns ExitCode
	let ticket = Token.create(1)
	let moved = keep(ticket)
	print("{moved}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: a-unique-local-lent-to-a-reading-parameter-stays-readable -->
`peek` only reads its parameter, so the call lends `ticket` and it is still readable.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

function peek(token Token) returns Tally
	return token.n
end 'peek'

function main() returns ExitCode
	let ticket = Token.create(1)
	let seen = peek(ticket)
	print("{seen} {ticket.n}\n")
	return 0
end 'main'
```
```stdout
1 1
```
```exitcode
0
```

<!-- test: a-unique-local-assigned-again-after-a-keeping-call-is-readable -->
The write gives `ticket` a new value, so the read after it is not of the moved one.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias TokenArray = Array with Token

function keep(consumes token Token) returns Tally
	var kept = TokenArray.create(0)
	kept.push(token)
	return 1
end 'keep'

function main() returns ExitCode
	var ticket = Token.create(1)
	let moved = keep(ticket)
	ticket = Token.create(2)
	print("{moved} {ticket.n}\n")
	return 0
end 'main'
```
```stdout
1 2
```
```exitcode
0
```

<!-- test: a-unique-union-arm-lent-to-a-reading-parameter-stays-readable -->
`peek` only reads, so the call moves nothing and the arm's `token` stays readable.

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

function peek(slot Slot, k Tally) returns Tally
	match slot 'which'
		empty then return k
		filled(token, n) then return try token.n + n + k otherwise panic("out of range")
	end 'which'
end 'peek'

function main() returns ExitCode
	let slot = Slot.filled(Token.create(1), n: 2)
	match slot 'which'
		empty then print("empty\n")
		filled(token, n) then print("{peek(slot, k: token.n)} {n} {token.n}\n")
	end 'which'
	return 0
end 'main'
```
```stdout
4 2 1
```
```exitcode
0
```

<!-- test: a-unique-union-kept-by-a-call-is-refused-when-matched-afterwards -->
`keep` stores the union, which moves `slot`, so matching it afterwards is a use of a moved value.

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

typealias SlotArray = Array with Slot

function keep(consumes slot Slot) returns Tally
	var kept = SlotArray.create(0)
	kept.push(slot)
	return 1
end 'keep'

function main() returns ExitCode
	let slot = Slot.filled(Token.create(1), n: 2)
	let moved = keep(slot)
	match slot 'which'
		empty then print("empty {moved}\n")
		filled(token, n) then print("{moved} {n} {token.n}\n")
	end 'which'
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-unique-union-kept-by-a-call-is-refused-when-matched-afterwards.maxon:28:8: use of moved value 'slot': its ownership moved to parameter 'slot'
```

<!-- test: a-noncopyable-field-handed-to-a-consuming-parameter-moves-it -->
`keep` consumes its argument, so handing it `holder.token` moves the token out of the holder's field.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

type Holder
	export var token as Token

	static function create(n Tally) returns Self
		return Self{token: Token.create(n)}
	end 'create'
end 'Holder'

typealias TokenArray = Array with Token

function keep(consumes token Token) returns Tally
	var kept = TokenArray.create(0)
	kept.push(token)
	return 1
end 'keep'

function main() returns ExitCode
	var holder = Holder.create(1)
	holder.token.n = 2
	let moved = keep(holder.token)
	print("{moved}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: a-noncopyable-element-read-handed-to-a-keeping-parameter-is-refused -->
An element read from an array names a slot the array goes on owning, so a keeping parameter cannot take it; `pop` moves one out.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias TokenArray = Array with Token

function keep(consumes token Token) returns Tally
	var kept = TokenArray.create(0)
	kept.push(token)
	return 1
end 'keep'

function main() returns ExitCode
	var tokens = TokenArray.create(0)
	tokens.push(Token.create(1))
	let moved = keep(try tokens.get(0) otherwise panic("one element"))
	print("{moved}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3901: <fragment>:23:30: 'get' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into parameter 'token'; 'Token' cannot be copied ('Token' is declared 'is noncopyable'), so take it out with remove, swapRemove, pop or drain, or keep it in a Slots and take it
```

<!-- test: a-unique-popped-from-an-array-is-handed-to-a-keeping-parameter -->
`pop` moves the element out of the array, so the value is the caller's own and `keep` may take it.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias TokenArray = Array with Token

function keep(consumes token Token) returns Tally
	var kept = TokenArray.create(0)
	kept.push(token)
	return 1
end 'keep'

function main() returns ExitCode
	var tokens = TokenArray.create(0)
	tokens.push(Token.create(1))
	let moved = keep(tokens.pop())
	print("{moved} {tokens.count()}\n")
	return 0
end 'main'
```
```stdout
1 0
```
```exitcode
0
```

<!-- test: a-unique-field-read-lent-to-a-reading-parameter-stays-readable -->
`peek` only reads its parameter, so `holder.token` is lent and stays readable.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

type Holder
	export var token as Token

	static function create(n Tally) returns Self
		return Self{token: Token.create(n)}
	end 'create'
end 'Holder'

function peek(token Token) returns Tally
	return token.n
end 'peek'

function main() returns ExitCode
	let holder = Holder.create(3)
	print("{peek(holder.token)} {holder.token.n}\n")
	return 0
end 'main'
```
```stdout
3 3
```
```exitcode
0
```

<!-- test: an-array-of-uniques-kept-by-a-call-is-refused-when-read-afterwards -->
An array holding a noncopyable is noncopyable-holding, so `keep` storing it moves `tokens`.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias TokenArray = Array with Token

typealias TokenArrays = Array with TokenArray

function keep(consumes tokens TokenArray) returns Tally
	var kept = TokenArrays.create(0)
	kept.push(tokens)
	return 1
end 'keep'

function main() returns ExitCode
	var tokens = TokenArray.create(0)
	tokens.push(Token.create(1))
	let moved = keep(tokens)
	print("{moved} {tokens.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/an-array-of-uniques-kept-by-a-call-is-refused-when-read-afterwards.maxon:26:18: use of moved value 'tokens': its ownership moved to parameter 'tokens'
```

<!-- test: an-array-of-uniques-lent-to-a-reading-parameter-stays-readable -->
`count` only reads the array, so the call lends it.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias TokenArray = Array with Token

function empty(tokens TokenArray) returns bool
	return tokens.isEmpty()
end 'empty'

function main() returns ExitCode
	var tokens = TokenArray.create(0)
	tokens.push(Token.create(1))
	print("{empty(tokens)} {tokens.count()}\n")
	return 0
end 'main'
```
```stdout
false 1
```
```exitcode
0
```

<!-- test: a-tuple-holding-a-unique-kept-by-a-call-is-refused-when-read-afterwards -->
A tuple holding a noncopyable is noncopyable-holding, so `keep` storing it moves `pair`.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias Pair = (Token, Tally)

typealias Pairs = Array with Pair

function keep(consumes pair Pair) returns Tally
	var kept = Pairs.create(0)
	kept.push(pair)
	return 1
end 'keep'

function main() returns ExitCode
	let pair = (Token.create(1), 2 as Tally)
	let moved = keep(pair)
	print("{moved} {pair.1}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-tuple-holding-a-unique-kept-by-a-call-is-refused-when-read-afterwards.maxon:25:18: use of moved value 'pair': its ownership moved to parameter 'pair'
```

<!-- test: error.a-unique-payload-of-a-var-union-kept-by-a-call -->
The `filled` arm moves the payload of `slot` into `token`, so handing `slot` to `tally` after `keep(token)` in the same arm is a use of a moved value.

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

typealias TokenArray = Array with Token

function keep(consumes token Token) returns Tally
	var kept = TokenArray.create(0)
	kept.push(token)
	return 1
end 'keep'

function tally(slot Slot) returns Tally
	match slot 'which'
		empty then return 0
		filled(token, n) then return try n + token.n otherwise panic("out of range")
	end 'which'
end 'tally'

function main() returns ExitCode
	let slot = Slot.filled(Token.create(1), n: 2)
	match consumes slot 'which'
		empty then print("empty\n")
		filled(token, n) then print("{keep(token)} {n} {tally(slot)}\n")
	end 'which'
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/error.a-unique-payload-of-a-var-union-kept-by-a-call.maxon:36:57: use of moved value 'slot': its ownership moved to a 'match consumes'
```

<!-- test: a-payload-binding-read-after-its-subject-is-handed-to-a-consuming-call-is-refused -->
The `filled` arm moves the payload of `slot` into `token`, so handing the whole union to `Box.wrap` makes the later read of `token` in the same statement a use of a moved value.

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
	export var slot as Slot

	static function wrap(consumes slot Slot) returns Self
		return Self{slot: slot}
	end 'wrap'

	function size() returns Tally
		return 1
	end 'size'
end 'Box'

function main() returns ExitCode
	let slot = Slot.filled(Token.create(1), n: 2)
	match slot 'which'
		empty then print("empty\n")
		filled(token, n) then print("{n} {Box.wrap(slot).size()} {token.n}\n")
	end 'which'
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:33:46: 'slot' is borrowed by a binding of an enclosing match on 'slot'; 'Slot' cannot be copied ('Slot' holds 'Token' in the payload 'token' of its case 'filled'; 'Token' is declared 'is noncopyable'), so change it after the match
```

<!-- test: a-field-read-after-it-was-moved-into-a-var-is-refused -->
`var alias = holder.token` moves the token out of the holder's field, so the read of `holder.token.n` after it is refused.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

type Holder
	export var token as Token

	static function create(n Tally) returns Self
		return Self{token: Token.create(n)}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.create(1)
	var alias = holder.token
	alias.n = 5
	print("{holder.token.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:24:23: 'holder.token.n' overlaps 'holder.token', which was moved into variable 'alias' at line 22; assign 'holder.token' again before using it
```

<!-- test: a-let-bound-to-an-element-read-names-the-element-in-place -->
A `let` bound to `tokens.get(0)` is lent the element where the array holds it, and the array still owns it, so reading both prints the token and the count of the array.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias TokenArray = Array with Token

function main() returns ExitCode
	var tokens = TokenArray.create(0)
	tokens.push(Token.create(1))
	let alias = tokens.get(0)
	print("{alias.n} {tokens.count()}\n")
	return 0
end 'main'
```
```stdout
1 1

```
```exitcode
0
```

<!-- test: a-conditional-with-a-noncopyable-field-read-arm-is-refused -->
The conditional moves the borrowed parameters' tokens into its result, which a parameter that is only read cannot give.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

type Holder
	export var token as Token

	static function create(n Tally) returns Self
		return Self{token: Token.create(n)}
	end 'create'
end 'Holder'

function pick(holder Holder, other Token, flag bool) returns Tally
	let chosen = holder.token if flag else other
	return chosen.n
end 'pick'

function main() returns ExitCode
	var holder = Holder.create(1)
	var other = Token.create(2)
	holder.token.n = 3
	print("{pick(holder, other: other, flag: true)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:21:22: 'holder.token' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; 'Token' cannot be copied ('Token' is declared 'is noncopyable'), so move the whole value instead of copying it
error E3900: <fragment>:21:41: 'other' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; 'Token' cannot be copied ('Token' is declared 'is noncopyable'), so move the whole value instead of copying it
```

<!-- test: a-let-bound-to-a-tuple-element-moves-it-out -->
`let alias = pair.0` moves the first element out of the tuple, and `pair.1` stays readable.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

function main() returns ExitCode
	var pair = (Token.create(1), 2 as Tally)
	let alias = pair.0
	print("{alias.n} {pair.1}\n")
	return 0
end 'main'
```
```stdout
1 2
```
```exitcode
0
```

<!-- test: a-unique-field-is-read-through-without-an-alias -->
`holder.token.n` reads a scalar through the field, which names no noncopyable.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

type Holder
	export var token as Token

	static function create(n Tally) returns Self
		return Self{token: Token.create(n)}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.create(4)
	holder.token.n = 6
	let seen = holder.token.n
	print("{seen} {holder.token.n}\n")
	return 0
end 'main'
```
```stdout
6 6
```
```exitcode
0
```

<!-- test: a-let-bound-to-a-noncopyable-field-moves-it-out -->
`view` is another spelling of `let`, and a `let` bound to `holder.token` moves the token out of the holder's field.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

type Holder
	export var token as Token

	static function create(n Tally) returns Self
		return Self{token: Token.create(n)}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.create(4)
	let lent = holder.token
	print("{lent.n}\n")
	return 0
end 'main'
```
```stdout
4
```
```exitcode
0
```

<!-- test: a-for-binding-over-noncopyables-handed-to-a-keeping-parameter-is-refused -->
The loop lends each element of `tokens`, so `keep`, which consumes its parameter, cannot take it.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias TokenArray = Array with Token

function keep(consumes token Token) returns Tally
	var kept = TokenArray.create(0)
	kept.push(token)
	return 1
end 'keep'

function main() returns ExitCode
	var tokens = TokenArray.create(0)
	tokens.push(Token.create(1))
	for token in tokens 'each'
		print("{keep(token)}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:24:16: 'token' is borrowed, not owned, so it cannot be moved into parameter 'token'; 'Token' cannot be copied ('Token' is declared 'is noncopyable'), so move the whole value instead of copying it
```

<!-- test: a-for-binding-over-uniques-handed-to-a-reading-parameter-is-accepted -->
`peek` only reads its parameter, so lending the loop's element is fine.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias TokenArray = Array with Token

function peek(token Token) returns Tally
	return token.n
end 'peek'

function main() returns ExitCode
	var tokens = TokenArray.create(0)
	tokens.push(Token.create(3))
	for token in tokens 'each'
		print("{peek(token)}\n")
	end 'each'
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: a-tuple-element-destructured-and-handed-to-a-consuming-parameter-moves-it -->
Destructuring moves the tuple's element out, so `keep`, which consumes it, takes it.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias TokenArray = Array with Token

function keep(consumes token Token) returns Tally
	var kept = TokenArray.create(0)
	kept.push(token)
	return 1
end 'keep'

function main() returns ExitCode
	let pair = (Token.create(1), 2 as Tally)
	let (token, n) = pair
	print("{keep(token)} {n}\n")
	return 0
end 'main'
```
```stdout
1 2
```
```exitcode
0
```

<!-- test: a-record-holding-an-array-of-noncopyables-is-noncopyable-and-cannot-be-cloned -->
`Wallet`'s only field is an `Array with Ticket`, an instance rather than a named record, and the one walk that decides whether a value can be copied reaches the `Ticket` inside it, so `clone()` is refused.

```maxon
typealias Serial = int(0 to u64.max)

typealias Tickets = Array with Ticket

type Ticket is noncopyable
	export var serial as Serial

	static function create(serial Serial) returns Self
		return Self{serial: serial}
	end 'create'
end 'Ticket'

type Wallet
	var tickets as Tickets

	static function create(serial Serial) returns Self
		var tickets = Tickets.create(0)
		tickets.push(Ticket.create(serial))
		return Self{tickets: tickets}
	end 'create'

	function count() returns Serial
		return self.tickets.count()
	end 'count'
end 'Wallet'

function main() returns ExitCode
	let wallet = Wallet.create(7)
	let copy = wallet.clone()
	print("{copy.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3918: <fragment>:30:20: a value of 'Wallet' cannot be copied: 'Wallet' holds 'Array with Ticket' in its field 'tickets'; 'Array with Ticket' holds 'Ticket' as its elements; 'Ticket' is declared 'is noncopyable'; remove 'is noncopyable' from 'Ticket' if its values can be copied, or move the value instead of copying it
```

<!-- test: a-record-holding-an-array-of-noncopyables-can-be-frozen -->
The same `Wallet` cannot be copied, but `freeze` moves it, so `freeze(Wallet.create(7))` is accepted and its count is read.

```maxon
typealias Serial = int(0 to u64.max)

typealias Tickets = Array with Ticket

type Ticket is noncopyable
	export var serial as Serial

	static function create(serial Serial) returns Self
		return Self{serial: serial}
	end 'create'
end 'Ticket'

type Wallet
	var tickets as Tickets

	static function create(serial Serial) returns Self
		var tickets = Tickets.create(0)
		tickets.push(Ticket.create(serial))
		return Self{tickets: tickets}
	end 'create'

	function count() returns Serial
		return self.tickets.count()
	end 'count'
end 'Wallet'

function main() returns ExitCode
	let wallet = freeze(Wallet.create(7))
	print("{wallet.count()}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: a-for-binding-over-noncopyables-assigned-to-a-field-is-refused -->
The loop only lends each element of `tokens`, so storing it in `holder.token` would give a noncopyable value two owners.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias TokenArray = Array with Token

type Holder
	export var token as Token

	static function create() returns Self
		return Self{token: Token.create(0)}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var tokens = TokenArray.create(0)
	tokens.push(Token.create(1))
	var holder = Holder.create()
	for token in tokens 'each'
		holder.token = token
	end 'each'
	print("{holder.token.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:27:18: 'token' is borrowed, not owned, so it cannot be moved into field 'token'; 'Token' cannot be copied ('Token' is declared 'is noncopyable'), so move the whole value instead of copying it
```

<!-- test: a-for-binding-over-noncopyables-returned-from-the-function-is-refused -->
Returning the lent element would hand a noncopyable value the array still owns to the caller.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias TokenArray = Array with Token

function firstOf(tokens TokenArray) returns Token
	for token in tokens 'each'
		return token
	end 'each'
	return Token.create(0)
end 'firstOf'

function main() returns ExitCode
	var tokens = TokenArray.create(0)
	tokens.push(Token.create(1))
	let first = firstOf(tokens)
	print("{first.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:16:10: 'token' is borrowed, not owned, so it cannot be moved into the return value; 'Token' cannot be copied ('Token' is declared 'is noncopyable'), so move the whole value instead of copying it
```

<!-- test: a-for-binding-over-noncopyables-pushed-into-another-array-is-refused -->
Pushing the lent element into `kept` would give a noncopyable value to a second array.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias TokenArray = Array with Token

function main() returns ExitCode
	var tokens = TokenArray.create(0)
	tokens.push(Token.create(1))
	var kept = TokenArray.create(0)
	for token in tokens 'each'
		kept.push(token)
	end 'each'
	print("{kept.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:19:13: 'token' is borrowed, not owned, so it cannot be moved into parameter 'value'; 'Token' cannot be copied ('Token' is declared 'is noncopyable'), so move the whole value instead of copying it
```

<!-- test: a-for-binding-over-noncopyables-bound-to-a-var-is-refused -->
Binding the lent element to a `var` would make a second name for a noncopyable value.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias TokenArray = Array with Token

function main() returns ExitCode
	var tokens = TokenArray.create(0)
	tokens.push(Token.create(1))
	for token in tokens 'each'
		var second = token
		print("{second.n}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:18:16: 'token' is borrowed, not owned, so it cannot be moved into variable 'second'; 'Token' cannot be copied ('Token' is declared 'is noncopyable'), so move the whole value instead of copying it
```

<!-- test: a-for-over-an-array-of-noncopyable-payload-unions-may-not-write-the-array -->
Each element is a union holding a noncopyable `Ticket`, so `slots.drain()` moves each out and the body may not write `slots`.

```maxon
typealias Tally = int(0 to 1024)

type Ticket is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Ticket'

union Slot
	held(ticket Ticket)
	empty
end 'Slot'

typealias SlotArray = Array with Slot

function main() returns ExitCode
	var slots = SlotArray.create(0)
	slots.push(Slot.held(Ticket.create(1)))
	for slot in slots.drain() 'each'
		match slot 'which'
			held(ticket) then print("{ticket.n}\n")
			empty then print("empty\n")
		end 'which'
		slots.push(Slot.empty)
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:27:3: 'slots' is drained by the enclosing loop over 'slots.drain()', which moves its elements out while the body runs, so 'slots' cannot be used here; use it after the loop
```

<!-- test: an-array-of-noncopyables-can-be-frozen -->
`freeze` moves the array, so an array holding noncopyable `Ticket`s can be frozen and its count read.

```maxon
typealias Tally = int(0 to 1024)

type Ticket is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Ticket'

typealias TicketArray = Array with Ticket

function make() returns TicketArray
	var tickets = TicketArray.create(0)
	tickets.push(Ticket.create(1))
	return tickets
end 'make'

function main() returns ExitCode
	let sealed = freeze(make())
	print("{sealed.count()}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: a-receiver-holding-uniques-read-by-a-builtin-twice-is-accepted -->
`count` only reads its receiver, so asking it twice moves nothing and the second read of `tickets` is legal.

```maxon
typealias Tally = int(0 to 1024)

type Ticket is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Ticket'

typealias TicketArray = Array with Ticket

function main() returns ExitCode
	var tickets = TicketArray.create(0)
	tickets.push(Ticket.create(1))
	let first = tickets.count()
	let second = tickets.count()
	print("{first} {second}\n")
	return 0
end 'main'
```
```stdout
1 1
```
```exitcode
0
```



<!-- test: a-let-rebind-of-a-let-unique-value-moves-it -->
`first` is a `let` holding a noncopyable value, and `let second = first` moves it, exactly as it does from a `var`: the read of `first` that follows is a use of a moved value.
```maxon
typealias Number = int(0 to 999)

type Ticket is noncopyable
	var n as Number

	static function create(n Number) returns Self
		return Self{n: n}
	end 'create'

	function show() returns Number
		return self.n
	end 'show'
end 'Ticket'

function main() returns ExitCode
	let first = Ticket.create(1)
	let second = first
	print("{first.show()} {second.show()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:19:10: use of moved value 'first': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: a-let-rebind-of-a-reply-moves-it -->
A `Reply` is noncopyable, so `let moved = pending` moves it out of `pending` and the later `pending.answer(4)` is a use of a moved value.
```maxon
typealias Number = int(0 to 999)

service Desk has stopPolicy Drain
	var n as Number

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function ask() returns Number throws ReplyStopped
		let pending = reply.later()
		let moved = pending
		moved.answer(3)
		pending.answer(4)
		return
	end 'ask'
end 'Desk'

function main() returns ExitCode
	let desk = spawn Desk.create()
	let asked = try desk.ask() otherwise panic("sent")
	let answer = try await asked otherwise panic("answered")
	print("{answer}\n")
	desk.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:15:3: use of moved value 'pending': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: a-noncopyable-union-copied-in-the-arm-that-lends-it-is-refused -->
`match slot` lends the noncopyable union to its arm, whose `token` binding views it, so `let copy = slot` in that arm gives the union a second name while it is lent.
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
	filled(token Token)
end 'Slot'

function main() returns ExitCode
	let slot = Slot.filled(Token.create(1))
	match slot 'which'
		empty then print("empty\n")
		filled(token) then let copy = slot
	end 'which'
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:21:33: 'slot' is borrowed by a binding of an enclosing match on 'slot'; 'Slot' cannot be copied ('Slot' holds 'Token' in the payload 'token' of its case 'filled'; 'Token' is declared 'is noncopyable'), so change it after the match
```

<!-- test: a-noncopyable-union-kept-by-a-call-in-the-arm-that-lends-it-is-refused -->
`keep` stores its argument, which moves `slot` out from under the `token` binding the arm reads, so the call is refused even though `token` is read before it.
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
	filled(token Token)
end 'Slot'

typealias SlotArray = Array with Slot

function keep(consumes slot Slot) returns Tally
	var kept = SlotArray.create(0)
	kept.push(slot)
	return 1
end 'keep'

function main() returns ExitCode
	let slot = Slot.filled(Token.create(1))
	match slot 'which'
		empty then print("empty\n")
		filled(token) then print("{token.n} {keep(slot)}\n")
	end 'which'
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:29:45: 'slot' is borrowed by a binding of an enclosing match on 'slot'; 'Slot' cannot be copied ('Slot' holds 'Token' in the payload 'token' of its case 'filled'; 'Token' is declared 'is noncopyable'), so change it after the match
```

<!-- test: a-noncopyable-union-stored-in-a-field-in-the-arm-that-lends-it-is-refused -->
Storing `slot` into a field in its own arm moves it, which the arm refuses.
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
	filled(token Token)
end 'Slot'

type Holder is noncopyable
	export var slot as Slot

	static function create(consumes slot Slot) returns Self
		return Self{slot: slot}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let slot = Slot.filled(Token.create(1))
	var holder = Holder.create(Slot.empty)
	match slot 'which'
		empty then print("empty\n")
		filled(token) then holder.slot = slot
	end 'which'
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:30:36: 'slot' is borrowed by a binding of an enclosing match on 'slot'; 'Slot' cannot be copied ('Slot' holds 'Token' in the payload 'token' of its case 'filled'; 'Token' is declared 'is noncopyable'), so change it after the match
```

<!-- test: a-closure-capturing-the-matched-noncopyable-union-in-its-arm-is-refused -->
A closure made in the arm captures `slot`, which moves it into the closure.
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
	filled(token Token)
end 'Slot'

function peek(slot Slot) returns Tally
	return match slot 'which'
		empty gives 0
		filled(token) gives token.n
	end 'which'
end 'peek'

typealias Probe = function() returns Tally

function run(f Probe) returns Tally
	return f()
end 'run'

function main() returns ExitCode
	let slot = Slot.filled(Token.create(1))
	match slot 'which'
		empty then print("empty\n")
		filled(token) then print("{run(function() gives peek(slot))}\n")
	end 'which'
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:34:56: 'slot' is borrowed by a binding of an enclosing match on 'slot'; 'Slot' cannot be copied ('Slot' holds 'Token' in the payload 'token' of its case 'filled'; 'Token' is declared 'is noncopyable'), so change it after the match
```

<!-- test: a-record-holding-the-matched-noncopyable-union-kept-in-the-arm-is-refused -->
The arm of `match holder.slot` lends the record `holder` that owns the union, so a call that keeps `holder` is refused.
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
	filled(token Token)
end 'Slot'

type Holder is noncopyable
	export var slot as Slot

	static function create(consumes slot Slot) returns Self
		return Self{slot: slot}
	end 'create'
end 'Holder'

typealias HolderArray = Array with Holder

function keepHolder(consumes holder Holder) returns Tally
	var kept = HolderArray.create(0)
	kept.push(holder)
	return 1
end 'keepHolder'

function main() returns ExitCode
	let holder = Holder.create(Slot.filled(Token.create(1)))
	match holder.slot 'which'
		empty then print("empty\n")
		filled(token) then print("{token.n} {keepHolder(holder)}\n")
	end 'which'
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:37:51: 'holder' is borrowed by a binding of an enclosing match on 'holder.slot'; 'Slot' cannot be copied ('Slot' holds 'Token' in the payload 'token' of its case 'filled'; 'Token' is declared 'is noncopyable'), so change it after the match
```

<!-- test: an-operand-of-a-cond-scrutinee-kept-in-the-arm-is-refused -->
A `cond` scrutinee moves both operands into its result, so `other` is a moved value when the arm keeps it.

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
	filled(token Token)
end 'Slot'

typealias SlotArray = Array with Slot

function keep(consumes slot Slot) returns Tally
	var kept = SlotArray.create(0)
	kept.push(slot)
	return 1
end 'keep'

function main() returns ExitCode
	let flag = true
	let slot = Slot.filled(Token.create(1))
	let other = Slot.empty
	match slot if flag else other 'which'
		empty then print("empty\n")
		filled(token) then print("{token.n} {keep(other)}\n")
	end 'which'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:31:45: use of moved value 'other': its ownership moved to the result of a conditional or match
```

<!-- test: a-by-reference-noncopyable-union-kept-in-its-own-arm-is-refused -->
A `mutates` parameter that is matched cannot be handed to a consuming call in its arm, as a local cannot be.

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
	filled(token Token)
end 'Slot'

typealias SlotArray = Array with Slot

function keep(consumes slot Slot) returns Tally
	var kept = SlotArray.create(0)
	kept.push(slot)
	return 1
end 'keep'

function consume(mutates slot Slot)
	match slot 'which'
		empty then print("empty\n")
		filled(token) then print("{token.n} {keep(slot)}\n")
	end 'which'
end 'consume'

function main() returns ExitCode
	var slot = Slot.filled(Token.create(1))
	consume(slot)
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:28:45: 'slot' is borrowed, not owned, so it cannot be moved into parameter 'slot'; 'Slot' cannot be copied ('Slot' holds 'Token' in the payload 'token' of its case 'filled'; 'Token' is declared 'is noncopyable'), so move the whole value instead of copying it
```

<!-- test: a-unique-union-lent-to-a-reading-call-in-its-own-arm-runs -->
A call that only reads the union lends it again: the arm may read `slot` through `peek` and `token` together.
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
	filled(token Token)
end 'Slot'

function peek(slot Slot) returns Tally
	return match slot 'which'
		empty gives 0
		filled(token) gives token.n
	end 'which'
end 'peek'

function main() returns ExitCode
	let slot = Slot.filled(Token.create(1))
	match slot 'which'
		empty then print("empty\n")
		filled(token) then print("{token.n} {peek(slot)}\n")
	end 'which'
	return 0
end 'main'
```
```stdout
1 1
```
```exitcode
0
```

<!-- test: a-unique-union-kept-after-the-match-ends-runs -->
The refusal covers the arm only: after the `match` the union is moved as any noncopyable value is.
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
	filled(token Token)
end 'Slot'

typealias SlotArray = Array with Slot

function keep(consumes slot Slot) returns Tally
	var kept = SlotArray.create(0)
	kept.push(slot)
	return 1
end 'keep'

function main() returns ExitCode
	let slot = Slot.filled(Token.create(1))
	match slot 'which'
		empty then print("empty\n")
		filled(token) then print("{token.n}\n")
	end 'which'
	print("{keep(slot)}\n")
	return 0
end 'main'
```
```stdout
1
1
```
```exitcode
0
```

<!-- test: another-unique-union-kept-in-the-arm-runs -->
Only the union the `match` lends is refused: a second noncopyable variable is kept in the arm as it would be anywhere.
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
	filled(token Token)
end 'Slot'

typealias SlotArray = Array with Slot

function keep(consumes slot Slot) returns Tally
	var kept = SlotArray.create(0)
	kept.push(slot)
	return 1
end 'keep'

function main() returns ExitCode
	let slot = Slot.filled(Token.create(1))
	let other = Slot.filled(Token.create(2))
	match slot 'which'
		empty then print("empty\n")
		filled(token) then print("{token.n} {keep(other)}\n")
	end 'which'
	return 0
end 'main'
```
```stdout
1 1
```
```exitcode
0
```

<!-- test: a-unique-parameter-discarded-with-let-underscore-runs -->
A function that discards a noncopyable parameter with `let _ = a` takes nothing from its caller.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function keepX(a Tk)
end 'keepX'

function main() returns ExitCode
	let a = Tk.create(7)
	keepX(a)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: the-caller-keeps-a-unique-value-its-callee-discards -->
The discard moves nothing out of the caller, so the caller still reads the value it passed.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function keepX(a Tk)
end 'keepX'

function main() returns ExitCode
	let a = Tk.create(7)
	keepX(a)
	print("{a.n}\n")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: a-borrowed-parameter-bound-to-a-name-in-a-branch-is-refused -->
Binding a noncopyable parameter that is only read to a name inside a branch would move it out of the caller's variable, so it is refused.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function discardWhen(a Tk, flag bool)
	if flag 'whether'
		let ignored1 = a
	end 'whether'
end 'discardWhen'

function main() returns ExitCode
	let a = Tk.create(7)
	discardWhen(a, flag: true)
	print("{a.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:14:18: 'a' is borrowed, not owned, so it cannot be moved into variable 'ignored1'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
```

<!-- test: a-unique-parameter-assigned-to-the-discard-runs -->
`_ = a` discards a noncopyable parameter as `let _ = a` does.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function dropIt(a Tk)
end 'dropIt'

function main() returns ExitCode
	let a = Tk.create(7)
	dropIt(a)
	print("{a.n}\n")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: a-noncopyable-parameter-read-after-its-discard-is-refused -->
The discard (a binding that takes the value) ends the function's use of the parameter, so reading it after is refused.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function keepX(consumes a Tk) returns Num
	let ignored1 = a
	return a.n
end 'keepX'

function main() returns ExitCode
	let a = Tk.create(7)
	let n = keepX(a)
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:14:9: use of moved value 'a': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: a-unique-parameter-discarded-in-a-loop-is-refused -->
The second lap discards a parameter the first lap already discarded.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function discardTwice(consumes a Tk)
	var i = 2 as Num
	while i != 0 'laps'
		let ignored1 = a
		i = try i - 1 otherwise panic("out of range")
	end 'laps'
end 'discardTwice'

function main() returns ExitCode
	let a = Tk.create(7)
	discardTwice(a)
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-unique-parameter-discarded-in-a-loop-is-refused.maxon:15:18: use of moved value 'a': it was moved in an earlier iteration of this loop
```

<!-- test: a-unique-value-rebound-as-isolated-reads-through-the-new-name -->
A rebind of a bare local through a cast to its own type hands the value to the new name, as a plain rebind does.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function main() returns ExitCode
	let r = Tk.create(5) as Tk
	let a = r as Tk
	print("{a.n}\n")
	return 0
end 'main'
```
```stdout
5
```
```exitcode
0
```

<!-- test: a-unique-value-read-through-its-source-after-an-isolated-rebind-is-refused -->
The source of a rebind through a cast to its own type no longer holds the value.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function main() returns ExitCode
	let r = Tk.create(5) as Tk
	let a = r as Tk
	print("{a.n} {r.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-unique-value-read-through-its-source-after-an-isolated-rebind-is-refused.maxon:15:16: use of moved value 'r': its ownership moved to a cast
```

<!-- test: a-union-holding-a-noncopyable-cannot-be-cloned -->
A union whose payload is noncopyable holds a noncopyable, so its `clone()` would give the payload a second owner.
```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	none
	have(t Token)
end 'Slot'

function main() returns ExitCode
	let slot = Slot.have(Token.create(1))
	let copy = slot.clone()
	match copy 'x'
		none then break
		have(t) then print("{t.n}\n")
	end 'x'
	return 0
end 'main'
```
```maxoncstderr
error E3918: <fragment>:19:18: a value of 'Slot' cannot be copied: 'Slot' holds 'Token' in the payload 't' of its case 'have'; 'Token' is declared 'is noncopyable'; remove 'is noncopyable' from 'Token' if its values can be copied, or move the value instead of copying it
```

<!-- test: a-field-handed-to-a-service-message-moves-out-of-the-record -->
A send moves its argument into the service, so handing it `holder.token` moves the token out of the holder's field.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

type Holder
	var token as Token

	static function create(consumes token Token) returns Self
		return Self{token: token}
	end 'create'
end 'Holder'

service Shelf has stopPolicy Drain
	var token as Token

	static function create(consumes token Token) returns Self
		return Self{token: token}
	end 'create'

	export function put(mutates self, consumes held Token)
		self.token = held
	end 'put'
end 'Shelf'

function main() returns ExitCode
	let shelf = spawn Shelf.create(Token.create(0))
	let holder = Holder.create(Token.create(1))
	try shelf.put(holder.token) otherwise ignore
	shelf.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-noncopyable-payload-lent-by-a-match-is-not-handed-to-a-service -->
The arm's binding borrows the noncopyable union it matched, so sending the payload would give the service a second owner while the union still holds it.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	none
	have(t Token)
end 'Slot'

service Shelf has stopPolicy Drain
	var token as Token

	static function create(consumes token Token) returns Self
		return Self{token: token}
	end 'create'

	export function put(mutates self, consumes held Token)
		self.token = held
	end 'put'
end 'Shelf'

function main() returns ExitCode
	let shelf = spawn Shelf.create(Token.create(0))
	let slot = Slot.have(Token.create(1))
	match slot 'x'
		none then break
		have(t) then try shelf.put(t) otherwise ignore
	end 'x'
	shelf.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:34:30: 't' is borrowed, not owned, so it cannot be moved into parameter 'held'; 'Token' cannot be copied ('Token' is declared 'is noncopyable'), so move the whole value instead of copying it
```

<!-- test: an-array-field-handed-to-a-service-message-moves-out-of-the-record -->
A send moves its argument into the service, so handing it the array `holder.tokens` moves the array and every token in it out of the holder's field.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias TokenArray = Array with Token

type Holder
	var tokens as TokenArray

	static function create(consumes tokens TokenArray) returns Self
		return Self{tokens: tokens}
	end 'create'
end 'Holder'

service Sink has stopPolicy Drain
	var count as Tally

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function take(mutates self, tokens TokenArray)
		self.count = try tokens.count() as Tally otherwise panic("count fits")
	end 'take'
end 'Sink'

function main() returns ExitCode
	let sink = spawn Sink.create()
	var holder = Holder.create(TokenArray.create(0))
	holder.tokens.push(Token.create(1))
	try sink.take(holder.tokens) otherwise ignore
	sink.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: an-owned-noncopyable-is-handed-to-a-service -->
A local the sender owns is moved into the message, and the service's own slot takes it.

```maxon
typealias Tally = int(0 to 1024)

type Token is noncopyable
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

service Shelf has stopPolicy Drain
	var token as Token

	static function create(consumes token Token) returns Self
		return Self{token: token}
	end 'create'

	export function put(mutates self, consumes held Token)
		self.token = held
	end 'put'
end 'Shelf'

function main() returns ExitCode
	let shelf = spawn Shelf.create(Token.create(0))
	let fresh = Token.create(1)
	try shelf.put(fresh) otherwise ignore
	try shelf.put(Token.create(2)) otherwise ignore
	shelf.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-sibling-field-of-the-array-a-for-walks-is-written-in-the-body -->
`for t in h.xs` lends only the array `h.xs`, so the body may write the sibling field `h.n`.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

typealias TkArray = Array with Tk

type H
	var xs as TkArray
	var n as Num

	static function create() returns Self
		var xs = TkArray.create(0)
		xs.push(Tk.create(1))
		return Self{xs: xs, n: 0}
	end 'create'
end 'H'

function main() returns ExitCode
	var h = H.create()
	for t in h.xs 'each'
		h.n = t.n
	end 'each'
	print("{h.n}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: the-holder-of-an-array-of-noncopyables-passed-to-a-writing-parameter-in-a-for-over-it-is-refused -->
`bump` takes `h` `mutates`, and `h.xs` is borrowed by the `for` over it, so the call in the body is refused.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

typealias TkArray = Array with Tk

type H
	var xs as TkArray
	var n as Num

	static function create() returns Self
		var xs = TkArray.create(0)
		xs.push(Tk.create(1))
		return Self{xs: xs, n: 0}
	end 'create'
end 'H'

function bump(mutates h H)
	h.n = try h.n + 1 otherwise panic("out of range")
end 'bump'

function main() returns ExitCode
	var h = H.create()
	for t in h.xs 'each'
		print("{t.n}\n")
		bump(h)
	end 'each'
	print("{h.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:33:8: 'h' is borrowed by the enclosing loop over 'h.xs', which lends its elements while the body runs; 'Array with Tk' cannot be copied ('Array with Tk' holds 'Tk' as its elements; 'Tk' is declared 'is noncopyable'), so change it after the loop
```

<!-- test: a-cond-of-lent-parameters-stored-keeps-the-then-arm -->
`stash` stores a `cond` of its two noncopyable parameters, so it keeps both, and the caller's `t` moves into the call.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Kp
	var k as Tk

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function chosen(n Num) returns bool
	return n != 0
end 'chosen'

function stash(consumes t Tk, consumes t2 Tk, mutates h Kp)
	let u = (t if chosen(1) else t2)
	h.k = u
end 'stash'

function main() returns ExitCode
	var h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	stash(t, t2: Tk.create(2), h: h)
	h.k.n = 5
	return 0 if t.n == 5 else 1
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-cond-of-lent-parameters-stored-keeps-the-then-arm.maxon:34:14: use of moved value 't': its ownership moved to parameter 't'
```

<!-- test: a-cond-of-lent-parameters-stored-keeps-the-else-arm -->
The `else` arm of the stored `cond` is kept as the `then` arm is, so the caller's `t` passed at `t2` moves into the call.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Kp
	var k as Tk

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function chosen(n Num) returns bool
	return n != 0
end 'chosen'

function stash(consumes t Tk, consumes t2 Tk, mutates h Kp)
	h.k = t if chosen(0) else t2
end 'stash'

function main() returns ExitCode
	var h = Kp.create(Tk.create(0))
	let t = Tk.create(1)
	stash(Tk.create(2), t2: t, h: h)
	h.k.n = 5
	return 0 if t.n == 5 else 1
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-cond-of-lent-parameters-stored-keeps-the-else-arm.maxon:33:14: use of moved value 't': its ownership moved to parameter 't2'
```

<!-- test: a-cond-of-noncopyable-locals-passed-to-a-call-moves-them -->
A `cond` handed straight to a call moves its operands, so using `q` and `q2` afterwards is refused.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function chosen(n Num) returns bool
	return n != 0
end 'chosen'

function readN(t Tk) returns Num
	return t.n
end 'readN'

function bump(mutates t Tk)
	t.n = try t.n + 1 otherwise panic("out of range")
end 'bump'

function main() returns ExitCode
	var q = Tk.create(1)
	var q2 = Tk.create(2)
	let z = readN(q if chosen(1) else q2)
	bump(q)
	bump(q2)
	print("{z} {q.n} {q2.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:7: use of moved value 'q': its ownership moved to the result of a conditional or match
error E3102: <fragment>:29:7: use of moved value 'q2': its ownership moved to the result of a conditional or match
```

<!-- test: a-cond-of-one-noncopyable-local-passed-to-a-call-moves-it -->
Both arms name the same local and the call takes it, so the write to `q` after it is refused.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function chosen(n Num) returns bool
	return n != 0
end 'chosen'

function readN(t Tk) returns Num
	return t.n
end 'readN'

function main() returns ExitCode
	var q = Tk.create(4)
	let z = readN(q if chosen(1) else q)
	q.n = 5
	print("{z} {q.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:23:2: use of moved value 'q': its ownership moved to the result of a conditional or match
```

<!-- test: a-cond-of-noncopyable-locals-as-a-receiver-moves-them -->
A `cond` that is the receiver of a call moves its operands, so `q` and `q2` are moved values afterwards.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function doubled() returns Num
		return try self.n * 2 otherwise panic("out of range")
	end 'doubled'
end 'Tk'

function chosen(n Num) returns bool
	return n != 0
end 'chosen'

function main() returns ExitCode
	var q = Tk.create(1)
	let q2 = Tk.create(2)
	let z = (q if chosen(0) else q2).doubled()
	q.n = 7
	print("{z} {q.n} {q2.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:24:2: use of moved value 'q': its ownership moved to the result of a conditional or match
error E3102: <fragment>:25:20: use of moved value 'q2': its ownership moved to the result of a conditional or match
```

<!-- test: a-cond-of-noncopyable-unions-as-a-match-subject-moves-them -->
A `cond` that is a `match` subject moves both unions, so showing them again after the match is refused.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

union Slot
	empty
	filled(token Tk)
end 'Slot'

function chosen(n Num) returns bool
	return n != 0
end 'chosen'

function show(slot Slot)
	match slot 'which'
		empty then print("empty\n")
		filled(token) then print("{token.n}\n")
	end 'which'
end 'show'

function main() returns ExitCode
	let u = Slot.filled(Tk.create(1))
	let w = Slot.filled(Tk.create(2))
	match (u if chosen(1) else w) 'picked'
		empty then print("none\n")
		filled(token) then print("picked {token.n}\n")
	end 'picked'
	show(u)
	show(w)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:35:7: use of moved value 'u': its ownership moved to the result of a conditional or match
error E3102: <fragment>:36:7: use of moved value 'w': its ownership moved to the result of a conditional or match
```

<!-- test: a-cond-of-unique-locals-bound-moves-both -->
Binding a `cond` moves every noncopyable local it names, whichever arm ran, so `q2` is moved.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function chosen(n Num) returns bool
	return n != 0
end 'chosen'

function main() returns ExitCode
	let q = Tk.create(1)
	let q2 = Tk.create(2)
	let r = q if chosen(1) else q2
	print("{r.n} {q2.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-cond-of-unique-locals-bound-moves-both.maxon:20:16: use of moved value 'q2': its ownership moved to the result of a conditional or match
```

<!-- test: a-cond-of-one-unique-local-bound-moves-it -->
A `cond` that names one noncopyable local in both arms moves it when bound: `r` would otherwise be a second name for `q`.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function chosen(n Num) returns bool
	return n != 0
end 'chosen'

function main() returns ExitCode
	let q = Tk.create(1)
	var r = q if chosen(1) else q
	r.n = 5
	print("{q.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-cond-of-one-unique-local-bound-moves-it.maxon:20:10: use of moved value 'q': its ownership moved to the result of a conditional or match
```

<!-- test: a-bound-cond-of-unique-locals-releases-the-other-arm -->
The bound `cond` owns the chosen value and the other local is released, on either path.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Kp
	var k as Tk

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function bound(flag bool) returns Num
	let q = Tk.create(1)
	let q2 = Tk.create(2)
	let r = q if flag else q2
	return r.n
end 'bound'

function stored(flag bool) returns Num
	var h = Kp.create(Tk.create(0))
	let q = Tk.create(3)
	let q2 = Tk.create(4)
	h.k = q if flag else q2
	return h.k.n
end 'stored'

function main() returns ExitCode
	print("{bound(true)} {bound(false)} {stored(true)} {stored(false)}\n")
	return 0
end 'main'
```
```stdout
1 2 3 4
```

<!-- test: a-cond-of-unique-locals-stored-moves-them -->
Storing a `cond` into a field moves the noncopyable locals it names.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Kp
	var k as Tk

	static function create(consumes k Tk) returns Self
		return Self{k: k}
	end 'create'
end 'Kp'

function chosen(n Num) returns bool
	return n != 0
end 'chosen'

function main() returns ExitCode
	var h = Kp.create(Tk.create(0))
	let q = Tk.create(1)
	let q2 = Tk.create(2)
	h.k = q if chosen(1) else q2
	h.k.n = 5
	print("{q.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-cond-of-unique-locals-stored-moves-them.maxon:30:10: use of moved value 'q': its ownership moved to the result of a conditional or match
```

<!-- test: a-cond-of-unique-locals-passed-to-a-keeping-callee-moves-them -->
A callee that keeps its parameter takes every noncopyable local of the `cond` passed there.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

typealias TkArray = Array with Tk

function chosen(n Num) returns bool
	return n != 0
end 'chosen'

function keep(consumes t Tk, mutates into TkArray)
	into.push(t)
end 'keep'

function main() returns ExitCode
	var kept = TkArray.create(0)
	let q = Tk.create(1)
	let q2 = Tk.create(2)
	keep(q if chosen(1) else q2, into: kept)
	print("{q2.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-cond-of-unique-locals-passed-to-a-keeping-callee-moves-them.maxon:27:10: use of moved value 'q2': its ownership moved to the result of a conditional or match
```

<!-- test: a-unique-local-passed-beside-a-cond-of-it-is-refused -->
The `cond` may be `q` itself, so passing `q` beside it would hand the callee two names for one noncopyable value.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function chosen(n Num) returns bool
	return n != 0
end 'chosen'

function total(a Tk, mutates b Tk) returns Num
	b.n = try b.n + 1 otherwise panic("out of range")
	return try a.n + b.n otherwise panic("out of range")
end 'total'

function main() returns ExitCode
	var q = Tk.create(1)
	let q2 = Tk.create(2)
	print("{total(q if chosen(1) else q2, b: q)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-unique-local-passed-beside-a-cond-of-it-is-refused.maxon:24:43: use of moved value 'q': its ownership moved to the result of a conditional or match
```

<!-- test: a-nested-cond-of-noncopyable-locals-passed-to-a-call-moves-them -->
A `cond` in an arm of another moves all three locals, so using them after the call is refused.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function chosen(n Num) returns bool
	return n != 0
end 'chosen'

function readN(t Tk) returns Num
	return t.n
end 'readN'

function main() returns ExitCode
	var q = Tk.create(1)
	var q2 = Tk.create(2)
	var q3 = Tk.create(3)
	let z = readN(q if chosen(0) else (q2 if chosen(0) else q3))
	q.n = 4
	q2.n = 5
	q3.n = 6
	print("{z} {q.n} {q2.n} {q3.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:25:2: use of moved value 'q': its ownership moved to the result of a conditional or match
error E3102: <fragment>:26:2: use of moved value 'q2': its ownership moved to the result of a conditional or match
error E3102: <fragment>:27:2: use of moved value 'q3': its ownership moved to the result of a conditional or match
```

<!-- test: a-nested-cond-of-unique-locals-bound-moves-them-all -->
Binding a `cond` whose arm is another `cond` moves every local either one names.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function pick(a bool, b bool) returns Num
	let q = Tk.create(1)
	let q2 = Tk.create(2)
	let q3 = Tk.create(3)
	let r = q if a else (q2 if b else q3)
	return r.n
end 'pick'

function main() returns ExitCode
	print("{pick(true, b: true)} {pick(false, b: true)} {pick(false, b: false)}\n")
	return 0
end 'main'
```
```stdout
1 2 3
```

<!-- test: a-nested-cond-bound-leaves-no-local-usable -->
`q3` is named only by the inner `cond`, and binding the outer one moves it too.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function chosen(n Num) returns bool
	return n != 0
end 'chosen'

function main() returns ExitCode
	let q = Tk.create(1)
	let q2 = Tk.create(2)
	let q3 = Tk.create(3)
	let r = q if chosen(1) else (q2 if chosen(1) else q3)
	print("{r.n} {q3.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-nested-cond-bound-leaves-no-local-usable.maxon:21:16: use of moved value 'q3': its ownership moved to the result of a conditional or match
```

<!-- test: a-try-fallback-of-a-unique-local-bound-moves-it -->
Binding a value `try` whose fallback is a noncopyable local moves the local, whichever edge ran: `r` would otherwise be a second name for `q`.
```maxon
typealias Num = int(i64.min to i64.max)

enum MkError implements Error
	none
end 'MkError'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function mk(n Num) returns Tk throws MkError
	if n == 0 'absent'
		throw MkError.none
	end 'absent'
	return Tk.create(n)
end 'mk'

function main() returns ExitCode
	let q = Tk.create(1)
	var r = try mk(0) otherwise q
	r.n = 5
	print("{q.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-try-fallback-of-a-unique-local-bound-moves-it.maxon:27:10: use of moved value 'q': its ownership moved to the result of a 'try'
```

<!-- test: a-try-fallback-of-a-noncopyable-local-passed-to-a-call-moves-it -->
A value `try` handed straight to a call moves its fallback local, so the second use of the local is refused.

```maxon
typealias Num = int(i64.min to i64.max)

enum MkError implements Error
	none
end 'MkError'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function mk(n Num) returns Tk throws MkError
	if n == 0 'absent'
		throw MkError.none
	end 'absent'
	return Tk.create(n)
end 'mk'

function readN(t Tk) returns Num
	return t.n
end 'readN'

function main() returns ExitCode
	var q = Tk.create(1)
	let z = readN(try mk(0) otherwise q)
	let w = readN(try mk(7) otherwise q)
	q.n = 5
	print("{z} {w} {q.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:30:36: use of moved value 'q': its ownership moved to the result of a 'try'
```

<!-- test: a-match-expression-naming-one-unique-local-in-every-arm-moves-it -->
A `match` expression whose every arm names `q` moves it once when bound, nested or not: `r` would otherwise be a second name for `q`.
```maxon
typealias Num = int(i64.min to i64.max)

enum Pick
	first
	second
end 'Pick'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function viaMatch(p Pick) returns Num
	let q = Tk.create(1)
	var r = match p 'k'
		first gives q
		second gives q
	end 'k'
	r.n = 5
	return q.n
end 'viaMatch'

function viaNestedMatch(p Pick, inner bool) returns Num
	let q = Tk.create(2)
	var r = match p 'k'
		first gives q
		second gives q if inner else q
	end 'k'
	r.n = 5
	return q.n
end 'viaNestedMatch'

function main() returns ExitCode
	print("{viaMatch(Pick.first)} {viaNestedMatch(Pick.second, inner: true)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-match-expression-naming-one-unique-local-in-every-arm-moves-it.maxon:24:9: use of moved value 'q': its ownership moved to the result of a conditional or match
error E3102: specs/regions-unique/a-match-expression-naming-one-unique-local-in-every-arm-moves-it.maxon:34:9: use of moved value 'q': its ownership moved to the result of a conditional or match
```

<!-- test: a-try-fallback-in-a-cond-of-a-unique-local-bound-moves-it -->
A conditional whose arms are a value `try` falling back to `q` and `q` itself moves `q` when bound, whichever edge ran.
```maxon
typealias Num = int(i64.min to i64.max)

enum MkError implements Error
	none
end 'MkError'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function mk(n Num) returns Tk throws MkError
	if n == 0 'absent'
		throw MkError.none
	end 'absent'
	return Tk.create(n)
end 'mk'

function chosen(n Num) returns bool
	return n != 0
end 'chosen'

function main() returns ExitCode
	let q = Tk.create(1)
	var r = (try mk(0) otherwise q) if chosen(1) else q
	r.n = 5
	print("{q.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-try-fallback-in-a-cond-of-a-unique-local-bound-moves-it.maxon:31:10: use of moved value 'q': its ownership moved to the result of a 'try'
```

<!-- test: a-merge-naming-one-unique-local-in-every-arm-hands-it-on-once -->
A conditional, a `match` expression and a value `try` that name `q` in every arm that can name it, alone or nested in another one, hand the one value on: each binding reads what `q` held, and nothing is released twice.

```maxon
typealias Num = int(i64.min to i64.max)

enum Pick
	first
	second
end 'Pick'

enum MkError implements Error
	none
end 'MkError'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function mk(n Num) returns Tk throws MkError
	if n == 0 'absent'
		throw MkError.none
	end 'absent'
	return Tk.create(n)
end 'mk'

function viaCond(flag bool, inner bool) returns Num
	let q = Tk.create(1)
	let q2 = Tk.create(2)
	let r = q if flag else q
	let s = (q2 if inner else q2) if flag else q2
	return try r.n * 10 + s.n otherwise panic("out of range")
end 'viaCond'

function viaMatch(p Pick, inner bool) returns Num
	let q = Tk.create(3)
	let q2 = Tk.create(4)
	let r = match p 'k'
		first gives q
		second gives q
	end 'k'
	let s = match p 'k'
		first gives q2
		second gives q2 if inner else q2
	end 'k'
	return try r.n * 10 + s.n otherwise panic("out of range")
end 'viaMatch'

function viaTry(code Num, flag bool) returns Num
	let q = Tk.create(5)
	let q2 = Tk.create(6)
	let r = try mk(code) otherwise q
	let s = (try mk(code) otherwise q2) if flag else q2
	return try r.n * 10 + s.n otherwise panic("out of range")
end 'viaTry'

function main() returns ExitCode
	print("{viaCond(true, inner: false)} {viaCond(false, inner: true)}\n")
	print("{viaMatch(Pick.first, inner: true)} {viaMatch(Pick.second, inner: false)}\n")
	print("{viaTry(0, flag: true)} {viaTry(7, flag: false)}\n")
	return 0
end 'main'
```
```stdout
12 12
34 34
56 76
```
```exitcode
0
```

<!-- test: a-bound-try-fallback-of-a-unique-local-releases-it-on-either-edge -->
The bound value `try` owns whichever value reached it, and the fallback local is released on both edges.
```maxon
typealias Num = int(i64.min to i64.max)

enum MkError implements Error
	none
end 'MkError'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function mk(n Num) returns Tk throws MkError
	if n == 0 'absent'
		throw MkError.none
	end 'absent'
	return Tk.create(n)
end 'mk'

function bound(n Num) returns Num
	let q = Tk.create(1)
	let r = try mk(n) otherwise q
	return r.n
end 'bound'

function main() returns ExitCode
	print("{bound(0)} {bound(7)}\n")
	return 0
end 'main'
```
```stdout
1 7
```

<!-- test: a-parameter-passed-beside-a-cond-of-it-to-a-mutates-parameter-is-refused-twice -->
A `cond` of two consumed parameters may be `t` itself, so passing `t` beside it hands the callee two names for one value; the `cond` is also a temporary at a `mutates` parameter.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function total(a Tk, mutates b Tk) returns Num
	b.n = try b.n + 1 otherwise panic("out of range")
	return try a.n + b.n otherwise panic("out of range")
end 'total'

function g(consumes t Tk, consumes t2 Tk, c bool) returns Num
	return total(t, b: t if c else t2)
end 'g'

function main() returns ExitCode
	print("{g(Tk.create(1), t2: Tk.create(2), c: true)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-parameter-passed-beside-a-cond-of-it-to-a-mutates-parameter-is-refused-twice.maxon:18:21: 't' is passed at two arguments of this call, and a value that cannot be copied has one name; pass it once
error E2013: specs/regions-unique/a-parameter-passed-beside-a-cond-of-it-to-a-mutates-parameter-is-refused-twice.maxon:18:23: the 'mutates' parameter 'b' changes its argument, so pass a variable, or a field or an element of one
```

<!-- test: a-bound-cond-of-noncopyable-parameters-moves-them -->
Binding a `cond` of consumed parameters moves them as `let u = t` moves `t`, so `t` is not written afterwards.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

function g(consumes t Tk, consumes t2 Tk, c bool) returns Num
	let u = (t if c else t2)
	t.n = 3
	return u.n
end 'g'

function main() returns ExitCode
	print("{g(Tk.create(1), t2: Tk.create(2), c: true)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:14:2: use of moved value 't': its ownership moved to the result of a conditional or match
```

<!-- test: a-literal-naming-a-unique-local-after-a-cond-of-it-is-refused -->
A tuple, a struct literal and a union case that name `q` after a `cond` that may be `q` would hold two names for one noncopyable value.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Two
	var a as Tk
	var b as Tk

	static function of(consumes q Tk, consumes q2 Tk, c bool) returns Self
		return Self{a: q if c else q2, b: q}
	end 'of'
end 'Two'

union Both
	none
	both(a Tk, b Tk)
end 'Both'

function chosen(n Num) returns bool
	return n != 0
end 'chosen'

function tuple() returns Num
	let q = Tk.create(1)
	let q2 = Tk.create(2)
	let t = (q if chosen(1) else q2, q)
	return try t.0.n + t.1.n otherwise panic("out of range")
end 'tuple'

function payloads() returns Num
	let q = Tk.create(1)
	let q2 = Tk.create(2)
	match Both.both(q if chosen(1) else q2, b: q) 'made'
		none then return 0
		both(a, b) then return try a.n + b.n otherwise panic("out of range")
	end 'made'
end 'payloads'

function main() returns ExitCode
	let two = Two.of(Tk.create(1), q2: Tk.create(2), c: true)
	print("{tuple()} {payloads()} {two.a.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-literal-naming-a-unique-local-after-a-cond-of-it-is-refused.maxon:17:37: use of moved value 'q': its ownership moved to the result of a conditional or match
error E3102: specs/regions-unique/a-literal-naming-a-unique-local-after-a-cond-of-it-is-refused.maxon:33:35: use of moved value 'q': its ownership moved to the result of a conditional or match
error E3102: specs/regions-unique/a-literal-naming-a-unique-local-after-a-cond-of-it-is-refused.maxon:40:45: use of moved value 'q': its ownership moved to the result of a conditional or match
```

<!-- test: a-literal-naming-a-unique-local-before-a-cond-of-it-is-refused -->
The order does not matter: naming `q` first and the `cond` second is refused as well.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Two
	var a as Tk
	var b as Tk

	static function of(consumes q Tk, consumes q2 Tk, c bool) returns Self
		return Self{a: q, b: q if c else q2}
	end 'of'
end 'Two'

union Both
	none
	both(a Tk, b Tk)
end 'Both'

function chosen(n Num) returns bool
	return n != 0
end 'chosen'

function tuple() returns Num
	let q = Tk.create(1)
	let q2 = Tk.create(2)
	let t = (q, q if chosen(1) else q2)
	return try t.0.n + t.1.n otherwise panic("out of range")
end 'tuple'

function payloads() returns Num
	let q = Tk.create(1)
	let q2 = Tk.create(2)
	match Both.both(q, b: q if chosen(1) else q2) 'made'
		none then return 0
		both(a, b) then return try a.n + b.n otherwise panic("out of range")
	end 'made'
end 'payloads'

function main() returns ExitCode
	let two = Two.of(Tk.create(1), q2: Tk.create(2), c: true)
	print("{tuple()} {payloads()} {two.a.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-literal-naming-a-unique-local-before-a-cond-of-it-is-refused.maxon:17:24: use of moved value 'q': its ownership moved to field 'a'
error E3102: specs/regions-unique/a-literal-naming-a-unique-local-before-a-cond-of-it-is-refused.maxon:33:14: use of moved value 'q': its ownership moved to field '0'
error E3102: specs/regions-unique/a-literal-naming-a-unique-local-before-a-cond-of-it-is-refused.maxon:40:24: use of moved value 'q': its ownership moved to field 'a'
```

<!-- test: an-interpolated-cond-of-noncopyable-locals-moves-them -->
Interpolating a `cond` of noncopyable locals moves them, so using them afterwards is refused.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable implements Stringable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function toString() returns String
		return "tk{self.n}"
	end 'toString'
end 'Tk'

function chosen(n Num) returns bool
	return n != 0
end 'chosen'

function main() returns ExitCode
	var q = Tk.create(1)
	var q2 = Tk.create(2)
	print("{q if chosen(1) else q2} and {q2 if chosen(1) else q} then {q.n}\n")
	q.n = 3
	q2.n = 4
	print("{q} {q2}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:23:39: use of moved value 'q2': its ownership moved to the result of a conditional or match
error E3102: <fragment>:23:60: use of moved value 'q': its ownership moved to the result of a conditional or match
error E3102: <fragment>:25:2: use of moved value 'q2': its ownership moved to the result of a conditional or match
```

<!-- test: a-fresh-result-holding-a-noncopyable-crosses-whole -->
`fresh` builds the `Conn` it returns, so its result holds nothing the sender names and moves into the service's message.
```maxon
typealias Integer = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Data
	var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Data'

type Conn
	var tk as Tk
	var data as Data

	static function create(consumes tk Tk, consumes data Data) returns Self
		return Self{tk: tk, data: data}
	end 'create'
end 'Conn'

service Sink has stopPolicy Drain
	var total as Integer

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function take(mutates self, consumes c Conn) returns Integer
		var own = c
		own.data.n = try own.data.n + 100 otherwise panic("out of range")
		self.total = try self.total + own.tk.n + own.data.n otherwise panic("out of range")
		return self.total
	end 'take'
end 'Sink'

function fresh(n Integer) returns Conn
	var c = Conn.create(Tk.create(n), data: Data.create(n))
	c.data.n = try c.data.n + 1 otherwise panic("out of range")
	return c
end 'fresh'

function main() returns ExitCode
	let svc = spawn Sink.create()
	let got = try await svc.take(fresh(1)) otherwise 0
	let c = fresh(2)
	let more = try await svc.take(c) otherwise 0
	print("{got} {more}\n")
	svc.stop()
	return 0
end 'main'
```
```stdout
103 208
```
```exitcode
0
```

<!-- test: a-result-sharing-a-part-with-the-sender-does-not-cross -->
`sharing` takes `d` into the `Conn` it returns, so the sender no longer holds `d` and its later write is refused.

```maxon
typealias Integer = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type Data
	var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Data'

type Conn
	var tk as Tk
	var data as Data

	static function create(consumes tk Tk, consumes data Data) returns Self
		return Self{tk: tk, data: data}
	end 'create'
end 'Conn'

service Sink has stopPolicy Drain
	var total as Integer

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function take(mutates self, consumes c Conn) returns Integer
		var own = c
		own.data.n = try own.data.n + 100 otherwise panic("out of range")
		self.total = try self.total + own.tk.n + own.data.n otherwise panic("out of range")
		return self.total
	end 'take'
end 'Sink'

function sharing(consumes d Data) returns Conn
	var c = Conn.create(Tk.create(1), data: d)
	c.data.n = try c.data.n + 1 otherwise panic("out of range")
	return c
end 'sharing'

function main() returns ExitCode
	let svc = spawn Sink.create()
	var d = Data.create(5)
	let c = sharing(d)
	let got = try await svc.take(c) otherwise 0
	d.n = 7
	print("{got}\n")
	svc.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:55:2: use of moved value 'd': its ownership moved to parameter 'd'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-try-fallback-of-a-loop-element-is-refused -->
A loop element stays owned by its array, so a value `try` whose fallback is one would give a second name to a noncopyable value the array goes on owning, as `let r = t` would.
```maxon
typealias Num = int(i64.min to i64.max)

enum MkError implements Error
	none
end 'MkError'

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

typealias TkArray = Array with Tk

function mk(n Num) returns Tk throws MkError
	if n == 0 'absent'
		throw MkError.none
	end 'absent'
	return Tk.create(n)
end 'mk'

function main() returns ExitCode
	var tokens = TkArray.create(0)
	tokens.push(Tk.create(1))
	for t in tokens 'each'
		var r = try mk(0) otherwise t
		r.n = 9
	end 'each'
	for t in tokens 'again'
		print("{t.n}\n")
	end 'again'
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:29:31: 't' is borrowed, not owned, so it cannot be moved into the result of a 'try'; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
```

<!-- test: a-cond-of-a-loop-element-and-a-fresh-value-is-refused -->
The fresh arm makes the `cond` own its result, and the loop element's arm is still a second name for a value the array owns.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

typealias TkArray = Array with Tk

function main() returns ExitCode
	var tokens = TkArray.create(0)
	tokens.push(Tk.create(1))
	for t in tokens 'each'
		var r = t if t.n == 1 else Tk.create(5)
		r.n = 9
	end 'each'
	for t in tokens 'again'
		print("{t.n}\n")
	end 'again'
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:18:11: 't' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; 'Tk' cannot be copied ('Tk' is declared 'is noncopyable'), so move the whole value instead of copying it
```

<!-- test: a-unique-operand-a-later-operand-moves-is-refused -->
A later argument that moves a noncopyable value an earlier one already passed — through a nested tuple, a call that keeps it, a closure that captures it, or a `cond` — would hand the callee two names for one noncopyable value.
```maxon
typealias Num = int(i64.min to i64.max)

typealias Reader = function() returns Num

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	function plus(o One) returns Num
		return try self.n + o.x.n otherwise panic("out of range")
	end 'plus'
end 'Tk'

type One
	var x as Tk

	static function of(consumes x Tk) returns Self
		return Self{x: x}
	end 'of'
end 'One'

function chosen(n Num) returns bool
	return n != 0
end 'chosen'

function total(a Tk, b (Tk, Num)) returns Num
	return try a.n + b.0.n + b.1 otherwise panic("out of range")
end 'total'

function sum(a Tk, b One) returns Num
	return try a.n + b.x.n otherwise panic("out of range")
end 'sum'

function run(t Tk, f Reader) returns Num
	return try t.n + f() otherwise panic("out of range")
end 'run'

function tupleArgument() returns Num
	let q = Tk.create(1)
	let q2 = Tk.create(2)
	return total(q, b: (q if chosen(1) else q2, 1))
end 'tupleArgument'

function keptArgument() returns Num
	let q = Tk.create(1)
	return sum(q, b: One.of(q))
end 'keptArgument'

function keptCond() returns Num
	let q = Tk.create(1)
	let q2 = Tk.create(2)
	return sum(q, b: One.of(q if chosen(1) else q2))
end 'keptCond'

function condBesideKept() returns Num
	let q = Tk.create(1)
	let q2 = Tk.create(2)
	return sum(q if chosen(1) else q2, b: One.of(q))
end 'condBesideKept'

function captured() returns Num
	let q = Tk.create(1)
	return run(q, f: function() gives q.n)
end 'captured'

function receiver() returns Num
	let q = Tk.create(1)
	return q.plus(One.of(q))
end 'receiver'

function parameterTuple(consumes p Tk, consumes p2 Tk) returns Num
	return total(p, b: (p if chosen(1) else p2, 1))
end 'parameterTuple'

function parameterKept(consumes p Tk) returns Num
	return sum(p, b: One.of(p))
end 'parameterKept'

function main() returns ExitCode
	let z = try tupleArgument() + keptArgument() + keptCond() + condBesideKept() + captured() + receiver() + parameterTuple(Tk.create(1), p2: Tk.create(2)) + parameterKept(Tk.create(1)) otherwise panic("out of range")
	print("{z}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-unique-operand-a-later-operand-moves-is-refused.maxon:45:22: 'q' is passed at two arguments of this call, and a value that cannot be copied has one name; pass it once
error E3102: specs/regions-unique/a-unique-operand-a-later-operand-moves-is-refused.maxon:50:26: 'q' is passed at two arguments of this call, and a value that cannot be copied has one name; pass it once
error E3102: specs/regions-unique/a-unique-operand-a-later-operand-moves-is-refused.maxon:56:26: 'q' is passed at two arguments of this call, and a value that cannot be copied has one name; pass it once
error E3102: specs/regions-unique/a-unique-operand-a-later-operand-moves-is-refused.maxon:62:47: use of moved value 'q': its ownership moved to the result of a conditional or match
error E3102: specs/regions-unique/a-unique-operand-a-later-operand-moves-is-refused.maxon:67:13: use of moved value 'q': its ownership moved to the closure that captures it; copy what the closure reads of 'q' into a 'let' before it and capture that, or make the closure in a function that is lent 'q' by a parameter, which the closure borrows
error E3102: specs/regions-unique/a-unique-operand-a-later-operand-moves-is-refused.maxon:72:23: 'q' is passed at two arguments of this call, and a value that cannot be copied has one name; pass it once
error E3102: specs/regions-unique/a-unique-operand-a-later-operand-moves-is-refused.maxon:76:22: 'p' is passed at two arguments of this call, and a value that cannot be copied has one name; pass it once
error E3102: specs/regions-unique/a-unique-operand-a-later-operand-moves-is-refused.maxon:80:26: 'p' is passed at two arguments of this call, and a value that cannot be copied has one name; pass it once
```

<!-- test: a-literal-whose-nested-operand-moves-a-unique-operand-is-refused -->
A field, an element or a payload naming `q` beside a nested literal or call that moves `q` is refused where the nested one names it.
```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

type One
	var x as Tk

	static function of(consumes x Tk) returns Self
		return Self{x: x}
	end 'of'
end 'One'

type Two
	var a as Tk
	var b as One

	static function of(consumes q Tk, consumes q2 Tk, c bool) returns Self
		return Self{a: q, b: One.of(q if c else q2)}
	end 'of'
end 'Two'

union Both
	none
	both(a Tk, b (Tk, Num))
end 'Both'

function chosen(n Num) returns bool
	return n != 0
end 'chosen'

function nestedCond() returns Num
	let q = Tk.create(1)
	let q2 = Tk.create(2)
	let t = (q, (q if chosen(1) else q2, 1))
	return try t.0.n + t.1.0.n otherwise panic("out of range")
end 'nestedCond'

function nestedTuple() returns Num
	let q = Tk.create(1)
	let t = (q, (q, 1))
	return try t.0.n + t.1.0.n otherwise panic("out of range")
end 'nestedTuple'

function payloads() returns Num
	let q = Tk.create(1)
	let q2 = Tk.create(2)
	match Both.both(q, b: (q if chosen(1) else q2, 1)) 'made'
		none then return 0
		both(a, b) then return try a.n + b.0.n otherwise panic("out of range")
	end 'made'
end 'payloads'

function main() returns ExitCode
	let two = Two.of(Tk.create(1), q2: Tk.create(2), c: true)
	print("{nestedCond()} {nestedTuple()} {payloads()} {two.a.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-literal-whose-nested-operand-moves-a-unique-operand-is-refused.maxon:25:31: use of moved value 'q': its ownership moved to field 'a'
error E3102: specs/regions-unique/a-literal-whose-nested-operand-moves-a-unique-operand-is-refused.maxon:41:15: use of moved value 'q': its ownership moved to field '0'
error E3102: specs/regions-unique/a-literal-whose-nested-operand-moves-a-unique-operand-is-refused.maxon:47:15: use of moved value 'q': its ownership moved to field '0'
error E3102: specs/regions-unique/a-literal-whose-nested-operand-moves-a-unique-operand-is-refused.maxon:54:25: use of moved value 'q': its ownership moved to field 'a'
```

<!-- test: a-cond-of-noncopyable-unions-as-a-match-subject-moves-each-into-the-match -->
A `match` over a `cond` moves every union the `cond` names into the match, so an arm that hands `u` on uses a moved value.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

union Slot
	empty
	filled(token Tk)
end 'Slot'

type Keeper
	var held as Slot

	static function create() returns Self
		return Self{held: Slot.empty}
	end 'create'

	function keep(mutates self, consumes s Slot)
		self.held = s
	end 'keep'
end 'Keeper'

function chosen(n Num) returns bool
	return n != 0
end 'chosen'

function main() returns ExitCode
	var k = Keeper.create()
	let u = Slot.filled(Tk.create(1))
	let w = Slot.filled(Tk.create(2))
	match (u if chosen(1) else w) 'picked'
		empty then print("empty\n")
		filled(token) then k.keep(u)
	end 'picked'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:39:29: use of moved value 'u': its ownership moved to the result of a conditional or match
```

<!-- test: a-cond-of-noncopyable-arrays-as-a-loop-source-moves-each-into-the-loop -->
A loop over a `cond` moves every array the `cond` names, so `xs.clear()` in the body uses a moved array.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

typealias Tks = Array with Tk

function chosen(n Num) returns bool
	return n != 0
end 'chosen'

function filled(n Num) returns Tks
	var xs = Tks.create(0)
	xs.push(Tk.create(n))
	return xs
end 'filled'

function main() returns ExitCode
	var xs = filled(1)
	let ys = filled(2)
	for e in (xs if chosen(1) else ys) 'each'
		print("{e.n}\n")
		xs.clear()
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:29:3: use of moved value 'xs': its ownership moved to the result of a conditional or match
```

<!-- test: a-write-through-a-try-bound-to-an-element-read-is-refused -->
A `var` bound to a `try` over an element read, with a fresh fallback, is a binding of the element the array still owns, so a write through it is refused.

```maxon
typealias Num = int(i64.min to i64.max)

type Token is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

typealias Tokens = Array with Token

function main() returns ExitCode
	var xs = Tokens.create(0)
	xs.push(Token.create(1))
	var k = try xs.get(0) otherwise Token.create(9)
	k.n = 4
	print("{k.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:18:2: 'k' borrows part of what the call it is bound to lends from and cannot be changed; 'Token' cannot be copied ('Token' is declared 'is noncopyable'), so change the subject itself instead of a binding of it
```

<!-- test: a-try-fallback-of-a-matched-payload-handed-to-a-keeping-call-moves-it -->
A `try` whose fallback is a payload the arm binds, handed to a call that keeps it, moves the payload out of the union as handing over the payload itself does, so the union is not read again.
```maxon
typealias Num = int(i64.min to i64.max)

type Token is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

union Slot
	empty
	filled(token Token)
end 'Slot'

enum MakeError implements Error
	none
end 'MakeError'

type Keeper
	var held as Token

	static function create() returns Self
		return Self{held: Token.create(0)}
	end 'create'

	function keep(mutates self, consumes t Token)
		self.held = t
	end 'keep'
end 'Keeper'

function mk(n Num) returns Token throws MakeError
	if n == 0 'absent'
		throw MakeError.none
	end 'absent'
	return Token.create(n)
end 'mk'

function show(s Slot)
	match s 'which'
		empty then print("empty\n")
		filled(token) then print("{token.n}\n")
	end 'which'
end 'show'

function main() returns ExitCode
	var k = Keeper.create()
	let s = Slot.filled(Token.create(3))
	match consumes s 'which'
		empty then print("empty\n")
		filled(t) then k.keep(try mk(0) otherwise t)
	end 'which'
	show(s)
	print("{k.held.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-try-fallback-of-a-matched-payload-handed-to-a-keeping-call-moves-it.maxon:54:7: use of moved value 's': its ownership moved to a 'match consumes'
```

<!-- test: a-field-path-over-a-cond-moves-every-holder-the-cond-names -->
A loop over a field read through a `cond`, and a `match` on one, move every holder the `cond` names, so using a holder after is refused; the plain loop's element is also read-only.

```maxon
typealias Num = int(i64.min to i64.max)

type Tk is noncopyable
	var n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Tk'

typealias Tks = Array with Tk

union Slot
	empty
	filled(token Tk)
end 'Slot'

type Holder
	var xs as Tks
	var u as Slot

	static function create(n Num) returns Self
		var xs = Tks.create(0)
		xs.push(Tk.create(n))
		return Self{xs: xs, u: Slot.filled(Tk.create(n))}
	end 'create'
end 'Holder'

function chosen(n Num) returns bool
	return n != 0
end 'chosen'

function reset(mutates h Holder)
	h.u = Slot.empty
end 'reset'

function loopThen() returns Num
	var h = Holder.create(1)
	var g = Holder.create(2)
	for e in (h if chosen(1) else g).xs 'each'
		let o = try h.xs.pop() otherwise Tk.create(0)
		e.n = try o.n + 2 otherwise panic("out of range")
	end 'each'
	return 0
end 'loopThen'

function loopElse() returns Num
	var h = Holder.create(1)
	var g = Holder.create(2)
	for e in (h if chosen(0) else g).xs 'each'
		let o = try g.xs.pop() otherwise Tk.create(0)
		e.n = try o.n + 2 otherwise panic("out of range")
	end 'each'
	return 0
end 'loopElse'

function matchThen() returns Num
	var h = Holder.create(1)
	var g = Holder.create(2)
	match (h if chosen(1) else g).u 'which'
		empty then return 0
		filled(token) then reset(h)
	end 'which'
	return 1
end 'matchThen'

function matchElse() returns Num
	var h = Holder.create(1)
	var g = Holder.create(2)
	match (h if chosen(0) else g).u 'which'
		empty then return 0
		filled(token) then g.u = Slot.empty
	end 'which'
	return 1
end 'matchElse'

function main() returns ExitCode
	print("{loopThen()} {loopElse()} {matchThen()} {matchElse()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-unique/a-field-path-over-a-cond-moves-every-holder-the-cond-names.maxon:42:15: use of moved value 'h': its ownership moved to the result of a conditional or match
error E2013: specs/regions-unique/a-field-path-over-a-cond-moves-every-holder-the-cond-names.maxon:43:3: 'e.n' is a part of 'e', the variable of a plain for, which lends each element read-only, and 'for mutates' walks only an Array place the function may change; change the collection through its own methods
error E3102: specs/regions-unique/a-field-path-over-a-cond-moves-every-holder-the-cond-names.maxon:52:15: use of moved value 'g': its ownership moved to the result of a conditional or match
error E2013: specs/regions-unique/a-field-path-over-a-cond-moves-every-holder-the-cond-names.maxon:53:3: 'e.n' is a part of 'e', the variable of a plain for, which lends each element read-only, and 'for mutates' walks only an Array place the function may change; change the collection through its own methods
error E3102: specs/regions-unique/a-field-path-over-a-cond-moves-every-holder-the-cond-names.maxon:63:28: use of moved value 'h': its ownership moved to the result of a conditional or match
error E3102: specs/regions-unique/a-field-path-over-a-cond-moves-every-holder-the-cond-names.maxon:73:22: use of moved value 'g': its ownership moved to the result of a conditional or match
```

<!-- test: error.a-noncopyable-slot-path-beside-its-root-in-one-call-is-refused -->
`h.t` and `h` reach one noncopyable value, and a callee is checked alone (ruling 18).
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

type Holder is noncopyable
	var t as Token

	static function create(consumes t Token) returns Self
		return Self{t: t}
	end 'create'
end 'Holder'

function both(mutates t Token, mutates h Holder)
	h.t = Token.create(9)
	t.n = 3
end 'both'

function main() returns ExitCode
	var h = Holder.create(Token.create(1))
	both(h.t, h: h)
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:27:15: 'h.t' and 'h' overlap, and 'h.t' is passed mutates, so the callee would reach one place through two names; pass separate values
```

<!-- test: error.a-container-reassigned-inside-a-for-that-lends-from-it-is-refused -->
The loop lends `tokens`' noncopyable elements, so the variable holding the container stays put in the body.
```maxon
typealias Count = int(0 to 1000)

typealias Tokens = Array with Token

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

function main() returns ExitCode
	var tokens = Tokens.create(0)
	tokens.push(Token.create(1))
	for mutates t in tokens 'each'
		tokens = Tokens.create(0)
		t.n = 6
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:18:3: 'tokens' is held by the enclosing 'for mutates' over 'tokens', which lends its elements to change while the body runs; change it after the loop
```

<!-- test: a-plain-part-beside-its-unique-root-in-one-call -->
`h.data` is a plain part of `h`, not a second name for the noncopyable value, so `h` is lent once in either order (ruling 44).
```maxon
typealias Count = int(0 to 1000)

type Box
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder is noncopyable
	var data as Box
	var n as Count

	static function create(data Box, n Count) returns Self
		return Self{data: data.clone(), n: n}
	end 'create'
end 'Holder'

function partFirst(d Box, mutates h Holder)
	h.n = try h.n + d.n otherwise panic("out of range")
end 'partFirst'

function rootFirst(mutates h Holder, d Box)
	h.n = try h.n + d.n otherwise panic("out of range")
end 'rootFirst'

function main() returns ExitCode
	var h = Holder.create(Box.create(2), n: 0)
	partFirst(h.data.clone(), h: h)
	rootFirst(h, d: h.data.clone())
	print("{h.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4
```

<!-- test: error.a-noncopyable-slot-path-beside-its-root-is-refused-in-either-order -->
`h.t` and `h` reach one noncopyable value whichever argument comes first (ruling 18).
```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

type Holder is noncopyable
	var t as Token

	static function create(consumes t Token) returns Self
		return Self{t: t}
	end 'create'
end 'Holder'

function both(mutates h Holder, mutates t Token)
	h.t = Token.create(9)
	t.n = 3
end 'both'

function main() returns ExitCode
	var h = Holder.create(Token.create(1))
	both(h, t: h.t)
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:27:15: 'h' and 'h.t' overlap, and 'h' is passed mutates, so the callee would reach one place through two names; pass separate values
```

<!-- test: error.a-noncopyable-slot-path-beside-its-receiver-names-self -->
`self.t` and `self` reach one noncopyable value, one of them passed `mutates`, and the refusal names the receiver as it is written.

```maxon
typealias Count = int(0 to 1000)

type Token is noncopyable
	var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Token'

type Holder is noncopyable
	var t as Token

	static function create(consumes t Token) returns Self
		return Self{t: t}
	end 'create'

	function lendBoth(mutates self)
		both(self.t, h: self)
	end 'lendBoth'
end 'Holder'

function both(mutates t Token, h Holder)
	t.n = 3
	print("{h.t.n}\n")
end 'both'

function main() returns ExitCode
	var h = Holder.create(Token.create(1))
	h.lendBoth()
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:20:19: 'self.t' and 'self' overlap, and 'self.t' is passed mutates, so the callee would reach one place through two names; 'Holder' cannot be copied ('Holder' is declared 'is noncopyable'), so pass separate values
```
