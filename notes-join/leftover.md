# The three calls refused where the array accepts

Compiler: the #1131 branch with the two leftover mends. Lines quoted are whole lines of SUBSET; each sentence starts and ends inside them.

## 1. `Option.none` beside `Option.some(3)`

### The call

```maxon
function pick(consumes a T, consumes b T) uses T returns Array with T where T implements Droppable
	return [a, b]
end 'pick'

function main() returns ExitCode
	let c = pick(Option.none, b: Option.some(3))
	print("{c.count()}\n")
	return 0
end 'main'
```

exit 1

```
error E3179: 1-call/main.maxon:6:15: the type argument 'T' of 'Option.none' is fixed neither by the arguments nor by where the result goes: pass an argument whose type names it, use the result where its type is declared (a return, an argument, an assignment), or call it through a typealias of the instance
```

### The array

```maxon
function main() returns ExitCode
	let c = [Option.none, Option.some(3)]
	print("{c.count()}\n")
	return 0
end 'main'
```

exit 0

```
2
```

### SUBSET

**No sentence refuses it in words.** The nearest is a condition on when such an argument takes the others' type, which `pick(a T, b T)` into a `let` does not meet:

`docs/SUBSET.md:1798-1804`

```
  conditional between `("a", 1)` and `("b", 2)`, fixes nothing and takes the type the others give. So does any other argument
  with no type by itself, a case with no payload or a value built of one, where
  its parameter names no type parameter or where the result goes gives every one that it names: it is typed for its
  parameter once the type arguments are fixed, as `take(Option.some(Option.none))` over a
  `take(o Option with (Option with Stock))`, and one that has a type by itself chooses as any argument does. With nothing to
  go by the call is `E3179` (`E3162` for a user-declared static called through a generic type's bare name), and where two
  bindings are the reason it names both.
```

Against the refusal:

`docs/SUBSET.md:2852-2853`

```
assignment, a typealias'd `let`). Otherwise the elements give it all at once, as the arguments of a call give a type parameter
(see "Calls infer"): `[a, b, c]` is an `Array with T` for the `T` that `f([a], b: [b], c: [c])` fixes for `f(a Array with T, b Array with T,
```

`docs/SUBSET.md:2855-2856`

```
itself, in the order written, with the type of none of the others; one that has no type alone (`Option.none`, `Array.create(0)`, a closure
that names no type) waits for the others to give it, and where every one waits the first is refused as it is alone. Numbers that no alias
```

## 2. `[3]` beside `Array.create(0)`

### The call

```maxon
function pick(consumes a T, consumes b T) uses T returns Array with T where T implements Droppable
	return [a, b]
end 'pick'

function main() returns ExitCode
	let c = pick([3], b: Array.create(0))
	print("{c.count()}\n")
	return 0
end 'main'
```

exit 1

```
error E3162: 2-call/main.maxon:6:29: the type argument 'Element' of '(Array with Element).create' is fixed neither by the arguments nor by where the result goes: pass an argument whose type names it, use the result where its type is declared (a return, an argument, an assignment), or call it through a typealias of the instance
```

### The array

```maxon
function main() returns ExitCode
	let c = [[3], Array.create(0)]
	print("{c.count()}\n")
	return 0
end 'main'
```

exit 0

```
2
```

### SUBSET

**No sentence refuses it in words.** The nearest is the same condition as for 1 (`Array.create(0)` is an argument with no type by itself; the examples the sentence names are cases):

`docs/SUBSET.md:1798-1804`

```
  conditional between `("a", 1)` and `("b", 2)`, fixes nothing and takes the type the others give. So does any other argument
  with no type by itself, a case with no payload or a value built of one, where
  its parameter names no type parameter or where the result goes gives every one that it names: it is typed for its
  parameter once the type arguments are fixed, as `take(Option.some(Option.none))` over a
  `take(o Option with (Option with Stock))`, and one that has a type by itself chooses as any argument does. With nothing to
  go by the call is `E3179` (`E3162` for a user-declared static called through a generic type's bare name), and where two
  bindings are the reason it names both.
```

Against the refusal: the two passages quoted under 1 (`docs/SUBSET.md:2852-2853`, `2855-2856`, which names `Array.create(0)`).

## 3. `Option.some((wideF, 900))` beside `Option.some((wideF, num()))`

### The call

```maxon
typealias Amount = int(0 to 100)

typealias Other = int(0 to 1000)

typealias Word = int(0 to 500)

function wideF(a Other) returns Amount
	return 14
end 'wideF'

function num() returns Word
	return 5
end 'num'

function pick(consumes a T, consumes b T) uses T returns Array with T where T implements Droppable
	return [a, b]
end 'pick'

function main() returns ExitCode
	let c = pick(Option.some((wideF, 900)), b: Option.some((wideF, num())))
	print("{c.count()}\n")
	return 0
end 'main'
```

exit 1

```
error E3005: 3-call/main.maxon:20:35: Value 900 is outside the range of 'Word' (int(0 to 500))
```

### The array

```maxon
typealias Amount = int(0 to 100)

typealias Other = int(0 to 1000)

typealias Word = int(0 to 500)

function wideF(a Other) returns Amount
	return 14
end 'wideF'

function num() returns Word
	return 5
end 'num'

function main() returns ExitCode
	let c = [Option.some((wideF, 900)), Option.some((wideF, num()))]
	print("{c.count()}\n")
	return 0
end 'main'
```

exit 0

```
2
```

### SUBSET

**Refused** by these (`Option.some((wideF, num()))` is no call that only literals fixed, so rule 1 makes it an argument with a declared type):

`docs/SUBSET.md:1752-1753`

```
     type. An argument that is wrong by itself (an undefined name, a missing member) is reported instead. A literal beside an argument of
     a declared type is no part of this join: it is built as `T` (4) and refused where it is written. An argument whose
```

`docs/SUBSET.md:1771-1772`

```
     `WordBox`. A `try` with an `otherwise` value and an `await` have the type of what they give. A literal's number that the alias of another literal's part does not
     hold gives the range that both span, as in an array, and one beside the alias of an argument is refused where it is written.
```

The array's acceptance is against:

`docs/SUBSET.md:2852-2853`

```
assignment, a typealias'd `let`). Otherwise the elements give it all at once, as the arguments of a call give a type parameter
(see "Calls infer"): `[a, b, c]` is an `Array with T` for the `T` that `f([a], b: [b], c: [c])` fixes for `f(a Array with T, b Array with T,
```
