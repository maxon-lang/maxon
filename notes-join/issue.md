# What a call does not give a value that waits for its type (task 843, issue 1131)

Each program is whole; the answers are of `maxon execute`. `1349206e` is main before this change, `final` the commit that takes the part out.

## 1. An untyped closure in a call

**Call**

```maxon
typealias Amount = int(0 to 100)

typealias Other = int(0 to 1000)

function double(a Other) returns Amount
	return a mod 101
end 'double'

function both(consumes a T, consumes b T) uses T returns Array with T where T implements Droppable
	return [a, b]
end 'both'

function main() returns ExitCode
	let c = both(double, b: function(a) gives a mod 7)
	print("{c.count()}\n")
	return 0
end 'main'
```

- `6e7bf6ee`: exit 1, `error E2015: main.maxon:14:35: the closure parameter 'a' has no type, which only a closure written where a function type is expected may leave out; write it: 'function(a Count) gives ...'`
- `a375ef58`: exit 1, `error E2015: main.maxon:14:35: the closure parameter 'a' has no type, which only a closure written where a function type is expected may leave out; write it: 'function(a Count) gives ...'`
- `1349206e`: accepted, prints `2`
- `final`: exit 1, `error E2015: main.maxon:14:35: the closure parameter 'a' has no type, which only a closure written where a function type is expected may leave out; write it: 'function(a Count) gives ...'`

**Array**

```maxon
typealias Amount = int(0 to 100)

typealias Other = int(0 to 1000)

function double(a Other) returns Amount
	return a mod 101
end 'double'

function main() returns ExitCode
	let c = [double, function(a) gives a mod 7]
	print("{c.count()}\n")
	return 0
end 'main'
```

- `6e7bf6ee`: accepted, prints `2`
- `a375ef58`: accepted, prints `2`
- `1349206e`: accepted, prints `2`
- `final`: accepted, prints `2`

**Call, in tuples**

```maxon
typealias Amount = int(0 to 100)

typealias Other = int(0 to 1000)

function double(a Other) returns Amount
	return a mod 101
end 'double'

function both(consumes a T, consumes b T) uses T returns Array with T where T implements Droppable
	return [a, b]
end 'both'

function main() returns ExitCode
	let c = both((double, 500), b: (function(a) gives a mod 7, 3))
	print("{c.count()}\n")
	return 0
end 'main'
```

- `6e7bf6ee`: exit 1, `error E2015: main.maxon:14:43: the closure parameter 'a' has no type, which only a closure written where a function type is expected may leave out; write it: 'function(a Count) gives ...'`
- `a375ef58`: exit 1, `error E2015: main.maxon:14:43: the closure parameter 'a' has no type, which only a closure written where a function type is expected may leave out; write it: 'function(a Count) gives ...'`
- `1349206e`: accepted, prints `2`
- `final`: exit 1, `error E2015: main.maxon:14:43: the closure parameter 'a' has no type, which only a closure written where a function type is expected may leave out; write it: 'function(a Count) gives ...'`

**Array, in tuples**

```maxon
typealias Amount = int(0 to 100)

typealias Other = int(0 to 1000)

function double(a Other) returns Amount
	return a mod 101
end 'double'

function main() returns ExitCode
	let c = [(double, 500), (function(a) gives a mod 7, 3)]
	print("{c.count()}\n")
	return 0
end 'main'
```

- `6e7bf6ee`: accepted, prints `2`
- `a375ef58`: accepted, prints `2`
- `1349206e`: accepted, prints `2`
- `final`: accepted, prints `2`

**Call, a case without a value**

```maxon
function named() returns Option with bool
	return Option.some(true)
end 'named'

function both(consumes a T, consumes b T) uses T returns Array with T where T implements Droppable
	return [a, b]
end 'both'

function main() returns ExitCode
	let c = both((named(), 500), b: (Option.none, 3))
	print("{c.count()}\n")
	return 0
end 'main'
```

- `6e7bf6ee`: exit 1, `error E3179: main.maxon:10:35: the type argument 'T' of 'Option.none' is fixed neither by the arguments nor by where the result goes: pass an argument whose type names it, use the result where its type is declared (a return, an argument, an assignment), or call it through a typealias of the instance`
- `a375ef58`: exit 1, `error E3179: main.maxon:10:35: the type argument 'T' of 'Option.none' is fixed neither by the arguments nor by where the result goes: pass an argument whose type names it, use the result where its type is declared (a return, an argument, an assignment), or call it through a typealias of the instance`
- `1349206e`: accepted, prints `2`
- `final`: exit 1, `error E3179: main.maxon:10:35: the type argument 'T' of 'Option.none' is fixed neither by the arguments nor by where the result goes: pass an argument whose type names it, use the result where its type is declared (a return, an argument, an assignment), or call it through a typealias of the instance`

**Array, a case without a value**

```maxon
function named() returns Option with bool
	return Option.some(true)
end 'named'

function main() returns ExitCode
	let c = [(named(), 500), (Option.none, 3)]
	print("{c.count()}\n")
	return 0
end 'main'
```

- `6e7bf6ee`: accepted, prints `2`
- `a375ef58`: accepted, prints `2`
- `1349206e`: accepted, prints `2`
- `final`: accepted, prints `2`

**Call, a declared number in the tuple**

```maxon
typealias Amount = int(0 to 100)

function amount() returns Amount
	return 40
end 'amount'

function named() returns Option with bool
	return Option.some(true)
end 'named'

function both(consumes a T, consumes b T) uses T returns Array with T where T implements Droppable
	return [a, b]
end 'both'

function main() returns ExitCode
	let c = both((named(), 500), b: (Option.none, amount()))
	print("{c.count()}\n")
	return 0
end 'main'
```

- `6e7bf6ee`: exit 1, `error E3179: main.maxon:16:35: the type argument 'T' of 'Option.none' is fixed neither by the arguments nor by where the result goes: pass an argument whose type names it, use the result where its type is declared (a return, an argument, an assignment), or call it through a typealias of the instance`
- `a375ef58`: exit 1, `error E3179: main.maxon:16:35: the type argument 'T' of 'Option.none' is fixed neither by the arguments nor by where the result goes: pass an argument whose type names it, use the result where its type is declared (a return, an argument, an assignment), or call it through a typealias of the instance`
- `1349206e`: accepted, prints `2`
- `final`: exit 1, `error E3179: main.maxon:16:35: the type argument 'T' of 'Option.none' is fixed neither by the arguments nor by where the result goes: pass an argument whose type names it, use the result where its type is declared (a return, an argument, an assignment), or call it through a typealias of the instance`

**Call, others that do not join, one of them a bare number**

```maxon
function three(consumes a T, consumes b T, consumes c T) uses T returns Array with T where T implements Droppable
	return [a, b, c]
end 'three'

function main() returns ExitCode
	let c = three("s", b: 3, c: function(a) gives a)
	print("{c.count()}\n")
	return 0
end 'main'
```

- `6e7bf6ee`: exit 1, `error E2015: main.maxon:6:39: the closure parameter 'a' has no type, which only a closure written where a function type is expected may leave out; write it: 'function(a Count) gives ...'`
- `a375ef58`: exit 1, `error E2015: main.maxon:6:39: the closure parameter 'a' has no type, which only a closure written where a function type is expected may leave out; write it: 'function(a Count) gives ...'`
- `1349206e`: exit 1, `error E3180: main.maxon:6:24: the arguments of 'three' give type parameter 'T' no one type: 'String' and 'int' have no type that holds both, and argument 1 gives 'String'`
- `final`: exit 1, `error E2015: main.maxon:6:39: the closure parameter 'a' has no type, which only a closure written where a function type is expected may leave out; write it: 'function(a Count) gives ...'`

docs/SUBSET.md says that such a closure is refused for that only where the others join. With `true` in place of `3` the call is `E3180`, as it says; beside a bare number it is the closure that is told. As in a375ef58.

## 2. Calls that 6e7bf6ee accepts and a375ef58 refuses

Not mended: the value's open form is its type as the literal beside it filled it (a `FullRangeFloat` from `1.5`, a `Character` from `'c'`), so it no longer gives way. 96845e73 mends both by reading the forms again where the join is refused (`readsExactly`), which touches `openForm`, `constructedForm`, the array's join and the call's. Used at the first reading it changes the type of other programs.

**`Option.some(1.5)` in a conditional, call**

```maxon
typealias Price = float(0.0 to 10.0)

function on() returns bool
	return "x".count() > 0
end 'on'

function price() returns Price
	return 2.5
end 'price'

function both(consumes a T, consumes b T) uses T returns Array with T where T implements Droppable
	return [a, b]
end 'both'

function main() returns ExitCode
	let c = both((price(), Option.some(price())), b: (price(), Option.none if on() else Option.some(1.5)))
	print("{c.count()}\n")
	return 0
end 'main'
```

- `6e7bf6ee`: accepted, prints `2`
- `a375ef58`: exit 1, `error E3180: main.maxon:16:51: the arguments of 'both' give type parameter 'T' no one type: '(Price, Option with FullRangeFloat)' and '(Price, Option with Price)' have no type that holds both, and argument 1 gives '(Price, Option with Price)'`
- `1349206e`: exit 1, `error E3180: main.maxon:16:51: the arguments of 'both' give type parameter 'T' no one type: '(Price, Option with FullRangeFloat)' and '(Price, Option with Price)' have no type that holds both, and argument 1 gives '(Price, Option with Price)'`
- `final`: exit 1, `error E3180: main.maxon:16:51: the arguments of 'both' give type parameter 'T' no one type: '(Price, Option with FullRangeFloat)' and '(Price, Option with Price)' have no type that holds both, and argument 1 gives '(Price, Option with Price)'`

**The same, array**

```maxon
typealias Price = float(0.0 to 10.0)

function on() returns bool
	return "x".count() > 0
end 'on'

function price() returns Price
	return 2.5
end 'price'

function main() returns ExitCode
	let c = [(price(), Option.some(price())), (price(), Option.none if on() else Option.some(1.5))]
	print("{c.count()}\n")
	return 0
end 'main'
```

- `6e7bf6ee`: exit 1, `error E3005: main.maxon:12:44: the elements of this literal are '(Price, Option with FullRangeFloat)' and '(Price, Option with Price)', and no one type holds both: give them one type`
- `a375ef58`: exit 1, `error E3005: main.maxon:12:44: the elements of this literal are '(Price, Option with FullRangeFloat)' and '(Price, Option with Price)', and no one type holds both: give them one type`
- `1349206e`: exit 1, `error E3005: main.maxon:12:44: the elements of this literal are '(Price, Option with FullRangeFloat)' and '(Price, Option with Price)', and no one type holds both: give them one type`
- `final`: exit 1, `error E3005: main.maxon:12:44: the elements of this literal are '(Price, Option with FullRangeFloat)' and '(Price, Option with Price)', and no one type holds both: give them one type`

**`['c']` beside `Array.create(0)`, call**

```maxon
typealias Amount = int(0 to 100)

function amount() returns Amount
	return 40
end 'amount'

function both(consumes a T, consumes b T) uses T returns Array with T where T implements Droppable
	return [a, b]
end 'both'

function main() returns ExitCode
	let c = both([['c'], Array.create(0)], b: [[amount()], Array.create(0)])
	print("{c.count()}\n")
	return 0
end 'main'
```

- `6e7bf6ee`: accepted, prints `2`
- `a375ef58`: exit 1, `error E3180: main.maxon:12:44: the arguments of 'both' give type parameter 'T' no one type: 'Array with (Array with Amount)' and 'Array with (Array with Character)' have no type that holds both, and argument 1 gives 'Array with (Array with Character)'`
- `1349206e`: exit 1, `error E3180: main.maxon:12:44: the arguments of 'both' give type parameter 'T' no one type: 'Array with (Array with Amount)' and 'Array with (Array with Character)' have no type that holds both, and argument 1 gives 'Array with (Array with Character)'`
- `final`: exit 1, `error E3180: main.maxon:12:44: the arguments of 'both' give type parameter 'T' no one type: 'Array with (Array with Amount)' and 'Array with (Array with Character)' have no type that holds both, and argument 1 gives 'Array with (Array with Character)'`

**The same, array**

```maxon
typealias Amount = int(0 to 100)

function amount() returns Amount
	return 40
end 'amount'

function main() returns ExitCode
	let c = [[['c'], Array.create(0)], [[amount()], Array.create(0)]]
	print("{c.count()}\n")
	return 0
end 'main'
```

- `6e7bf6ee`: exit 1, `error E3005: main.maxon:8:37: the elements of this literal are 'Array with (Array with Amount)' and 'Array with (Array with Character)', and no one type holds both: give them one type`
- `a375ef58`: exit 1, `error E3005: main.maxon:8:37: the elements of this literal are 'Array with (Array with Amount)' and 'Array with (Array with Character)', and no one type holds both: give them one type`
- `1349206e`: exit 1, `error E3005: main.maxon:8:37: the elements of this literal are 'Array with (Array with Amount)' and 'Array with (Array with Character)', and no one type holds both: give them one type`
- `final`: exit 1, `error E3005: main.maxon:8:37: the elements of this literal are 'Array with (Array with Amount)' and 'Array with (Array with Character)', and no one type holds both: give them one type`

**A third, found by the comparison: a conditional with a character, beside an alias**

```maxon
typealias Amount = int(0 to 100)

typealias Other = int(0 to 1000)

typealias Offset = int(-50 to 50)

function on() returns bool
	return "x".count() > 0
end 'on'

function double(a Other) returns Amount
	return a mod 101
end 'double'

function offset() returns Offset
	return -20
end 'offset'

enum Colour
	red = 5
	green = 700
end 'Colour'

function three(consumes a T, consumes b T, consumes c T) uses T returns Array with T where T implements Droppable
	return [a, b, c]
end 'three'

function main() returns ExitCode
	let pair = (1, 60)
	let colour = Colour.green
	let c = three([(double, offset())], b: [(function(a) gives a mod 101, colour), ((double, 'c') if on() else (double, pair.1))], c: [(double, 900)])
	print("{c.count()}\n")
	return 0
end 'main'
```

- `6e7bf6ee`: accepted, prints `3`
- `a375ef58`: exit 1, `error E3180: main.maxon:31:41: the arguments of 'three' give type parameter 'T' no one type: 'Array with (fn(Other) returns Amount, Offset)' and 'Array with (fn(Other) returns Amount, int(-9223372036854775808 to 9223372036854775807))' have no type that holds both, and argument 1 gives 'Array with (fn(Other) returns Amount, Offse`
- `1349206e`: exit 1, `error E3180: main.maxon:31:41: the arguments of 'three' give type parameter 'T' no one type: 'Array with (fn(Other) returns Amount, Offset)' and 'Array with (fn(Other) returns Amount, int(-9223372036854775808 to 9223372036854775807))' have no type that holds both, and argument 1 gives 'Array with (fn(Other) returns Amount, Offse`
- `final`: exit 1, `error E3180: main.maxon:31:41: the arguments of 'three' give type parameter 'T' no one type: 'Array with (fn(Other) returns Amount, Offset)' and 'Array with (fn(Other) returns Amount, int(-9223372036854775808 to 9223372036854775807))' have no type that holds both, and argument 1 gives 'Array with (fn(Other) returns Amount, Offse`

## 3. A case of an enum in a tuple beside an alias

**Call**

```maxon
typealias Amount = int(0 to 100)

function amount() returns Amount
	return 40
end 'amount'

enum Colour
	red = 5
	green = 700
end 'Colour'

function both(consumes a T, consumes b T) uses T returns Array with T where T implements Droppable
	return [a, b]
end 'both'

function main() returns ExitCode
	let c = both((1, Colour.red), b: (2, amount()))
	print("{c.count()}\n")
	return 0
end 'main'
```

- `6e7bf6ee`: accepted, prints `2`
- `a375ef58`: exit 1, `error E3180: main.maxon:17:35: the arguments of 'both' give type parameter 'T' no one type: '(int(1 to 1), Colour)' and '(int(2 to 2), Amount)' have no type that holds both, and argument 1 gives '(int(1 to 1), Colour)'`
- `1349206e`: exit 1, `error E3180: main.maxon:17:35: the arguments of 'both' give type parameter 'T' no one type: '(int(1 to 1), Colour)' and '(int(2 to 2), Amount)' have no type that holds both, and argument 1 gives '(int(1 to 1), Colour)'`
- `final`: exit 1, `error E3180: main.maxon:17:35: the arguments of 'both' give type parameter 'T' no one type: '(int(1 to 1), Colour)' and '(int(2 to 2), Amount)' have no type that holds both, and argument 1 gives '(int(1 to 1), Colour)'`

Changed by a375ef58; its parent accepts it. docs/SUBSET.md, "Calls infer", takes a case by its own number where it is "written as the argument", and an enum beside an alias that holds all its numbers: `Amount` does not hold 700. The call answers as the array now.

**Array**

```maxon
typealias Amount = int(0 to 100)

function amount() returns Amount
	return 40
end 'amount'

enum Colour
	red = 5
	green = 700
end 'Colour'

function main() returns ExitCode
	let c = [(1, Colour.red), (2, amount())]
	print("{c.count()}\n")
	return 0
end 'main'
```

- `6e7bf6ee`: exit 1, `error E3005: main.maxon:13:28: the elements of this literal are '(int(-9223372036854775808 to 9223372036854775807), Amount)' and '(int(-9223372036854775808 to 9223372036854775807), Colour)', and no one type holds both: give them one type`
- `a375ef58`: exit 1, `error E3005: main.maxon:13:28: the elements of this literal are '(int(-9223372036854775808 to 9223372036854775807), Amount)' and '(int(-9223372036854775808 to 9223372036854775807), Colour)', and no one type holds both: give them one type`
- `1349206e`: exit 1, `error E3005: main.maxon:13:28: the elements of this literal are '(int(-9223372036854775808 to 9223372036854775807), Amount)' and '(int(-9223372036854775808 to 9223372036854775807), Colour)', and no one type holds both: give them one type`
- `final`: exit 1, `error E3005: main.maxon:13:28: the elements of this literal are '(int(-9223372036854775808 to 9223372036854775807), Amount)' and '(int(-9223372036854775808 to 9223372036854775807), Colour)', and no one type holds both: give them one type`

**Call, the case as the argument**

```maxon
typealias Amount = int(0 to 100)

function amount() returns Amount
	return 40
end 'amount'

enum Colour
	red = 5
	green = 700
end 'Colour'

function both(consumes a T, consumes b T) uses T returns Array with T where T implements Droppable
	return [a, b]
end 'both'

function main() returns ExitCode
	let c = both(Colour.red, b: amount())
	print("{c.count()}\n")
	return 0
end 'main'
```

- `6e7bf6ee`: accepted, prints `2`
- `a375ef58`: accepted, prints `2`
- `1349206e`: accepted, prints `2`
- `final`: accepted, prints `2`

## 4. "fatal: a refusal was hidden"

**A call in an array**

```maxon
function named() returns Option with bool
	return Option.some(true)
end 'named'

function both(consumes a T, consumes b T) uses T returns Array with T where T implements Droppable
	return [a, b]
end 'both'

function main() returns ExitCode
	let c = [both(named(), b: Option.none).count()]
	print("{c.count()}\n")
	return 0
end 'main'
```

- `6e7bf6ee`: exit 1, `error E3179: main.maxon:10:28: the type argument 'T' of 'Option.none' is fixed neither by the arguments nor by where the result goes: pass an argument whose type names it, use the result where its type is declared (a return, an argument, an assignment), or call it through a typealias of the instance`
- `a375ef58`: exit 1, `error E3179: main.maxon:10:28: the type argument 'T' of 'Option.none' is fixed neither by the arguments nor by where the result goes: pass an argument whose type names it, use the result where its type is declared (a return, an argument, an assignment), or call it through a typealias of the instance`
- `1349206e`: exit 1, `error E2004: main.maxon:11:10: fatal: a refusal was hidden (a compiler bug: no error it follows from was reported): 'c' was declared with a type that was refused`
- `final`: exit 1, `error E3179: main.maxon:10:28: the type argument 'T' of 'Option.none' is fixed neither by the arguments nor by where the result goes: pass an argument whose type names it, use the result where its type is declared (a return, an argument, an assignment), or call it through a typealias of the instance`

Of the compilers here (0.7.0, 6e7bf6ee, a375ef58, 1349206e, 96845e73, final) 1349206e alone shows it, so it came with ea167d84, f20b6fc7 or 1349206e; which one was not run. By reading: f20b6fc7 keeps what refuses such an argument on the part (`heldBack`), and a second reading of the call, whose argument is known to fail, makes a new part without it. In a tuple the same main accepts the call for the same reason. It is a refused case of tests/errors now.

Also seen, and left as it is on main: an array whose waiting elements nest calls or arrays is read again at every level.
`[(Option.none, <the same again>.count()), (named(), 900)]` checks in 1.2 s at 10 levels, on main and on the final commit
(0.25 s at 8). 6e7bf6ee and a375ef58 refuse that program.

## 5. The five causes in 96845e73, and what a sound design needs

96845e73 let one function, `joinHeld`, say for calls, arrays and branches what a waiting value gives. It joined the typed values
first, read each waiting one with every integer of that join left open, and widened the join by the integers found. The review
found programs that main or 6e7bf6ee accepts refused. Traced in runs, the causes were five:

1. `openForm` gave a variable of an enum the range of its cases wherever an integer is taken, not only where the integers are
   left open. Beside a `Byte`, which stands whatever number is beside it, a conditional was then refused.
2. `givesTwice` counted a waiting argument, so the one typed literal was read again by its open form. A cast in it that had
   waited itself gave its alias there, where the literal was of the whole word.
3. "Left open" was a range that no word holds (`openInteger`), so a real integer to every join. Two aliases inside a tuple
   clashed unseen, and the first written stood.
4. The same range took part in joins as a value: beside an `Amount` or a 7 it stood, and they were lost.
5. A literal that has a type only because a waiting value in it widened one gave that type up to the others (`yields`). Where
   those hold an enum and no integer, nothing widened them.

Mends of all five passed every known program, and a random comparison of 9,000 expressions still found refusals of another
form, most with an enum and an alias in one conditional. One mend broke a program that 96845e73 accepted.

What a sound design needs:

- **"Open" is no type.** An integer that is asked for and not yet known is a mark of its own in a form, which joins with nothing
  and which no code can take for a range. A form is a type with such marks, apart from the types of values.
- **One form for each value, found once.** What a value holds (its numbers as ranges, its aliases, the cases of its enums, the
  parts that its place has to give) comes from one reading, is kept, and does not hang on what stands beside it. Nothing reads
  a value again to learn what it holds, which also ends the growth with the depth.
- **Aliases that a waiting value holds are told apart** from those that a typed value gives, in the form, at every depth. Only
  the second choose a type. Causes 2, 3 and 5 are this difference being lost once a literal has a type.
- **One join over all forms at once**, for the call, the array and the branch, that gives a type or two values that clash. No
  second try with other forms where the first is refused.
- **The rules first, in SUBSET:** what an alias in a waiting value does beside an alias, a number, a `Byte` and an enum, in a
  table of cases, and whether a call is to answer as the array there.
- **The comparison as its test:** `back/cb.py` (code, place, text and type found against two compilers) and `gen/g3.py` (the value
  that each expression must have), in every order, before a change of this code lands.
