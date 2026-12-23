---
title: Variables
description: Mutable (var) and immutable (let) bindings, including top-level variables.
sidebar:
  order: 6
---

A `let` is a read-only place: its name is never reassigned and nothing reached through it is changed (a store into a
field of it, a `mutates` method, a `mutates` argument are **E2013**). A `var` is a place that may be assigned and
changed. A number, `bool`, enum or `String` has no record behind its name, so changing one is reassigning it, and it
needs a `var`. A record, union or `String` has one owner: binding it to another name moves it (see
[Moves and Sharing](/docs/language/ownership-and-borrowing/#moves)).

## Mutable Variables (`var`)

```maxon
typealias Tally = int(0 to u64.max)

function main() returns ExitCode
	var x = 42 as Tally // a Tally: the cast names the type
	x = x + 5 // reassignment is range-checked against Tally
	// var y = 42 // E2004: A var cannot start from a bare number: write 'var name = expr as Type'.
	return x as ExitCode
end 'main'
```

A `var` holding a number names its alias where it is born, locally, at file scope and as a `static`. A bare
number, arithmetic over bare numbers (`16 * 1024`), a plain `let` constant, a number of a range that no alias
names (arithmetic whose range leaves its operands' alias, as `var v = b * 2` over a `Byte` `b`), and an array, map
or tuple literal of such numbers are refused as its initializer (**E2004**); cast it
(`var size = (16 * 1024) as ByteCount`). A `var` initialized from a value of some alias, or from arithmetic over
one whose range the alias holds, is that alias.

## Fixed Variables (`let`)

```maxon
let pi = 3.14159

let name = "Maxon"

// pi = 3.14 // E2013: 'pi' is a let and cannot be reassigned
```

A `let` bound to a bare number, to arithmetic over bare numbers or to a literal container of them is a
**constant**: it acts like the literal it holds, and fits any alias its value fits, checked at compile time
at each use. A `let` computed from such constants or from a loop counter between two literal bounds carries
the range its value can have, and each use is checked against it the same way, for integers and floats
alike. A `let` of a number whose range the compiler cannot know (`let w = 1 shl k`) is **E2004**; write
`let w = (1 shl k) as Width`. A literal cast (`let port = 8080 as Port`) makes the `let` a value of the
alias (see [Construction](/docs/language/ranged-typealiases/#construction)).

A closure that changes a constant array, map or tuple it captured (see [Closures](/docs/language/functions/#closures)) changes its copy, which the
literal does not show, so a use there that needs the constant at another type is **E3005**. Give the `let` its type where
it is declared (`let a = [1, 2, 3] as Numbers`); a use that takes the value then needs `a.clone()`.

```maxon
typealias Port = int(0 to 65535)

function open(p Port) returns Port
	return p
end 'open'

function main() returns ExitCode
	let base = 8000
	let port = base + 80 // a constant: 8080
	print("{open(port)}\n") // 8080
	// open(base * 10) // E3005: Value 80000 is outside the range of 'Port' (int(0 to 65535))
	return 0
end 'main'
```

A `let` is a read-only place. A field store, a method that writes its receiver (`push`, `set`, `remove`, `clear`,
...) and a callee that writes its parameter need a `var` (or a `mutates` parameter, or a `mutates self` receiver):

```maxon
typealias Count = int(0 to 1000)

typealias Counts = Array with Count

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var p = Box.create(1)
	p.n = 2 // a field store through a var
	var xs = Counts.create(0)
	xs.push(p.n) // so is a method that writes its receiver
	// let q = Box.create(3)
	// q.n = 4 // E2013: 'q.n' cannot be changed because 'q' is a let; declare it with 'var'
	print("{p.n} {xs.count()}\n") // 2 1
	return 0
end 'main'
```

What a `let` refuses is any change:

- Assigning to it is **E2013** (`'p' is a let and cannot be reassigned`). The same wording covers a `for`
  variable, a `match` or `if let` binding and a tuple element bound by `let`. A `let` field is `'version' is a
  let field and cannot be reassigned`. A store into a field of a `let`, or a call of a `mutates self` method on it, is
  **E2013** too, worded for what it does: `'p.n' cannot be changed because 'p' is a let; declare it with 'var'`. A
  `match` binding with no `mutates` that is changed in place says it borrows part of the match subject, and a plain `for`
  variable says to write `for mutates`.
- Passing it to a `mutates` parameter is **E2013** too, because that parameter changes the caller's variable:
  bind it to a `var`.
- A number, `bool`, enum or `String` held by a `let` cannot change at all, since changing one is reassigning
  it. Declare it `var` when it must.

A name bound from a record moves it, so only one name reaches a record at a time:

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var r = Box.create(5)
	var c = r // r moves into c; reading r now is E3102
	c.n = 7
	var d = c.clone() // an independent copy
	d.n = 8
	print("{c.n} {d.n}\n") // 7 8
	return 0
end 'main'
```

Data that nothing may write is a separate notion from the keyword: constant data, frozen data and a stored `Map`
key stay read-only wherever they are bound (see [Fixed Variables](#fixed-variables-let)
and [Constant Data](/docs/language/ownership-and-borrowing/#constant-data)).

## Rules

- Every variable is initialized where it is declared, and its type is inferred from the initializer.
  A declaration takes no type annotation: `var x as Tally = 0` is **E2010** (`Expected '=' but got 'as'`).
  A cast names the type instead — `var x = 0 as Tally` declares a `Tally`; a file-scope `let` takes the same cast (`let limit = 5 as Tally`).
- **A `var` is born a value of its alias, and every assignment to it is checked against it** (see
  [Range Checks](/docs/language/ranged-typealiases/#range-checks)).
- **A `var` takes the brand of the first branded value stored into it** when its initializer has none:
  `var a = [1 as Item, 2 as Item]` followed by `a = xs` for an `Xs` makes `a` an `Xs` for its whole life,
  and a later store of a `Ys` is **E3005** (`cannot assign a value of type 'Ys' to variable 'a', which
  holds 'Xs'`). The first store in source order decides. See [Generic-Instance and Function-Type Aliases Are Brands](/docs/language/ranged-typealiases/#generic-instance-and-function-type-aliases-are-brands).
- Variables are block-scoped. A name is bound once in a scope: a second binding of it in the same scope is **E3006**.
  A binding in a block may shadow one of an enclosing block: inside the block the name means the inner binding, and
  after the block the outer one again.
- **A `var` is for a name that is reassigned or changed**: an assignment, a field store, a `mutates` argument, or a
  method that takes `mutates self` each need one. A `let` is a read-only place, so each of those through a `let` is
  **E2013**. The compiler does not report a `var` that is never changed, or a variable that is never used.
  The name `_` discards: it creates no binding and may appear several times in one pattern (`for (_, _) in pairs`). A parameter named `_` takes its argument unnamed, so
  reading `_` in the body is **E2004**, and one signature may declare several. In a destructuring, `_`
  discards its element: `let (a, _) = t` declares `a` alone, and `(let _, let b) = t` declares `b`
  alone. Names such as `_x` are ordinary variables.
- **A record, union or `String` has one owner.** `let b = a` and `var b = a` move `a` into `b`, and reading `a`
  afterwards is **E3102** until it is assigned again. `a.clone()` is the independent copy (see
  [Moves and Sharing](/docs/language/ownership-and-borrowing/#moves)). Numbers, `bool` and other scalar values are always independent copies
  and never move:

  ```maxon
  typealias Coord = int(i64.min to i64.max)

  type Point
  	export var x as Coord

  	static function create(x Coord) returns Point
  		return Point{x: x}
  	end 'create'
  end 'Point'

  function main() returns ExitCode
  	var a = Point.create(1)
  	var b = a // a MOVES into b; reading a afterwards is E3102
  	b.x = 10
  	a = Point.create(2) // assigning a makes it usable again
  	var c = Point.create(3)
  	var f = c.clone() // an independent record
  	f.x = 40
  	print("{a.x} {b.x} {c.x} {f.x}\n") // 2 10 3 40
  	return 0
  end 'main'
  ```

## Top-Level Bindings

A `let` can be declared at file scope, outside any function:

```maxon
typealias Tally = int(0 to u64.max)

let START = 10 as Tally

let MAX_SIZE = 1024

let names = ["ada", "alan"]

let dataFile = FilePath from "data.txt"

function main() returns ExitCode
	print("{START} {MAX_SIZE} {names.count()} {dataFile.filename()}\n") // 10 1024 2 data.txt
	return 0
end 'main'
```

- `let` declares a constant any function in its directory can read. A file-scope `var`, with or
  without `export` before it, is a syntax error: state a function updates is a local `var` passed to a `mutates`
  parameter, a field of a record, or the
  fields of a [service](/docs/language/async/#services--spawn).
- A binding shares its directory's one namespace with every other top-level name (see
  [Bare Names and Ambiguity](/docs/language/namespaces/#bare-names-and-ambiguity)), and another directory's binding is read through
  its directory: `alpha.LIMIT`.
- An initializer is a value the compiler knows before the program runs, and it **calls nothing** but what
  [Constant Data](/docs/language/ownership-and-borrowing/#constant-data) lists: literals, arithmetic, casts, enum and union cases, array, map and tuple
  literals, `Type from "literal"`,
  `ArrayAlias from [...]`, a function name (`let step = countdown`), and another top-level `let`, declared
  before or after it, in this file or one it can see (`let B = A`). A call is **E3220** (`the initializer of
  'shared' calls 'Cache.create': a module-level or static `let` initializer calls nothing, so write a literal,
  or build the value where it is used`), and a call in the initializer of a number, `bool` or enum binding is
  **E2045** (`Function calls are not allowed in global variable initializers`). A closure literal's body is not
  part of the initializer: `let total = function(n int) gives helper(n)` builds a function value, and `helper`
  runs when `total` is called. A call that receives the closure, `wrap(function(n int) gives helper(n))`, is
  still a call the initializer makes. A constant is built where it is read, its closure's body with it, so the
  constants and raw values that body names are ones the constant depends on.
- A constant depends on every constant and raw value that the code of its value reads, whether or not a run would meet
  the read: in the initializer, in the literal that a literal factory's call stands for, in the body of an operator or
  an `init` that a type defines and of the functions these call, and in the defaults that a literal or a call leaves
  out and the functions those call. A function that such an operator's, `init`'s or function's body names counts, called
  or not, and so does what its closures call, and the method that a generic function calls through a bound is the one of
  the type it is called with. So
  `let m = Meta.create(1)`, where `create` is `return Self{c: n if n > 0 else m.c}`, depends on itself. A default
  whose argument is given is not read, and naming a case (`Kinds.one`) reads no raw value. A raw value read off a
  value that names no case, itself or by a constant or a `let`, is any case's.
- In a constant's own expression, a default or a literal factory, a function named as a value and the calls in a
  closure do not count, so a table of handlers may be read by its handlers. A call through an interface value is not
  followed, nor is a send to a service. A cycle through any of these exceptions overflows the stack where a run meets it.
- An initializer is outside every function, so a `return` in it is **E2080**, naming the binding.
- A binding that holds a scalar — a number, a `bool` or an enum case — is a compile-time
  constant, inlined at every use. Its initializer must have a value known at compile time, as a body knows
  `2 * WIDTH` or `sqrt(4.0)`. A derived constant keeps its operands' typealias, as in a
  body: with `let a = 5 as Small`, `let s = a + a` is a `Small`.
- A name in an initializer resolves as it does in a function body: a name nothing declares is
  **E3004**, one the file cannot see is **E3008**, and one several directories
  declare is an error. That one diagnostic covers every read and assignment of the binding. A tuple
  assignment naming a module-level binding is **E2015**; assign the element to a local and store that.
- Nothing runs before `main` on behalf of a top-level `let`. Initializers that depend on each other in a
  cycle are **E2012**, whether or not anything reads them, and through a closure's body too: `let again =
  function(n int) gives again(n)` is refused,
  and a function, which is not built where it is called, may call itself. Their order in the source does not
  matter. A `let`'s value is image data, laid down
  in read-only memory as one copy that every function and thread reads, and it is constant data (see
  [Constant Data](/docs/language/ownership-and-borrowing/#constant-data)); `.clone()` gives a copy that can be changed. A static field
  follows the same rules (see [Static Fields](/docs/language/composite-types/#static-fields)).
- A struct literal at file scope is **E3076**; declare a `static let` holding the literal inside the type
  (`static let origin = Self{x: 0, y: 0}`), or build the record where it is used.
- An initializer whose value has an interface type is **E2015**: an interface value is two words, a value
  and its witness, and a global holds one. Return a concrete type from the initializer, or hold the interface
  in a function's local.
- A tuple literal is accepted in an initializer wherever a function body accepts one, with the same type.
  `let pair = (1, "one")` is a tuple of the types its elements have; a slot that states a tuple type —
  an element of `ArrayAlias from [...]` (`let steps = Steps from [(0, 1), (2, 3)]` over
  `typealias Steps = Array with Step` and `typealias Step = (Word, Word)`), a struct literal's field
  (`static let origin = Holder{step: (7, 9)}`), a factory parameter, a union payload, or an element of another
  tuple — gives each element that slot's type. A tuple literal inside extra parentheses is the same tuple, and a
  `var` born from a tuple of bare numbers is refused as it is in a body.
- A module-level `let` is constant data (see [Constant Data](/docs/language/ownership-and-borrowing/#constant-data)): a write through it is **E2013**, and
  `.clone()` gives a copy that can be changed.
- A `spawn` in a global initializer is **E3220**, like any call; start services in `main`, or declare a
  a service owned by one function. The
  defaults are built after every global initializer has run.
- An unmarked top-level declaration is visible to its directory; `export` widens it to the tree rooted at its
  directory's parent, and `public` to every file (see [Visibility](/docs/language/namespaces/#visibility)).
