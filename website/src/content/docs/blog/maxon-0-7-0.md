---
title: Maxon 0.7.0
description: Release notes for Maxon 0.7.0 — what changed in the compiler and standard library.
date: 2026-12-23
tags:
  - release
excerpt: Maxon 0.7.0 is out. Here's what changed.
---

**Maxon 0.7.0 is released.** Archives for every supported target are on the
[GitHub releases page](https://github.com/maxon-lang/maxon/releases/tag/v0.7.0).

## What changed

This release brings back what 0.6.0 left out: the language server and the VS Code features that need it, the debug adapter and
the MCP server, the debugger on Linux and macOS, WebAssembly output, the sanitizer, coverage, profiling and `maxon lint`.

Run `maxon breaking-changes --since=0.6.0` after upgrading: a project that 0.6.0 built holds no record of the release that built
it, so its first build with this release reports none of the changes below. `maxon check` names what to change in a program, and
`maxon fix` makes the repairs that keep its meaning.

### Breaking changes

#### Syntax

- A directive is the whole of its `#` word: `#ifos(Windows)`, which 0.6.0 could read as `#if os(Windows)`, is the unknown
  directive `#ifos` (`E1009`), as is any word that runs on past `#if`, `#else` or `#endif`.
  Fix: write a space after the directive, `#if os(Windows)`.
- A raw newline inside a byte string `b"..."` is `E1002` (unterminated), as in a string.
  Fix: write `\n`, and keep the literal on one line.
- `extension` takes a type's name or `int` alone: `extension Array with Integer`, whose arguments 0.6.0 ignored, is `E2010`,
  as is a tuple, a function type, `Self` or an `int(...)` range there.
  Fix: extend the generic type by its name, `extension Array`, with a `where` clause to limit its methods.

#### Names and constants

- A type's members share one namespace, so these are `E3006`, extensions in other modules included (`E3942` at a use where
  two modules' extensions add the two): a `static let` and a field, method or `static function` of its name; a field and an
  extension method; a case and a method, `static let` or `static function`; a nested typealias and a member; an enum case
  named `hash` or `equals` where the compiler grants that method. The compiler's own names are reserved: a case, method or
  `static let` named `fromName`, `fromRawValue`, `allCases` or `allCaseNames` in an enum (`fromName` or `allCaseNames` as a
  union's method or static, any of the four or `unionCases` as its case), a message of one of those names where its service's
  `Message` or `request` union is written, a field or `static let` named `clone`, a member named `Message` or `request`
  that an `extension` adds to a service, and a member `Message` in the body of a service whose message names a policy.
  Fix: rename one of the two and update its uses (a `Listing.entry` that is both a case and a method: rename the method
  `entryNumber`). To meet an interface's `static` requirement `fromName` or `fromRawValue` with the built-in lookup,
  declare its signature, `static function fromName(name String) returns Self throws __EnumLookupError`.
- A constant or raw value that depends on itself through code its value runs (a literal factory, an operator, an `init`,
  a function they call, a default left out) is `E2012`, in an arm no run takes too. 0.6.0 ran such a program where no run
  met the cycle, and overflowed the stack where one did.
  Fix: pass the value as an argument, or read it from a constant outside the cycle.
- A type written `Owner.member` in an `export` or `public` surface is judged by the visibility of the owner, the typealias and
  the typealias's target (`E3167`), as a plain name is: `export function draw(rows Holder.Rows)`, an exported field typed
  only by its default, an exported typealias in an extension over a less visible type, a less visible service's `handle`.
  Fix: give the named type the declaration's visibility (`export typealias Rows` in `Holder`), or narrow the declaration.
- A closure that changes a constant it captured cannot also use it as another type, such as an argument for a parameter of
  `Array with Count`: `E3005`, where 0.6.0 built the literal again, without the change. A closure held by a `let`, a
  `static let`, a default or a raw value also has a function body's rules: a `let` of an integer literal above `i64.max`
  that no use types is `E2011`.
  Fix: type the constant where it is declared (`let a = [1, 2, 3] as Numbers`, then pass `a.clone()`), or type the literal
  (`18446744073709551615 as <alias>`).
- `T.Message` of a `type` names nothing (`E3011`, or `E2073` where a value is written): only a service has messages.
  Fix: declare it `service T` if `spawn` starts it, else declare a `union` with the cases the code makes.
- `Type from "text"` needs an `init` that takes a `String` (`E3005`); 0.6.0 passed any other parameter the text's address.
  Fix: declare `static function init(value String) returns Self` and convert in it (`value.clone()` to keep the text).
- A type that no value can exist of is `E4014` also where 0.6.0 accepted it: a generic record that holds itself at another
  argument (`next as Node with Small` in `type Node uses T`), through `frozen`, `FixedArray with N T` or `SideTable`, or a
  service message that takes the error of its own send.
  Fix: break the cycle with `Option with Node` or an `Array`.

#### Arithmetic and types

- A closure with no `returns` and no expected function type gives a bare number the unnamed full type of its family, in
  tuples, arrays and maps too. After `let f = function() gives 0.5`, passing `f()` as a `Ratio`, or `f` as a
  `function() returns Ratio`, is `E3005`; `1 if c else 2` likewise loses its narrow range.
  Fix: `function() returns Ratio gives 0.5`, or write the closure where its function type is expected.
- A character literal, an enum value used as a number and a `requires` constant are no longer taken for 0 by the range
  analysis. `'a' + 1` is 98 and must fit where it stands (`E3005`), and it names no alias, `Codepoint` included. An enum
  value counts as any of its raw values, so what may fail is `E3057` (or `E3976` for a `requires`). A `String`, `Character`,
  `bool` or float constant in a `requires` clause is `E3975`.
  Fix: use a type that holds the number, subtract the base meant (`c - 'a'`), or guard with `if` or `try ... otherwise`.
- A `try` around something that cannot fail is `E3944` in more places: in a constant, `static let` or raw value
  (`(try 5 mod 3 otherwise 8) as Tag`), around a cast of a float constant its alias holds (`try 0.5 as Ratio`, which 0.6.0
  refused without `try`), and around arithmetic on a `try ... otherwise panic(...)`, whose result 0.6.0 widened to include 0.
  Fix: remove the `try` and its handler, or run `maxon fix`.
- A `try` whose expression can fail with two error types, such as `try parse(s) as Byte otherwise panic("out of range")`,
  is `E3991`: its one handler answered both.
  Fix: `let n = try parse(s)`, then `try n as Byte otherwise ...`; or `try (try parse(s) otherwise 0) as Byte otherwise ...`.
- An element assigned through `for mutates` or in a `parallel` loop must fit the element type (`E3005`, `E3009`); 0.6.0
  stored any value, so `x = 98` went into an `Array with int(0 to 3)`.
  Fix: `x = try w as Index otherwise 0`, or give the array a wider element type.
- A constant or bound past `i64.max` is the number written: `"{u64.max}"` prints `18446744073709551615` where 0.6.0 printed
  `-1` (boxed as a `Stringable` and as an enum raw value too, and `fromRawValue(-1)` no longer finds `u64.max`). A counted
  `for` counts by its numbers, so `0 upto v` runs where `v` is 2^63 and `v to 3` does not. A negative value joined with one
  past `i64.max`, as `[-1] if c else [u64.max]` or as the two bounds of a `for`, is `E3005`.
  Fix: for the signed reading of the bits, store the value in a `bits(64)` alias and cast that to a signed one; cast both
  elements or bounds to one alias.
- Negative constants are held to what they can be compared with. A comparison of a `bits(64)` value with one no longer
  proves a cast (`E3057` after `if x >= 0 and x <= -1`). A `match` range bound outside the subject's type is `E3005`
  (`-3 to -1` over an `int(0 to u64.max)`). A constant below `i64.min` is `E2011`, or `E3005` for a negation, where 0.6.0
  kept the low 64 bits.
  Fix: bound and match with values the type holds (`x <= 3`, `0 to 2`), or write a wrapping negation over `bits(64)`.
- A tuple cast converts each element as `element as T` alone does, so a literal under `as` with a character or enum case
  into an integer column is `E3009` or `E3131`. A cast also takes its operand: the source cannot be used after a cast that
  converts an element (`E3102`), and a borrowed tuple cannot be cast (`E3900`).
  Fix: cast a copy, `t.clone() as T`; convert the element first (`.rawValue`, the code point).
- In `extension int`, `Self` is the receiver's integer type, so arithmetic, bitwise operators, shifts and negation on it
  are `E2004` (`Cannot operate on Self and int`). A `Wide = int(0 to u64.max)` receiver now prints, compares and sorts
  unsigned.
  Fix: convert first, `try self as FullRangeInt otherwise ...` (or `self as Word64` for its bits).
- An array size that overflows a word panics `panic: array size overflows` (0.6.0: `panic at arrays.maxon:<line>: ...`), and
  an allocation past 2^48 bytes ends `fatal error: runtime: out of memory`, exit 2.
  Fix: update a test or script that matches the old text.
- Where the branches of a conditional, the arms of a `match`, or a call and its `try` fallback are arrays of bare numbers
  of different ranges, only a literal, or a `let` bound to one, is built as the joined array; a variable, a clone, a tuple
  element or a call's result of another range is `E2028`, `E3005` or `E3059`.
  Fix: give every value one written element type, as `Nums from [300]` beside a variable made as `Nums from [1, 2]`.

#### Enums and unions

- Integer raw values that no one 64-bit type holds (a negative one beside one past `i64.max`, or counting past `u64.max`)
  are `E3032`. A compiler-made enum's constant `.rawValue` (`ArrayError.emptySlot.rawValue`) is the case's position, where
  0.6.0 folded every one to `0`.
  Fix: keep all raw values within `i64` or all within `u64`; compare the case itself where code relied on `0`.
- Cases that write characters or named constants are held to what they write: two equal raw values are `E3031`
  (`first = 'n'` and `second = 'n'`, or two constants equal to `"s"`), `fromRawValue` finds a case by the constant's value,
  and interpolating such a value writes the raw value (`"{Direction.north}"` is `n`, not `north`). The runtime `.rawValue` of
  a type whose integer raw values are constants is a `Count` or `FullRangeInt`, not the constants' alias.
  Fix: give each case its own value; interpolate `.name` for the name; write `try value.rawValue as <alias> otherwise ...`.
- A `try` that leaves on failure (`otherwise panic(...)`, `return`, `throw`, or none) and gives an enum value where its
  number is wanted now gives the case's raw value: `show(try colorOf(x) otherwise panic("no"))` prints `20` for
  `green = 20`, where 0.6.0 printed the case's position, `1`.
  Fix: where the position was relied on, write `.ordinal` on the value.

#### Ownership and borrowing

- A change through a place that a method or a collection's `get` lends is a change of the receiver: assigning through it,
  passing it `mutates`, or calling a `mutates self` method or a capture-mutating function value on it, through any chain of
  such calls. It is `E3186` while what the receiver lent is still in use (a `let` or `var`, a `for`, a `match`, an argument,
  an operand, a part of a string, an assignment's target), and `E3943` or `E3102` while a coroutine has the receiver. A lent
  place passed `mutates` to an `async` call lends the receiver to the coroutine, and is `E2015` unless the receiver is a
  local `var` or a `mutates` parameter (or a field of one) and the place is no element of a collection.
  Fix: change after the last use of what is lent, or keep a `.clone()` of it; walk a copy; await the coroutine before using
  the receiver.
- No other argument of a call, nor its receiver, may take or change what the argument of a `lazy` parameter reads, however
  deep: in a nested call (`show("{xs.count()}", y: names(xs))` with a `consumes` or `mutates` parameter), a branch, a
  fallback, an interpolation or a closure called there (`E3983`). The same holds for a change of what a `let` it reads was
  lent from, for a change made through a lent place inside the lazy argument, and for a lazy argument that calls a
  `mutates captures` function value.
  Fix: bind the lazy argument's value with `let` before the call, and pass the name.
- What a call of a function value gives, where it holds a borrow (an iterator, a view), borrows the function value, whose
  closure may own what it points into. Returning or storing it where it may outlive the function value is `E3927`
  (`return f()` over a local `f`; `return ops.pick(items)` over a local `ops` whose field holds even a named function;
  keeping what `make()()` or `f.clone()()` gives), and assigning the function value, or calling one that mutates its
  captures again, while the result lives is `E3186`. A closure that stores into a captured variable a value borrowing its
  parameters or other captures is `E3927` too. A named function, a closure that captured only copies of scalars and a
  `let` bound to one lend nothing.
  Fix: keep the function value in a local that lives as long as what it gives (bind `make()` first), or take it, or the
  record holding it, as a `let` parameter; call a named function by name; copy a view that must outlive it (`toArray()`);
  have a closure return the value and store it where it is called.
- More values that hold a borrow are held to what they borrow (`E3927` where one may outlive it, `E3186` for a change while
  it lives). A record, tuple or union that holds a view and also owns storage lends itself, so `return keep.shown()` over a
  local `keep` is refused. A variable, field or `self` is not given a value that borrows itself
  (`self.shown = self.items.slice(..)`, `E3927`). An error that holds a borrow (a payload that is an iterator) borrows what
  the failing call was lent: its handler, where it names the error, may not change that, and may not let it borrow what the
  `try` declares; passing it on past a local is `E3927`.
  Fix: keep the record or value in a local that lives as long as the result, or store a copy (`toArray()`); leave the error
  unnamed (`otherwise 'h'`) where the handler does not read it, or declare what it borrows outside the `try`.
- While a mutating closure that changes `self` lives, nothing else uses `self` written out, whole or a part of it (`E3186`),
  as it was for a bare field and for a `mutates` parameter: `show(function() gives self.renew(), p: self.port)`.
  Fix: read what the call needs into a `let` before the closure is made (`self.port.clone()`), or end the closure first.
- Views, temporaries and the parts of a literal are held as places are. A place lent through a view argument
  (`firstOf(names.slice(..))`) holds the array, so changing it while the result is used is `E3186`; so is a later argument
  that changes what an earlier view or `self.firstName()` holds (`show(names.slice(..), w: wipe(names))`), and a later part
  of a tuple, record literal or case payload that changes or moves what an earlier one borrows (`(walkOf(items),
  grow(items))`). A `try` with a fallback holds what the fallback holds too, so a local fallback in a function that
  `returns borrowed` is `E3926`, and a binding keeps a fallback the statement makes only until its block ends or it is
  assigned again (`E3927`, `E3186`). A branch of a conditional or `match`, a side of a `try` and a lazy argument give no
  value that borrows what they make and drop (`walkOf(makeItems()) if c else w`, `E3927`), and a view stored through a lent
  place must not outlive what it borrows (`E3927`).
  Fix: compute the later argument or part into a variable first, copy instead of borrowing (`.clone()`, `toArray()`), end
  the view before the change, or bind what a branch borrows to a local before it.
- The `await` of a function that returns a managed place `borrowed` (`await async pick(tags)`) gives the borrowed place,
  held to its lenders as without `async`: changing `tags` while it is used is `E3186`, and moving it into an owner `E3900`
  or `E3901`. The promise is awaited or cancelled in the function that started it, never returned, stored or passed on,
  even where the call was lent only a literal (`E3212`). The variable of any promise whose `async` call was lent data may
  not be passed to a `mutates` parameter (`E3212`).
  Fix: change `tags` after the last use, or copy: `(await async pick(tags)).clone()`; to hand a promise on, start a
  function that returns its own value (`return tags.clone()`); give each promise its own variable.
- A method that returns a borrowed place lends it to be changed only as a place of the declared result type. With a
  read-only receiver, a place of another type (an `int` field as a `float`, a range as another typealias, a subtype as its
  parent) is given as a converted value to read, and changing it is `E2013`; a `mutates self` method that returns one is
  `E3926`, as is one of a generic type or an interface extension that returns a String literal.
  Fix: declare the result with the place's type, change the field or element itself, or declare `returns T`.
- A `let` field cannot be changed through what a method lends, nor can anything inside one. A `mutates self` method that
  returns such a place with `returns borrowed` is `E3926`. A method with a read-only receiver that returns one lends what
  it returns only to be read, so changing it is `E2013`, as is changing a `let` field selected from a lent place
  (`h.first().letField = v`).
  Fix: declare the field `var`, or lend it from a method without `mutates self` and only read it.
- A change through a lent place, or through the variable of a `for mutates` or a parallel loop, ends what the compiler knew
  of the receiver or collection: an index, a table key or an arithmetic operation proven before it needs proof again
  (`E3057`), also after a call that does this to its parameter. So does an element at an index that changes, also within one
  statement (`xs.get(i).n = next(i)`).
  Fix: test again after the change, read with `try ... otherwise`, convert a key with `try t.check(k)`, or change the index
  in a statement of its own.
- An element of a frozen collection is never lent to change: `for mutates` over a frozen array, a change through the
  variable of a loop over one, and a change of what `get` lends from a frozen array or map are `E3197`. So is a change of
  frozen contents selected from a place that a method lends (`h.first().frozenField.count = 1`), and a `mutates self`
  method that returns them with `returns borrowed` is `E3926`.
  Fix: change a copy, `var c = thaw(frozen)`.
- A value moved in the condition of a `while` is moved again on the next pass (`E3102`), as one moved in the body is.
  Fix: make the value inside the loop, or move it once before the loop and test the result.

#### Loops, iterators and views

- A `let` or `var` bound to what a value lends is not read after a loop or a move has changed the value (`E3186`): in the
  next pass, the first statement of the body, another iteration of a parallel loop or after the loop. A `for` changes what
  it walks where its `createIterator()`, `current()` or `advance()` takes `mutates self`, and over `drain()`; `for mutates`
  and `parallel` change it where the body changes the variable. A `match consumes` arm that reads what the moved field lent,
  and a failure handler that reads what was lent by a value already moved into an earlier argument, are refused too.
  Fix: bind it again after the change (first in the body), or bind a `.clone()` before the loop, `match` or call.
- A `for` is held to what the written calls of `createIterator()`, `current()` and `advance()` are. A `createIterator()`
  that takes `mutates self` needs a changeable collection, so a `let`, a `let` parameter or a field of one is `E2013`
  (through an interface too); so does a bound whose `createIterator()` returns a borrowed cursor without taking
  `mutates self`. Over a frozen value, any of the three taking its receiver as anything but `let` is `E3197`. A `current()`
  or `advance()` that takes `consumes self` or `destructs self` is `E3996`, and a `createIterator()` that takes it moves
  the collection, so a later use is `E3102`.
  Fix: declare the collection `var` or the parameter `mutates` (in a bound, `createIterator(mutates self)`); walk a
  `.clone()` or a `thaw` where it must not change; declare `current()` with no receiver convention.
- The variable of a `for mutates` is an element of the array it walks. Passing it `mutates` beside the array, or beside
  anything that holds the array, is `E3186`; so is a change through it while a `let` bound in the body to an element of the
  array is still used, or inside an inner `for` over the same array. While a coroutine started in the body has the array,
  a change through it is `E3943` or `E3102`. While a closure that reads the variable lives, replacing the element is `E3186`.
  Fix: read what the call needs into a `let` before the loop or pass a `.clone()`; change the element after the last use of
  the `let`, or before the closure is made; await the coroutine first.
- A loop that is not unrolled and gives two variables lent tuples of twelve interface values each, each tuple made from
  the other variable's values (`t = turn(u.0, ...)`, then `u = turn(t.0, ...)`), is `E5001` on x64: it needs 15 registers
  of 14. 0.6.0 compiled it.
  Fix: hold at most eleven interface values in each such tuple, or give only one of the two variables a new tuple in a pass.

#### Tables and keys

- Through a method that lends a place in a value holding a table's owner inside it (`w.keys().push(k)`), or through a
  requirement on a type parameter or an interface (`s.lent().push(k)`), no key is stored (`E3057`), nor is a table replaced
  where the owner holds keys of it elsewhere: the call does not name the owner. A key read through such a lend, or from the
  variable of a `for` over a cursor that holds an owner of its table or that `createIterator()` makes, is not known to be
  the table's. In a generic function, a store through such a lend
  (`exchange(s.slot(), value: v)`) is refused where it runs with a type that holds a key.
  Fix: store through the owner by name (`w.owner.kids.push(k)`), or call a method or requirement that takes the key
  (`addKid(k)`, met with `try self.nodes.check(k)`); index with a key from such a read after `try t.check(k)`.
- Every key that the owner of a table stores is proven one of its keys: a number written there (`t.kids.push(0)`,
  `t.root = Option.some(9)`), a key stored through a `try`, a loop's variable or a generic type's method, and
  `resize(n)` on an array of keys, which fills it with zeros, are `E3057` otherwise. So is giving the table that a method
  of the owner lends to `exchange` or to a function that may replace it, while the owner holds keys of it.
  Fix: store the key that `push` gave or `try t.check(n)` returns; shorten with `truncate(n)`; replace the owner whole.

#### Defaults, closures and interpolation

- What the default of an argument makes ends with the statement of the call that leaves the argument out, and what the
  default of a field makes ends with the statement of the record literal. Binding, storing or walking what a call gives out
  of a default, past that statement, is `E3927` (`let x = pick()` of `function pick(items Nums = numbers()) returns
  borrowed Nums`), and returning it from a function that `returns borrowed` is `E3926`. A result or error that holds a
  borrow (an iterator) borrows the default whether or not the function puts it there; a function that returns a place from
  a view in a `var`, a destructuring, a `match` binding or a loop variable may give out any parameter; and a call that could
  store the default's borrow through a `mutates` argument is refused. A default in the program's constant data is lent as
  before.
  Fix: bind the value to a variable and pass it (`let items = numbers()`, then `pick(items)`), or copy (`pick().clone()`);
  where a call could store it, declare the parameter `consumes`; give such a field no default.
- Code that runs where it is used is judged there for waits and sends: the default of a parameter or field that is left
  out, a constant's value and a record or function raw value, and a function named as, or given by, a parameter's default.
  A message, `finish` or `spawn` factory that reaches a reply wait this way is `E3221` (a policy's `admit` or `shed`, or a
  method meeting a `requires service` interface, `E3210`), and a posted kind's handler that reaches a send of a kind with
  no policy is `E3957`.
  Fix: pass the argument or write the field where the message calls; read the constant or raw value outside the message and
  pass it in; or take the wait or send out of the default, the value or the function it names.
- An interpolation calls `toString` as the written `x.toString()` does, and a comparison operator calls `equals` or
  `compare` the same way. A `toString` that takes `mutates self` is `E2013` on a `let` or a temporary, `E3197` on a frozen
  value and `E3186` where the value is borrowed. One that takes `consumes self`, or its format as `mutates` or `sets`, and
  an interface's `equals` or `compare` that takes its receiver or operand as anything but `let`, are `E3187` there. The
  text of a `toString` that `returns borrowed String` is held until the string is joined, so a later part that changes the
  value is `E3186`.
  Fix: interpolate a `var` or a `.clone()`, compute a later part into a variable first, or declare no convention; write
  `a.equals(b)` as a call.
- A closure that would own a value holding a promise at any depth, or a generic closure at an instance whose type argument
  holds one, is `E3141`.
  Fix: copy the fields the closure reads into locals first (`let n = holder.n`), or pass the holder to the closure's call.

#### Interfaces and conformances

- A generic interface named after `extends` or `implements` is written with its arguments (`E2056`), and an interface with
  no `uses` takes no `with`, in a clause or as `Iface.handle with X` and `Iface.take.sendError with X` (`E2055`). An
  interface no longer takes its parent's arguments from a `uses` of its own, or from a conformance written beside it.
  Fix: declare the parameter and pass it on, `interface Sub uses Item extends Walker with Item`; write `implements Sub with X`
  for `implements Walker with X, Sub`; delete a `with` where there is no `uses`.
- `BidirectionalIterator` and `CoalescingPolicy` now declare the parameter they pass on, so implementing either implies its
  parent at that argument. A bare `implements BidirectionalIterator` or bound `where T implements BidirectionalIterator` is
  `E2056`, and so is naming the parent beside it.
  Fix: write `implements BidirectionalIterator with X` in place of both conformances, and `CoalescingPolicy with M` in place of
  `OverloadPolicy with M, CoalescingPolicy`.
- A type implements an interface once, at one binding. Two ways to one interface that differ in their associated types
  (`implements Left with String, Right with Integer` over one `Base`, an `extends`, or two bounds of one parameter) are
  `E3995` at the second.
  Fix: bind the interface alike on both paths, or keep only one of the two.
- Where extensions of two modules give a type two bindings of one interface, the first module visited no longer wins. A call
  that infers an associated type from such an argument alone is `E3179`, a bare widening or a call of an interface
  extension's method is `E3941`, and a bound that names neither binding is `E3133`.
  Fix: name the binding: use the result where its type is declared, or write `(t as Base with Integer).again()`.
- Some methods no longer meet a requirement (`E3016`): one with type parameters of its own; a library type's method that is
  not `public`; a `Table`'s or `SideTable`'s `get` and `set`; and a built-in method that not every instance could call
  directly, such as an `Array`'s `contains` over elements that may not be `Equatable`, `awaitAny`, `readWord64` or a
  `Promise`'s `cancel` (a raw member such as `requestCancel` is `E3185`).
  Fix: give the method no type parameter; declare the method in your extension; add the `where` the message names (`extension
  Array implements Finds with Element where Element implements Equatable`); or wrap the value in a type of your own.
- A requirement that lends (`returns borrowed` of a view, or of a scalar from a `mutates self` method) is not met by a method
  that gives a value (`E3016`). A `mutates self` method that lends a tuple is `E9000`: a store through it was lost.
  Fix: declare the method `returns borrowed` and lend a place or view that `self` holds, or drop `borrowed` from the
  requirement; drop `mutates` from a method that lends a tuple.
- Interfaces, instances and typealiases that only share a name are no longer taken for one another. A value put in two modules'
  interfaces of one name runs each one's own method, and `try h as Box with (Source with String)` of a `Box with (Source with
  Count)`, or of another function typealias of the same shape, fails with `CastError.otherType`.
  Fix: cast to the type the value was made with, and call the method of the interface you mean.

#### Generics and bounds

- Every instance is held to every bound, where it is written and in generic code whether it is called or not (`E3017`): a
  typealias over a bound declared later or naming a typealias, a bound handed up by `extends`, a conditional conformance's
  condition that the generic's own `where` does not give, and `Copyable` or `Droppable` that an interface extends but the
  argument, such as a `noncopyable` box, does not have. A conflicting `where` over an inherited bound is `E3995`.
  Fix: give a type argument that meets the bound, add the bound to the generic's `where`, or declare the conformance in the
  module of the call.
- Generic code is judged at each set of type arguments, not only at the first: a message that calls through a bound a method
  that waits on another party is `E3221`, and a handler that reaches that way a send of a kind with no policy is `E3957`.
  Fix: take the reply in another message, name a `@policy` on the kind sent, or leave the wait or send out of that method.
- A type parameter's value bounded by one interface is not converted to another interface's value, even a parent's (`E3005`);
  0.6.0 could run the wrong method.
  Fix: pass the value as its own type, or bound the parameter by the interface it is put in.
- Generic code cannot put into an interface value a result whose type, at that instance, may hold a promise (`E3919`) or an
  OS handle (`E3217`), where the associated type is itself held at an interface.
  Fix: bind the type parameter to a type that holds neither, or call the method on the value itself.
- A bounded type parameter of an interface may stand for a borrowing type, such as a cursor or a view, only where an instance
  requirement returns it by value (`E3927` at the conformance, and in code that stores or captures such a value).
  Fix: bind an owned type (`toArray()` of a view), or declare a requirement that returns the parameter.
- A bare `float` or `int` binds no associated type (`implements Taker with float`, in a bound or an `extends` too):
  `E2062` or `E2061`.
  Fix: bind a ranged alias, `FullRangeFloat` or `FullRangeInt` for the whole kind, and write it in the methods.
- `sendable` and `isolated` in a `where` clause are region bounds, so an interface of either name bounds nothing, and a
  function's or an extension's `where` that writes one is `E3215`.
  Fix: rename the interface.
- A parameter's default that drops a value of a type parameter needs `Droppable` stated by its own function or type
  (`E3919`), whatever another method states.
  Fix: add `where T implements Droppable` to the function with the default.
- Interpolating a value of a type parameter calls the `toString` of its bound for an enum, a union or a `Character` too,
  where 0.6.0 wrote the case name, raw value or character.
  Fix: where the case's own name is wanted, return `.name` or `.rawValue` from that `toString`.
- A static `let` of a generic type whose value depends on the instance (a closure that calls a static through a typealias of
  the type, a literal of such a typealias, or a read through `Self.` of a static that does) is one per instance. `Wrapper.v`
  is `E2056`.
  Fix: read it through an instance, `typealias Names = Wrapper with String`, then `Names.v`.

#### Preconditions

- A method that meets a requirement of an interface has exactly that requirement's preconditions, its `requires` clauses and
  table-key ties, and a method that meets several needs the same on each (`E3977`). 0.6.0 let a call through an interface
  skip them.
  Fix: give the requirements the same lines, or test in the body, `let key = try self.t.check(k) otherwise ...`.
- A `requires` clause is proven by every call: through an interface value or a bound, by `==` and `<`, an interpolation,
  `Type from`, a `for`, and a case of a service's message union (`E3976`). A line on the cursor that `createIterator` makes for
  a `for` is `E3978`.
  Fix: test the condition with `if`, or add a `requires` clause to the caller; for such a cursor, walk it with a `while` that
  calls `current` and `advance` by name.
- What a test learned of a place is forgotten after a `for` moves it, or an interpolation's `mutates self` `toString` changes
  it, so a later line, access or arithmetic that relied on it is refused (`E3976`, `E3057`).
  Fix: test it again after the loop or the interpolation.

#### Extensions

- A method that an interface's extension adds, called through a bound on a frozen value, is `E3017` where it takes its
  receiver as `mutates` or `consumes`, or gives or takes `Self` other than as a `let` parameter; 0.6.0 built a program that
  crashed.
  Fix: give the generic code an owned value, `thaw(...)`.
- An extension outside a type's directory no longer reaches its unexported members by bare name, in a closure, a static's
  `self.field = ...` or a `Self{...}` literal (`E3014`). A bare name that is a static `let` or typealias of the type now means
  that member, over a declaration of the extension's own module (`E3008` if unexported).
  Fix: export the member, or call a method the type declares; qualify the module's declaration with its module's name.

#### Services

- A function whose result can hold a `Reply` through a type declared after the function, or in another file of its module,
  is `E3222`, as one whose type is declared before it is.
  Fix: keep the `Reply` in the service's state, a container or a message argument, and answer it where it is held.
- Only a `service` implements `Ends`: a `type`, `enum` or `union` that does is `E3998`. An `extension` adds no message,
  factory or `finish` to a service, no conformance to an interface of the library's `services` module (`Ends`, `StopsNow`,
  the policy interfaces) and no method that meets one (`E3994`), and a type's declaration must itself meet the
  requirements of such an interface (`E3016`). In 0.6.0 an extension's members escaped the rules of a service, and its
  `finish` never ran.
  Fix: declare the message, `finish`, `admit` or `shed`, and its `implements`, in the type itself. Where a value that is no
  service has something to end, give it a destructor (`destructs self`) and call it.
- A service's state is made only by its factory and stays with its service: a record literal of a service's type outside
  such a factory, or a factory called without `spawn`, is `E3972`, and a state that is held by another state, copied,
  passed, replied, thrown, frozen or captured by an owning closure is refused too (`E3972`, `E3918`, `E3217`, `E3140`,
  `E3963`, `E3171`, `E3141`).
  Fix: build `Self{...}` in the factory, or make the value a `type` that the service holds; send fields or the handle.
- A service declares no message named `stopped`, `notifyStopped`, `post`, `mostQueued` or `isStopRequested` (`E3973`),
  which every handle has as a method. A field, constant or type named `reply` is what `reply.later()` calls its `later`
  on, so it no longer defers the reply.
  Fix: rename the message (and the interface requirement it meets), or the field, constant or type.
- A send from a cancelled coroutine of `main`, a test or what they start fails with the new `SendError.cancelled` where
  backpressure would park it (0.6.0 waited for the service to catch up). `SendBusyError` and a message's own send error
  gain `cancelled` too, so a `match` that named every case is `E2026`.
  Fix: add a `cancelled` arm, ending any arguments it holds as the `serviceStopped` arm does. Where a reply's own error enum
  has a `cancelled` case, rename it or handle the send and the await apart (`E3991`).
- What a message, a factory or a `finish` runs in a coroutine or a `parallel` loop now works for its service, as its own
  code does. `self.stop()` and `self.stopNow()` there stop it (0.6.0 could ignore them), `underLoad()` gives its load (it
  could be `false`), a send to a service that is behind no longer parks, and the service's end (`wait()`, `stopped()`,
  `notifyStopped`) waits for services ended there.
  Fix: move out of the coroutine or loop a stop that should not happen. Where a parked send bounded a queue, send a batch
  per message and continue with a message to `self.handle`, or send from `main`.
- A generic service is judged at the instance that is spawned, also from generic code: an error that cannot cross back to
  the sender is `E3140`, a state that holds a promise is `E3216`, and a state that cannot be dropped, with no `Ends`,
  is `E3956`, such as one that keeps service owners in an `Array with T`.
  Fix: throw and keep only what can cross and be dropped: await a coroutine in the message that starts it, and use a
  service's `.handle` as the type argument, not its owner.
- A case written after a typealias of an instance, `BoolBox.Message.put(x)`, whose payload mentions a type parameter is of
  that instance, inside the generic service's own code too, so a payload value of another instance is `E3005`. 0.6.0 ignored
  the typealias and compiled it.
  Fix: write the case after the bare name, `Box.Message.put(x)`, or after a typealias of the instance the value is of.
- A variable, field or collection of a generic service's messages holds those of one instance, so another instance's is
  `E3005`, and so is any instance's where a case that fixes no type parameter typed the place (`var m = BoolBox.Message.tick`,
  then `m = BoolBox.Message.put(x)`). 0.6.0 compiled both.
  Fix: give the place its instance where it is made, `var m = BoolBox.Message.tick as BoolBox.Message`.
- A failed send to a generic service of a message that takes a value that cannot be dropped now gives the arguments back
  in the message's own send error, as for other services. Dropping that error (`otherwise ignore`) is `E3919`.
  Fix: `otherwise (e)`, then `match consumes e` and end what the `serviceStopped` and `cancelled` arms hold.
- More ways of waiting are found in code that holds a service (a message, a factory, a `finish`: `E3221`): a `for`,
  an interpolation, a comparison or a `Type from` literal whose method awaits a reply, and a function value that awaits
  one, passed through a type parameter's bound. Policy hooks (`admit`, `shed`) are held to the same rule (`E3210`), since
  `OverloadPolicy` and `SheddingPolicy` now `requires service`.
  Fix: send the request with the service's handle and handle the reply in another message, or wait from `main` or a
  coroutine it starts.
- `PerClientFair` takes a type that implements the new `ClientKey` interface in place of a key function, as a second type
  argument, and `PerClientFair.Key` is gone.
  Fix: declare `type ByClient implements ClientKey with Api.Message` with a `clientOf(message Api.Message) returns Count`,
  then write `PerClientFair with (Api.Message, ByClient)` and `PerClientFair.create(ByClient.make())`.
- A program built with `--count-allocations`, as every `maxon test` program is, now waits as `main` returns for green
  threads that are in a blocking call (a read of standard input, a file operation, a file lock), where it exited with 99.
  A call that never returns keeps the program running.
  Fix: before `main` returns, end what the call waits for, and `wait()` on a service whose messages are to run.

#### Promises, cancellation and parallel loops

- `Array.awaitAny` and `Slots.awaitAny` take `mutates self` (`E2013` on a `let` parameter), and with no promise left to
  wait for they panic at once, where 0.6.0 hung or ended in a deadlock.
  Fix: declare the collection `var` or `mutates`, wait from one coroutine at a time, and check `count()` first.
- A cancel now reaches further: the coroutines the cancelled one awaits (`await`, `awaitAny`), down the chain, and every
  iteration of a `parallel` loop it runs. Their sleeps and event waits end early. Results still arrive.
  Fix: run work that must take its full time outside what may be cancelled, or send it to a service.
- A cancel, or the drop of the promise, ends a wait for a child process (`Subprocess.run`, `MxSubprocess.run`), which
  fails with `ioFailed`. The child is not ended. 0.6.0 waited for it.
  Fix: `await` where the child must have finished; to stop it early, end the run with a `RunEnd`, or call
  `Process.endDescendants()` after the cancel.
- Dropping a value now cancels every promise it holds, at any depth, before it waits for any, so a coroutine that had not
  started never runs. In 0.6.0 some of those nested in records, union payloads or cleared elements ran.
  Fix: `await` a promise whose coroutine must run before what holds it is dropped.
- A promise whose result or error cannot be dropped (it has a destructor, holds one, or owns a service) is not cancelled
  (`E3017`), dropped with what holds it or discarded (`E3919`), and `async` takes no service owner (`E2015`).
  Fix: `await` it and end the value; empty a collection of such promises and call `dropEmpty()`; pass `.handle`.
- `async File.readText(path)` and other `async` calls of built-ins now lend their arguments as any `async` call does,
  where 0.6.0 moved them in: changing or moving the local before the `await` is `E3943`, and the promise cannot leave the
  local's scope (`E3212`).
  Fix: pass `path.clone()`.
- A `parallel` loop's error must be able to leave its iteration: one that may hold a promise or an OS handle is `E3963`
  (0.6.0 panicked), and one that cannot be dropped is `E3919`, since the loop keeps one error and drops the rest. In a
  `test`, a failing iteration may not drop a live promise or a value that must be ended (`E3212`, `E3213`, `E3919`).
  Fix: handle the failure in the loop's body, end what is held there, and throw an error that can be dropped; in generic
  code bound it `where T implements Droppable`.
- A program's `extension Promise` may not declare `requestCancel`, nor an `extension Slots` `dropEmpty` (`E3006`).
  Fix: rename the method.
- `SampleTimer.wait()` parks only its green thread, so other coroutines run between samples; `SampleTimer.ready()` is
  removed, the first deadline is one interval after `create`, and missed deadlines collapse into one.
  Fix: delete the `ready()` calls; count elapsed periods with `Clock.nowNanos()`, not by counting waits.

#### Standard library

- A program's `extension` cannot add a member under a name the library now has: `String.cutPrefix`, `cutSuffix` and `lines`;
  `Array.findFirstWhere`, `binarySearch` and `binarySearchBy`; `int.fromDigits` (each `E3942` where the name is used); and
  `Option.holds` (`E3006` at the declaration). Every other new library member of an existing type can collide the same way.
  Fix: delete your member and call the library's where it does the same work, or give yours another name.
- Library declarations that were public only for the library's own use are hidden from programs (`E3011` for a type, `E3004`
  for a function, `E2004` for a constant, `E3018` for a field, `E4006` for a method): the inner typealiases of the
  collections and iterators that an `extension` of yours could name bare (`ElementKeep`, `SortComparator`,
  `ElementPredicate`, `ElementTransform`, `ElementMemory`, `Entry`, `Key`, `Values`, `ArrayIter`, `ListIter`, `SetIter`,
  `SlotMapIter`); `AeadSealedParts`; `PostedMessage.registered`; `WallClock.appendRfc3339Millis` and
  `appendRfc3339Nanos`; in system/debuggee `DebugTransferBytes`, `NoTraceSignal`, `TransferSize` and `transferSizeOf`; and
  in system/subprocess `ChildProbeMs`, `DefaultPumpWaitMs`, `OutputHealth`, `SpawnEnvironment`, `SpawnPreparation`,
  `StdinFeed`, `StdioRuntimeTriple`, `StreamCapture`, `awaitChildEnd`, `concludeChild`, `ChildPump.pollWithoutRearming` and
  `PumpTail.drainAndEndHolders`.
  Fix: in an extension, declare the alias you need (`typealias Keep = function(Element) returns bool`,
  `typealias Iter = ArrayIterator with Element`); elsewhere use the documented API that wraps the declaration (an `Aead`'s
  `seal` and `open`; `Subprocess`, `StreamingSubprocess`, `ChildPump` and `runChildFedAfterLine`).
- The grapheme functions of text/unicode are gone or hidden: `countGraphemes`, `byteIndexToGraphemeIndex`,
  `findGraphemeStart`, `findGraphemeEnd`, `graphemeOffsetToBytePos`, `graphemeBreakProperty`, `isExtendedPictographic` and
  `BreakProperty`.
  Fix: use `String`'s own operations: `s.count()` for `countGraphemes(s)`, and `indexAfter`, `indexBefore` or iteration for
  the rest.
- `JsonDoc.get(id)` lends the node in place (`returns borrowed JsonNode`) where it returned a copy, and `JsonDoc.add`,
  `JsonNode.stringNode`, `arrayNode` and `objectNode` consume their arguments. Changing the node `get` gave is `E2013`,
  passing a borrowed value to one of the others is `E3900`, and using a value after passing it is `E3102`.
  Fix: write `doc.get(id).clone()` where the copy is changed or kept, and pass `.clone()` of a value you borrow or use again.
- `Math.sin`, `Math.cos` and `Math.tan` compute as Go's `math` does, so results differ in the last digits, mostly for
  arguments past π/4: `sin(π)` is `1.2246467991473515e-16` where it was about `-1.7e-13`. They now answer in constant time,
  and give NaN for ±inf and NaN, where ±inf never returned.
  Fix: update expected output or tests that pin the digits of a sine, cosine or tangent.
- `HeapStats.allocationsTagged`, `HeapStats.bytesTagged` and `HeapBucketIndex` are removed: they answered 0 in every build.
  Fix: delete the reads.

#### Networking and HTTP

- Every `HttpHandler` must decide whether to accept a request before the server reads its body; a handler without the
  method is `E3016`.
  Fix: add `function admit(head RequestHead) returns HttpAdmission` to each handler and return `HttpAdmission.accepted` to
  keep its behaviour.
- `HttpServer` answers `400 Bad Request` without calling the handler for a malformed `Host` field: an invalid IP literal,
  an incomplete percent escape, or a port that is not a number from 0 to 65535.
  Fix: send a nonempty host, put an IPv6 address in brackets and write the port in decimal digits, as in `Host: [::1]:8080`.
- `parseRequestHead` takes one more argument, `mutates fields HeadFields`, after `maxFields` (`E3036`): the room it reads
  field lines into, which one caller reuses from request to request.
  Fix: declare `var fields = HeadFields.create()` and call `parseRequestHead(bytes, from: 0, maxHead: 32768, maxLine: 8192,
  maxFields: 100, fields: fields)`.
- The HTTP internals that programs could reach are hidden or removed: `httpBuildRequest`, `httpConnectTargetOf`,
  `httpResponseStatusOf`, `HttpConnectTarget`, `HttpResponseStatus`, `HttpUrlScheme`, `httpParseRequestHead`,
  `HttpRequestHead` and `httpDeclaredBodyLength` (`E3011` for a type, `E3004` for a function).
  Fix: use `HttpClient` and `HttpServer`, or read a request's head with `parseRequestHead`, which frames its body.
- The TLS internals are hidden from programs: the TLS 1.2 and 1.3 key schedules and record protection, the handshake
  messages and codec, the client and server handshake types, `TlsSession`, `TlsEndpoint` (which a type of yours can no
  longer implement), `TlsClientConfig`, `TlsServerConfig`, `TlsPrivateKey`, `TlsX509Peer`, `TlsHandshakeError`, the other
  `Tls12*`, `Tls13*`, `Tls*` wire types and `tls*` helpers, and `TlsIdentity`'s `chain` and `key` fields; `TcpStreamReader`
  and `TlsStreamReader` are gone by name too (`E3011`, `E3004`, `E2004`, `E3018`).
  Fix: use `TlsClient`, `TlsListener`, `TlsStream`, `TlsClientOptions`, `TlsServerOptions` and `TlsIdentity.fromDer` or
  `fromPem`; spell a reader `StreamReader with TcpClient` or `StreamReader with TlsStream`.
- `X509.parse` accepts a certificate whose public key it does not verify by (P-521, DSA and others) where it failed with
  `X509Error.unsupportedAlgorithm`: `X509KeyAlgorithm` gains the case `unknown`, and checking a signature by such a key
  throws `X509VerifyError.unsupportedAlgorithm`. A `match` that does not name the case is `E2026`.
  Fix: add an `unknown` arm to a `match` over `X509KeyAlgorithm`.
- A host name resolves to every address it has, IPv4 and IPv6, and `TcpClient.connect` dials them as Go's `Dialer` does,
  so a name with an `AAAA` record can be reached over IPv6 where it got one IPv4 address. On Linux the resolver now works
  as Go's: it applies `/etc/resolv.conf`'s `search` suffixes and `ndots` (a name with no dot is tried with each suffix
  before it is asked as written, so it can reach a different host), and asks over UDP, falling back to TCP.
  Fix: write a fully qualified name with a trailing dot (`"host.example.com."`) to have it asked as written, or an address
  literal (`"192.0.2.1"`, `"::1"`) to choose the family.

#### Processes and subprocesses

- On every system, a run that collects a child's output takes a deadline. `Subprocess.run(executable, arguments)` needs
  `deadline:`, `Subprocess.runWithDeadline` is gone, `MxSubprocess.run(executable, arguments, deadline)` has no default,
  `Configuration.create(executable, deadline, workingDirectory)` takes it second, and every `deadline` is a
  `WaitDeadlineMs` (at least 1). `MxWaitDeadline` is `WaitDeadline` (`none` or `within(ms)`, so `within(0)` is `E3005`,
  as is a `Count` not proven at least 1), and `MxExecutable` is `Executable`.
  Fix: write `Subprocess.run(executable, arguments, deadline: ms)`, `Executable` and `WaitDeadline`; convert a `Count`
  with `try n as WaitDeadlineMs otherwise ...`; use `StreamingSubprocess` or `runDetached` for a child with no bound.
- On every system, `Configuration.runDetached()` and `MxSubprocess.runDetachedConfiguration` return the child's
  `ProcessHandle` where they returned its `Pid`, and the child gets the standard streams the configuration names where all
  three were discarded: `collect` (the default) is discarded, and an input of `bytes` or `hold` throws `spawnFailed`.
  Fix: ask the handle (`hasEnded()`, `waitExit`, `kill()`, `identity().pid`) and `close()` it; set a stream the child must
  not share to `discard` or `none`, and give bytes of input as a file.
- On every system, `Process.isAlive` is removed, since another process can take an id once its process has ended.
  `Process.endDescendants()` throws `DescendantsEndError` (`unlisted`, `unfinished`, `survived(pid)`) where it panicked.
  Fix: ask the handle that `runDetached()` or `StreamingSubprocess.openProcess()` gives, or the `ProcessIdentity` that the
  process's holder prints; write `try Process.endDescendants() otherwise panic("...")`.
- On every system, the `wait()` of a `StreamingSubprocess`, and a `pollExit()` or `pollTermination()` that sees the exit,
  let go of the child: its `details()` and `openProcess()` then throw `notFound`, and on Windows its id is free once no
  process holds a handle of it.
  Fix: read `details()`, or take `openProcess()`, before the wait.
- On every system, a run whose deadline passes after its child exited, while another process still holds the output open,
  throws `outputHeld` where it threw `timeout`: `MxSubprocessError.outputHeld(streams, status, stdout, stderr,
  exitTreeEnd)`, `SubprocessError.outputHeld`, `StreamError.outputHeld(reason)`, `PumpEvent.held(stream)` and
  `FedChildOutcome.outputHeld`. A `match` that names every case of one of these is `E2026`.
  Fix: add the `outputHeld` or `held` arm; wait for the other process before the child exits, or redirect its output.
- On every system, the library's tail timers are removed: `PumpTail`, `TailEnd`, `SurvivorEnd`, `RunEndsWhen`,
  `ChildRunReport.survivors` and the `endsWhen:`, `tailSilenceMs:` and `tailCapMs:` arguments of `runChildFedAfterLine`.
  `ChildEnd.deadline` carries the tree's end, a `ChildLineSink` needs a `held(stream)` method, and
  `MxCollectedOutput.create` takes a seventh argument, `exitTreeEnd`.
  Fix: delete those arguments; call `pump.drainAndRelease(child, into: sink)`; read `ChildEnd.deadline(tree)`; add
  `held(stream)`; pass `exitTreeEnd: ExitTreeEnd.notAsked` where a program builds an `MxCollectedOutput`.
- On every system, `MxSubprocessError.treeNotEnded(elapsedMs, ...)` is `treeNotEnded(cause, ...)`, the cause a
  `TreeEndCause` (`deadline(elapsedMs)`, or `start`, which only macOS gives), and `RunProcessError` gains `treeNotEnded`
  (`E2026` in a `match` that names every case).
  Fix: read `elapsedMs` from `deadline(elapsedMs)` of the cause, build one with `TreeEndCause.deadline(ms)`, and add the
  `RunProcessError` arm.
- On every system, a `ChildPump` delivers a line longer than its reader's cap in pieces, each a `said` event, and reads on,
  where it gave `broke(stream, reason: "a line ran past the reader's cap")` and stopped reading the stream.
  Fix: to refuse long lines, add up the bytes of the pieces and refuse there.
- On every system, `Process.enterBackgroundPriority()` and `BackgroundPriority` are removed, and `ProcessPriorityError`
  gains `unexplained` (`E2026` in a `match` that names every case).
  Fix: call `try Process.setPriority(ProcessPriority.background) otherwise ...`, read it with `Process.priority()`, and add
  the `unexplained` arm.
- On Linux and macOS, `ExitCode` is `int(0 to 255)`, where it was `int(0 to u32.max)` as it still is on Windows: a larger
  constant is `E3005`, and a value not proven to fit is `E3057`.
  Fix: write `try code as ExitCode otherwise panic("...")`, or run `maxon fix`.
- On every system, a program that panics, faults or meets a fatal error of the runtime exits with 2, where it exited with
  1 (panic, fault), 70, 92, 116 or 123, and lists every green thread's stack. A deadlock writes `fatal error: all green
  threads are asleep - deadlock!`. A SIGILL, SIGTRAP, SIGABRT or SIGSYS (and SIGQUIT, SIGSTKFLT, SIGEMT) on Linux and
  macOS, and an unhandled exception on Windows, end the same way with a `fatal error:` line, even where the program was
  started ignoring the signal; only an ignored SIGHUP or SIGINT stays ignored. On Windows a fault outside the program's
  own code is left to the code that handles it.
  Fix: check for exit code 2 and the line on standard error; watch `quit` (`InterruptWatch`) to live through a SIGQUIT.
- On every system, a child and every process it starts end when the program that started it ends, however it ends; only
  the program's own `runDetached()` outlives it. On Windows a program that runs a child needs Windows 10 or later, or a
  Wine that implements `NtCreateWaitCompletionPacket` and its two sibling calls.
  Fix: start a child that must outlive the program with `runDetached()`.
- On Linux, a deadline and `StreamingSubprocess.endTree()` end every process of the run's tree, one whose parent has ended
  and one a member started with `runDetached()` included. To hold the tree, the child's parent is a process of the runtime
  named `maxon-reaper`, so its `getppid` and its `parent` in `Process.list()` are no longer the program's id, and a start
  needs `/proc` mounted.
  Fix: start a process that must outlive a run's deadline from outside the run; pass a child the program's id explicitly.
- On macOS, a deadline, `endTree()`, `ProcessHandle.killTree()` and `Process.endDescendants()` reach only the live members
  of the process groups held for the run, the root or the program: a process that leads another group (a nested Maxon
  program's child, `setpgid`, a detached start) is left running and not reported.
  Fix: keep a process that an end must reach in its parent's group, or kill it by its own handle.
- On Windows, `ProcessHandle.killTree()` leaves a process that the tree started with `runDetached()`, as on Linux and
  macOS (a deadline and `endTree()` of a run still end it), and `kill()` of a process whose exit is under way throws
  `notFound`, not `notPermitted`.
  Fix: end a detached process through its own handle or `ProcessIdentity`; take `notFound` as ending.
- On Windows, a child of a program with no console (a service, a GUI program, an agent's tool), and every detached child,
  gets a console of its own with no window, where a window opened or the child had no console.
  `Process.endDescendants()` no longer reports that console's `conhost.exe`.
  Fix: none needed; no option starts a child with a window of its own.
- On Linux and macOS, `Process.namespace()` identifies the machine across reboots: Linux answers the machine id, `/` and
  the pid namespace link (`73a649...c5/pid:[4026531836]`) where it gave the link alone, and macOS the platform UUID where
  it gave the boot session's.
  Fix: read `/proc/self/ns/pid` or `sysctl kern.bootsessionuuid` for the old value.

#### Files, directories and paths

- On every system, `Directory.create` is gone (`E3004`).
  Fix: call `try Directory.createAll(path) otherwise ...`, or `Directory.createTemporary(pattern)` for a new directory.
- On every system, a `match` that names every case of `DirectoryDeleteError` or `TemporaryDirectoryError` is `E2026`:
  `Directory.delete` of a directory that another process holds throws the new `busy` where it threw `deleteFailed`, and
  `TemporaryDirectoryError` gains `badPattern` and `createFailed`.
  Fix: add those arms.
- On every system, `FileReadError`, `FileDeleteError` and `FileInfoError` are one enum, `FileAccessError` (`notFound`,
  `accessDenied`, `busy`, `failed`).
  Fix: rename all three to `FileAccessError`.
- On every system, `FilePath` has no `toString()` and is not `Stringable`: `"{p}"` is `E3016`, `p.toString()` is `E4006`,
  and an array of them has no `joined`.
  Fix: write `p.path`, `"{p.path}"`.
- On Linux and macOS, `\` is a byte of a file's name, where `FilePath` turned it into `/`; the compiler reads source and
  project paths so too (`X:` starts no drive, and a module directory with a `\` in its name is `E3182`).
  Fix: write paths with `/`; convert text that uses `\` with `text.replace("\\", with: "/")`.
- On Windows, a device path (`\\?\C:\a`, `\\.\C:\a`, `\\?\UNC\server\share`) is accepted, where `FilePath.from` threw
  `invalidCharacter`, and its prefix and volume are its root; `join` onto `\\server\share` writes the separator. A file URL
  whose escape spells a forbidden character (`%7C`) now throws `FilePathError`.
  Fix: drop code that relied on the throw for a device path, and a separator added by hand after such a root.
- On Windows, `Directory.list` returns an empty array for an empty drive root where it threw `notFound`, and throws where
  the system stops reading part of the way, where it returned a partial listing.
  Fix: test `isEmpty()` for an empty root, and handle the error as a listing that is not known.
- On Windows, `File.info` (and `FileStamp.of`) follows a symbolic link or junction, as on Linux and macOS: a dangling link
  throws `notFound` and a system paging file `busy`.
  Fix: ask about the link itself with `File.linkMode` and `File.readLink`.
- On Windows, every open of a file shares reading, writing and deleting, so reading, writing or deleting a file that
  another handle holds succeeds where it threw `busy`; `File.delete` of a program that runs, or just ran, throws `busy`
  where it threw `accessDenied`.
  Fix: exclude other processes with `FileLock.acquire`; match `busy` for an executable, or wait with
  `Directory.removeTree(path, waitForBusy: WaitDeadline.within(ms))`.
- On Windows, `Directory.removeTree` and `removeContents` empty a directory that another process runs in and report the
  directory itself, where they left its entries.
  Fix: move what must survive out of it first.
- On Windows, a console is read and written as UTF-8 whatever its code page (`Console.stdin()`, `CONIN$`, `CONOUT$`,
  `print`), where it used the code page's bytes. Pipes and files are unchanged.
  Fix: delete any code-page conversion.

#### Sampling and debugging APIs

- On every system, `SampledProcess` holds and reads a thread instead of copying its stack. Removed: `capture`,
  `SampleCapture`, `SampledStack`, `StackWindow`, `StackWindowOffset`, `StackReservation`, `trackSavedFrames`,
  `SavedFrame`, `SavedFrameLocation`, `signalTrampoline`, `SignalTrampoline`, `LinkRegister.isWithin`,
  `cyclesAreNanoseconds()`, and `SamplerError.signalTrampolineUnavailable` and `callingThread`.
  `cycles` answers a `SampleReading` of CPU nanoseconds (`settled` or `running`), and a thread of the caller's own process
  cannot be sampled (`ownProcess`).
  Fix: call `hold`, `read` from the held `registers`, then `resume`, or use `maxon profile run`; take nanoseconds with
  `reading.leastCycles()`.
- On every system, `SamplerError.accessDenied` is `notAttachable`, with a `message()` that says what the system refused,
  and the enum gains `ownProcess`, `alreadyHeld`, `notHeld` and `cycleCounterStood`. Windows' `open` throws `notAttachable`
  for a process it may not open, not `noSuchProcess`.
  Fix: match `notAttachable`, print `e.message()`, and add arms to an exhaustive `match`.
- On every system, `SampledProcess.modules()` is `modules(started, deadlineMs:)` and waits for the loader until that
  deadline, where it gave up after a fixed time; a process that has ended throws `noSuchProcess`.
  Fix: call `modules(Clock.nowMs(), deadlineMs: ms)`.
- On Windows, a `DebugPort` holds a thread it suspended until `resume`, `close()` or its drop, a second `suspend` does not
  count, and `resume` of a thread it does not hold answers false. `readMemory` and `writeCode` move any length, where more
  than 512 bytes threw.
  Fix: resume once, through whatever suspended the thread; check the length yourself where a long transfer must be refused.
- On Windows, `DebugPortEvent.processCreated` and `threadCreated` carry a last value, `threadBase`.
  Fix: add a binding (`_`) at the end of each such pattern.
- On Windows, the static functions of `Debuggee` other than `launch` are removed (`waitEvent`, `continueEvent`,
  `readMemory`, `writeCode`, `readContext`, `writeContext`, `suspend`, `resume`, `breakIn`, `detach`, `closeHandle`,
  `terminate`).
  Fix: call the `DebugPort` method of the same name with the handle a `DebugPortEvent` gives, and drop `closeHandle`.
- On Linux, `TraceThreadState.isRunning()`, `isUninterruptible()` and `isTraceStopped()` are `isIn(state)`, and
  `ProcessTrace.wait` takes `target:` in place of `process:`.
  Fix: write `state.isIn(TraceProcessState.running)` and `trace.wait(ms, target: TraceWaitTarget.process(id))`.
- On every system, `__DebugStream.nameId(name)` is a value the compiler does not know, `int(0 to 65535)`, so using it
  where only some ids fit is `E3057`.
  Fix: give it a type that holds `int(0 to 65535)`, or convert it with `try`.

#### Commands and options

- A command line that `check`, `execute`, `fmt`, `fix`, `qualify`, `rename` or `monitor` refuses (no path, a bad `--filter=`), a
  verb `cache` does not have, and `check --verify-ir` without `--codegen` exit 1, where they exited 2.
  Fix: in a script, treat any non-zero status as the failure; `test` still exits 2 for a command line it refuses.
- `--debug-info` is gone from `build`, `run` and `test`, which now write the `<output>.mxdbg` debug information by default,
  project builds included. The executable is the same byte for byte.
  Fix: delete `--debug-info`; where the `.mxdbg` file is not wanted, pass `--no-debug-info`, or state `debug_info` as false in
  the project's build.
- `maxon build`, and a task that describes a build, print `Compiled -> <path>` on standard output, where a success was silent,
  and compile nothing, printing `Up to date -> <path>`, where nothing the output was made from has changed. A `.staging-<hex>/`
  directory, which holds the output's lock, stays beside the output.
  Fix: do not require empty output from a successful build, pass `--rebuild` where a script needs a compile, and add
  `.staging-*/` to `.gitignore`.
- `maxon fmt` and `maxon fix` of a directory leave out the directories below it named `bin` or `obj` or starting with `.`, as a
  build does. `fmt` also lays out the `.maxproj` and `.maxtasks` files it finds, refuses a named file that is not a source it
  reads with `E1909`, and no longer ends its count with "skipped because they test the layout rules".
  Fix: name a left-out directory itself (`maxon fmt . tools/bin`), name only `.maxon`, `.maxtest`, `.maxproj`, `.maxtasks` and
  `.md` files, and commit the layout of the project files.
- `maxon cache` with no verb prints `<root>: <files> files, <bytes> bytes`, naming the cache root where it named the `modules`
  directory below it, and then a line for each compiler's entries.
  Fix: a script that reads the report takes the totals from its first line.
- `maxon monitor --filter=mm` is refused.
  Fix: use `--filter=log`, `--filter=sched` or `--filter=all`.
- `maxon fix` leaves to the author three changes that alter what a program does: `mutates` on a `let` parameter of a type that
  does not change in place or that the body replaces whole, the end of a value whose type has more than one destructor that takes
  nothing, and a cast to a type that does not hold every value of the value's type (`E3005`).
  Fix: write the change the program means, or run `maxon fix --choices` to make the one the diagnostic names.
- `maxon interp` halts (exit 6, `heapCounts`) where a program reads a `HeapStats` count, where it answered with a count that no
  executable gives.
  Fix: run the program with `maxon execute`.
- Options for work on the compiler are gone: `spec-test --interpret`, `--record-only=` and `--env-runner=`, `corpus
  --env-runner=` and `interp --frees`.
  Fix: drop them; `spec-test --record-passed --only=<file.md>` records the passes of one spec file.
- Only the checkout that built the running compiler (or pins it as its seed) gives its `maxon-bin/`, `tests/runtime/` and
  `tests/library/` the raw surface, and only its `specs/` may stage a case in the library or runtime. A directory of one of
  those names anywhere else is ordinary source (`E3152`, `E3185`).
  Fix: keep such code and such spec cases in the compiler's checkout, built by its own compiler or its seed; elsewhere use the
  public API that the diagnostic names.

#### Projects, tasks and tests

- A directory is built one way, whoever names it. `maxon build <directory>` of a directory with a `.maxproj` file builds that
  project's target, where it compiled the sources and ignored the project file. `Build.delegate` to a directory with no project
  file builds its sources, where it was refused, and may name no `target:` there.
  Fix: to compile the sources directly, name a source file or a directory with no project file.
- `maxon test` of a directory, and `test`, `check`, `fix`, `qualify` and `rename` of a `.maxtest` file, compile from the source
  root that a target of the project's `.maxproj` file builds, so names are qualified from that root; a path in no target's root
  is `E1905`, and a directory whose tests belong to several projects is refused. With no `.maxproj` file above it, the path
  itself is the root, where the highest directory above it that holds source was.
  Fix: qualify names from the root the target builds and run `maxon test` on each root the refusal names; with no project file,
  put an empty `.maxproj` file in the directory that is meant as the root.
- A link inside a project to a directory the project reaches anyway is `E1907`, and a directory that cannot be listed, or a
  link whose target is gone, is `E1908`: the first compiled twice and the others were silently left out.
  Fix: remove or repoint the link, or make the directory readable, or rename it to start with `.`, which leaves it out.
- An exported function in an `#if` branch that a `.maxproj` or `.maxtasks` file's compile keeps is a target or a task like any
  other, so a bare `maxon build` of a project file that gains one this way lists the targets and is refused.
  Fix: name the target (`maxon build <target>`), or remove `export` from a function that is no target.
- `maxon test` starts each test process in the directory of its `.maxtest` file, where it started it in the directory the
  command was run from.
  Fix: spell a relative path in a test from the directory of its `.maxtest` file.
- A failed test is the last one its process runs: `maxon test` runs the tests after it in a new process, and the executable
  that `maxon test --list --build` writes, run directly, stops there.
  Fix: have no test depend on what a failed test left behind; run the binary once for each test, as
  `maxon-test '--select=<select>'` with the `select` that `maxon test --list --json` gives.
- On Linux and Windows the runners no longer arm descendant tracking in the programs they run: the runner ends a program's
  whole process tree once it exits, and names what it ended.
  Fix: a program that relied on the end of its descendants calls `try Process.endDescendantsForExit()` before `main` returns.

#### Debugger and editor

- `maxon debug --batch` writes the program's own output and error on standard output, as
  `{"event":"output","text":"..."}` events, where they went to standard error. It also writes a
  `{"event":"ready","state":"..."}` line after the launch and after each command, `help` answers with a
  `help` event, and the program's standard input is empty where it was the debugger's.
  Fix: read the program's output from the `output` events, skip events a script does not use, and give a
  program its input as arguments or a file instead of the debugger's standard input.
- `maxon debug --stop-timeout=` takes 0.001 to 3600 seconds; a larger value is refused.
  Fix: pass at most `--stop-timeout=3600`.
- `maxon debug --symbolize` refuses `rip=0x<address>` given without `diag_base=0x<address>`. A fault's line
  now prints both.
  Fix: pass both words of the fault line: `maxon debug --symbolize <exe> rip=0x<a> diag_base=0x<b>`.
- The `.mxdbg` debug-info format has changed: `maxon debug` refuses the sidecar of an executable that 0.6.0
  built (`it is version 12 of the format, and this compiler reads version 16`).
  Fix: build the executable again, or symbolize a shipped 0.6.0 build with the 0.6.0 compiler.

### Added

- **The language server returns, as `maxon lsp`** (`maxon lsp-server` in 0.5.0). Diagnostics are what `maxon check` reports on the open texts, project by project,
  with quick fixes, hover, go to definition, find all references, rename across every file of the program, completion, semantic
  tokens, outline, folding, linked editing and formatting. This repository's Claude Code plugin, `maxon-lsp`, runs it.
- **The MCP server returns, as `maxon mcp`** (`maxon mcp-server` in 0.5.0), on standard input and output or over HTTP on the loopback (`--http`), with tools that
  build, run, test, format, check and debug a program, find references, look up an error code and list breaking changes.
- **The debug adapter returns, as `maxon dap`** (`maxon dap-server` in 0.5.0). It launches an executable, a source file, a project or one test, with conditional
  and function breakpoints, green threads, stepping, pause and command completion in the console.
- **The debugger runs on x64 and arm64 Linux and on arm64 macOS**, as well as x64 Windows: `maxon debug`, `maxon dap` and the MCP
  `debug_*` tools. `StreamingSubprocess.spawnTraceable` with `traced` starts a child stopped under the calling thread's trace on
  Linux, where it threw `spawnFailed`.
- **More debugger commands**: `until`, `pause`, `detach`, `threads` and the green-thread commands (`gt`, `gt-backtrace`, `gt-park`,
  `gt-resume`), `frame`, `trace`, conditional breakpoints (`break <target> if i == 3`), `--env=`, `--cwd=`, command completion
  (`--complete=`) and commands read from standard input (`--commands=-`). `--symbolize` takes a quoted runtime dump, and it and
  `--dump-info` take a `.mxdbg` file.
- **The VS Code extension works with the compiler again**, with debugging, **Debug Test** and a Test Explorer that lists tests
  through the compiler. Its own changelog lists the changes.
- **`maxon lint`** is back: the diagnostics of `check` and the lint rules, of a file, a directory or a project target, with
  `--tests` for the files of tests and `--fix` to make every repair that keeps the program's meaning.
- **Coverage** is back: `maxon build --coverage`, then `maxon coverage run|report`, with each line's count and each branch arm,
  as text or `--json`.
- **Profiling** is back. `maxon profile run <exe>` reports where a program's CPU time goes (text, `--json` or `--folded`
  stacks); against 0.5.0, `--target-env=` is spelled `--env=` and `--timeout=` is in milliseconds. `maxon build --heap-profile`
  and `maxon heap run|report` report which stacks allocated the heap, in place of 0.5.0's `--census-by-tag` and
  `--allocations-by-tag`.
- **The sanitizer** is back: `maxon build --sanitize`, or `maxon --sanitize execute <file>`, checks each proven access, read of
  freed memory, free and leak as the program runs, and exits 66 with a `sanitizer:` report.
- **Up-to-date builds with locks.** A build whose inputs are unchanged compiles nothing, `--rebuild` compiles anyway, two builds
  of one output take turns, and a build can replace a program that is running.
- **The report of breaking changes.** A project's build and tests list the breaking changes since the release that last built
  it, each with its fix, and `maxon breaking-changes` prints them, as text or `--json`. 0.6.0 recorded no release, so the first
  build after upgrading reports nothing: run `maxon breaking-changes --since=0.6.0`.
- **Scriptlib.** A one-file program sees the packages of a `scriptlib/` directory beside the compiler's library, and
  `maxon check scriptlib` (0.5.x's `check-scriptlib`) checks them all.
- **Diagnostic and measurement options** are back: `--metrics=<file>`, `--log=build:<level>` (which says why a build
  compiles), `--emit-ir-function=`, `--explain-inline` and
  `--poison-freed`.
- **`maxon dupescan`** reports duplicated and near-duplicated Maxon code, and **`maxon waitscan`** the loops that wait by
  sleeping or yielding.
- **`--exit-on-stdin-eof`**, on every command, ends the command and every program it runs when its standard input closes, so an
  editor or an agent can stop it.
- **WebAssembly output.** `maxon build --target=wasm32-wasi` writes a `.wasm` component of WASI 0.2.6, made whole by the compiler with
  no external tool. Run it with `wasmtime run -S cli-exit-with-code=y <file>.wasm`. A program of one thread prints to standard output
  and error, reads its arguments and environment, the clocks and random numbers, sleeps, panics (exit code 2, no stack trace) and ends
  with its exit code. A call of what the target lacks is refused with `E3104`, at the call: files and directories, standard input,
  processes and `Subprocess`, sockets, shared memory, green threads, `async`, `parallel` loops, `spawn` and services. `os(Wasi)` and
  `arch(wasm32)` hold in such a build. A build for it takes no build cache and writes no debug information, and refuses `--coverage`,
  `--heap-profile`, `--debugstream`, `--emit-map` and `--fast-preemption`. `maxon test --target=wasm32-wasi` runs the tests where a
  wasmtime is in `vendor/wasmtime/` in or above the compiler's directory.
- **Float patterns in `match`.** A float value or range is an arm's pattern (`0.0 upto 0.5 then ...`, `0.5 then ...`).
- **`if let _ = try f()`** runs its block when the call succeeds and drops the result.
- **Cases written as their raw value.** An enum or union case may be a string or character literal alone (`"North"`,
  `'w'`), which is both its name and its raw value, and a named constant given as a raw value counts as that constant's value.
- **`#elseif`** stands between `#if` and `#else` or `#endif`, any number of times.
- **Line breaks inside brackets.** A call, a parameter list, a tuple, a literal or a parenthesized expression may be written
  across lines.
- **Ranged typealiases in generic types.** A generic type, or an extension of one, may declare an `int`, `float` or `bits(n)`
  typealias; each instance's values are a type of their own. A typealias of an instance names its generic type's typealiases
  (`IntPool.Idx`, `IntPool.Items`).
- **Interface extensions on enums and unions.** An enum or a union takes the methods that an extension of an interface it
  implements adds, as a type does.
- **Region bounds.** `where T implements sendable` or `isolated` on a generic type admits only type arguments that may cross
  between threads (`E3215`).
- **Types that contain themselves.** A record or union may hold its own type, directly or through other types, whenever a value
  of it can exist: a list or a tree needs no container between (`var next as Option with Node`), and a list of any length is
  freed and cloned in constant stack. A tree takes a stack frame for each level along its other children. A WebAssembly program
  that drops or clones such a type needs an engine with tail calls.
- **A `for` over a lent cursor.** A type whose `createIterator()` `returns borrowed` a cursor that it holds in a `var` field
  can be walked by `for` through a `var` or a `mutates` parameter; each loop goes on where the last one stopped.
  0.6.0 refused it (`E9000`).
- **The scheduler trace returns.** `--async-trace` (on `build`, `execute` and `run`) builds a program that writes each event
  of its green threads and processors, in Go's `runtime/trace` names, and `maxon monitor --filter=sched` prints them.
- **Deadlock reports name the waits.** A deadlock now says what each waiting green thread waits for, such as
  `main awaits a reply of Keeper.later`.
- **A dump of a running program.** SIGQUIT (Ctrl-\) on Linux and macOS, or the event `Local\maxon-dump-<pid>` on Windows,
  makes a program that runs the scheduler write the state of its processors, threads and green threads, and exit with 2.
- **`h.isStopRequested()`** says, without waiting, whether a service was asked to stop, so a long message can end early.
- **`PendingView.age(i)`** gives a shedding policy how long a queued message has waited.
- **An `async` call takes a view**, such as a slice of an array. What the view borrows is lent until the `await`. The promise
  of a call that takes one at a `let` parameter stays in the scope that starts it (`E3212`).
- **An `async` call gives a value that holds a borrow**, such as a view or an iterator. What the `await` gives borrows what
  the result of a direct call would, and the promise stays in the scope that starts it (`E3212`).
- **Values that cannot be dropped cross interface handles.** A `File` or another such value is sent through `I.handle`, and
  a failed send gives it back.
- **The types a service makes can be named**, such as `Worker.work.awaitError` and, for a generic service,
  `Box.request with Small`. Every service's message union, `Api.Message`, is named from any module, and a generic
  service's through a typealias of an instance, `SmallBox.Message`.
- **Two testing variables of the runtime**: `MAXON_AFFINITY=I` runs a program on one logical processor (Windows and Linux),
  and `MAXON_ASYNC_TRACE=held` makes the order of an `--async-trace` run on one processor repeatable.
- **HTTP admission and TLS security.** `HttpHandler.admit` refuses a request from its head, before the body is read, with
  `HttpAdmission.refused(answer)`, and `HttpExchange.security()` tells a handler whether the request came over TLS, and
  with what protocol, cipher suite, ALPN protocol and client chain.
- **More `String`, `Array` and `Option` operations.** `String.cutPrefix`, `cutSuffix` and `lines`; `binarySearch`,
  `binarySearchBy` and `findFirstWhere` on `Array` and `ArrayView`, and `ArrayView.containsWhere`; `Option.holds`; and
  `Slots.dropEmpty`.
- **Integers in any base.** An integer type's `fromString` takes `base:` from 2 to 36 (the type `Radix`), and `fromDigits`
  reads digits with no sign.
- **Hex and Go-style quoting.** `Hex.encode` and `Hex.decode` (`HexError`), `Strconv.quote`, `appendQuote` and `quoteRune`,
  `Unicode.isPrint` and `utf8AppendCodepoint`.
- **A Markdown reader.** `MarkdownDocument.scan` reads a file's fenced blocks, comments and spec cases (`FencedBlock`,
  `PlacedComment`, `SpecCase`, `MarkdownComment`, `CaseBlockRole`), and `Markdown` holds its line helpers.
- **Certificates and digests.** `Certificate.raw` is the certificate's bytes, and `Digest.usesHardware()` says whether the
  processor's SHA instructions compress its blocks.
- **`TestCompiler`.** A test asks `TestCompiler.path()` for the compiler that runs it.
- **A process named exactly.** `ProcessIdentity` is a process's id with its start, from `ProcessHandle.identity()` or
  `ProcessEntry.identity()`. It prints as `<pid>@<start>`, and another process reads that text to `open()`, wait for or ask
  about that process and no other that took its id.
- **The program's own environment.** `Process.setEnvironmentVariable` and `Process.removeEnvironmentVariable`
  change the program's own environment.
- **The processor time of the whole machine.** `Process.machineCpu()` reads the busy and idle time summed over every
  processor.
- **More control of a child.** `StreamingSubprocess.spawnTraceable` chooses each standard stream (a pipe, inherited, none, or
  stderr onto stdout); `Configuration.endsTreeAtExit` ends a child's tree at its exit and `exitTreeEnd` says what it ended;
  `openProcess()` gives the child's `ProcessHandle`.
- **Ending a run from outside it.** The `RunEnd` service ends the runs that hold its handle, as a deadline would, and
  `Configuration.dumpGrace` first asks a Maxon child for the dump of its runtime's state.
- **Linux programs from Windows.** `Wsl` builds the run of a Linux program in WSL's default distribution, so that a deadline
  and a tree's end reach its Linux processes.
- **Directories.** `Directory.createAll` and `Directory.createTemporary`, and `Directory.list(path, endingIn:)` to list only
  the names with an ending.
- **Files.** `File.readRange` reads part of a file, `FileStamp.of` tells whether a file changed since it was read, and
  `FileLock.acquireAnnouncing` says that it is waiting before it waits.
- **Path text.** `FilePath.isSeparator`, `rootLengthOf`, `joinedSpelling`, `toSlash` and `fromSlash`.
- **Replacing files whole.** The `pidspace` module writes and replaces a file in one step through a name of its own beside
  it, and tells which such leftovers belong to processes that have ended.
- **Framed messages on a stream.** `readContentLengthFrame`, `writeContentLengthFrame` and `writeLineFrame` read and write
  the `Content-Length` framing of the Language Server and Debug Adapter Protocols.
- **`SharedSegment.withdraw`** removes the name that a publisher which ended without its drop left behind.
- **Debugger interfaces on macOS.** `MachTask` drives a debuggee through its Mach task (memory, threads, registers,
  exceptions).

### Changed

- **`maxon fix`** fixes a `.maxtest` file of tests, and `--choices` makes a change that the diagnostic names where it is the
  author's to choose.
- **Test results in JSON** name the project's `root` (and `roots` in a listing), and a failed test carries `failedAt`, the file
  and line of the operation that ended it.
- **The build cache** is bounded at 10 GiB, `maxon cache` reports each compiler's share and `cache records` lists what it
  holds. Where the first cache root the environment names cannot be made, the compiler warns and works without a cache.
- **Speed**: fewer allocations. A case that carries nothing allocates nothing, a union of at most seven cases that each carry
  nothing or one heap value is one word with no box of its own, and an `Option with String` is the `String`'s own two words. 0.6.0
  allocated a box for each.
- **Speed**: faster emitted code and runtime. A `Map` or `Set` that grows moves each entry once, a copy of an array or a `String`
  no longer zeroes its storage before writing it, a `String` that owns no memory is dropped and copied without a call, and a counted
  loop is unrolled even where it holds checks.
- **Programs are larger.** The smallest program, built with `--no-debug-info`, takes 74 KB on x64 Linux, 87 KB on arm64 Linux,
  50 KB on x64 Windows and 116 KB on arm64 macOS, where 0.6.0 made 25 KB, 25 KB, 7 KB and 82 KB: the runtime that a program carries
  does more.
- **Layout is `maxon fmt`'s business.** The compiler requires only indentation, one statement per line, labels and directives
  at the start of their line. Spacing and blank lines are not checked, `/* ... */` comments are accepted anywhere, and a
  source file may start with a byte order mark.
- A closure parameter written without a type takes the convention of the expected function type as well as its type, so
  `function(xs) gives xs.push("b")` fits `function(mutates Names)`.
- A borrowed result borrows only the arguments that the function may return a place of, read from its body: in
  `pick(a, other: b)`, which returns only `a`, `b` may change while the result is used.

### Fixed

- A slice or other view read from a field of a temporary (`labelled(tags).seen`) read freed memory where a conditional, a `match`
  or the fallback of a `try` gave it.
- A value computed in an expression before a `try` was freed while still in use where that `try` caught the `throw` of a handler
  inside it: the array of `take(words(), n: try f(try g() otherwise throw E.failed) otherwise 0)` where `g` failed. The program
  read freed memory or crashed. An argument that is consumed, a record, a tuple, a union, a list, an `async` call and a message
  to a service all met it.
- At a stop in optimized code, the debugger's `locals` and `print` now read the locals of an inlined function, and show an array's
  current elements inside a loop that keeps them in registers.
- A build from the build cache could accept a program that `maxon check` refuses, as when an edit in one module stopped a
  function from panicking: the executable then died on an illegal instruction.
- A build from the build cache could keep the old line that another module's stored code names (`__line__`, a panic's) after an
  edit above it, and so give another answer than a build without the cache: in a block of a constant's, a static `let`'s or a
  default's closure, and in the raw value of an enum's or a union's case.
- A build from the build cache could keep a sender's old code when an edit made a message of another module start or stop
  deferring its reply with `reply.later()`: the program then stopped with a deadlock, or its `await` gave an empty value.
- In a loop, a `let` or `var` bound to an interface value that a function lent back (`returns borrowed`), alone or in a
  tuple, could read what a later run of that call lent: after `let a = pick(z)` and then `z = pick(other)`, `a` showed
  `other`.
- The diagnostics of `maxon test` name your files, where they named copies of them under `.maxon/test/staged/`.
- `maxon check` of a `.maxproj` or `.maxtasks` file reported `E3001: No 'main' function found`.
- `maxon check --tests` and `maxon fix` of a project of tests that has no `main` reported `E3001`.
- A test that awaits a promise whose function throws fails, naming the error and the line of the `await`; it crashed with
  "raised an error that it does not handle".
- Two types of one name in two modules (interfaces, or integer or float typealiases), or two modules that each extend `int`, `float`
  or another shared type, could share one compiled function or table, so a program with no error ran the other module's method.
- A throw out of the block of `if let x = try f()` (or `if var`) freed the value bound there twice, which corrupted the heap.
- A copy of a field bound before the field is assigned (`let old = self.names.clone()`), with a check between them that could leave
  the function, could free the field's value twice.
- A closure that captured a `let` bound to a literal built the literal again: a call in it ran a second time, a `var` in it was read
  as it was by then, and a name moved since ended the program with a nil pointer access.
- On x64 a valid function could stop the compiler with `virtual register N is read but never defined`, for example a `panic`
  with several interpolations of a module constant.
- The time to check or build a program grew with the square of the width of a declaration (a record, enum or interface of thousands
  of members).
- `HeapStats` counts only the program's own allocations. In 0.6.0 a call such as `File.exists` counted the runtime's scratch memory,
  on Linux a process's details and a search of the path for a program lowered `allocationsLive()`, and `threadAllocations()`,
  `threadFrees()`, `threadBytes()` and `thread()` read the system thread's heap, counting what other green threads did on it.
- A union case payload with no type (`a(x)`) is a syntax error, `E2010`; it crashed the compiler.
- A `mutates self` method in an extension of `String` compiles; it crashed the compiler.
- Parameter defaults that need each other are `E2012`, and so are a raw value whose closure reads what holds it and a
  constant that holds itself through a field's default; each crashed the compiler.
- A static called through a generic type's bare name compiles where its code needs nothing of the type argument left open;
  it was `E3162`.
- A generic service's message made where nothing names its instance is `E3162` where the code that makes its payload needs
  the type argument (`sizeof`, a call through a bound, an interpolation); it crashed the compiler.
- `maxon interp` reported a memory-model violation in a correct program that drops a record holding a view of an array, or
  that clones an interface value of a record held in place in another, or of one that a loop variable or a binding borrows.
- A comparison whose `equals` or `compare` returns a borrowed value (`returns borrowed bool`) reads the value; it tested the
  address of the place, so `a == b` was true whatever the method said.
- A comparison whose `equals` or `compare` throws, and a `Type from` literal whose `init` throws, need a `try` (`E3057`), and an
  `init` with no parameter or several is `E3004` at a `Type from "text"`: each crashed the compiler. A `Type from` literal whose
  `init` takes a `lazy` parameter runs.
- `Type from` a literal finds an `init` and a conformance that an extension declares (they were `E3004` and `E3005`), and
  `Alias from "text"` of a generic type's instance builds (it failed at the link).
- `for x in value` finds a `createIterator()`, and a cursor's `current()` and `advance()`, that an extension adds (`E2015`).
- A `for` over a collection whose `createIterator()` takes `consumes self` gives the collection up to it; leaving such a loop
  could free the collection twice and crash. Over a value of a type parameter with no `Droppable` bound it compiles (`E3919`).
- Two values of one `frozen with T` type compare with `==` (`E3005`).
- A frozen interface value can be given to a type parameter bounded by its interface.
- Generic code can put a `Box with T` into an interface value that holds `T` at an interface that `T`'s bound names (`E3126`).
- A `where` extension's typealiases see its bounds: `typealias Keys = Set with T` compiles where the `where` gives what `Set`
  needs (`E3017`).
- A closure in generic code whose result holds a value of the type parameter in a tuple returns the right values for a number
  or a record of numbers; the caller read wrong words.
- `"{x:format}"` calls the `toString(format)` that a type parameter's bound or an interface value requires, and `"{v}"` of an
  interface value calls a `toString` that an extension of the interface adds (both `E3016`).
- A method with type parameters of its own that an interface's extension adds, and that takes one of them `consumes`, can be
  called; it stopped the compiler.
- A call through `Self.` of a function that a `static let` holds compiles (`E3004`).
- On a value of an `extension int` method's receiver past `i64.max`, `toString` and `compare` read it as unsigned: `u64.max`
  printed `-1` and sorted below 1.
- A call of another module's generic with `Box with Meter` or `Array with Meter`, whose conformance holds where `Meter`
  implements an interface, compiles where only the caller sees `Meter`'s conformance (`E3017`), and so does a send of a message
  whose generic policy type the service's module binds by a conformance only it sees.
- A `try` over a call that lends a place, with a value on failure, in a `while` condition no longer leaks the fallback on
  each pass.
- A map literal whose key or value expression throws after an earlier one made a fresh `String` frees that `String` once,
  not twice.
- Arrays of bare numbers of different ranges joined by a conditional or `match` give their right elements: `[1, 2] if c
  else [300]` read `513`.
- A `let` bound to a literal of bare numbers can be read after it was bound to another name; it was `E3102`.
- Rare hangs of the scheduler under load are fixed: a green thread readied or a deadline passing at the wrong moment could
  be left waiting for good, a sender slowed by backpressure could end the program in a false deadlock, and a preemption
  could be lost.
- `stopNow()` through the handle of an interface that is or extends `StopsNow` crashed with a nil pointer access.
- Generic services: a message built from the type parameter under `Latest` or `DropOldest`, a message posted by a timer or a
  watch, and a generic service that implements `Ends` crashed the compiler. `Box.Message` can be written inside `Box`,
  and a service's message and send-error unions have `unionCases`.
- A handle converted to an interface handle whose requirement only an extension of the service meets crashed the compiler;
  it is `E3136`.
- An `async` call passes any number of arguments: 0.6.0 refused more than eight (`E2015`), and crashed on eight or fewer that
  take more than eight words, such as five `String`s.
- `Json.parse` of a string whose `\u` escape holds a byte that is not a hex digit, or whose text ends inside the escape,
  throws `JsonError.invalidEscape` or `unexpectedEof`, where it ended the program with `panic: out of range`.
- A DER length whose octets run out throws `DerError`, an X.509 name with a malformed hex digit throws
  `X509Malformation`, and the resolver passes on the error of reading an answer's name, where each panicked with an
  overflow message.
- `HttpServer` sees at once that a client has closed its sending side right after a keep-alive request, where the
  connection stayed open until the idle timeout (75 seconds by default).
- An `HttpServer` connection's timer reads what has arrived before it acts, so a request that lands as an idle or head
  deadline passes is no longer lost to a connection reset.
- On Windows a wait for a child's exit could last to its deadline, or for ever after a deadline's kill, when the system did
  not deliver its job's message that the child had ended.
- On Windows a deadline and `StreamingSubprocess.endTree()` could leave a process running (a fork of msys's `sh` among them)
  and still answer that the tree had ended, and these and `killTree()` could end a process outside the tree that had taken
  the id of one inside it.
- On Linux, `File.writeText` and `File.writeBinary` of a FIFO whose reader is a child the program starts meanwhile no longer
  hang, and opening a file to write no longer fails once 256 are open for writing.
- `File.writeText` and `File.writeBinary` throw when closing the file fails (an NFS flush's `EIO`), where they reported
  success.
- `Process.environmentVariable` of a name with a NUL, or on Linux and macOS with an `=`, finds no variable, where it could
  give another variable's value or read past one.

### Removed

- `maxon scale-test`, which 0.6.0 listed as returning, is not a command: it and `verify-recheck` and `verify-warm-rebuild` were
  for work on the compiler, whose own build tools now measure and check the same.

### Host differences

- A `ProcessHandle`'s exit code is a value on Windows only. On Linux and macOS `waitExit` says `unsupported` for the code of
  every process, a child of this program included.
- `ExitCode` is 0 to `u32.max` on Windows and 0 to 255 on Linux and macOS.
- `killTree` on Linux ends every process it finds, not every descendant: a grandchild whose parent has exited is found only
  if it is in a process group that the root leads. On macOS it ends only the live members of the process group held for the
  root. On both, a tree whose root has ended is `notFound`; the orphans of an ended root are found on Windows only.
- The tree of a child's run, which its deadline and `endTree()` end, is every process the child started, and theirs, on
  Windows and Linux, and only the process groups the run holds on macOS. A `runDetached` that a member of a run makes ends
  with that run on Windows and Linux and survives it on macOS.
- A Linux listing's resident figure is approximate, and can read low or 0 for a small process; the `details()` of an opened
  process is exact.
- `terminate` on Windows is the close of the console, and a logoff or a shutdown only where the system delivers one to the
  program, which it does to a service and not to an interactive console program.
- Windows signals only `kill` through a `ProcessHandle`, and watches only `interrupt` and `terminate`.
- On macOS a wildcard listen may share its port with another program's 127.0.0.1 listener. This is Go's behaviour, kept.

## Install

To install Maxon or upgrade an existing install, see [Installation](/docs/getting-started/installation/), which also
shows how to install a specific release.
