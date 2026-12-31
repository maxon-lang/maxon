---
title: Maxon 0.8.0
description: Release notes for Maxon 0.8.0 — what changed in the compiler and standard library.
date: 2026-12-30
tags:
  - release
excerpt: Maxon 0.8.0 is out. Here's what changed.
---

**Maxon 0.8.0 is released.** Archives for every supported target are on the
[GitHub releases page](https://github.com/maxon-lang/maxon/releases/tag/v0.8.0).

## What changed

Maxon programs can now call C libraries, make and extract archives, and profile themselves. Green threads start small, so
a program can hold hundreds of thousands of them, and several faults that gave wrong results or read freed memory are fixed.

### Breaking changes

#### Syntax

- The parameter convention `sets` is removed. `sets` is an ordinary name, and a declaration that writes it before a
  parameter is a syntax error.
  Fix: return the value. A function that can miss throws, and one with several values returns a tuple:
  `function find(name String, sets id Id) returns bool` becomes `function find(name String) returns Id throws Miss`,
  with a `Miss` that is an error without a payload.

- Each branch of an `#if` must end every block it opens. A branch that opens a function, type or loop and leaves
  its `end` outside the branch now gives `E2010` even on targets that leave the branch out.
  Fix: move the matching `end` into the same branch as the header. If only the body varies, put the header before
  `#if` and its `end` after `#endif`.

- Every line of an `#if` branch is indented deeper than its `#if`, and `#else` and `#endif` are no deeper than it
  (`E2010`). 0.7.0 compiled some programs that broke this, such as a taken branch holding the `end` of its function at
  the margin or a left-out branch with a later line at the depth of `#if`.
  Fix: indent the branch a tab deeper than its `#if`, put the directives at the depth of the `#if`, and move an `end` that
  closes a block opened before the `#if` below the `#endif`.

- `requires` clauses end a declaration's header: each stands on the line of its function or interface requirement, or on
  a line of its own below it, one tab deeper. Where clauses stand below, a blank line must follow the last one, before
  the body or an interface's next member, and leaving it out is refused (`E2010`, `Expected a blank line`). `maxon fmt`
  writes the clauses on the declaration's line where that is at most 120 columns, a tab counted as four, so `fmt --check`
  lists a file that 0.7.0 formatted with such clauses below.
  Fix: run `maxon fmt`, which puts the clauses on the declaration's line, or writes each below it with the blank line.

- A `requires` clause between `#if` and `#endif` below a header is refused (`E2010`): a declaration and its clauses are
  one line to the compiler, so no directive stands inside it.
  Fix: write the whole declaration, its header, clauses and body, in each branch of the `#if`.

- A `requires` clause of `main`, or of a target or task of a project file, that its constants do not satisfy is refused
  (`E3976`), since nothing calls them that could prove it; 0.7.0 accepted the program and never tested the clause.
  Fix: change the clause so that it holds, or remove it.

- A message's policy and a parallel loop's worker setting are clauses of the declaration: `has backlogPolicy T` on the
  message's header replaces `@policy T` on the line above it, `has workers n` before the loop's label replaces
  `@workers n` on the line above the loop, and the interface `OverloadPolicy` is `BacklogPolicy`. The language has no `@`
  form.
  Fix: run `maxon rewrite --clauses <path>`, which writes the clauses and the new name, then `maxon fmt`.
- `otherwise (from)` or `otherwise (to)` before a label binds the error to that name and names the handler's block, as
  with any other name. 0.7.0 read `(from)` there as the value that the `try` gives where it fails, in parentheses, and
  the label as that of the `if` or the loop whose condition the `try` ends.
  Fix: drop the parentheses: `if limit == try read() otherwise from 'same'`.

- A name that starts with `__` is refused (`E2051`) also where a `for`, a pattern, the `(name)` of an `otherwise` or of a
  conditional `try`'s `else`, or a `let` or `var` of a tuple assignment declares it. 0.7.0 accepted it there.
  Fix: give the name no leading `__`.

#### Constants

- A top-level or `static let`, a case's raw value or a field's default that would lay out more than 16777216 bytes (2^24)
  in the executable's data is refused (`E3227`), which names the bytes it would lay out. 0.7.0 laid it out, however large.
  Fix: build the value in a function that returns it, and read what the function returns where the constant was read:
  `let table = Wholes.create(3000000, zeroed: true)` becomes `function table() returns Wholes` with
  `return Wholes.create(3000000, zeroed: true)`.

#### Arithmetic and types

- A constant past `i64.max` that has no alias is shifted as the unsigned number it is: a `shr` of it fills with zeros and
  cannot fail, so a `try` around one is refused (`E3944`), and a `shl` that loses a bit fails, as `u64.max shl n` does for an
  `n` of 1. 0.7.0 shifted it as a signed word, whose `shl` gave 18446744073709551614 there. Written as a literal on the left
  of a shift, such a number is refused (`E2011`), as beside every other operator.
  Fix: remove a `try` the message names; to drop the high bits of a `shl`, make the constant a `bits(64)`; name a literal
  (`u64.max`, a `let`) or cast it.

- A local, a parameter, a field or a top-level binding named as a sized type is what `u16.max` and `u16.min` read,
  where 0.7.0 read the limit of the type and said nothing: with `let u16 = Limits.of(1)`, `u16.max` is that record's
  field `max`, and with `let u16 = 5` the member is refused, as of any integer.
  Fix: where the limit is meant, give the local, parameter, field or binding another name.

- A field or a top-level binding named `bool`, `float`, `String` or `Character` is what stands before a `.` after its
  name, where 0.7.0 read the built-in type: beside a field `float`, `float.fromString("1")` is a call on the field.
  So is a type parameter of one of these names in a call, as it was in a read: in a type that `uses float`,
  `float.fromString` no longer calls the built-in parser and is refused.
  Fix: where the built-in type is meant, give the field, binding or type parameter another name.

- A program writes no name that starts with `__`, whatever it names, but for `__DebugStream`, `__EnumLookupError`,
  `__file__` and `__line__` (`E3185`). 0.7.0 refused the raw types and calls of its tables alone, and accepted the rest:
  an error of a built-in such as `__ManagedFileError`, `__Raw` written as a type, and an `extension` of such a type,
  `extension __ServiceOwner` and `extension __ServiceHandle` among them.
  Fix: write the public type the message names, where there is one. An error a library function throws needs no name:
  bind it with `otherwise (e)` and match its cases. In place of a method that an extension added to every service's owner
  or handle, write a function that takes the `T.owner` or the `T.handle`.

- A `try` block whose only operations that can fail stand where no path reaches, after a call of a function that never
  returns or after an `if` and `else` or a `match` whose branches all return, covers nothing that can fail: `E3944`. An
  access there that no `try` covers, `E3057` before, needs none.
  Fix: run `maxon fix`, which removes the `try` and its handler.

- A left shift between two integer constants now gives `E3005` if the result loses bits beyond 64 bits.
  This includes `3 shl 63` and `1 shl 64`. The count itself has no upper bound, so `0 shl 64` still gives 0.
  Fix: to discard high bits, declare `typealias Word = bits(64)` and use a pattern on the left, as in
  `(3 as Word) shl 63`. Write the bits of a negative number in unsigned form, such as `0xfffffffffffffffe` for −2.

- A `var`, and a closure with no `returns`, bound to arithmetic take the nearest alias that the aliases of all its
  operands are or implement, where 0.7.0 took the first operand's. So over a `count` of a `Count` and an `index` of an
  `ElementIndex`, `var n = count mod 10 + index mod 10` is an `ElementIndex`. A use that needs the first operand's alias
  is `E3005`; a `try` that only the first operand's range could fail is `E3944`; a `try` around arithmetic on such a `var`
  fails at the shared alias's bounds, so a program can give another result; and where the operands' aliases share none,
  the `var` is `E2004` and the closure returns a bare number.
  Fix: cast the arithmetic where it is written, to the alias wanted: `var n = (count mod 10 + index mod 10) as Count`,
  `function(a A, b B) gives (a + b) as A`, or `gives try (a + b) as A otherwise 0`.
- The range of a right shift is known from its count, where only the range of its left operand was: `word shr 49` of a
  `bits(64)` is at most 32767. So a `try` around what that rules out, as `try (word shr 49) as Top otherwise 0` with a `Top` of
  `int(0 to 32767)`, is `E3944`.
  Fix: remove the `try` and its handler, or run `maxon fix`.
- What a `try` or an `if let` binds, assigns or gives to a call keeps what is known of it, where 0.7.0 knew only its range: how it
  lies to a count or to another variable, and the table whose key it is. A value after `otherwise` keeps what both have. So
  behind `let last = try xs.count() - 1 otherwise return 0` a `try` around `xs.get(last)` is `E3944`, as is one around arithmetic
  (`try n - 1` where an earlier `try n - 1` or `try n - 2` did not fail), around a cast of what such a sum proves in range, around
  a `get` by the name of an `if let` or by an assigned `at = try at - 8 otherwise at`, and around a `get`, a `set` or a call at an
  argument that is a `try` itself (`try xs.get(try xs.count() - 1 otherwise return 0) otherwise 0`).
  Fix: remove the `try` and its handler, or run `maxon fix`.
- What guards and bindings prove of how variables and counts lie to one another holds until one of them changes, however many
  others the function compares or binds beside them, and through any number of comparisons between the two: 0.7.0 kept 32 such
  facts at a time and followed three. So a `try` around an access or arithmetic that such a guard rules out is `E3944`, as
  around `xs.get(i)` behind `if i >= xs.count() then return 0` and forty other guards.
  Fix: remove the `try` and its handler, or run `maxon fix`.
- A branch that can never run is checked like any other: arithmetic, a cast and a call with a `requires` line in it are held to a
  guard or a `try`, as a `get` was before. Under `let level = 0 as Count`, `if level > 2 then print("{n - 1}")` is `E3057`, and a call
  there of a function that `requires n <= 9` is `E3976`, unless something before it rules the failure out. 0.7.0 did not judge them.
  Fix: remove the branch, or test there what it needs, `if level > 2 and n > 0 then print("{n - 1}")`.
- A `try` around a `get` or `set` at a conditional expression whose arms are both proven inside
  (`try xs.get(a if a > b else b)`) is `E3944`, as the call cannot fail.
  Fix: remove the `try` and its handler, or run `maxon fix`.
- The number of a part of a constant is known as a constant's is, where its alias was all that was known of it. So with
  `let pair = (9 as Small, 1)` a `try` around what that number cannot fail (`try 100 / (pair.0 as Count) otherwise 0`) is
  `E3944`, and a constant index past a fixed array (`try slots.set(pair.0 as Count, value: 3) otherwise panic("x")` of a
  `FixedArray with 8`) is `E3005`, as both are where the constant is that number itself. So is a field of a constant record,
  a static one too: with `let db = Database.create()`, whose body is `return Self{n: 7}`, `try db.n as ExitCode otherwise 1`
  is `E3944`.
  Fix: remove the `try` and its handler, or run `maxon fix`; index inside the array.
- A conditional or a `match` of float constants, or one that joins an integer range and a float or a float range and a
  number outside it, has the range that all of them span, so a `try` around a cast of it to a type that holds them is
  `E3944`, as the cast cannot fail, and a value pattern outside the range is `E3005`. With
  `let ratio = 0.25 if first else 0.75`, `try ratio as Unit otherwise 0.0` into a `float(0.0 to 1.0)` is one, and so is
  `try joined as Wide otherwise 0.0` into a `float(-1000.0 to 1000.0)` where `let joined = a if first else b`, `a` is an
  `int(0 to 10)` and `b` a `float(0.0 to 1.0)`. 0.7.0 compiled them.
  Fix: remove the `try` and its handler, or run `maxon fix`; remove the pattern that nothing matches.
- An array or a map literal, a conditional and a `match` take the type that all their values give, where 0.7.0 took the
  first one's or joined them one pair at a time. So one can have another type, and a use of the old one is `E3005`:
  `[1.5, price]` and `[[1.5], [price]]` hold a `Price`, as with `price` first, where 0.7.0 gave `FullRangeFloat`;
  `[(amount, 7), (7, amount)]` holds `(Amount, Amount)`; `[[1], [amount]]` holds `Array with Amount`; `price if c else
  amount`, and a `match` whose arms give `7`, `1.5` and `price`, are a `Price`, where 0.7.0 gave `FullRangeFloat`, so a
  `var` that starts from one takes only a `Price`; `three() if c else sized()`, whose branches are of the typealiases
  `FixedArray with 3 Amount` and `FixedArray with Amount`, is of the second, where 0.7.0 let it go as well into another
  typealias of `FixedArray with Amount`, and so is a `match` or a `try` with its fallback of the two; and a closure that
  states its parameters and no result, after a function that returns an alias, gives what its body gives.
  Fix: write the type with a typed head (`Prices from [1.5, price]`), or cast the value
  (`var v = (price if c else amount) as FullRangeFloat`).
- A float that no alias names and that a conditional chooses between constants is fitted to the alias beside it, where
  that holds it, in the parts of a tuple of a literal and among the arguments of a call too: with
  `let k = 3.5 if c else 0.5`, `[(k, 1), (price(), 1)]` holds `(Price, ...)` and `larger(k, b: price())` gives a `Price`,
  where 0.7.0 gave `FullRangeFloat`. A use that needs the wider type is `E3005`.
  Fix: cast the value of the alias beside the float (`[(k, 1), (price() as FullRangeFloat, 1)]`,
  `larger(k, b: price() as FullRangeFloat)`).
- Values of two aliases that share no ancestor have no one type whatever stands beside them: with `amount` and `other` of two
  such aliases, `[amount, 500, other]` is `E3005`, a `match` whose arms give the three is `E3005`, and
  `amount if a else (500 if b else other)` is `E2028`. So is a value that may be negative beside values of two subtypes of an
  alias past `i64.max`, though it joins each by itself: `small if a else (slight if b else -1)`, with `small` and `slight` of
  subtypes of an `int(0 to u64.max)`, is `E3005`. 0.7.0 joined them one pair at a time.
  Fix: cast one to the other's alias (`other as Amount`), or each to one that holds them all.
- An enum with numbers beside integers that no alias names is `E3005` in a literal, `[5, 1, Level.low]`, also in the tuples,
  arrays and maps that it holds (`[(5, true), (Level.low, true)]`, `[[5], [Level.low]]`), and `E3059` in the tuple of a
  `try`'s `otherwise` value beside a computed integer (`try pick((true, a + 1)) otherwise (true, Level.low)`).
  Fix: give the literal its type with a typed head (`Amounts from [5, 1, Level.low]`), or take the number of the case
  (`Level.low.rawValue`).
- A `let` above `i64.max` in a tuple, an array or a map of a literal that no place types, beside a value of an alias that
  admits it (`[(big(), 1), (d, 1)]`, `[[big()], [d]]`) or of a written number above `i64.max` (`[[9223372036854775808], [d]]`),
  is `E2011`, and so is one in the tuple of a `try`'s `otherwise` value.
  Fix: give the `let` its type where it is made: `let d = 18446744073709551615 as Big`.
- A value keeps the brand its header writes in places that dropped it, so a value of one typealias of a generic instance is
  `E3005` where another of the instance is wanted (with `typealias Ys = Array with Count` beside `Xs`): what an `await` gives
  of a message's reply or of an `async` call, held in a local, a tuple, a collection, a field or a payload too; a name bound
  by destructuring a call's result, by a `for` over `enumerated()`, a cursor or tuples, and by `if try`; a payload of
  `T.request`, or of the error of a send that gives its arguments back, and a case of one made of another brand; what a
  `match` expression gives, or a `try` from its fallback; and a typealias of a generic service's body (`IntPool.Idx`) that
  comes through its handle, so handles and owners of a service that declares one, spawned through two typealiases of one
  instance, no longer meet in a variable, a conditional or a `match`. A `var`, a collection or a `Promise with Ys` written
  as a type takes no promise of an `Xs`, a cast to a written tuple or promise type has that type's brands, and a message
  that defers its reply meets an interface's requirement only with the requirement's brands (`E3016`).
  Fix: re-brand the value with `as` (`(await reply) as Ys`, `reply as Promise with Ys`, `h as Pool.handle with Count`),
  which `maxon fix` writes for most of these, or declare the place with the type the value has.
- A value seen through an instance keeps the instance's brand, so a value of one typealias of a generic instance is `E3005`
  where another of the instance is wanted (with `typealias Ys = Array with Count` beside `Xs`). Through
  `typealias XsBox = Box with Xs` that is what `Box uses T` declares as a `T`: a field, a parameter, a result, a tuple's item,
  a loop's element and a payload, so also what `Slots with Xs` and `Map with (String, Xs)` give and take, the values of a map
  literal, and a case of a generic union, of `XsBox.request` or of `XsBox.Message` made of another brand or passed where
  `OtherBox` is wanted. It is also: the items of a tuple over a typealias of the type's body (`(Idx, Count)` is
  `(IntPool.Idx, Count)` through `IntPool`); an error that is itself an instance, which `throw` no longer takes into a function
  that `throws` another brand, nor a `try` pass on (`E3059`), nor one `try` block name two of (`E3991`), nor a method throw for
  an interface's requirement of another (`E3016`); the parts of a tuple or promise typealias that a type's body declares; and
  what a `let` bound to a function gives. What a requirement gives and takes through a typealias of a generic interface is
  seen through it too. Handles of a generic service spawned through two typealiases that write different brands no longer
  merge (`E2028`, `E3005`).
  Fix: re-brand the value with `as` (`box.held as Ys`, `throw e as OtherFail`, `h as Pool.handle with Ys`), which `maxon fix`
  writes for most of these, or declare the place with the type the value has. Where a `try` passed the error on, give it a
  handler that throws it re-branded, `otherwise (e) 'why'` with `throw e as OtherFail` in it.
- The head of a literal names its brand wherever the literal stands, so a literal with a head of another brand than the
  place is `E3005`: an element of another literal (`Rows from [B from [1]]` where `Rows` holds `A`, a map's key or value,
  elements nested deeper, the elements of a type that is `InitableFromArrayLiteral`) and a parameter's default
  (`a A = B from [1]`). A default is judged as an argument written there, so one that is a call or a value of another brand
  is `E3005` too.
  Fix: drop the head, or write the place's (`Rows from [[1]]`, `Rows from [A from [1]]`); `maxon fix` writes the place's.
  A default of another brand that has no head is re-branded with `as`.
- A type written with arguments carries their brands, so it no longer fits every brand of its shape: a value written
  `Array with Ys` where an `Xs` or a `Rows` (`Array with Xs`) is wanted is `E3005` (`rows(rowsOfYs())`), as are a result
  that is a generic type at other arguments (`p.flip()`, which returns `Pair with (B, A)`) where another typealias is
  wanted, a literal entry at a parameter written `Map with (String, Xs)` that carries another brand, and a method that
  gives `Array with Ys` where its interface requires `Rows` (`E3016`). A written `Self` is the brand of what the member is
  seen through, in a payload, a field or an `Array with Self` too. A `Table` holds its elements to the brand its typealias
  writes for them. So do the messages of a handle of a service, and a store into a field seen through an instance.
  Fix: re-brand the value with `as` (`rowsOfYs() as Rows`, `p.flip() as XY`), which `maxon fix` writes for most of these, or
  write the place's brand in the type.
- A bound (`where S implements Source with Xs`), the head of a conformance and an interface written with arguments carry
  their brands, so a type whose head writes another brand (`implements Source with Ys`) is `E3005` where it is bound to the
  parameter, put where the interface is wanted or joined with a value of it, a generic body gets what it calls on the
  parameter with the bound's brand (`takesYs(s.next())` is `E3005`), and a method whose brands differ from those its head
  gives the requirement is `E3016`. A member that an extension of the interface adds is seen the same way, on a conformer
  as on a bounded parameter, and a call that infers a parameter holds its bound at every brand that its arguments bring.
  Fix: write the wanted brand in the head of the conformance (`implements Source with Xs`) or in the bound, or re-brand
  what a body gets with `as`.
- A type written where no value is yet carries its brand: a variable declared without one (`var a as Xs`, `var t as
  (Xs, Ys)`), the parameters and result that a closure writes, and a field that writes a default and no type, which takes
  its default's. So `a = ys`, a call of a closure, where it is written or through a `let` bound to it, and a store into such
  a field are `E3005` with another brand.
  Fix: re-brand the value with `as` (`a = ys as Xs`), or write the type the value has.
- A module-level or `static` `let` bound to a named function gives what the function declares where it is called, so
  `Taker(ys)` for `let Taker = takesXs` is `E3005`.
  Fix: re-brand the argument with `as`, or call a function of the brand you have.
- A module-level `let` and a `static let` carry the brand of their value, as a local does, so `ys(g)` after
  `let g = Xs from [1]` is `E3005`. The elements of a literal passed to an array parameter written `Array with Xs`, through
  a typealias of the type's body, or as `Array with Element` of an instance are held to that brand.
  Fix: re-brand the value with `as` (`ys(g as Ys)`), or give the constant or the element the brand of the place.

#### Float conversion

- `trunc(x)` on a float can throw `ArithmeticError.overflow` unless a constant or the declared range proves
  the whole part fits `FullRangeInt`. A constant that overflows is a compile error.
  Fix: handle overflow with `try trunc(x) otherwise …` or give the argument a float alias with narrower bounds.
  One handler covers both operations in `try trunc(x) as Count otherwise 0`.

#### Enums and unions

- A `match` or a conditional expression whose arms give one constant is held to what it runs, alone or inside an operator,
  a `try` or a copy. An operator, a `try` or a `.clone()` around one gave the constant and never made the calls, so a throw
  there was lost (`1 + match ...`, `-(1 if f() else 1)`). Alone, an arm that threw with nothing to catch it went on with a
  zero, and what its subject changed was still taken as proven, so an index past an array ran unchecked. Now the calls run,
  a throwing call needs a `try` (`E3057`), a throwing arm needs a `try` or a function that `throws` (`E3059`), and what
  they change is no longer proven afterwards. A constant that casts one with a panicking arm, `((1 if ok else panic("x"))
  as Count, 2)`, panics where it is read. A `try` over constants that nothing can fail, `try 1 otherwise 1` or
  `try width + 2 otherwise panic("x")`, is `E3944`.
  Fix: cover the expression with `try ... otherwise`, or declare the function `throws`; remove a needless `try`, or run
  `maxon fix`.
- A module-level or `static let`, or the raw value of a case, that is one number given by a branch that panics
  (`let x = 1 if limit > 5 else panic("x")`, alone, inside an operator such as `1 + (...)`, or through a constant that
  names it) panics where it is read, as does a case counted up from such a case. 0.7.0 gave the number and never ran the
  branch. So does a raw value that is the known part of a constant that has to be built: `first = pair.0 as Count` of
  `let pair = (5, "a" if limit > 5 else panic("x"))` builds the pair at each read of `first`'s number.
  Fix: write the number the program means, or a condition that holds.

#### `Option`, and lookups that can miss

- `Option` is gone from the library: the type, its cases `some` and `none`, and `isSome()`, `holds` and `unwrap()`. A
  program that names it does not compile, unless it declares a union of that name itself.
  Fix: where a function returned `Option with T`, declare an error, such as `enum Miss implements Error` with the case
  `notFound`, and write `returns T throws Miss`, `throw Miss.notFound` for `return Option.none` and `return v` for
  `return Option.some(v)`. A caller writes `try find() otherwise ...` where it asked `isSome()` and then `unwrap()`,
  `try find() otherwise panic("why it cannot miss")` for a bare `unwrap()`, and `if let v = try find() 'found'`, with an
  `else` block for what `none` did, for a `match`. Where a field, an element or a parameter was `Option with T`, declare
  a union beside its owner whose cases name its states, such as `union Limit` with `unlimited` and `atMost(n Total)`,
  and `match` it where its value is read.
- `RequestHead.field(name)` returns the `String` and throws `HttpFieldError.absent` for a head with no such field.
  `FieldLookup` is gone, and `HttpFieldError` has the case `absent`.
  Fix: `try head.field(name) otherwise ...`, or ask `head.hasField(name)` where only the field's presence is wanted; add
  `absent` to a `match` that names every case of an `HttpFieldError` (`E2026`).
- `Markdown.commentAt`, `Markdown.commentValue` and `MarkdownComment.caseName()` throw `MarkdownError`, `noComment` for
  a line that holds no comment and `noValue` for a body with no `:`, where they returned an `Option`.
  `FencedBlock.inner` is an `InnerFence`, `closedCleanly` or `opensAt(line)`, and `MarkdownDocument.tests` a
  `TestsHeading`, `missing` or `at(line)`.
  Fix: `try` each of the three calls with what to do on a miss, and `match` the two fields.
- `MachTask.identity(thread)` throws `DebuggeeError.unreadable` for a thread that has ended, and `receive(budgetMs)`
  throws `MachError` where it gave `none`: `budgetSpent` where no exception came within the budget, and `unclaimed` for
  a task with no claim. `MachError` has the case `budgetSpent`.
  Fix: `try task.identity(thread) otherwise ...`; `try task.receive(budgetMs) otherwise (e) 'silent'`, where
  `e == MachError.budgetSpent` is the wait that ended with nothing; add `budgetSpent` to a `match` that names every case
  of a `MachError` (`E2026`).
- The `tail` of `ownEntryAfterSweep` is an `OwnEntryTail`, `untailed` or `tailed(text)`.
  Fix: pass `OwnEntryTail.tailed(text)` for `Option.some(text)`, and `OwnEntryTail.untailed`, or nothing, for
  `Option.none`.
- `Configuration.launcherRoute`, `setLauncherRoute` and the `launcherRoute:` of `runChildFedAfterLine` take a
  `LauncherReach`, `direct` or `through(route)`; `Configuration.runEnd`, `setRunEnd` and the `runEnd:` of
  `runChildFedAfterLine` take a `RunEndBinding`, `unbound` or `bound(handle)`. `setLauncherRoute(LauncherReach.direct)`
  takes away a route that the child has, where 0.7.0's `setLauncherRoute(Option.none)` left it in place.
  Fix: write `LauncherReach.through(route)` and `RunEndBinding.bound(handle)` for `Option.some`, and
  `LauncherReach.direct` and `RunEndBinding.unbound` for `Option.none`. Leave out the call of `setLauncherRoute` where
  the child is to keep its route.
- `Wsl.readiness()` and `Wsl.readinessOf(exitCode)` are `Wsl.requireReady()` and `Wsl.requireReadyOf(status)`, which
  return where WSL runs a Linux program and throw `WslUnready`, `unstarted(error)` or `noDistribution(status)`, where it
  does not. `WslReadiness` and its `problem()` are gone.
  Fix: `try Wsl.requireReady() otherwise (e) 'unready'`, where `e.message()` says why, and what makes WSL run a program;
  pass `requireReadyOf` `TerminationStatus.exited(code)` where the program passed a code, and write the payload of
  `noDistribution`, a `TerminationStatus` where it was an exit code, with its `description()`.
- `WslLeftRunning.startFailure` is `start`, a `WslStart`, `started` or `refused(failure)`, which `WslLeftRunning.create`
  takes too.
  Fix: `match` `start` for `refused(failure)`; pass `create` `WslStart.refused(failure)` for `Option.some(failure)` and
  `WslStart.started` for `Option.none`.

#### Closures

- A `return` inside a closure that writes no `returns` (in a `try`'s `otherwise`, or in its handler block) gives a value of
  the type that the closure's expression gives, as in a function that writes that type. A value of another type, or a
  constant outside that type's range, is `E3005` at the `return`, and a number that may be outside it is `E3057`, where
  0.7.0 compiled each and returned the value as it stood. A closure whose expression never comes (a `panic`) and that
  returns from inside it is `E2015`.
  Fix: return a value of the closure's result, or write the result: `function() returns T gives …`. Narrow a number that
  may not fit: `otherwise return try n as Percent otherwise 100`. A closure whose expression never comes and that returns
  no value is written for a function type that returns nothing: `(function() gives …) as Action`.

#### Ownership and borrowing

- A promise whose call is given an interface value that another call lends (`async show(petOf(dog))`) stays in its scope
  also where `dog` is a constant (`E3212`), where 0.7.0 allowed it to escape.
  Fix: pass a `.clone()` to hand the promise on.

- The value of a `lazy` parameter ends with the statement that reads the parameter, or with the branch, the arm or the side of
  a `try` that does, so nothing that borrows it may outlive that: `E3927` for a name bound to what a call lends of it
  (`let head = message.trim()`, `let name = try names.get(0) otherwise ""`), a value that holds a borrow of it, such as a view, a
  cursor or a record of one, a closure that captured it and is bound or given to a coroutine that a later statement awaits, a
  promise of a call that lends a place in it, and an error that borrows it where a handler names the error. It is so too
  where every caller gives a variable, which the function cannot tell.
  Fix: read the parameter in the statement where its value is needed, bind a copy,
  `let head = message.trim().clone()`, or declare the parameter without `lazy`.
- A call whose result holds a borrow, such as a view, is `E3927` where it gives a `lazy` parameter that the result may borrow a
  value made in the call, a default among them, or the caller's own `lazy` parameter. 0.7.0 refused it only where the result was bound.
  Fix: bind the value, or a copy of it, to a variable first and pass that.
- A binding to what a `try` lends is refused where the value that its fallback makes borrows what ends with the statement,
  such as a cursor of an array made there: `let r = try same(w, no: true) otherwise lend(over(numbers()))`, and a `try`
  nested in the fallback that lends a cursor of such an array on a success, are `E3927`. 0.7.0 compiled them, and `r` read
  freed memory.
  Fix: bind the array to a variable first and make the cursor from that variable.
- A value that is not `Droppable`, given as the fallback of a `try` that lends a place
  (`len((try all.get(8) otherwise Conn.open("x")).name)`), is `E3919`, and a promise given so is `E3213`. 0.7.0
  compiled both, and dropped the value without its destructor or cancelled the promise.
  Fix: bind the fallback to a variable first, give `otherwise` that variable, and end it after the last use.
- In generic code, a fallback made in the argument of an `async` call that is not awaited at once, whose type names a type
  parameter (`let p = async len((try pick(at, look: mine) otherwise LookT.of(self.items)).label)`), moves into the
  coroutine, so an instance where that type is bound to its green thread is `E3217`. 0.7.0 compiled it.
  Fix: bind the fallback to a variable first and give `otherwise` that variable.

- In a method of a union, or of an extension of `String` or of an interface, a `mutates self` method may replace what `self`
  holds. While a closure that reads `self` lives, and while a call that was passed `self` by value evaluates its later
  arguments, a call of one is `E3186`: `self.show(self.renew())`, where `show` only reads its `self`.
  Fix: bind the result first, `let n = self.renew()`, then `self.show(n)`; make the closure after the change.
- In a `mutates self` method of an extension of `Array` or `Table`, a call that holds `self` by value, as a receiver it
  only reads or as an argument, while a later argument changes `self` is `E3186`: `self.show(self.added(x))`,
  `self.get(self.added(x))`, `Self.pair(self, b: self.added(x))`. 0.7.0 compiled it.
  Fix: compute the argument into a `let` first, `let i = self.added(x)`, then `self.show(i)`.
- A function value holds what its closure borrows wherever it waits. 0.7.0 held them for a closure written in the call that
  takes it, but not the parts that one bound to a name first borrows, nor what one given to an `async` call borrows, so
  **a program could read freed memory**:
  `apply(self.names, f: f)`, where `f` reads `self.names` and `apply` changes it, or `let p = async twice(f)` and a use of
  what `f` changes before the await. In a call this is `E3186`. Until the await of an `async` call, a change or a move of
  what its function value reads is `E3943`, and any use of what it changes is `E3102`.
  What a call lends back, `pick(f)` where `pick` `returns borrowed`, holds what `f` borrows, bound by `let` or by `if let`, so
  storing it, or passing it where a type parameter stands, is `E3925`.
  So does a tuple that holds one, as `pair(f, n: 1)` lends it: a change of what its function value reads, beside it in a
  call, is `E3186`, and a `clone()` of the tuple, or passing it where a type parameter stands, as `T` or in `(T, Count)`, is
  `E3925`.
  Fix: await the promise before the use; or give the closure a copy, `let copy = self.names.clone()` before it and `copy`
  in its body. A closure that names a part, `self.names`, leaves the others free, so name the part and not the whole.
- A function value that is only lent, a `let` or `mutates` parameter of function type, outlives no call by way of a tuple or
  of a call through a function value. 0.7.0 compiled these, and **a program could read freed memory**. A lent function
  value, a closure that borrows, or a tuple that holds either is `E3925` as an argument of a call through a function value
  that can keep it or give it out, since its code may be written over a type parameter: where its result can hold a
  function value (`function(Reader) returns Reader`, an array or a record of them, an interface value, any promise), where a
  `mutates` parameter of it can, or where its type `mutates captures`. Given to any other, as
  `function(Reader) returns Count`, it stays legal. `E3925` too is returning, storing, throwing or cloning a part of a tuple that a call lends (`t.0`, `pair(f, n: 1).0`, a destructured item, the
  tuple's `clone()`) or of a `let` or `mutates` tuple parameter, and passing a lent tuple where a type parameter stands.
  Fix: take the parameter with `consumes` and pass it a function value that owns what it holds, or keep it no longer than the
  call: call it, or pass it to a named function that declares its parameter with a function type. For a closure that borrows
  a local, give it a copy to own, `let copy = s.clone()` before it and `copy` in its body.
- A closure over a type parameter does not keep what it is lent where the type parameter stands for a function type, or for a
  tuple with one, and the closure's type shows no place for it: `function(x T) gives Self.held(x)` of a
  `function(T) returns Count` is `E3925` at the instance `T` is `Reader`, since a call of it is given function values that
  borrow. 0.7.0 compiled it, and **a program could read freed memory** where the code sent the function value to a service in
  an interface value. A closure that ignores `x`, or only gives it to a call of a function value, stays legal.
  Fix: have the closure take the value with `consumes`, `function(consumes x T)`, and pass it a function value that owns what
  it holds; or call the function by its name in place of the closure.
- A method that an extension of an interface adds over a type parameter, `function take(f E) returns E` in `extension Seq`,
  does not meet a requirement that takes a function type there, `function take(f Reader) returns Reader` with `E` bound to
  `Reader` (`E3016`). A call through the requirement only lends the function value, and the method's code may keep it. 0.7.0
  compiled it, and **a program could read freed memory**.
  Fix: declare a `take` of the type's own that takes a `Reader`.
- The body of a parallel loop that changes its own element does not read the array, by whichever way it reaches it (`E3962`). 0.7.0
  refused only the name of the variable that the loop walks. It compiled a bare field, `parallel x in names` in a method whose body
  changes `x` and reads `names` or `self.names`; a method that reads it; the array that a closure around the loop captured;
  `self.items` in the body of `parallel tag in item.tags` in `for mutates item in self.items`; and a function value that reads the
  array, called in the body or passed on. **An iteration could read an element while another freed it.**
  Fix: use the loop's element, and `.enumerated()` for its index; bind before the loop what the body needs,
  `let total = names.count()`, or a copy, `let copy = self.names.clone()`; call a method that reads the array on a copy of its receiver,
  `let copy = self.clone()`, or pass it what it needs; call the function value outside the loop, or let it capture such a copy.
- A parallel loop that changes its own element changes the array to what held it before the loop, as `for mutates` does: a view of it
  (`let part = xs.slice(0, endIndex: 2)`), a record or a tuple that holds one, and a `for` around the loop that walks the same
  array make the change `E3186`. Such a view holds the variable whole, so one of `t.notes` refuses a parallel loop that changes `t.names`,
  and it holds it until its scope ends, though nothing reads it after. 0.7.0 compiled these, and **the view could read freed memory**.
  Fix: end the view before the loop, in a block of its own; or make it of a copy, `let copy = xs.clone()`, or `let copy = t.notes.clone()`
  for a view of `t.notes`, which the loop's body may then read.
- A closure that changes a place, one that it owns among them, does not capture a `let` that is lent from the place (`E3186`):
  `let first = try names.get(0) otherwise ...` and a closure that calls `names.clear()` and reads `first`. 0.7.0 compiled it, and
  **the closure read freed memory**.
  Fix: bind the `let` to a copy, `(try names.get(0) otherwise ...).clone()`, or read the element inside the closure.
- A closure that changes the scalar variable of a `for mutates` is `E2013`, as one that changes a `String` or a record was: it
  changed a copy, and the element kept its value.
  Fix: change the variable in the loop's body, or pass it to a `mutates` parameter.
- In generic code, a call that leaves out an argument whose default lends a value of a type parameter's type, or one that holds
  such a value, and gives it to a message or the factory of a service, needs that
  type to be `Copyable` (`E3901`), as any copy there does. 0.7.0 copied the value at an instance that could, and at any other the
  compiler panicked.
  Fix: add the bound `where T implements Copyable`, or pass the argument.
- A default that makes the owner of a service, or a value that holds one, and gives it to nothing that ends it is `E3919`, as
  the same value written as an argument or in a statement is: `function lentKeep(keep Keep.owner = spawn Keep.create(5))`,
  `n Num = lentKeep(spawn Keep.create(5))`, and the default of a field that computes with one so. 0.7.0 compiled these, and
  the service was never ended.
  Fix: declare the parameter `consumes` and end the owner in the function, or leave the default out and have each caller
  spawn and end it.
- A default that makes more than 1000 other defaults in place is `E3909`. A default that lends what it makes (a borrowed
  result, a view, an iterator, a part of what it made) is made again wherever another default leaves it out, so a chain of
  such defaults that each leave out the one before twice doubles the build at each link. Every copy counts, whether or not the
  program runs it: a chain whose second read stands behind a `lazy` parameter or in the fallback of a `try` is refused too,
  though it runs few of the copies. 0.7.0 compiled such chains. Constants and raw values are not held to the limit and are
  not counted.
  Fix: in the default that the error names, pass an argument for one that it leaves out, or have one that lends its value
  give its own, as `.clone()` of a borrowed array or `String` does. A default that is a literal of constants (`[1, 2, 3]`) is
  made in place even with `.clone()` after it: pass the argument, or, where the parameter only reads the value, name a
  constant that holds it.
- A borrowed result holds what a view passed to a `consumes` or `destructs` parameter borrows, where the result may lie
  in that view, so a change of the array while the result is in use is `E3186`. Where `Part` is an
  `ArrayView with String`, `labelled(s String, consumes p Part)` returns `(s, p)` as borrowed and `whole` gives a view
  of `names`, then after `let r = labelled("x", p: whole(names))`, `names = other()` ahead of a read of `r` is refused.
  The same holds where a record or a tuple holds the view (`return (s, w.view)`, `return (s, t.0)`), and for
  `consumes self` and `destructs self`. A call through an interface or a type parameter holds what every such argument
  borrows, whatever the method gives. 0.7.0 compiled these and held nothing for the caller, so the change freed what the
  view read. Keeping the result past a temporary array that such a view is of is `E3927`.
  Fix: change the array after the last use of the result, or copy what is still needed before the change, with
  `.clone()` of a `String` or a record that the result or the view gives. Bind a temporary array to a variable first.
- A borrowed tuple holds no view that borrows from a `lazy` parameter (`E3986`): `return (s, p)` with `lazy p Part`, or
  `return (s, w.view)` with `lazy w Window`. 0.7.0 compiled these.
  Fix: take the parameter without `lazy`.
- An assignment to an item of a tuple that a method of a generic type lends out of its value changes the value:
  `h.lent().0 = 2`, where `lent() returns borrowed T` returns a field and an instance binds `T` to a tuple. 0.7.0 changed a
  copy, so the value kept its number, or a `String` that the assignment had freed.
  Fix: where the value is to stay as it is, change a copy: `var item = h.lent().clone()`.
- What is taken out of a tuple that is bound to a borrowed result holds what the tuple is lent from (`E3186`): after
  `let t = pair(names)`, where `pair` returns `borrowed (Part, String)` and `Part` is an `ArrayView with String`, the view of
  `let p = t.0` or of `let (p, s) = t`, and a clone, a slice, an iterator, a record or a tuple made from it, keep `names`
  from being changed or moved until their own scope ends. A tuple lent from two values holds both, whichever item is taken
  out. 0.7.0 compiled such a change, and the view then read freed memory.
  Fix: change the array after that scope, give what is taken out a block of its own that ends before the change, or copy out
  what is used later: `.toArray()` of a view, `.clone()` of a `String`.
- The key type of a `Table` is one declaration, so `as` no longer re-brands a container of keys over another module's typealias of
  that name and range, one that implements `TableKey` or not: with `typealias NodeKey = int(0 to i64.max) implements TableKey`
  in two modules, `keys as Array with other.NodeKey` is `E3131`. 0.7.0 compiled it, and a number pushed through the cast was
  read as a key of the table with no check.
  Fix: use one module's typealias in both places, or make a new array and cast each number, `k as other.NodeKey`.
- A method that lends a table, or a place that holds keys, cast to an instance over another module's typealias of an element's
  name and range is held to the rules of keys as one that lends it with no cast is: replacing the table while its owner holds
  keys of it, or storing a key that nothing proves, is `E3057`.
  Fix: name the owner and check the key, `try owner.nodes.check(k)`, or replace the owner whole.
- `self` under a cast that converts nothing (`change(self as Self)`) is refused at a `mutates` parameter as `self` is
  (`E2013`). 0.7.0 compiled it in a method that it built no code for, one that is generic or belongs to a generic type and
  that nothing calls.
  Fix: pass a field of `self` or call a method on it, or delete the method where nothing calls it.
- A value lost after a `drain()` is refused (`E3919`), where 0.7.0 dropped it without its destructor: one in an array that a
  drain left empty and that a method then assigned by the field's bare name (`items = more`), or assigned after another
  field was moved out, and a record with a destructor whose arrays were drained and that no destructor ended.
  Fix: drain the array again after it is given a value, and call one of the record's destructors.

#### Loops, iterators and views

- The body of a `for` over `drain()` calls no function value that reads the array, and passes none on (`E3186`), as it could never
  name the array itself: after `let size = function() gives self.names.count()`, a `size()` within
  `for name in self.names.drain()` is refused, since the walk is moving the elements out. 0.7.0 compiled it.
  Fix: call the function value before the loop and use what it gave, or call it after the loop.
- What a function `returns borrowed` borrows only the arguments that its `return`s lie in, a view and an iterator too, so a
  `var` that holds such a view takes no view later of another argument (`E3927`): `var r = first(a, other: b)`, where
  `first` returns only its first parameter, and then `r = b`. 0.7.0 compiled it, and held every argument until the
  variable's scope ended.
  Fix: declare a new variable for the second view.
- What a value lent is not read past a `break` or other way out that leaves a call for a failure, where the value had moved into
  an earlier argument of that call and the failure drops it (`E3186`).
  Fix: bind a `.clone()` of what was lent before the call.
- No part of a literal holds what another part lent (`E3186`): in `let (rows, at) = (table.rows, walk(first))`, where `first`
  is lent from `table.rows` and `walk` gives an iterator over it, the iterator read freed memory once `rows` had ended.
  Fix: make the borrowing value after the literal, from the variable the other part went to, or give it a `.clone()`.
- What a value moved into a temporary lent is not read after the branch of a conditional or the right operand of an `and` or
  an `or` that made the temporary (`E3186`): `both((words, 5).1 if long else 0, b: size(first))`, where `first` is lent from
  `words`. 0.7.0 compiled it, and it read freed memory. Outside an argument, a field that moves into a temporary ends what
  it lent at once, as a variable does: `(keep.spot if new else other).name == lent.name` is refused too.
  Fix: compute the later value into a variable before the statement, or bind a `.clone()` of what was lent.
- A closure in a branch of a conditional, or cast to an alias, holds what it borrows against the other arguments of its call,
  as one written as the argument does (`E3186`): `replace(rows, by: (function() gives rows.count()) if long else other)`,
  where `replace` takes `mutates rows`. 0.7.0 compiled it, and the closure read freed memory.
  Fix: pass a copy made before the call, or capture one.
- The parts of a call and of a literal are computed in the order the source writes them. 0.7.0 computed every key of a map
  literal before its first value, the arguments of a call in the order of the parameters, the fields of a record literal and
  the payloads of a union case in the order of their declarations, the value of an `exchange` before its place, and each
  default in its parameter's or field's place.
  So `[f(): g(), h(): i()]` called `f`, `h`, `g`, `i` and now calls `f`, `g`, `h`, `i`; `draw(0, y: next(), x: next())` now
  calls `next` for `y` first; `exchange(slots.get(pick()), value: make())` now calls `pick` and then `make`; and the default
  of a parameter or field that is left out runs after the written parts, unless the parameter is lazy.
  Fix: write first the part whose effect must come first, or compute it into a variable before the statement; where a
  default must run first, write it out in that place.
- A part of a call, a record literal or a union case is judged against what the parts written before it moved, borrowed and
  changed, so these, which 0.7.0 compiled, are refused: `two(0, b: keep(name), a: length(name))`, where `keep` takes what it
  is given, is `E3102`; `look(0, b: try texts.get(0) otherwise panic("none"), a: cleared(texts))` is `E3186`; and in
  `look(true, b: cleared(nums), a: nums.get(0))`, under an `if` that proves `nums` holds an element, the `get` is `E3057`.
  Fix: write the part that reads before the one that takes or changes, or compute it into a variable first.
- A key, a run of keys and the first bound of a `for` are judged by what the parts computed after them changed, so these,
  which 0.7.0 compiled, are `E3057`: `Graph{key: rows.push(row), n: emptied(rows), rows: rows}`, where `emptied` may replace
  the table, and so with `rows.check(k)`, `rows.keys()` or a key read out of the owner in place of the push; and the cast in
  `for i in b to raised(b)` with `(i - b) as Count` in the body, where `raised` changes `b`. 0.7.0 then read past the end of
  the table, and gave a `Count` below 0.
  Fix: compute the part that changes the table or the variable into a variable before the literal or the loop.
- What an expression gives is no longer known by a variable or a count that a part of the same expression changes: in
  `let last = xs.count() - (1 if emptied(xs) else 1)`, where `emptied` clears `xs`, `xs.get(last)` is `E3057`, and so where an
  assignment, an arm, an index of another array, an end of a `slice` or a bound of a `for` takes the expression; a `requires` line that
  needs it is `E3976`. The order of the parts makes no difference, so `(1 if emptied(xs) else 1) + xs.count()` proves nothing of
  `xs` either, and a change in the handler of a `try` inside the expression counts where that handler throws to a `try` around it,
  as in `xs.count() - (try (1 if (try risky() otherwise throw emptied(xs)) else 1) otherwise 1)`. 0.7.0 compiled these, and read
  past the end of the array with no check.
  Fix: compute the part that changes the variable or the collection into a variable first, and test the index after it.
- A step or a test in a `while` loop whose condition is `i + k < n` is bounded by `k` only where the loop leaves `k` as it was:
  where the body assigns `k`, an `i = i + 1` that needs that bound is `E3057`. 0.7.0 compiled it, and `i` could pass the range
  of its type.
  Fix: test `i` itself in the condition, `while i < 15 and i + k < 20`, or handle the failure with `try`.
- A key read out of the variable of a `for` that walks a copy of an owner's part (`for link in g.links.clone()`, `enumerated()` of
  it too) is a key of the owner's table only where the loop's body never replaces that table: with `g = Graph.make()`, or a call
  that may replace `g` or its table, anywhere in the body, a `g.rows.get` by the key that `link.up` holds and a store of it into `g`
  are `E3057`, and a call that ties the key to `g.rows` is `E3976`. 0.7.0 compiled these, and read past the end of the new table.
  Fix: convert the key with `try g.rows.check(key) otherwise ...`, or replace the owner after the loop.
- A key or a run of keys read out of a copy of an owner's part is a key of the owner's table only where nothing computed after the
  copy may replace that table: after `let k = try g.ks.clone().get(emptied(g)) otherwise ...`, where `emptied` may replace `g` or
  its table, `g.rows.get(k)` is `E3057`, and so where an assignment, an arm of a `match` or a `for` over a run takes what the copy
  gives. 0.7.0 compiled these, and read past the end of the new table.
  Fix: compute the argument into a variable before the statement, or convert the key with `try g.rows.check(k) otherwise ...`.
- The value of an assignment is judged after the call in its target, which runs first: in
  `board.at(keep(name)).n = length(name)`, where `at` lends the place it gives and `keep` takes `name`, the value's `name` is
  `E3102`; and after `let seen = board.first()`, `board.emptied().name = seen.name.clone()`, where `emptied` takes
  `mutates self` and lends a place, is `E3186`. 0.7.0 compiled both, and the value read what had been moved or freed.
  Fix: compute the value into a variable before the assignment.
- A `break` that would leave a match expression (`let w = match k 'which'`, whose arms `gives` a value) is `E2001`, bare or
  naming the match's label: the match had no value then, and the program read one that was never written.
  Fix: give a value in its place (`otherwise words("none")`), name the loop to leave (`break 'each'`), or write the match as
  a statement that assigns a `var`.
- A function that returns a value and ends with a `match` whose arms all return or panic, where a `break` in the handler
  of a `try` leaves that `match` (`default then return f(try g() otherwise break 'which')`), is `E3013`. So is one that ends
  with a call of a function whose own last statement is such a `match` with arms that panic. 0.7.0 compiled both: taking the
  `break` reached the end of the function, which gave zero or died on an illegal instruction.
  Fix: write a `return` or a `panic` after the `match`, or after the call, for when the `break` is taken; or stop in the
  handler (`otherwise panic("why")`) where it never is.
- A loop that needs more registers than the target has, at a point before a call where a value is read for the last time,
  is `E5001`. It compiled, with a store and a load on each pass for a value held across the call, which the call keeps a
  register for. A loop on x64 that carries ten floats across a call of seven float arguments is one.
  Fix: hold values that the loop carries in an array that the loop indexes, as the message says.
- On arm64 a hot loop has 24 general-purpose registers where it had 25: x28 names the stack that a green thread runs on. A loop that
  holds 25 values in registers at once, such as one that turns 23 variables round, is `E5001`. It compiled.
  Fix: hold one of the values in an array that the loop indexes, as the message says.

#### Generics and bounds

- An extension is seen in every module that reaches the module that writes it, where that module declares the type or the
  interface the extension extends, or an interface it says the type implements. 0.7.0 saw it only in modules that name
  that module, so a program could be refused (`E3005`, `E3011`, `E3016`, `E3017`, `E4006`) until another line mentioned
  the module, and now compiles. A module that reaches such a module and did not name it now sees its members and
  conformances, so it can be refused: two members of one name (`E3942`), two conformances to one interface (`E3941`,
  `E3995`), a region bound that is now judged at a conformer (`E3215`), or an unmarked method of the extension that now
  comes before the one the call ran (`E3008`). A call can also run another method: the type's own extension comes before
  an extension of an interface, and an extension of a derived interface before one of its base.
  Fix: rename or remove one of the two members or conformances, meet the region bound at the conformer, or mark the
  method `export`. Where the method the call ran before was meant, call it through a bound of its interface, or rename the
  new one.
- A type parameter that a float literal and a value of an alias both name is of that alias whichever is written first, where a
  literal written first made it the type that its own numbers have. So with `lastOf(a Array with T, b T)`,
  `lastOf([2.5], b: price())` is a `Price` where it was a `FullRangeFloat`. A use that needs the wider type is `E3005`, as it
  was with the arguments the other way round.
  Fix: cast the result to the type the use needs (`lastOf([2.5], b: price()) as FullRangeFloat`), or the value where it is given.
- A user-declared generic union's `fromName` call is `E3179` when nothing supplies its type arguments. A `Droppable` bound on
  `T` leaves `T` unknown even when `Choice.fromName("empty")` selects a case without a payload.
  Fix: declare `typealias StringChoice = Choice with String` and call `StringChoice.fromName("empty")`, or give
  the result its type with `as Choice with String` before `otherwise`.
- A message of a generic service that reaches a method of its own type parameter through two or more nested conditional
  conformances (`extension Wrap implements Tap where T implements Tap`), whose method the check cannot see, is refused as one that
  waits on another party or sends a kind with no policy (`E3221`, `E3957`).
  Fix: call the type parameter's method outside the message, or bound it by an interface that `requires service`.
- A message, factory or `finish` of a generic service, and a method of a generic type that meets a requirement of an interface
  that `requires service`, is refused for a call that waits on another party, sends a kind with no policy or cannot be seen also
  where that call lies past type arguments nested more than 16 levels deep (`E3221`, `E3210`, `E3957`), even where the message is
  never sent, the method never called or the deep call never runs, as it is where the call lies within the 16 levels. 0.7.0 compiled
  such a program where its functions were in one module and refused it where they were in two.
  Fix: remove the message or the dead call, or nest less.
- A chain of types that calls through bounds make holds at most 512 of them, and a call that starts a longer one is `E3930`,
  whether or not anything runs it. So is a value put in an interface whose methods start one. Such a chain comes of a method that an extension of an interface adds and that calls one of
  the interface's associated type, where each type binds that to the next: `extension C0 implements Holder with (C1 with T)`,
  `extension C1 implements Holder with (C2 with T)` and so on. 0.7.0 compiled one of any length that has an end, and never
  finished the check of one that has none.
  Fix: declare the method in a type in the middle of the chain, with the body that the extension gives it (`tap` in
  `type C256 uses T`). What it calls then starts a chain of its own.
- A case written after a typealias of an instance, whose payload mentions a type parameter, is of that instance also where the
  payload is itself a message, or holds some, that nothing types: with `hold(m Box.Message with T)` in `service Outer uses T`,
  `BoolOuter.Message.hold(Box.Message.tick)` is `BoolOuter`'s. So one written after another instance is refused beside it, in
  either order (`E3005`; `E2028` in a conditional), and so is one that goes to a place of another instance, written there or
  held in a variable (`let m = BoolOuter.Message.hold(Box.Message.tick)`, then `m` where a `WordOuter.Message` is taken). A
  collection that a variable made of open messages is refused in the payload of any instance (`let ticks = [Box.Message.tick]`,
  then `WordOuter.Message.many(ticks)`). 0.7.0 lost the instance and compiled them.
  Fix: write each case after a typealias of the one instance they are to have, or after the bare name,
  `Outer.Message.hold(Box.Message.tick)`; write the collection in the payload itself, or cast it where it is made.
- A conformance met by a method that an extension of an interface adds is `E3016` where the type implements that interface
  only under conditions that the conformance does not give (`extension Fin implements Tap` beside `extension Fin implements
  Holder with (T) where T implements Mark`, where an extension of `Holder` adds the `tap` that `Tap` requires), since an
  instance that does not meet the condition has no such method. 0.7.0 compiled one that no such instance used.
  Fix: add the condition to the `where` of the conformance (`extension Fin implements Tap where T implements Mark`).
- What only an instance of generic code shows cannot be compiled (`E3106`, `E3217`, `E3926`, `E9000`) is refused in a
  function that is called and has a `lazy` parameter, as in any other. 0.7.0 accepted such a program, which could crash.
  Fix: make the change that the error names, in the function's body.

#### Text

- A byte of a `String` that starts no well-formed UTF-8 sequence is read as U+FFFD, one byte long, by `codepoints()`,
  `utf16()`, `count()`, `for c in s`, `indexAfter`, `charAt`, the trims and `Character.codepoint()`. 0.7.0 did not check
  the bytes, so text from outside a program (`String.from`, a file, an argument, a socket) could give a code point above
  U+10FFFF typed as `Codepoint`, for which the compiler had dropped the bounds test: **an index made from it could access
  an array out of bounds**. It also gave surrogates, let a bad byte swallow the bytes after it (a newline among them), and
  gave `asciiValue()` of 0 for a lone byte such as `F0`, which now throws `CharacterError.notAscii`.
  Fix: take U+FFFD as the mark of a bad byte. Where the bytes themselves are wanted, read them with `bytes()` or `byteAt`:
  a `String` keeps them as they are.

- `{value:q}` of a `String` or a `Character` writes U+0080 to U+009F, the line terminators U+2028 and U+2029 and the
  bidirectional controls U+202A to U+202E and U+2066 to U+2069 as `\uXXXX`. 0.7.0 wrote them as they are, so quoted
  text could start a terminal's control sequence (U+009B) or reorder the line around it, and was no literal that compiles.
  `Expect`'s failure messages quote their values this way.
  Fix: where a program or a test compares quoted text that holds one of these characters, expect its escape (`\u009B`).

- `utf8DecodeAt` gives U+FFFD for a byte that starts no well-formed UTF-8 sequence, where 0.7.0 gave the byte itself, so
  that 0x80 was U+0080 and 0xE9 was U+00E9.
  Fix: ask `utf8SequenceWidth(s, pos: at)`, which is 0 for such a byte, and take the byte with `s.byteAt(at as Count)`.

- `writeLineIfs` is gone from the library: it wrote Maxon source for this compiler's own tools (`E3004`).
  Fix: write the source to a file and run `maxon rewrite --single-line-if <path>`.

#### Hashing

- `int.hash()` and `float.hash()` are seeded, as `String.hash()` is: each process draws a seed at startup, so `5.hash()`
  is no longer 5 and differs between runs, and no one can tell before a program runs which number keys of its `Map` or
  `Set` share a hash.
  Fix: compare hashes only within one process. Where the number itself was wanted, use the value. For a digest that is
  the same everywhere use `sha256`.

#### Random numbers

- `Random.draw()`, `Random.below(n)` and `Random.bytes(n)` are methods of a `Random` value, not static functions, and a
  call through the type's name is `E3193` (`draw`) or `E3005` (`below` and `bytes`).
  Fix: make a source with `var random = Random.create()` and call `random.draw()`, `random.below(n)` or
  `random.bytes(n)`. A draw changes the source, so it is a `var`: `Random.create().bytes(16)` is `E2013`.

- `Random` throws nothing and `RandomError` is gone: where the system refuses random bytes, the program ends with a panic.
  Fix: remove the `try` and its `otherwise` from a draw (`E3944`), take `throws RandomError` off a function that only
  passed it on (`E3113`), and remove the handling of `RandomError.unavailable`.

- `TlsError.entropyUnavailable` is gone: where the system refuses a handshake its random bytes, the program ends with a
  panic.
  Fix: delete `entropyUnavailable` from the arms of a `match` on a `TlsError` (`E3034`).

#### Services

- A `service`, and a type with a destructor, can no longer be a shedding policy named as a type (`E3949`). 0.7.0 accepted
  both and made a value for `shed` that nothing had made: for a `service`, `self.handle` in `shed` was the handle of the
  service that asked, so its sends ran the policy's messages on that service's state.
  Fix: declare the policy as a `type` with no fields. A type with a destructor may instead be held in a `var` field of the
  service, set by its factory and named `self.field` in the clause.
- A service says on its declaration how it ends, in its stop policy, and whoever stops it no longer chooses:
  `service Log has stopPolicy Drain` runs the messages still queued, `service Cache has stopPolicy Discard` drops them, and
  a declaration with no stop policy is `E3908`. `StopsNow`, `stopNow()`, `self.stop()`, `self.stopNow()`, an owner's `shutdown()`
  and `wait()` and a handle's `shutdown()` are gone.
  Fix: end the header of a service that was stopped with `stopNow()` with `has stopPolicy Discard`, and that of every
  other one with `has stopPolicy Drain`, which `maxon fix --choices` does, and remove `implements StopsNow` and
  `extends StopsNow`. Write `o.stop()`, which also waits for the end, for an owner's `o.shutdown()`, `o.stopNow()` and
  `o.wait()`, one for a stop and the `wait()` after it, and `h.requestStop()`, which waits for nothing, for a handle's `shutdown()` and `stopNow()`; write `self.handle.requestStop()` for `self.stop()` and
  `self.stopNow()`. Where another party stops the service and the owner only waited, write `await o.stopped()` and then
  `o.stop()`. A service that was stopped both ways takes one end: with `Discard`, `await` a reply before the
  stop whose queued messages must run. With `Drain`, an await's error no longer has the `serviceStopped` that `StopsNow`
  added: remove that arm.
- A send that a statement makes as a branch of a conditional, an arm of a match or a `try` inside its `try`, or writes into
  a tuple, an array or a map that it drops, is `E3190`, as the send alone is:
  `try (a.save() if primary else b.save()) otherwise ignore` and `try (a.save(), b.save()) otherwise ignore` no longer
  compile, where 0.7.0 dropped the reply and its error without a word.
  Fix: await each send in a statement of its own, `if primary then try await a.save() otherwise ignore`, keep the reply,
  `let p = try ...`, and await it, or drop it on purpose with `_ = try (...)` under no `otherwise` or one that leaves.
- A `try` with `otherwise ignore`, or with a handler block that runs off its end, over an expression that gives a value that
  cannot be dropped, the owner of a service, a value with a destructor or one that holds either, is `E3919`, as `_ = ...`
  over it is: 0.7.0 dropped it, running none of its destructors (`try stack.pop() otherwise ignore` over values with one),
  and never stopped the service of an owner that a conditional, a match, a `try` inside or a call gave.
  Fix: bind the value, `let listener = try ... otherwise return`, and end it with one of its destructors, or an owner with
  `stop()`.
- A service's method named `stop`, and a message named `requestStop`, are `E3973`, since the owner and every handle have a
  method of the name.
  Fix: rename the method, and the interface requirement it meets.
- A message posted to a service behind its stop is dropped on every service, not only on one that implements `Ends`.
  Fix: ask for the stop after the last post you need.
- `_ = spawn W.f()` in `main`, a test, or a coroutine or `parallel` loop of theirs returns once the service has ended,
  where 0.7.0 went on at once and could return from `main` before the service had run anything.
  Fix: where the caller must go on while the service works, bind the owner, `let worker = spawn W.f()`, and call
  `worker.stop()` where its end is needed.
- A `static let`, `static function` or nested `typealias` named `handle` or `owner` in a service or an extension of it
  conflicts with the type the compiler declares (`E3006`). Fields, instance methods and messages can keep either name.
  Fix: rename the static member or typealias and update its uses.
- `has backlogPolicy self.field` needs a `var` field for a policy that sheds (`PerClientFair`, or a `SheddingPolicy` of your own): a `let`
  one is `E2013`, because `shed` takes its policy as `mutates self`. 0.7.0 accepted the `let`, and there a policy that
  keeps state, such as a count of what it shed, changes that `let` field while the service runs. A policy that only admits or
  refuses messages may stay in a `let` field.
  Fix: declare the field `var`, as `var sampler as KeepEveryThird`; `maxon fix` does it.
- A message of a generic service that takes what nothing says is droppable, such as a `Crate with T`, has a send error of
  its own at every type argument, `Keeper.take.sendError with X`, unless it names a policy other than `Keep`. A function
  that sends it and says `throws SendError`, a `match` of its error's cases that binds no
  payload, `otherwise ignore` in generic code over an unbounded `U`, and a `try await` whose one handler named the errors of
  both the send and the reply (`E3991`) no longer compile.
  Fix: write `throws Keeper.take.sendError with X`; bind each arm's payload and move it on; handle the send and the await
  apart; or keep `SendError` with `where T implements Droppable` on the message, or `where U implements Droppable` on the
  generic code.
- A generic service is held at each instance to what only that instance can tell of a value that cannot be dropped. A spawn
  is refused where a message or its factory takes one as a `let` (`E3966`), a message's policy may drop it (`E3967`) or the
  service's stop policy is `Discard` and the message has no `unrun` body (`E3958`), and so is a send of a message that only the sender's
  module gives the instance, by a conformance the spawning module does not see; a post of such a message is `E3968`, and
  its handle becomes no interface handle whose send would drop it (`E3177`). 0.7.0 compiled these and dropped the value
  without its destructor.
  Fix: declare the parameter `consumes`, name `has backlogPolicy Keep`, give the message of a service whose stop policy
  is `Discard` an `unrun` body that ends the value, or add `where T implements Droppable` to the message, which makes it no message of that instance; send
  the value instead of posting it, and send through the service's own handle.
- A post of a message whose `where` its service's instance does not meet is `E3017`, as a send of it is; a message posted
  as a variable may be any case, so each kind's `where` must be met.
  Fix: write the case in the post, or meet the bound.

- A service is behind until half a turn (32 messages) is left, where 0.7.0 kept it behind until its queue was empty, and a turn that
  ends with 32 or fewer left does not make it behind. So `underLoad()` is false for the last 32 messages of a backlog, and `Refuse`
  and `DropNewest` take messages again from then on. A service that sends itself 100 messages, each of which prints `underLoad()`,
  prints another list than on 0.7.0.
  Fix: a program that wants "until nothing is left" keeps a field of its own, such as a count of the messages it expects,
  and asks that.

- A service that sends to a slower one is held to its speed though its own timers, sockets or watches keep posting to it. 0.7.0 let such a
  service handle its messages for as long as its queue was not empty, so the slower one's queue grew without end and the tasks that sent to either could
  wait for good. Now the service handles what it held as the slower one fell behind, and then nothing until that one has caught up
  with what it was sent. So its timers are handled later than they were due while it is held, and a ticker skips the ticks it
  missed. A service that sends to several slow ones is held by each, and goes on once none of those it sent to while they were behind
  still holds it: the slowest sets its speed, and one that never comes back from a call holds it for good.
  Fix: where a service's timers must not wait for the one it sends to, name `has backlogPolicy DropNewest`, `Latest` or `Refuse` on the message it
  sends: such a send never holds its sender while it is dropped, replaced or refused.

#### Promises, cancellation and parallel loops

- A value that waits for its call while the handler of a later argument runs is dropped where the handler leaves, after
  what the handler evaluates, where 0.7.0 dropped it first. A program sees it where the value holds a promise or a
  `Reply`: in `take(Job.start(), n: try count() otherwise return fallback())` the job's coroutine runs while `fallback()`
  waits and is cancelled then, and a `Reply` fails its sender's `await` only then; the operand of a `throw` is evaluated
  first in the same way. `otherwise panic` drops nothing: the panic cuts such a coroutine off, where 0.7.0 cancelled it and
  waited for it to end.
  Fix: compute what can fail before the call, `let n = try count() otherwise return fallback()` and then
  `take(Job.start(), n: n)`; `await` a coroutine that must end before a panic.
- A failure that drops a value while a coroutine still reads what the value lent is `E3186`: a `try` block around
  `take(entry, n: try count(), m: await read)`, where `read` is `async length(name)` and `name` is lent from `entry`.
  0.7.0 compiled it, and the coroutine read freed memory.
  Fix: `await` the coroutine before the statement that moves the value, or give it a `.clone()`.
- A call of a function value that mutates its captures is `E3943` while a coroutine reads what an earlier call of it gave, or
  the value that holds it, as an assignment to it there is: `_ = f()` after `let q = async read(f())` and before
  `await q`, where `f` gives a view, a cursor or a record of one, and `b.f()` while an `async` call is lent `b`. 0.7.0
  compiled it, and the coroutine could read freed memory.
  Fix: `await` or cancel the coroutine in a statement before the call, `let text = await q` and then `f(text)` in place of
  `f(await q)`, or give it a copy, `async read(f().toArray())`.
- Generic code is held at each instance to what an `async` call may give its coroutine: a value bound to its green thread is
  `E3217` there and one that can hold a `Reply` `E3222`, as in code that names the type. With
  `function ask(s T) uses T returns bool where T implements Told`, whose body is `return await async told(s)`, `ask(pin)` of a type that
  holds a `MachinePin` is refused, at the `async` call. 0.7.0 compiled it, and the program could end in a fatal error when the coroutine
  released the pin. So is a closure of generic code that captures one, `function() gives s.told()`, a `Reply` that generic code puts in
  an interface value, and a coroutine or a closure given an iterator or a view over values bound to their green thread.
  Fix: make the call without `async`, or read what the coroutine needs before it, `let told = s.told()`, and pass that; pass the
  value to the closure's call as an argument in place of the capture.
- The operand of a parallel loop's worker setting (`has workers n`) is held to the rules of the code around the loop: an
  operation in it that can fail needs its `try` (`E3057`), a value it moves is not used afterwards (`E3102`), and what it
  changes is known no longer. 0.7.0 checked none of it, so `@workers (10 / d)` ended the program with a panic where `d` was 0, with
  a `try` around the division too.
  Fix: handle the failure with `try`, or compute the count into a variable before the loop.
- A `parallel` loop that reads the collection whose elements it changes inside the payload of a generic service's message
  is `E3962`, as the read is anywhere else in the loop's body. 0.7.0 compiled it where the payload takes its type from the
  message, as `Box.Message.put(Sized.of(size(xs)))` does in `parallel x in xs` with a `Sized uses U` whose `of` names no `U`.
  Fix: read what the message needs before the loop, `let n = size(xs)`.
- The body of a `parallel` loop over an array written under a cast that converts nothing (`parallel x in (names as Others)`)
  does not read the array while it changes its element (`E3962`), as the body of a loop over `names` does not. 0.7.0 compiled it, and an
  iteration could read an element while another changed it.
  Fix: use the loop's element, and walk `.enumerated()` for its index.

#### Files

- `FilePath.isInside` and `FilePath.startsWith` answered `false` of what lies under a prefix that ends in a separator, as
  `/`, `C:\` and `/foo/` do, and of the directory itself: they looked for a second separator after the one there. The
  separators that end the prefix are now no part of the directory that it names. `FilePath.relativeTo` reads its base in
  the same way, so `C:` relative to `C:\`, and the empty path relative to `/`, throw `FilePathError.noParent`, where they
  gave the empty path.
  Fix: a program that relies on `false` for a prefix that ends in a separator compares the two paths'
  `comparisonSpelling()`.
- On Linux and macOS a write past the process's limit of a file's size (`ulimit -f`) fails with an error,
  `FileWriteError.failed` from the file writers, where 0.7.0 ended the program by `SIGXFSZ` (status 153 in a shell) and nothing
  after the write ran. A `print` to a file at the limit is dropped, as one to a full disk is, and a `SIGXFSZ` sent to the
  program from outside is ignored. A child still starts with the default action.
  Fix: handle the error of the write, such as the one `File.writeText` throws, and end the program there where it should
  not go on.
- One `readSome` of a file gives at most 16 MiB, where 0.7.0 gave as many bytes as were asked for
  (`reader.source.readSome(20000000)`).
  Fix: read until `readSome` gives an empty array, or use `readToEnd`, `readBytes` or `File.readRange`.
- `writeNewFile` creates its path exclusively. If the path already exists, the call leaves it intact and reports
  `ReplaceError.unwritten(FileWriteError.alreadyExists)`.
  Fix: use `File.writeBinary` to truncate an existing file or `File.replace` to publish the new bytes atomically.
- `renameInto` moves a file aside only to a name that nothing has. A file already at `aside` is left as it is and the call
  throws `ReplaceError.unmovedAside(FileRenameError.alreadyExists)`, where 0.7.0 moved the file of the target over it. Its
  move back after a refused rename likewise leaves a file that another writer has put at the target meanwhile, and throws
  `stranded`.
  Fix: delete the earlier file at `aside` before the call, or give a new name.
- On Linux and macOS `renameInto` with `keepsEarlier` moves a symbolic link whose target is gone aside (`movedAside`), as it
  does a file, where 0.7.0 renamed over it (`nothingThere`). On Windows it moves a symbolic link to a directory that is gone
  aside too, where 0.7.0 threw `directoryThere`.
  Fix: none where `movedAside` is handled as for a file; delete the link first to have `nothingThere`.
- Neither the sweep of `BesideSweep.byWriter` nor `endedBesideFiles` takes the `aside` file of an ended process while no file
  is at its target: it may be the only copy of what was there.
  Fix: where that copy is not wanted, delete it, or write the target, after which the next sweep removes it.
- `besideOf` names a file `maxon.tmp-<space>-<pid>-<role>-<nanoseconds>-<tag>` in the target's directory, where the tag is a
  digest of the target's name, in place of `<target>.tmp-<space>-<pid>-<role>-<nanoseconds>`: a name is no longer for a longer
  target, so a file of any name can be replaced.
  Fix: take the path from `besideOf(...).path(role)`, and ask `namesBesideFile` whether a path is such a file, rather than
  building the name from the target's.
- On Linux `FilePath.resolvedPhysically()` needs no `/proc`. It walks the path itself and follows up to 255 links, where
  0.7.0 followed 40. A relative path in a removed working directory throws `notFound`, where 0.7.0 gave a path ending
  ` (deleted)`, and one below a directory that the process may not search throws `accessDenied`.
  Fix: none, but give search permission on the directories above the working directory where a relative path is resolved.
- On macOS `FilePath.resolvedPhysically()` asks the system for the path without opening the file. It names a file that the
  program may not read and a socket, where 0.7.0 threw `accessDenied` and `failed`, and a FIFO, where 0.7.0 waited for
  a writer, for ever where none came. A `/dev/fd/N` path, `/dev/stdin` among them, is answered as `realpath` answers it,
  `/dev/fd/N`, where 0.7.0 gave the path of the file that was open there, or threw `failed` where that was a pipe.
  A relative path in a removed working directory throws `notFound`, where 0.7.0 gave the path the directory had.
  Fix: none for a file that was refused before. Where the path of the file behind a standard stream was wanted, give the
  program that file's path.
- On Windows a write that replaces a hidden or a system file succeeds and keeps the file's attributes: `File.writeText`,
  `File.writeBinary`, `FileWriter.open` and a child's `OutputDestination.file`, where 0.7.0 refused each with access denied.
  Fix: none needed. A program that relied on the refusal checks the attribute itself before it writes.
- On Windows `File.createText` and `FileWriter.openNew` at a symbolic link whose target is gone throw `alreadyExists`, as they
  do on Linux and macOS, where 0.7.0 made the file that the link names.
  Fix: delete the link first, or create the file at the path that it names (`Link.target`).
- `File.readLink` and `FileLinkError` are gone: `Link.target(path)` gives the text of a link and throws `LinkError`, which has the
  case `busy` besides. A path that ends in a separator names no link on any system: `Link.target` of `link/` throws `notALink`
  where the link leads to a directory, and `notFound` where it does not.
  Fix: write `Link.target` for `File.readLink` (`E3004`) and `LinkError` for `FileLinkError` (`E3011`), add a `busy` arm to each
  `match` on it (`E2026`), and take the separator off a path to read the link itself.
- `FileKind` has the case `junction`, and on Windows `File.linkMode` of a junction is `FileKind.junction`, not
  `irregular`.
  Fix: add a `junction` arm to each `match` on a `FileKind` (`E2026`), and test for `junction` where the program took
  `irregular` for a junction.
- On Windows a volume mounted in a folder is no link and no delete removes it: `Link.target` of the folder throws
  `notALink`, where `File.readLink` of 0.7.0 gave the volume's name (`\??\Volume{…}\`), and `Directory.delete` of it throws `deleteFailed`, where
  0.7.0 removed the folder. `Directory.removeTree` of a tree that holds one leaves it and answers it, where 0.7.0 removed
  the folder too.
  Fix: take the volume off its folder first (`mountvol <folder> /D`), and then delete the folder. Where `File.readLink` told
  whether a volume is mounted, compare `File.linkMode(path).kind` with `FileKind.irregular`, which such a folder is.
- On Linux and macOS `Directory.removeTree` and `Directory.removeContents` leave a volume mounted inside the tree with all it holds
  and answer the directory it is mounted at. 0.7.0 answered that directory too, but **deleted every file of the volume**.
  `Directory.removeTree` of a directory that a volume is mounted at answers it and deletes nothing, where 0.7.0 emptied the volume,
  and a call that waits for busy entries does not wait for one.
  Fix: to empty a volume call `Directory.removeContents` with the directory it is mounted at; to remove that directory unmount the
  volume first.
- On Windows `Link.target` of a link or a junction to a folder of a volume by its GUID gives a path that can be opened,
  `\\?\Volume{…}\…`, where `File.readLink` of 0.7.0 gave `\??\Volume{…}\…`, which Windows' calls do not take. A link that holds no text the system
  reads, such as one that WSL makes, throws `failed`, where 0.7.0 threw `notALink`.
  Fix: use the text as it is, and remove code that wrote `\\?\` for its `\??\`. Match `failed` where such a link is met.
- `File.delete` deletes only files and `Directory.delete` only empty directories, on every system: a link of any kind, a junction
  and one whose target is gone among them, throws `isLink` from both and stays, and `Link.delete` deletes it. 0.7.0's
  `File.delete` removed a link, but on Windows threw `accessDenied` for a link to a directory and a junction, which its
  `Directory.delete` removed there; for any other link `Directory.delete` threw `deleteFailed`.
  `File.delete` and `deleteWhileBusy` throw `FileDeleteError` (`notFound`, `accessDenied`, `busy`, `isLink`, `isDirectory`,
  `failed`), where 0.7.0 threw `FileAccessError`, and a directory there is `isDirectory`, not `accessDenied`. A file given to
  `Directory.delete` is `notADirectory`, not `deleteFailed`. `DirectoryDeleteError` has the cases `isLink` and `notADirectory`.
  Fix: delete a link with `Link.delete(path)`, whose error is a `LinkError`. Where a program may meet either, call `File.delete`
  and, on `isLink`, `Link.delete`. Write `FileDeleteError` for the `FileAccessError` of a delete (`E3005`), and add the new cases
  to each `match` on the error of a delete (`E2026`).
- `File.delete` and `Directory.delete` of a path that ends in a separator (`a/`, on Windows also `a\`) answer for the directory
  it leads to, never for the file or the link before the separator, on every system. `File.delete` deletes nothing: a directory
  there, through a link or a junction too, is `isDirectory`, and anything else is `notFound`. `Directory.delete` removes an
  empty directory, throws `deleteFailed` for a link to a directory and removes neither, and throws `notFound` after a file, a
  link to one or a link whose target is gone. So `Directory.removeTree` of a link to a directory so spelled answers it and
  removes nothing. On Windows 0.7.0 threw `failed` from `File.delete` and `deleteFailed` from `Directory.delete` for `file\`,
  and for `link\` or `junction\` to a directory threw `accessDenied` from `File.delete` and removed the link with
  `Directory.delete`. On Linux 0.7.0 `File.delete` of `link/` threw `notFound`, and `removeTree` of it answered that nothing was
  left.
  Fix: take the separator off to name the entry itself, and match `isDirectory` where `File.delete` is given a directory.
- On Linux and macOS `File.renameNew` of a directory below itself (`d` to `d/new`) throws `failed`, as `File.rename` does, where
  0.7.0 threw `accessDenied` (`notFound` on Linux for `d/new/`), and so does one of a directory on a file system that has no
  exclusive rename.
  Fix: match `failed` there.
- On Windows `File.info` and `File.mode` report a reparse point that is no link as itself, `irregular` where it is a file: an app
  execution alias under `WindowsApps` threw `failed`. The page file, which threw `busy`, has its size, its times and the kind
  `regular`. A path on a server that is not there is `notFound`, where it was `failed`.
  Fix: none needed. A program that took `failed` for an alias, or `busy` for the page file, gets an answer there.
- On Windows `File.exists`, `Directory.exists` and `Directory.isDirectory` answer for what a link names, as they do on Linux and
  macOS: a symbolic link or a junction whose target is gone is not there, where 0.7.0 said that it is. The page file and a
  device such as `NUL`, which 0.7.0 said are not there, are.
  Fix: use `File.linkMode(path)` to ask about the link itself; it throws `notFound` where there is none.
- `Directory.currentPath()` throws `PathResolveError`: `notFound` for a working directory that has been removed, which
  Linux and macOS allow, `accessDenied` for one the process may not look up, and `failed` for any other refusal, where
  0.7.0 panicked.
  Fix: write `try Directory.currentPath() otherwise ...` at each call, with the handling the program wants, such as
  `panic("no working directory")`.
- A `FileLock.acquire` or `acquireAnnouncing` that waits for a lock the program itself holds parks its green thread. A program
  in which nothing can run any longer ends with `fatal error: all green threads are asleep - deadlock!`, a line such as
  `main waits for the lock of the file two-locks.lock, which this program holds` and exit code 2, where 0.7.0 hung: a second
  `acquire` by the holder of a file's exclusive lock is one. The other coroutines of a waiting green thread also run
  meanwhile, where 0.7.0 ran none of them until the lock was taken, so what they do can come in another order. This holds for files
  on ext2, ext3, ext4, xfs, btrfs, tmpfs or f2fs on Linux, on a local APFS or HFS+ volume on macOS and on a local NTFS volume
  on Windows. A wait for a lock that another process holds, or for a file on any other file system, such as the overlayfs of a container, is as in
  0.7.0. A volume of the list on which two files have one identity can have a wait reported that is none: two cloned NTFS volumes, a driver that
  calls its file system NTFS while its file indexes are not unique, and a tmpfs with 32-bit inode numbers once they have wrapped.
  Fix: release the lock before asking for the same file again, or ask with `tryAcquire`, which never waits. Where code relied
  on a coroutine having its lock before the next line ran, `await` that coroutine before that line.

#### Streams

- `StreamError` has a case `compressed(error)`, for compressed data that cannot be decompressed, and since it is thrown by
  writes too, its `displayReason()` says `the stream timed out` and `the stream failed: <reason>` where it said `the read
  timed out` and `the read failed: <reason>`. A `match` that names every case of a `StreamError` is `E2026`.
  Fix: add a `compressed(error)` arm, or `compressed` to an arm that shares its action, and expect the new texts where a
  program's output or a comparison holds the old ones.

- `StreamReader` is a `ByteSource`, with a public `readSome(most)`, and `FileSource` is a `ByteStore`, with `size` and
  `readAt`. A program's extension that declares a member of one of these names on that type is `E3006`, and one that makes
  `StreamReader` a `ByteSource` itself is `E3941`.
  Fix: give the extension's member another name, or remove it and call the type's own; delete an extension that declares
  the conformance.

#### Maps, sets and HTTP

- `HttpClient` sends `Content-Length: 0` with a `POST`, `PUT` or `PATCH` that has no body, where 0.7.0 sent no length and some
  servers answered 411.
  Fix: none is needed, unless a server or a test compares the bytes of the request: expect the field.
- A `Map` or `Set` of at most eight entries no longer iterates in the order of insertion: its order differs between runs, as
  a larger one's does.
  Fix: sort the keys, or keep an `Array` beside the map, where an order is needed.
- The fields of an HTTP head are written in name order, without regard to case, those of one name in the order they were
  added: the request of `HttpClient.send`, after its `Host` line, which leads also where the caller set it; the head of
  `httpBuildResponseHead`; and the `HttpFields` of an `HttpAnswer`, which were sent in the order they were added. A common
  name is sent as it is usually spelled (`Content-Type`) and any other as it was set, where the first two sent each in lower case.
  Fix: read a field by its name, not by where it stands in the head.
- `HttpFields.add` throws nothing, and `HttpFieldError.statedByTheConnection` is gone: a `Date`, `Content-Length`,
  `Transfer-Encoding` or `Connection` that a handler adds is sent as given, in place of the server's own.
  Fix: remove the `try` and its `otherwise` from `HttpFields.add` (`E3944`), and `statedByTheConnection` from the arms of a
  `match` on an `HttpFieldError` (`E3034`). Where a handler adds fields it does not choose, such as those of an answer it
  passes on, leave these four out.
- `HttpHeaders.set` and `HttpRequest.setHeader` throw `HttpFieldError`: `invalidName` for a name that is no token, such as
  one with a space or a colon, and `invalidValue` for a value that holds a control byte other than a tab, or a `Host` that is
  not a host and an optional port.
  Fix: `try` the call, `try request.setHeader("X-Name", value: v) otherwise (e) 'refused'`, and answer the refusal.
- The map `HttpHeaders.headers` and its type `HttpHeaders.CaseInsensitiveHeaders` are gone.
  Fix: use `set`, `get`, `has`, `remove` and `names()`.
- `HttpRequest.create` throws `HttpError.invalidUrl` for a URL whose path or query holds a space, a control byte or a byte
  that is not ASCII, and `HttpClient.send` for one whose host is empty or holds a comma.
  Fix: percent-encode the byte, as `%20` for a space and `%C3%A9` for `é`.
- `HttpClient.send` throws `HttpError.invalidUrl` for a host that holds a `%`, and for a name whose last part is a number
  but which is not an address of four decimal numbers, such as `127.1`, `2130706433`, `0x7f000001` or `127.0.0.1.`. A
  system reads many such names as an address that the client's own rules do not see.
  Fix: write an address as four decimal numbers, as `127.0.0.1`, and a name with no escape.
- A `Transfer-Encoding` set on a request or on the headers of `httpBuildResponseHead` is left out of the head, as a
  `Content-Length` is: the head states the length of its body itself.
  Fix: give the body as it is, without the coding's framing.
- `HttpFieldValue.of` throws `invalidValue` for every control byte but a tab.
  Fix: take the byte out, or send the text encoded, as in Base64.
- `HttpFieldName from` and `HttpFieldValue from` panic for a literal that `of` refuses.
  Fix: write a literal that is a field's name (a token) or a field's value (no control byte but a tab).
- `HttpClient` reads a response as strictly as `HttpServer` reads a request, and throws `HttpError.invalidResponse` for one
  with both a `Content-Length` and a `Transfer-Encoding`, a `Content-Length` sent twice, also where the two are equal, a
  transfer coding other than one `chunked`, `chunked` in HTTP/1.0, a status line that is not HTTP/1.x's or whose reason holds
  a control byte, or a malformed chunk extension or trailer.
  Fix: have the server send one framing, `Content-Length` or `Transfer-Encoding: chunked`, as RFC 9112 section 6 gives it.
- `HttpClient` throws `HttpError.invalidResponse` for a head or a trailer section of more than 100 field lines, and for interim
  responses and a head of more than 64 KiB together.
  Fix: have the server send fewer or shorter headers.
- `HttpClient.send` reads the answer of a server that closed before it had the whole request, and returns it, follows
  its redirect or throws its proxy's refusal, where it threw `sendFailed`.
  Fix: judge the answer's status as any other's; do not take a sent request's success from the lack of `sendFailed`.
- `HttpClient` follows a redirect, a 301, 302, 303, 307 or 308 with a `Location`, where it returned the 3xx: `send`, `get`,
  `post`, `put` and `delete` give the answer of the request that the redirect asks for, and throw
  `HttpError.redirectRefused` for one that leads from `https` to `http`, one whose `Location` is no `http` or `https` URL,
  and one past 10 redirects. A redirect to another origin takes no `Authorization` or `Cookie` with it, but a 307 or 308,
  and a 301 or 302 to a method other than `POST`, send the body to that origin too; and a server can send the client to an
  address of the client's own machine or network.
  Fix: where the 3xx itself is wanted, or where a URL or a server is not trusted, make an `HttpRequest`, pass
  `redirects: HttpRedirects.returned` to `HttpClient.send`, and judge each `Location` yourself.
- `HttpClient` sends each request through the proxy that `HTTPS_PROXY`, for an `https` URL, or `HTTP_PROXY`, for an
  `http` one, names, where either case of the name is set and `NO_PROXY` does not cover the URL; a `localhost` or loopback
  URL goes direct.
  Fix: where a request must not go by the environment's proxy, pass `proxy: HttpProxy.direct` to `HttpClient.send`.
- A `Proxy-Authorization` set on a request no longer reaches a server: `HttpClient.send` leaves it out of a direct
  request and of one through a tunnel, and sends it only on an `http` request to a proxy that has no user name of its own.
  Fix: give a proxy its user name and password with `HttpProxyServer.setCredentials`, or in its address.
- `HttpError` has the cases `redirectRefused(reason, location)` and `proxyFailed(error)`, and `StatusCode` the cases
  `seeOther`, `temporaryRedirect` and `permanentRedirect`, so 303, 307 and 308 are no longer `other`.
  Fix: add the cases to a `match` that names every one (E2026), and match those three statuses by name.
- `HttpServer` answers 414 where a request line is longer than `ServerConfig.maxRequestLineBytes`, which was a 431, and 501 for a
  method of more than 34 bytes and for a transfer coding it does not know before a last `chunked`, which were each a 400.
  `parseRequestHead` refuses with the same statuses.
  Fix: a client, or a test, that looked for the old status looks for the new one.
- `HttpServer` answers 400 to a request whose `Connection` and `Expect` lists hold more than 16 empty members together.
  Fix: leave out the commas with nothing between them.
- `HttpServer` answers 400 to an absolute-form request target whose authority is not a host and an optional port, such as one
  with a user name.
  Fix: send the target without the user name, and credentials in `Authorization`.
- In a request with an absolute-form target, `http://example.com/a`, the `Host` that a handler reads from its `RequestHead` is
  the target's authority, and no longer the `Host` field that was sent.
  Fix: a handler that took the host from `target()` in this case reads `Host` alone. A client sends the same host in both.

#### Sockets

- `TcpClient.adopt` and `ArrayIterator.create` are `export` (library-internal) rather than `public`, since their
  parameters are library-tier `__ManagedSocket` and `__ManagedMemory` types that no program could name.
  Fix: programs use `TcpClient.connect` / `TcpListener.accept` and `Array.createIterator` / `Array.cursor`.

- A read, a send or an accept of a socket made once its deadline has passed is `timedOut` before it takes or sends anything,
  as Go's is, and so are `readAvailable`, `readAvailableInto`, `trySend` and `tryAccept`. 0.7.0 made the call first and looked
  at the deadline only where the call would have waited, so bytes that had come, a connection with room and a connection that
  was waiting were still given past it, and the calls that never wait ignored it. A `send` of much data whose deadline passes
  part of the way throws `timedOut` with what was sent before then gone.
  Fix: set the deadline again, or clear it with `0`, before a call that is to take what has come. A service that reads with
  `readAvailable` under a deadline handles `timedOut`.
- `TcpClient.sendFile` leaves the connection the write deadline it had before the call: the one `setWriteDeadline` set, passed
  or not, or none. 0.7.0 left the deadline of the file's last slice, which bounded what was sent after it.
  Fix: call `setWriteDeadline` after a `sendFile` to bound the sends that follow it.
- On Windows a `TcpClient.sendFile` whose write deadline passes leaves the connection open, as on Linux and macOS: what had
  gone stays gone, and what is sent next follows it. 0.7.0 reset the connection there.
  Fix: `close` the connection after a `sendFile` that threw `timedOut`, where the peer is not to take the part of the file as
  the whole of an answer.
- A `TlsStream` whose write deadline has passed when its peer asks for new keys (a TLS 1.3 KeyUpdate) does not send the reply,
  and the read goes on: every later `send` throws `timedOut`, as in Go. 0.7.0 sent the reply where the connection had room.
  Fix: `setWriteDeadline(0)` once the sends that a deadline bounds are done.
- `TcpClient.connect` and `TcpListener.bind` throw `resolveFailed` for an IPv6 literal that writes `::` after all eight of
  its groups, as `1:2:3:4:5:6:7:8::`, which is no address. 0.7.0 read the eight groups and left the `::` out.
  Fix: write the address without the `::`.

#### Parsing text

- `float.bitsFromText(text)` returns `FullRangeInt` and throws `ParseError` (`ParseError.invalidFormat` for malformed
  text, `ParseError.outOfRange` for a magnitude past `f64.max`), matching `float.fromString`, where 0.7.0 returned the
  reserved union `__FloatTextResult` (`bits(value)`, `overflow`, `malformed`), which is gone.
  Fix: read the bits with `try float.bitsFromText(text)` and handle `ParseError.invalidFormat` and `ParseError.outOfRange`
  in `otherwise` instead of matching `bits`, `overflow` and `malformed`.
- `float.fromString` and `float.bitsFromText` refuse text that is not written as a float literal or a whole number is,
  such as `.5`, `5.`, `1.e5`, `1.0e`, `_1.0`, `1._0` and `1.0e1_0`, throwing `ParseError.invalidFormat`, where 0.7.0 read
  each of them as a number.
  Fix: write a digit on each side of the point and after the `e`, with no `_` in the exponent: `0.5`, `5.0`, `1.0e10`.
- `URL.parse` and `URL.resolve` refuse a character that RFC 3986 does not let its part of a URL hold: a control character
  (a line break among them), a space, `"`, `<`, `>`, `\`, `^`, `` ` ``, `{`, `|`, `}`, a `[` or `]` outside an IP literal,
  and a character that is not ASCII. 0.7.0 took them, so `http://good.test\@other.test/` was a URL of `other.test`. In a
  path they throw `URLError.invalidPath`, and in a user name, a query or a fragment `URLError.invalidEncoding`. So does an
  address in `HTTP_PROXY` or `HTTPS_PROXY`, whose user name or password must be percent-encoded.
  Fix: percent-encode the character, as `%20` for a space and `%5B` for `[`.
- `URL.parse` throws `URLError.invalidHost` for a host of four numbers that is no IPv4 address, such as `256.1.1.1` or
  `01.2.3.4`, and takes an empty host before a port: `http://:80/` parses, with the host `""`.
  Fix: write an address as four numbers from 0 to 255 with no leading zero, and test `host()` for `""` where one is needed.
- `URL.parse` leaves out only spaces, tabs and line ends at the ends of its text, not other whitespace such as a no-break
  space, which it refuses.
  Fix: `trim()` the text before the call.
- `URL.parse` throws the error of the first part that is at fault: `http://a b/%GG` is `invalidHost`, where it was
  `invalidEncoding`.
  Fix: where a program tells the errors apart, expect the one of the first part.
- `X509.parse` throws `X509Error.invalidEncoding` for a certificate whose subjectAltName or nameConstraints holds a
  directoryName that is not a valid Name, where 0.7.0 read the certificate. `X509.verify` refuses such a leaf as
  `invalidCertificate` and leaves such a root or intermediate out.
  Fix: reissue the certificate with a well-formed directoryName.
- `X509.parse` throws `X509Error.unsupportedAlgorithm` for a certificate whose signature or public key has an algorithm the
  library does not verify by (SHA-1 with RSA, ECDSA with SHA-512, P-521, DSA and others), where 0.7.0 read it, and
  `X509.verify` leaves such a root or intermediate out: a chain that ends in a root signed by itself with SHA-1 is
  `unknownAuthority`.
  Fix: pass `acceptUnsupported: true` to `X509.parse` or `X509.verify`. Nothing verifies by such an algorithm with it either.
- `TlsClientOptions.setTrustedRoots`, a listener whose options ask for client certificates, and `TlsIdentity` refuse a root,
  or an own first certificate, with such an algorithm: `TlsError.certificateRejected(unsupportedAlgorithm)`.
  `setTrustedRoots` also refuses a root that does not parse, with `invalidCertificate`, where 0.7.0 left it out in silence.
  The roots that the system trusts are taken as before.
  Fix: replace the certificate, or pass `acceptUnsupported: true` to `setTrustedRoots`, `requestClientCertificates` or
  `requireClientCertificates` to keep the root. Leave a root that does not parse out of the list.
- A TLS handshake leaves out an intermediate with such an algorithm and judges the chain without it, where 0.7.0 kept it. A
  chain that needs it is refused as `unknownAuthority`: 0.7.0 refused it as `unsupportedAlgorithm` where the library verifies
  the chain, and took it where macOS or Windows does and trusted it. An intermediate of such an algorithm that the platform
  found itself is refused as `unsupportedAlgorithm`.
  Fix: have the server send intermediates signed with a supported algorithm. Where a program tells the errors apart, expect
  `unknownAuthority`.
- `X509.parse` reads a certificate whose authorityKeyIdentifier holds an authorityCertSerialNumber that is empty or is no
  minimal INTEGER, where 0.7.0 threw `X509Error.invalidEncoding`, and `X509.verify` takes such a certificate where 0.7.0
  refused it as a leaf and left it out as a root or an intermediate.
  Fix: where a program or a test relies on the refusal of such a certificate, expect it to be read.

#### JSON

- `JsonError` is a union whose cases carry where the problem is (`JsonPosition`), and it has three new cases:
  `nestedTooDeeply` (arrays and objects nested more than 512 deep, counted together, where 0.7.0 read any depth and could
  end with `panic: stack overflow`), `invalidUtf8` (strings whose bytes are not UTF-8, where 0.7.0 read the bytes as they
  were), and `numberOverflow` (a number too large for a float, where 0.7.0 threw `invalidNumber`). A `match` that names
  every case of a `JsonError` is `E2026`, and a case is no longer a value to compare with `==`.
  Fix: add arms for `nestedTooDeeply`, `invalidUtf8` and `numberOverflow`, `match` on the case instead of comparing with
  `==`, expect `numberOverflow` for overflowing numbers, decode non-UTF-8 text before parsing, and flatten documents nested
  deeper than 512. The place is `e.position()`.

- `Json.parse` skips a byte order mark before the document, where 0.7.0 threw `JsonError.unexpectedChar`.
  Fix: none, unless a program relied on the refusal; then look for the mark before parsing.

- `JsonDoc.getInt` throws `JsonAccessError.outOfRange` for a number past `int(i64.min to i64.max)`, where 0.7.0 gave
  `i64.min`. A `match` that names every case of a `JsonAccessError` is `E2026`.
  Fix: add an `outOfRange` arm, and read a number that can be that large from `numberText`.

- `JsonDoc.getInt` reads the digits a number was written with: 9007199254740993 and 9223372036854775807 are themselves,
  where 0.7.0 gave 9007199254740992 and `i64.min`, and 2.9999999999999999999 is 2, where it gave 3.
  Fix: none, unless the float's reading was wanted, which is `trunc(doc.get(id).numberValue)`.

- `Json.stringify` and `Json.stringifyPrettyNode` throw `JsonWriteError` for a value that JSON cannot hold: NaN and the
  infinities, which 0.7.0 wrote as `null`, a string or a key that is not UTF-8, whose bytes it wrote as they were, and more
  than 512 levels of nesting. A call without `try` no longer compiles.
  Fix: write `try` with an `otherwise`: a `panic` where the document is one `Json.parse` read or holds only finite numbers
  and UTF-8 text. Add `JsonNode.nullNode()` where a NaN or an infinity was meant to be `null`.

- `Json.quote` and `Json.appendQuoted` throw `JsonQuoteError` for a text that is not UTF-8, whose bytes 0.7.0 wrote as they
  were. A call without `try` no longer compiles.
  Fix: write `try` with an `otherwise`: a `panic` where the text is known to be UTF-8.

- A logger writes U+FFFD in a quoted text for each byte that is not UTF-8, where 0.7.0 wrote the byte, so a JSON line is
  always JSON.
  Fix: none.

- `Json.stringify` and `Json.stringifyPrettyNode` write a parsed number that had no fraction and no exponent with its own
  digits: 18446744073709551615 stays as it is, where 0.7.0 wrote 18446744073709552000.0.
  Fix: expect the digits of the source. To write the float, put `JsonNode.numberNode(node.numberValue)` in the node's
  place.

- The `stringValue` of a parsed number node holds the number's text, where it was empty.
  Fix: `match` on a node's `kind` before reading `stringValue`.

- `JsonDoc` has `numberText`, so a program's extension of `JsonDoc` that declares a member of that name is `E3006`.
  Fix: give the extension's member another name, or remove it and call the type's own.

#### Processes and subprocesses

- A run that exceeds `OutputDestination.collect(limitBytes)` ends the running child and throws
  `MxSubprocessError.outputTooLong` with the stream, limit and both output prefixes. If ending the tree fails,
  `treeNotEnded` carries `TreeEndCause.outputTooLong`. The default for `MxSubprocess.run` and `Configuration`
  is 16 MiB per stream. A limit of zero allows only empty output. Previously a positive limit silently cut the
  output and zero collected it all.
  Fix: handle `outputTooLong` in matches on both unions. For larger output, raise the limit or redirect the
  stream with `OutputDestination.file(path)`. For whole output with inherited input, use `Subprocess.run`
  or `Subprocess.runInDirectory`.

- A spawn whose `Environment.custom` or `inheritUpdating` names a variable by the empty text, or by a name that holds a `=`
  past its first byte, throws `spawnFailed`, where 0.7.0 gave the child a variable of another name.
  Fix: put what follows the first `=` into the value.
- On Linux, macOS and WASI a variable that a program was started with more than once is its first entry alone:
  `Process.currentEnvironmentEntries()` and every child that inherits the environment leave the later ones out, where
  0.7.0 gave them out until the program set or removed that variable, and an empty entry is no part of the environment.
  `Process.environmentVariable("")` throws `variableUnset`, as on Windows, where 0.7.0 gave the value of an entry that
  begins with `=`.
  Fix: take the one value of a name. A child that is to see particular entries is given them by `Environment.custom`.
- After the line of a panic, a fault or a fatal error a program writes `stack trace, build <id>` and, for each
  thread, its calls as offsets in the code, where 0.7.0 wrote the line alone, or, in a program with
  the scheduler, each green thread's stack as addresses. Where the build's `.mxdbg` file is beside the program, under
  `maxon execute` and `maxon test`, and in the program of a task or of a project file, the names, files and lines of the
  calls follow the offsets. The dump of the runtime's state and the stacks of a `sanitizer:` report list calls as offsets
  too, without their `diag_base=`. `maxon debug --symbolize <exe> "<the text>"` names the calls of a quoted text.
  The dump lists the caller of a function that keeps no frame record, or that was stopped before it had made it, which
  0.7.0 left out, and says `...a caller may be missing...` where nothing tells that caller.
  Fix: compare the panic's first line only. A program that reads the calls of a trace or a dump takes, beside the offsets,
  an offset with a `?` behind it, `outside`, `...<N> left out...` and `...a caller may be missing...`. Nothing else is to be
  done.
- On Linux and macOS a program without the scheduler that writes to a broken pipe or socket other than its standard output
  or error gets the failure (`EPIPE`), where it died of `SIGPIPE`, and a `SIGPIPE` sent to it from outside is ignored,
  where it ended the program. A program with the scheduler did both in 0.7.0.
  Fix: handle the error of the write, such as the one `File.writeText` throws.
- On Windows, `Wsl.maxonRun` takes the launcher's path, `launcher:`, and the launcher is a program of its own: a program
  built for x64 Linux whose code calls `Wsl.serveLaunch()`. A Maxon program that does not call it and is started as a
  launcher exits 127 with a message that names the reserved argument. On every system `maxonRun` takes no `token:`: each call draws a token
  of its own and hands it back as `WslRun.token`, and `WslRun.create` takes one.
  Fix: build `function main() returns ExitCode`, `Wsl.serveLaunch()`, `return 127` with `maxon build --target=x64-linux`
  and pass its path as `launcher:`, or call `Wsl.serveLaunch()` in the program's `main` and pass its own path there. Drop the
  `token:` argument, pass `run.token` to `Wsl.leftRunning`, and give `WslRun.create` the run's token.
- On Linux and macOS, a first argument that begins with the byte 0x01 then `maxon-` is reserved: a program started with one
  that it does not serve exits 127 before `main`, with a message that names it.
  Fix: pass such a value as a later argument.
- On Linux and macOS, a program named without a path is the first file of the name on `PATH` that the process may execute,
  where the first file of the name was taken and its start refused as access denied. Where the process may execute none,
  the start is refused as before. An empty entry of `PATH` is `.`, as in Go, where it named the root directory.
  Fix: name a file that must not be passed over by its path, `Executable.path`; write `/` in `PATH` to search the root.
- On a system without `/dev/null`, a run that needs it throws `MxSubprocessError.spawnFailed` with a reason that names it,
  where 0.7.0 threw `executableNotFound` for the program that it was to run. On Linux every run that is not detached needs it.
  Fix: match `spawnFailed`, and give the container its `/dev/null`.
- A program found only through the working directory is not run. Where the file of a bare name is found through an empty or
  relative entry of `PATH`, such as `.` or `bin`, or on Windows in the working directory, and no later absolute entry names
  the same file, the spawn throws `MxSubprocessError.foundRelativeToWorkingDirectory(name, path)`, and the built-in
  `Subprocess` and `Debuggee.launch` `SubprocessError.foundRelativeToWorkingDirectory`, where 0.7.0 ran it. A `match` over
  either error has a new case.
  Fix: name the file with its directory, `./tool`, or put an absolute directory that holds the program on `PATH`; add an
  arm for the case.
- On Windows a bare name is searched for as Go's `exec.LookPath` searches it: in the working directory, unless
  `NoDefaultCurrentDirectoryInExePath` is set, and in `PATH`. 0.7.0 searched the directory the program was loaded from
  first, and the system directories and the Windows directory before `PATH`. A name with an extension that no file has as
  given is now also tried with each `PATHEXT` extension.
  Fix: put the directory on `PATH`, or give the program by its path, `Executable.path`.
- A relative name or path of a program is read against the child's working directory at every start. The built-in
  `Subprocess.runInDirectory` of 0.7.0 read one with a directory part against the program's own on Windows and on macOS 15.
  An `Executable.path` with no directory part, `tool`, is the file of that name in the child's working directory, where with
  `WorkingDirectory.inherit` and in the built-in `Subprocess` it was searched for as a bare name. A start whose relative
  working directory cannot be made absolute, as from a working directory that has been removed, fails with the system's
  error, and on Windows a rooted name, `\tool`, with a directory on a share is refused (`os error 161`).
  Fix: give the absolute path of a file of the program's own directory, or `Executable.name` for a search of `PATH`, and an
  absolute working directory.
- `Process.executablePath()` is the path that the running program's file has now. After a rename it is the new path, where
  0.7.0 gave the one the program was started by on macOS and Windows. It throws `pathUnavailable` where the file has been
  deleted or replaced, where 0.7.0 gave a path that ends in ` (deleted)` on Linux, and on macOS the path that led to
  another file.
  Fix: handle `pathUnavailable`, or keep the path from a time before the program's file can change.
- On Linux and macOS, Ctrl-C and the terminal's other signal keys reach the programs that a program runs, where 0.7.0 gave
  them to the program alone. On Linux every child of a run is in the program's process group, so a signal that a child sends
  to its own group (`kill 0`) reaches the program too; on macOS the keys reach a child whose standard input is the terminal.
  Fix: start a child that is to be spared with `runDetached()`, which also takes it out of the program's tree, so that no run
  waits for it or collects its output. Where a child is to finish by itself after Ctrl-C, watch `interrupt`
  (`InterruptWatch`) until it has ended. On Linux, start a child that signals its own group through `setsid`.
- On macOS a child whose standard input is the terminal has the terminal while it runs, so the program's own read of it
  meanwhile stops the program's job, where 0.7.0 left the terminal with the program.
  Fix: read before the child starts or after it has ended, or give the child another standard input (`none`, `bytes` or a
  pipe).
- `maxon execute` (and `maxon <file>.maxon`) and `maxon run` leave Ctrl-C and SIGHUP to the program they run, pass SIGTERM
  on to it and wait for it, and where SIGINT, SIGTERM or SIGHUP ended the program they end by that signal. 0.7.0 ended at
  once at any of the three, and its program with it, and exited 1 after a message where a signal ended the program alone. A
  program that takes the signal now runs on and gives the exit code.
  Fix: to end a command and its program at once, send it SIGKILL; to ask them to end from a script, send SIGTERM, since on
  Linux a SIGINT or SIGHUP sent to the command alone does nothing. Read a program's end by one of the three as the command's end by it (128
  plus the signal in a shell).
- On Linux and macOS a child of a program that was started with SIGTERM, SIGTSTP, SIGTTIN or SIGTTOU ignored, as after a
  shell's `trap '' TERM`, starts with it ignored too, as with SIGINT and SIGHUP, where 0.7.0 gave the child the default action.
  Fix: watch the signal (`InterruptWatch`) while the child starts, which gives the child the default action.
- On macOS, a program whose file was replaced or deleted since it started can no longer start an attached run: it fails
  as `spawnFailed`, with a reason that says to start the program again. 0.7.0 ran whatever file the program's path then
  led to in the program's place, or failed with `os error 31`. A renamed program starts its runs.
  Fix: start the program again after its file is replaced, as by an upgrade.
- On Linux and macOS, a start that the system refuses says what for in the number of its reason and in `OsErrorCode`: 193 for
  a file that is no program of the system, 206 for a name or arguments that are too long, 1921 for links that lead back to
  themselves and 89 for a system that starts no more processes, the codes of Windows, where 0.7.0 gave 31 for each. On Linux
  the reason for arguments that are too long no longer names `/proc/self/exe`.
  Fix: where a program compares the code or the reason with 31, compare it with the code that is meant.
- A program's `extension Process` cannot add a member named `idForName` or `idFromName`, which the library now has (`E3942`
  where the name is used).
  Fix: delete your member and call the library's, or give yours another name.
- `Pid` is `int(1 to 4294967295)` on every target, where it was `int(0 to u64.max)`: an id of Windows is an unsigned 32-bit
  number. A constant outside that range is `E3005`, so a `0 as Pid` kept for no process no longer compiles, nor does
  `Process.open(0)`. A cast of a wider number to a `Pid` can fail (`E3057`), a `try` that only the old range could fail is
  `E3944`, and `Pid.fromString` and `Pid.fromDigits` throw `outOfRange` for such a number. `Process.open` answers `notFound`
  on Linux and macOS for an id past 2147483647.
  Fix: where a program kept no process as 0, declare a union whose cases name the states, such as `unheld` and
  `held(pid Pid)`; narrow a number from outside where it arrives, with `try n as Pid otherwise ...`; where a `Pid` is
  converted to a narrower type of the program's, widen that type to 4294967295 or handle the failure with `try`; remove
  a needless `try` and its handler, or run `maxon fix`.
- `ProcessEntry.parent` is a `ProcessParent`, `parentless` or `child(of)`, where it was a `Pid` that was 0 for a process
  with no parent.
  Fix: `match` it, or ask `entry.parent.isChildOf(id)` where the program compared it with an id.
- `Process.list()` leaves out the entry the host lists for the system itself under id 0, the kernel's on macOS and the
  System Idle Process on Windows, which no program can open, wait for or stop.
  Fix: drop the code that looks for that entry, or that skips it.
- On macOS, `hasEnded()`, `waitExit` and `notifyExit` say that a process has ended once its exit is done and it has let go of
  its files and locks, where they could say so as the exit began. A process whose exit is stuck, such as one whose terminal
  holds output that nothing reads, has not ended, so a `waitExit()` with no deadline waits for it.
  Fix: give `waitExit` a deadline where the exit may be stuck, and read or close the terminal that the process writes to.
- How a child ended is a `TerminationStatus`, `exited(code)` or `signalled(signal)`, everywhere the library says it. On
  Linux and macOS a child that a signal ended was the exit code 128 plus the signal through the built-in `Subprocess` and
  through a `StreamingSubprocess`, and is `signalled(signal)`. A Windows child always `exited`, a killed one with 1.
  `StreamingSubprocess.wait()` returns the status where it returned an `ExitInt`, and a status written into a string is
  the name of its case. `TerminationStatus.code()` is gone, and the number of `signalled` is a `SignalNumber`. The type
  has `exitedWith` and `description`, so a program's extension of it cannot declare either (`E3006`).
  Fix: `match` the status, or ask `isSuccess()`, or `exitedWith(code)`, which is false for a signal; where a number past
  128 meant a signal, match `signalled` and name it with `Signal.fromNumber(signal)`; where the text is for a person,
  write `status.description()`. Delete a member of your extension that has one of the two names, or give it another.
- `ExitPoll.exited(code)` is `ExitPoll.ended(status)`, and `StreamingSubprocess.pollTermination()` and `TerminationPoll`
  are gone. `ChildEnd.exited(code)` is `ChildEnd.ended(status)`.
  Fix: match `pollExit()` for `ended(status)`; name the `ChildEnd` arm `ended(status)`.
- `ProcessWait.ended` holds a `Reading with TerminationStatus`, where it held a `Reading` of the exit code, and
  `ProcessExitCode` is gone.
  Fix: match the status, or ask `isSuccess()` or `exitedWith(code)`; write `ExitInt` for `ProcessExitCode`.
- `Subprocess.run` and `Subprocess.runInDirectory` return an `MxCollectedOutput`, and the built-in `CollectedOutput` is
  gone. `MxCollectedOutput.exitCode()` is gone too.
  Fix: write `MxCollectedOutput` for `CollectedOutput`; ask `succeeded()` or `status.exitedWith(code)`, or `match` its
  `status`.
- `Subprocess.run` and `runInDirectory` start a child as `MxSubprocess.run` does. A start that fails before the program is
  launched, as where no pipe can be made, throws `spawnFailed`, where it threw `ioFailed`.
  Fix: handle such a start as `spawnFailed`.
- The first argument (`argv[0]`) of a child of `MxSubprocess.run`, of a `Configuration` and of a `StreamingSubprocess` is
  the name as written, the word of `Executable.name` or the path of `Executable.path`, where 0.7.0 gave the path of the
  file that the search found. The file found is still the one started. A batch file on Windows is as before.
  Fix: a child that needs its own path asks `Process.executablePath()`; a parent whose child reads it from its first
  argument starts it with `Executable.path` of an absolute path.
- A `TreeEnd` is `ended` or `left(found)`, where `found` is a `TreeLeft`: `survived` (a process of the tree was seen to
  run on after the end), `refused(osError)` (the system refused the signal that would end it, which 0.7.0 answered as
  `survived`) or `unconfirmed(reason)` (nothing can say that the tree has ended, as where the time for the end passed
  before it was done or its processes could not all be listed). `MxSubprocessError.treeNotEnded` and `WaitRefusal.treeNotEnded` carry that `TreeLeft` in place
  of the `osError`, and `survived` has no code, where it was 31. Their reasons say what is left of the tree.
  Fix: match a `TreeEnd` by `ended` and `left(found)`, and a `TreeLeft` by `survived`, `refused(osError)` and
  `unconfirmed(reason)`; read the `TreeLeft` of `treeNotEnded` where a program read its `osError`.
- On Linux a run whose deadline comes after its child's exit, before the run's `maxon-reaper` has reported that exit, answers
  as the exit does (`outputHeld` where a process still holds the output), where 0.7.0 answered a `timeout`; a reaper that
  reports nothing for five seconds more makes the answer `statusLost`. A reaper that is stopped once it has reported the exit holds up no wait and no release
  for more than five seconds, where 0.7.0 waited until it went on.
  Fix: handle `outputHeld`, `statusLost` and `treeNotEnded` beside `timeout` where a run's deadline is handled.
- On Linux before 5.17 a run says how its child ended where the child's first thread had left alone and a signal, a core dump
  or another thread's exit then ended it (`StreamingSubprocess.wait` and `pollExit`, `Subprocess.run`), where 0.7.0 gave
  `exited` with the first thread's own code, as 0 for a child that was killed: those kernels say that code of a child that is
  not reaped yet (changed by Linux commit 907c311f37ba). The run now gives what the reap reads.
  Fix: none.
- On Linux an end of a run whose `maxon-reaper` was ended from outside never says that the run's tree has ended:
  `StreamingSubprocess.endTree` and `endAtDeadline` answer `left` with `TreeLeft.unconfirmed` and a reason that names the
  reaper, and a deadline and a `RunEnd` throw `treeNotEnded` with it, where 0.7.0 answered `ended` and `timeout`. The end
  still ends the child
  and what descends from it, but a process of the tree whose own parent had ended may run on, and nothing tells of it.
  Fix: treat `TreeLeft.unconfirmed` as a tree that may still run, and end by its own handle (`Process.open`) a process
  that must not.
- On Linux a start whose `maxon-reaper` is ended from outside before it has told the start that the child runs is a start:
  `Subprocess.run` then throws `treeNotEnded` at its deadline or `statusLost` once the child has ended, and a spawn of
  `StreamingSubprocess` gives the child, where 0.7.0 threw `spawnFailed` and left the child running. A start that finds the child
  ended and waited for by another process throws `treeNotEnded` with the cause `TreeEndCause.start`.
  Fix: handle `treeNotEnded` and `statusLost` beside `spawnFailed`, and start nothing again after them as if nothing ran.
- A `RunEnd` that ends a run before the run's deadline is the run's end for a fed run (`runChildFedAfterLine`) and for a
  streaming child that `endAtDeadline` ends, as it is for a collected run: the fed run's `ending` is `deadline`, and a read
  of the child's output reaches its end. 0.7.0 could answer the child's exit, a kill's among them, or `outputHeld` where the
  deadline came as the `RunEnd` was ending the tree.
  Fix: handle the `deadline` ending of a fed run that a `RunEnd` ends, whenever its deadline comes.
- On Linux a child is given the open-file limit that its parent started with only while the parent's limit still reads as
  its start raised it, so a limit set since from outside (`prlimit`) is the child's, where 0.7.0 replaced it.
  Fix: a child that needs one limit sets it itself, or is started through a shell that does (`ulimit -S -n`).
- A run of a child that exited 0 throws `ioFailed`, naming the stream and the system's error, where the system refused a
  write of its input or a read of one of its outputs: `MxSubprocess.run`, a `Configuration`'s `run()`, `Subprocess.run` and
  `runChildFedAfterLine`, where 0.7.0 answered success with the bytes it had. A child that stopped reading its input fails
  no run, and a child that did not succeed gives its own status.
  Fix: handle `ioFailed` where the run is made.
- On Linux and macOS a failure of a pipe, a start or an end of a process whose `errno` is EBADF, EFAULT, EINVAL, EIO, ENOMEM
  or EPIPE names the Windows code for it (`os error 6`, 998, 87, 1117, 8 or 109), where 0.7.0 gave 31 or the number of
  the `errno`: an `OsErrorCode` is Windows' code on every system.
  Fix: compare with Windows' code.
- `WslStartFailure.launcherRefused` holds a `LinuxErrno`, where it held an `OsErrorCode`: the number is Linux's `errno`.
  Fix: give the place that takes it the type `LinuxErrno`.
- `FedChildOutcome.outputBroken` is gone.
  Fix: drop the arm, and handle the `ioFailed` that `runChildFedAfterLine` throws.
- On Windows a process started with an empty command line, which only the system's native calls can do, has one argument,
  the program's path, where 0.7.0 gave none.
  Fix: none.
- `ProcessTrace.configure` asks the kernel to stop a thread on its way out and at an `execve` too (`PTRACE_O_TRACEEXIT`,
  `PTRACE_O_TRACEEXEC`), and `TraceEvent` gains the case `exitEvent`. 0.7.0 reported neither, so a tracer waited for a stop
  that never came of a first thread that had left alone, and of a thread that had called `execve`, which goes on under the
  process's id.
  Fix: add an arm for `exitEvent` to a `match` on `TraceEvent`, and `resume` the thread at that stop: it reports nothing
  more but its end, so ask no stop of it. Take the stop after an `execve` as an `otherEvent`, whose thread `executedAs`
  names.
- `ProcessTrace.resume` answers true for a thread that a kill, as that of another thread's `execve`, has taken from the stop
  that was read last, whose end is still to be reported, where 0.7.0 answered false. `cloneChild` throws `unreadable` where
  the thread does not stand at the stop for its clone, where 0.7.0 gave what the kernel's message was at another stop, such as
  an exit status, for a thread's id.
  Fix: learn of a thread's end by its report from `wait`, and call `cloneChild` at a `cloneEvent`.
- On Linux a wait for a child that this process traces (`StreamingSubprocess.wait`, `waitExit`, `Subprocess.run`) gives how
  the child ended although nobody has read the trace's reports, where 0.7.0 ran to its deadline and threw `timeout`.
  Fix: none.

- `Process.list()` and `Process.entry(pid)` throw `ProcessError.failed` where the host does not let the program read the
  whole listing. On Linux 0.7.0 left out each process whose file it could not open for want of a file descriptor or memory,
  so that a program near its limit of open files got a short or an empty list, and `notFound` for a process that ran.
  Fix: handle `failed`, and close files or raise the limit of open files before the listing.

- On macOS, `MachTask.attach` of the program's own process throws `notAttachable`, as a trace of its own thread is refused on
  Linux. 0.7.0 gave the task, whose `suspend` stopped the caller for good.
  Fix: attach to another process, which may be the program started again as a child.
- On macOS, `details()` of the program's own process gives `peakResident` as a value, where it was `unsupported`. A
  program that took the absence as given for every live process on macOS takes another arm.
  Fix: match the `Reading` itself and do not decide by the system: another process's peak and every `peakCommit` stay
  `unsupported` there.

- `CappedRetention` keeps the first lines in a quarter of its cap and the last lines in the rest, where 0.7.0 kept the
  first lines alone. What `take()` leaves out is said between the two as `(<n> lines omitted)`, where 0.7.0 ended the
  text with `(<n> further lines omitted)`.
  Fix: where a program compares or reads the text of `take()`, expect the new line and the lines that follow it. `<n>`
  counts the whole lines left out, and `(part of a line omitted)` stands where there is none.

#### Threads

- A program whose green threads need more than 10,000 threads at once, as one with that many blocking calls under way does,
  ends with `fatal error: thread exhaustion` (exit 2), as a Go program does. 0.7.0 set no limit of its own.
  Fix: bound how many blocking calls are under way at once.
- A green thread that finishes with a pin (`Scheduler.pinToMachine()`) ends its OS thread, as a Go program's does, so that no other
  green thread runs on a thread whose priority, user or signal mask it changed. In 0.7.0 the thread went on to run others. What the
  system ties to the thread ends with it: on Linux a process that it traces, on Windows one that it debugs.
  Fix: call `Scheduler.unpinFromMachine()` for each pin before the green thread finishes, where its thread is to live on.

- `Scheduler.processorCount()` keeps the count that the program started with. 0.7.0 worked it out again at each call, so it followed
  a `MAXON_MAX_PROCS` that the program set for itself, an affinity mask or a CPU quota that changed, while the scheduler did not.
  Fix: set `MAXON_MAX_PROCS` before the program starts.
- Sleeps that fall due together resume in deadline order, the earliest first, within one pass whose sleepers fit in the
  room of their processor's run queue: 256 slots less what the queue already holds. Beyond that the order is the run
  queue's, as in Go. Timer messages (`Timer.notifyAfter`, `Ticker`) that fall due together reach their service in
  deadline order. 0.7.0 resumed the earliest and then the rest latest first, and delivered such messages latest first.
  Fix: nothing, for a program that orders its work by its own awaits and messages; one that relied on the old order orders
  that work itself.

#### Logging

- The `write` of a `LogWriter` runs in a service's code. A record that a task logs (`main`, a test body, their coroutines
  and the parts of their parallel loops) is written by a service of the library's, one for each such sink, while the task
  waits; 0.7.0 ran it on the thread that logged, where a writer that sent to a service which logged through the same root
  could deadlock. So in `write` of a task's record an owner's `stop()` and a one-shot no longer wait for the end,
  `underLoad()` is whether the library's service is behind, a `Scheduler.pinToMachine()` lasts for that record's message at
  most, and a send does not wait: what one `write` sends is all queued, and a receiver that is behind holds up the records
  that come after, once the library's service has written those it already held. A writer that sends to several receivers is
  held up by each that is behind, so records go on once none of them holds it. A cancel does not end a log call's wait, and a send in `write` is not refused because the coroutine that logged
  was cancelled: a program that awaits a cancelled coroutine before it lets the writer's receiver go on, where 0.7.0 ended,
  can now wait for good. `wasm32-wasi` has no services, and nothing changes there.
  Fix: nothing for most writers. Release a pin in the `write` that takes it. Where the code after a `stop()` or a one-shot
  in `write` needs the end to have come, do that work in `finish`; where `write` must run where the record is logged, log
  from a service that does what it needs. Where a program awaits a cancelled coroutine that logs to a writer whose receiver
  is held up, let the receiver go on first, or log before the receiver is held up.

#### Project files and tasks

- A target of a project file that runs `maxon` on its own project is refused where that command would run the target again,
  and so is a task that runs itself through `maxon run` with the same words: `the target `build` started this command, which
  would run `build` again without end`. 0.7.0 ran it, without end unless the program ended the repetition itself, as by a
  variable or a file that it looked for.
  Fix: run the command from a task, or from another target that it does not run. A task that is to run itself takes other
  words the second time.
- `maxon build` of a folder that holds no `.maxproj` file, and `maxon execute` of a folder, compile it with the settings of
  the target of the project file in or above it that builds exactly that folder, as `maxon check` does: its `defines` (a
  `--define=` wins), `version` and `debug_info`. To learn them every target of that project file is run, and one that fails
  or a project file that does not compile refuses the command. 0.7.0 ran no target and compiled the folder with no settings.
  Fix: to compile a folder without a project's settings, move it out of the directory of the project file.
- `maxon build <file>` and `maxon execute <file>` compile the file with the settings of the target of the project file
  above it that builds exactly that file, as `maxon check` does: its `defines` (a `--define=` wins), `version`,
  `debug_info` and C libraries, whose declarations are written and compared. To learn them every target of that project
  file is run, and one that fails or a project file that does not compile refuses the command. 0.7.0 ran no target and
  compiled the file with no settings.
  Fix: to compile a file without a project's settings, move it out of the directory of the project file.
- `maxon execute` of such a folder, and of a file below a project file, writes what the targets print, as `maxon run`
  does, before the program's own output and on the same standard output, and hands them the command's standard input: a
  script that reads the output of a piped `execute` reads both.
  Fix: have the targets print with `printError`, or move the file or folder out of the directory of the project file.
- A target of a project file that runs a generator of its own project by `maxon execute` or `maxon build` on a folder or
  file inside the project is refused: the command would run the target again to learn how that folder or file is built.
  0.7.0 ran the generator.
  Fix: move the step to a task of a `.maxtasks` file that no target starts, or move the folder or file out of the directory
  of the project file.
- A command that is given a directory, a build of a project and the language server skip a source file, a test file and a
  project file whose name starts with `.`, as they skip such a directory. 0.7.0 read them. A file named on the command line
  is read whatever its name.
  Fix: rename the file.

#### Sampling another process

- The library's `Sampler` is gone, on every system: `SampledProcess`, `SampleTimer` and every type beside them. 0.7.0 looked at a
  running program from outside it.
  Fix: start the program with `MAXON_CPU_PROFILE`, or call `CpuProfile.start` in it, and read the file with
  `maxon profile report`.
- On Windows `notAttachable()` panics: a `DebugPort` drives only a program that this process starts, so Windows refuses no trace.
  Fix: call it on macOS and Linux alone, inside an `#if`.

#### Memory

- `HeapStats.scavenge()` gives every group of free pages back to the system on the first call, however lately it was freed,
  as Go's `debug.FreeOSMemory` does, and answers the bytes that call gave back. 0.7.0 gave back only what an earlier release
  had already found free, so memory freed just before a call waited for a second one.
  Fix: drop the second call. A program that adds the two answers, or takes the first to be 0, reads the first call's alone.

### Added

#### C libraries

- **Call C libraries from Maxon**, dynamic or static (`.lib`, `.a`), on x64 Windows, x64 and arm64 Linux and arm64 macOS,
  with no C compiler or system linker. You declare a `foreign type` with its `foreign function`s. The C code runs in a worker
  process of its own, so a crash or an exit in C becomes a typed Maxon error.
- The declarations cover C scalars, structs by value, arrays and strings, a C function called by another name (`has symbol`),
  what may be null (`ForeignMaybeNull`), an address that C sets (`taking`), a lifecycle for each instance (`uses`), memory in
  the worker (`ForeignBlock`) and pointer constants (`ForeignPointer.constant`).
- **Callbacks**: C can call your Maxon functions, for one call or kept, from its own threads too (answered during a call or
  by `serve`). A call can have a deadline (`setDeadline`), and another green thread can end the worker (`ender()`).
- **`maxon safeffi generate`** writes the declarations from a C header, with starter tests under `--tests`, and
  **`maxon safeffi check`** compares declarations with the header and the library. `build`, `run` and `test` keep the
  declarations that a project file lists up to date; `check`, `lint` and the language server report drift and write
  nothing. A `hints:` entry has the build write a method that returns what a C function writes through its parameters.

#### Archives, streams and files

- **Archives**: `Archive` lists, creates and extracts tar, tar.gz and zip files. `TarReader`, `TarWriter`, `ZipReader` and
  `ZipWriter` work over any source or sink. Extraction reads and judges the whole archive before it changes anything, writes
  nothing through a link or outside the target directory, and takes size limits.
- **Streams and compression**: `ByteSink`, `ByteStore`, `BytesSource`, `BytesSink`, `FileSink`, `Crc32`, `DeflateReader`,
  `DeflateWriter`, `Gzip`, `GzipReader` and `GzipWriter`.
- **Links**: `Link` makes, reads and deletes symbolic links, and junctions on Windows.
  `File.createHardLink` makes a hard link, and `File.isSameFile` tells whether two paths lead to one file.
- `File.replace` creates or replaces a file in one rename, with `FileGuarantee.durable` to ask for persistence.
- `Directory.entries` gives each entry with its kind, and `OpenDirectory` holds a directory open to open its files by name.

#### Network, numbers and text

- `HttpClient` follows redirects and uses HTTP and HTTPS proxies (`HttpProxy`, from the environment or named).
  `HttpResponse.answerer()` says who made a response. `HttpResponder.openStream` streams a response and reports a client
  that has gone.
- `SeededRandom` gives numbers that a seed decides, the same on every target, with `split()` for parallel loops. `Random`
  and `SeededRandom` implement `RandomSource`, which your own type may too.
- `String.padStart` and `String.padEnd` pad a text to a number of characters.
- Byte search (`ByteSearch`, `ByteNeedles`, `LineHits`), `ByteCopy`, `Bits`, `PercentEncoding`, `Strconv.appendInt` and
  `appendUint`, public UTF-8 helpers, `ByteArray.appendString`, `File.openPlain`, `Console.kind` and `Console.write`.

#### Language and concurrency

- **`async` starts any call**: a method, a closure or other function value, a call through an interface, a built-in, and
  a function that returns a float or takes a `lazy` parameter. `await` and `.cancel()` work over a conditional or a `match`
  of `async` calls.
- **Services say how they stop**: `has stopPolicy Drain`, `Discard` or a policy of your own says what becomes of queued
  messages. An owner's `stop()` ends the service, `requestStop()` asks for the end and waits for nothing, and a message
  that holds a value which cannot be dropped has an `unrun` body.
- A `match` arm can change a payload in place: `port(mutates p)`.
- `requestCancel()` on a promise asks a program's coroutine to stop, and its outcome is still awaited.
- `ProcessHandle.killTree()` and `StreamingSubprocess.endTree()` report what was left (`TreeLeft`). Also new:
  `Process.idForName`, `Process.idFromName`, and `acceptUnsupported` to take a certificate with SHA-1 or an unknown
  algorithm.

#### Tools

- **A CPU profiler inside every program**: set `MAXON_CPU_PROFILE=<rate>:<path>`, or call `CpuProfile.start(path)` and
  `CpuProfile.stop()`, on Windows, Linux and macOS. `maxon profile report` reads the file.
- **Crash reports name your code**: a panic or a fault lists its calls with files and lines where the `.mxdbg` file is
  beside the program.
- **Canra specs**: `maxon spec search`, `add`, `outdated` and `update`, run by `maxon spec-test` and by tests
  (`maxon test --vector=<id>` runs one vector). `maxon mcp` has `spec_*` tools. `maxon init` writes an `AGENTS.md`.
- **Several programs in one source root**: `--program=<name>` builds, runs, checks or tests a program in a directory of
  its own beside the shared modules.
- **Coverage of many processes**: a coverage build writes one file for each process where `MAXON_COVERAGE_DIR` is set, and
  `maxon coverage` adds them up.
- The language server answers callers and callees, implementations and workspace symbols, and knows the members that the
  compiler gives a type.

### Changed

- **Green threads start small and grow**: 2 KiB (8 KiB on Windows) that grows up to 256 MiB, where 0.7.0 reserved 256 MiB
  of address space for each. Hundreds of thousands of coroutines can wait at once on Linux, where 0.7.0 ended near 32,000.
  A build takes about 5% longer.
- **Faster**: `String` keys of `Map` and `Set`, sorting arrays of records, reading floats, CRC-32 and gzip, string search
  and HTTP headers, workloads with many tasks and services, and program start on Linux. Closures that do not escape and
  function values that capture nothing allocate nothing, as an empty `Array` does.
- **Faster builds and editing**: small uncached `check`, `build` and `lint` runs, incremental builds (which use idle
  cores), and the language server after an edit in a large project. Executables are smaller.
- A `TcpListener` queues as many connections as the system allows, where 0.7.0 queued 128.
- `HttpServer` joins a folded header line with one space before it reads the value.
- An `extension` in the module of its type or interface is visible wherever that type or interface is.
- `if`/`else` expressions can choose between two owned promises, as `match` does.
- `maxon lint` asks for `bytes.appendString(text)` in place of `bytes.append(text.toByteArray())` (`E3923`), and `--fix`
  writes it.
- An editor session survives a crash or an upgrade of the compiler behind `maxon lsp`.
- `maxon mcp` speaks MCP `2026-07-28`, with debug session handles, progress over HTTP and cancellation when a client goes.
- The debugger and `maxon monitor` wait on the system instead of polling, a value that is gone reads `optimized out`, and
  Debug Test judges a test as `maxon test` does.

### Fixed

#### Wrong results, memory corruption and crashes

- On x64, a call with arguments on the stack on a path into a `panic` could give a wrong number or an empty `String` in
  place of its result, with no error.
- A constant whose value comes from a default that calls a static function of a generic type could hold a wrong value,
  mostly with no message, where that type keeps a record or tuple of plain values in a field of a type parameter, or writes
  an optional or an array of records over its parameter. The same value made at run time was right.
- On Linux and macOS, `Directory.removeTree` deleted the files of a volume mounted inside the tree. It now stays on the
  directory's own device.
- Reads past the end of an array with no check, or a crash where a panic was due: an element read at a fixed index in
  nested loops; an index or a table key proven from a value that its own expression then changed; a map literal whose later
  key empties the collection that an earlier value reads.
- Reads of freed memory: a borrow of a `lazy` parameter's value kept past its statement; a function value from the fallback
  of a `try`; a view replaced before the `await` of the coroutine that reads it; some `async` calls with an interface
  value, a literal or a frozen value; a function value that reads an array during a `for` over `drain()`. Some of these
  programs are now refused (see "Breaking changes").
- `exchange` could read a value already moved, or swap past the end with no check.
- A `let` bound to a tuple constant that has to be built could crash the program.
- `Array.sortUnstable` and `sortUnstableBy` left arrays of more than 32 elements out of order where values repeat.
- An integer written where a generic case holds a float was read as another number.
- A `var` of an enum or union given another case read the raw value of its first case.
- A `break` in a `try` handler inside a `match` could skip the statements after the `match`, so that a function returned
  zero.
- A shift by 2^63 or more used the low bits of the count. An `if` whose body only did constant arithmetic could lose a
  failing check. `trunc` of NaN, infinity or a huge value gave a result that depended on the processor.
- A service that stopped itself as its owner ended it could corrupt memory or hang.
- A `Map` or `Set` with many keys of one hash took memory until the program ran out.

#### Hangs, leaks and failures at run time

- On Linux, a program could die silently when several signals came at once.
- A program that failed on two threads at once, or on a single processor, could hang instead of ending.
- On x64 a ready task could wait although a processor was idle.
- On Linux and macOS, a program that read its terminal and was started by another stopped for good, and an interrupted
  system call could cut a sleep, a poll or a file operation short.
- On macOS and Windows, a host name lookup held up the coroutines beside it and ignored deadlines and cancel.
- `TcpClient.connect` to a local port with no listener could connect to itself.
- On Linux, a child killed after its first thread had left could be reported as exit code 0 (kernels before 5.17), and a
  detached start panicked on a system with no `pidfd_open`.
- Defaults that a refused or failed call never used, and some borrowed results in loops, leaked memory.
- A program could not open more than about a million log sinks in its life.
- Large writes of `print` and `printError` from several threads could mix.
- A `FileLock` wait that could never end is now reported.
- A custom `LogWriter` could deadlock with a service that logs through the same sink.

#### Network, text and the library

- `HttpClient` reads an early answer such as 401 or 413, and no text from outside reaches a request head unchecked.
- `HttpClientLimits.timeoutMs` and a `TlsStream` read deadline end an exchange with a server that never stops sending.
- `TlsStream` handles a failed KeyUpdate reply and a failed send correctly, and sends `close_notify` once.
- `HttpServer` accepts `Expect` as a list, and `respondFile` sends exactly the length it announced.
- `URL.parse` refuses control bytes and bad IPv6 literals, and `URL.resolve` gives a URL that parses back to itself.
- `Json.getInt` keeps every digit of large integers, and `Json.parse` no longer overflows the stack on deep input.
- Long numbers are read in linear time, `float.fromString` reads extreme forms correctly, and some powers of two no longer
  print an extra digit.
- On Windows, `Process.removeEnvironmentVariable` removes every copy of a name, and system libraries are loaded from
  System32 alone, never from a file of that name beside the program.
- AES-GCM key material that a signal had saved is now wiped.

#### Compiler, build and editor

- Compiler panics, internal errors and builds that never ended on valid or nearly valid code: some loops over a `bool` or
  with a checked bound, a `lazy` parameter read in a `try` fallback, a union and a service of one name, interface defaults,
  extensions that meet a library's bound, and long chains of defaults.
- Valid programs were refused: a `try` over several awaited sends, `if let _ = try`, literals in generic calls whose order
  mattered, a checked key passed straight as an argument, code in a branch that can never run, a `var` given again what a
  call lends, and `E5001` on some loops.
- The build cache could accept a program that `check` refuses, hide errors, or give a false `E3104`.
- `maxon fix` and `lint --fix` deleted some statements that have an effect, and code after an `#if` that returns, which runs
  on the other targets.
- `maxon build`, `check`, `test`, `lint`, `fmt` and `lsp` hung on a named pipe or socket with a source file's name, and a
  command that rewrites a source could leave it truncated when the write failed.
- On a file system that ignores case, the language server could panic on one file opened under two spellings.
- On arm64, a program with more than 128 MB of code did not link.
- macOS executables record the real SDK version, so system libraries no longer behave as for an old system.

#### Debugger, profiler and installers

- `maxon profile run` charged time to sleeping and waiting threads. The program now takes the samples itself.
- A breakpoint stops once for each run of its statement, and not before the parameters are ready.
- The debugger handles stacks deeper than 100 calls, shows closure captures correctly, and no longer hangs or crashes on
  threads that end or are killed. Damaged `.mxdbg`, heap and profile files are refused with an error.
- `maxon coverage` placed branches of cached modules at line 1.
- A lost exit code is no longer reported as a failed launch.
- The install scripts time out a stalled download and try again.

### Removed

Each of the first three breaks source code; "Breaking changes" has the fix.

- `Option`. A lookup that can miss now throws.
- The parameter convention `sets`. Return the value.
- The library's `Sampler`, which looked at a running program from outside. Use the in-program CPU profiler.
- `maxon fuzz`, a tool for work on the compiler. It is a command of `maxon-dev`, which is built from the repository.
- `maxon rewrite --attributes`.

## Install

To install Maxon or upgrade an existing install, see [Installation](/docs/getting-started/installation/), which also
shows how to install a specific release.
