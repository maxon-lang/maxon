# Release notes

What changed in each release of the Maxon compiler and standard library, newest first.

Maxon breaks compatibility whenever a change makes the language better ([why](https://maxon.dev/docs/getting-started/introduction/)).
The first build of a project with a new release lists the breaking changes since the release that last
built it, and the MCP `breaking_changes` tool answers the same.

A change after which Maxon source that the release before compiled fails to compile or runs differently is
listed under `### Breaking changes`, one `- ` bullet each: the change, then an indented `Fix:` line saying
how to put the project right.
`## Unreleased`, when present, holds the breaking changes of the release being prepared and takes the
release's version as its heading when the release is cut.

## Unreleased

### Breaking changes

#### Concurrency

- An interface that extends `Awaitable` gets `E3921`. In 0.8.0 a type implementing that interface could pass for a
  promise in a generic wait.
  Fix: remove `extends Awaitable` from the interface and keep its other requirements. Where a generic function needs
  both, write `where T implements Ready and Awaitable` for an interface named `Ready`.

- Timers due at the same moment fire in the order they were armed, a reset or a rearm of a `Timer` and a cancel that ends
  a sleep counting as arms. 0.8.0 could fire the last before the second.
  Fix: nothing, for a program that orders its work by its own awaits and messages; one that relied on the old order orders
  that work itself.

- With `MAXON_PREEMPT=off`, the monitor still takes the processor of a green thread that stays in a blocking call, and hands
  it to the green threads queued behind it, as Go does under `GODEBUG=asyncpreemptoff=1`; only its asks to stop a green
  thread are off. In 0.8.0 the variable turned that off too, so a green thread in a blocking call kept its processor until
  the call returned, and a program on one processor stood still while one call blocked.
  Fix: a program that needs work to wait for a blocking call says so with an `await` or a message, not by holding the
  processor through the call.

- A `match` on a message of a service, a value of `Service.Message`, does not bind `mutates` a payload that a `requires`
  clause of the message names, or one that a key parameter ties to a table: it is `E3978`. 0.8.0 accepted the change, and
  the message, whose body trusts what was proved where the message was made, then read past the end of an array or a table.
  Fix: bind the payload without `mutates`, and make a new case from its parts: `match consumes` the message, test the
  condition, and write `Service.Message.kind(...)` again.

- A type that nests without end by promises, such as a union with a case of `Promise with (Self over a larger argument)`, has no
  drop also where a part before the one that nests has a destructor or a type parameter without a bound: an `async` call that
  takes a value of it is `E3184`, a call that is lent one made in its argument `E3919`, and a field of it in the
  declaration of a generic foreign type `E3935`. 0.8.0 accepted each of these.
  Fix: have the type hold itself over its own type parameters, or take each value of it apart; for a call that is
  lent one, bind it to a variable first and take that apart after the call.

#### Collections

- An `Array` or `ByteArray` that grows takes all the room of the memory block it is given, so `capacity()` answers
  other numbers than in 0.8.0 as it grows: an array of integers pushed to 833 elements has room for 896 where it had 1232,
  one pushed to 513 has 896 where it had 832, and a byte array's first growth has room for 16 bytes where it had 4.
  `create(n)`, `create(n, zeroed: false)` and `reserve(n)` give exactly the room asked for.
  Fix: take `capacity()` for how many elements fit before the array grows, and state a count with `create` or `reserve`
  where the program depends on it.

#### Arithmetic and types

- `CivilYear` runs from −300,000,000,000 to 300,000,000,000 and `UnixDays` from −109,572,750,719,528 to
  109,572,749,280,837. In 0.8.0 both took the full signed 64-bit range and conversions between dates and days could overflow.
  Fix: use `CivilYear` and `UnixDays` for calendar inputs. For a wider count, check the conversion with
  `try year as CivilYear` or `try days as UnixDays` and handle an out-of-range value with `otherwise`.

- `v.clone()` of a value over a type parameter, such as an `Array with T`, is refused (`E3918`) in each function without
  `where T implements Copyable`, also where an earlier function of the module has that bound. 0.8.0 took the bound of the first
  function that asked for that of the others, so it accepted the clone, which copied values that are not `Copyable`.
  Fix: add `where T implements Copyable` to the function, or move the value instead of copying it.

- A `bits(n)` variable that a loop may step past an end of its width, where it wraps, has no bound from the loop: an index
  or a divisor that leaned on that bound is `E3057`. 0.8.0 took the steps in a `for` loop, and those of the counter of a
  `while` loop, for an integer's, which cannot wrap, and compiled the operation with no check. With `at = at - 1` in three
  turns from 0, `at` was taken to stay 0, and `xs.get(at as Count)` read outside the array; with `at = at + 1` from the
  last pattern, it was taken to stay there, and `700 / at` divided by 0. A variable that the loop keeps inside its width has
  its bound as before.
  Fix: state the bound with a condition where the variable is used, `if at != 0` for a divisor, and for an index
  `let i = at as Count` and `if i < xs.count()`; or handle the failure, `try xs.get(at as Count) otherwise 0`.
- What a closure captures, and a bare name of a field, have the typealias they are declared with, so one that goes where
  another typealias of the same instance is wanted is `E3005`, as is a value of another stored through a mutating closure
  into the variable it captured; and a captured `let` of a function holds its arguments to the function's parameters. 0.8.0
  accepted each of these.
  Fix: write the parameter, the field or the variable of the value's typealias, or re-brand the value with `as`
  (`wants(ids as Nums)`).
- `sizeof` reports the selected integer and bit-pattern widths and the aligned declared layout of records and tuples. An
  integer or `bits` alias takes 1, 2, 4 or 8 bytes by its range or width, an enum 1 or 2 by its count of cases, a union
  what the value it is held as takes, and `ExitCode` 4 on every target. A union whose cases each carry no payload or one
  number (an integer, `bits`, a `bool`, an enum or a float), one of them with a number, takes the number's bytes where
  one case carries and the number's bytes have a pattern that no value of it has for each case without a payload:
  `value(n int(0 to 1000))`, and `value(n int(0 to 1000)) / missing / unknown`, are 2, one over `int(i32.min to 0)` is
  4, and a union over a `bool`, an enum, `int(-5 to 5)` or `int(0 to i64.max)` is as wide as its number. Otherwise,
  where no number is wider than 4 bytes, it takes the number of its case and then the number, twice the bytes of the
  widest of the two: one over `int(i32.min to i32.max)`, `ExitCode` or a `float32` beside one case with no payload is 8,
  two cases that each carry a byte are 2, and a `u16` beside an `i8` is 4. Otherwise it takes 16, the number and the
  index of its case, as one over a `float`, a `bits(64)` or an `int(0 to u64.max)` beside a case with no payload does,
  or `value(n int(0 to 1000)) / sum(n int(0 to u64.max))`. None of these is in a box where it is held, so making one
  allocates nothing; 0.8.0 put each in a box for every value with a number, but a union of one case that carries a
  number and at most one that carries nothing. A record of a union of 16 bytes and a `bool` is 24, where it was 16. A
  thrown one of 16 bytes is in a box while it is thrown, as is one whose number and empty cases together use every
  64-bit pattern. A record or a tuple takes its parts at their natural alignment, in the order of
  their declaration, padding counted. 0.8.0 gave 8 for every integer alias, enum and union, and 8 for each field of a
  record and each element of a tuple. Values take those bytes in memory too: an array of 50,000 numbers of 16 bits takes
  100,024 bytes where it took 400,024, one of 50,000 records of a byte, a 32-bit number, a `bool` and a 16-bit number
  600,024 where it took 1,600,024, and a map of 50,000 pairs of 16-bit numbers 333,400 where it took 1,119,832. The
  compiler builds its own source in 2.58 GB at most, where it took 3.36. Programs that rely on eight bytes to a field
  can compute different constants and sizes: a record of two `int(0 to u32.max)` fields is 8, where it was 16. One that
  takes such a constant for a bound of a range, for the raw value of an enum's case or for what it divides by can stop
  compiling, as where two raw values are now one.
  Fix: use the sizes that the protocol states for encoded data. For a count of eight-byte fields, use the count of fields
  times 8. Use `sizeof` where the language's layout is the measure wanted. A record that crosses to C has C's layout there,
  as before, and what a program reads and writes with the library's calls has the same bytes: neither needs a change.
  A program that counts on a `sizeof` of 8 for a union of 16 bytes, or on the size of a record or an array that holds
  one, takes the size from `sizeof`.
- An 8-byte integer beside empty cases takes 8 bytes if its range leaves a pattern for each empty case, and 16
  otherwise. With one empty case, `int(-3000000000 to 3000000000)` takes 8 bytes. Both `int(i64.min to i64.max)`
  and `int(0 to u64.max)` take 16 with that case. In 0.8.0 `sizeof` gave 8 for all three unions.
  Fix: use `sizeof` on the union or the record that contains it to compute sizes. Use explicit widths for stored data.
- An entry of a map literal passed where an interface is wanted has the typealias that the interface is given there, also where
  the interface takes the arguments of the map in another order, as `Valued with (Value, Key)`: another typealias is `E3005`.
  0.8.0 accepted it.
  Fix: make the entry of the typealias that the place wants, or re-brand it with `as`.
- A call that infers a type parameter binds it with the brand of its arguments, so its result carries the brand wherever
  the declaration writes the parameter: what `keep(ys)` returns, an element or an item of what a generic returns, the
  promise of an `async` call of it, the error it throws, and `Box.create(ys)` or `Cell.held(ys)` of a generic type named
  bare. `spawn Keeper.create(ys)` of a generic service named bare gives a `Keeper.owner with Ys`, so its replies are
  `Ys`, and `FixedArray.create(value: ys)`, or with a count, where a place states its length is a
  `FixedArray with 2 Ys`. A parameter that only a bound names (`I` of `where S implements Source with I`) takes the brand of the
  argument's conformance, and a type given where `T` is bound to an interface, alone, beside a value of the interface,
  or as an item of a tuple literal, brings the brand that its head writes of it. Such a result where an `Xs` is wanted
  is `E3005` (`E3059` for an error). Two arguments that bring one parameter two brands are `E3005` at the later written
  one, also as entries of a literal at an `Array with T`, `exchange(ysVar, value: xs)` among them. A case of a generic
  union, a message of a generic service among them, holds the union's bounds at those brands too: of a union
  `where S implements Source with I`, `Hold.one(y, last: xs)`, `y` being a source of a `Ys`, is `E3005`. 0.8.0 accepted
  all of these, and that `exchange` put a value of one typealias into a place of the other.
  Fix: re-brand the value with `as` (`keep(ys) as Xs`, `first(xs, y: ys as Xs)`), which `maxon fix` writes for most of
  these.
- A read through a `frozen with` value, and a frozen value lent where what it holds is wanted, take the brand of what it
  holds: `takesXs(f.item)` of a frozen `Box with Ys`, and `takesXs(f)` of a frozen `Ys`, are `E3005`. So is a member that
  is `Self` under the owner's name, read through a typealias and given where another's is wanted: the handle that a
  generic service's message gives as `Pool.handle`, a case that `fromName` makes and a `static let` of `Self` that each
  instance has. The `Reply` that `reply.later()` gives is a `Reply with` the brand that the message writes for its result,
  so it answers no value of another. A fixed array that `create` makes with a constant count through a typealias that
  states none keeps that typealias's brand: `takesXsRun(YsRun.create(2))` is `E3005`.
  Fix: make the value of the typealias that the place wants, or re-brand it with `as` (`thaw` a frozen value first).
- A handle, a view and a fixed array are held to the brands of their parts wherever they go, not only where a typealias of
  one instance meets another: a handle or an owner to its service's arguments, a view to its array's element, a fixed array
  to its element whatever count it states. A handle spawned through `Keeper with Ys` where a `Keeper.handle with Xs` or a
  typealias of one is wanted, a `FixedArray with 2 Ys` where a `FixedArray with Xs` is, and a slice of a `YsRows` where an
  `ArrayView with Xs` is are `E3005`. A merge keeps what either side holds, so `counted if c else run` of two elements'
  brands is refused too.
  Fix: make the value with the element's typealias that the place wants, or re-brand it with `as`.
- A typealias that a generic type declares over its type parameter, named through an instance, has the brands that the
  instance writes. With `type Bag uses T` declaring `typealias Items = Array with T`, and `typealias YsBag = Bag with Ys`,
  an element of `YsBag.Items` is a `Ys`: taking one as an `Xs`, or putting an `Xs` into one, is `E3005` wherever the name is
  written, as a parameter, a result, a field, a cast, a bound, a head or a typealias of its own, and at the head of
  `YsBag.Items.create(0)` and `YsBag.Items from [..]`. So is it of a typealias that an interface's extension gives each
  type that implements it. 0.8.0 gave these no brand and accepted both.
  Fix: take the value as the typealias that the instance writes, or re-brand it with `as` (`ys as Xs`).
- An instance written with a part of no typealias, `Hold with (YSrc, Array with Count)` under `where S implements Source with
  I`, has for that part the typealias that the bound gives it, `Ys` where `YSrc` implements `Source with Ys`, in a typealias,
  a parameter, a field, a result and wherever else a type is written. So its `I` where an `Xs` is wanted, and an `Xs` where
  its `I` is, are `E3005`, as is an instance that two bounds give two typealiases for one part. It is so too where the
  head, the interface's parent or the bound that gives the typealias is itself written by a typealias, `typealias
  YSource = Source with Ys`, or stands under the `where` of an extension. 0.8.0 accepted each of these.
  Fix: take the value as the typealias that the bound gives, or re-brand it with `as` (`h.last as Xs`).
- The `where` of an interface counts typealiases. With `interface Links uses E, M where M implements Source with E` and a
  `YSrc` that implements `Source with Ys`, a type or an extension that `implements Links with (Xs, YSrc)` is `E3005`, and
  under `where L implements Links with (Xs, M)` a value of `M` gives an `Xs`: where a `Ys` is wanted it is `E3005`, and so
  is a call whose `M` is a `YSrc`. All the bounds of one type parameter count together, in any order, whether its type, an
  extension, a method or the `where` of an interface gives them, and so do the interfaces that an interface extends: where one
  alone writes a typealias for a part, it counts for all that reach that interface. By type too, a bound and an `extends` are now held to the `where` of the interface that they name:
  under `interface Need uses K where K implements Comparable`, `where T implements Need with Rough` is `E3017` where
  `Rough` is not `Comparable`. 0.8.0 accepted each of these.
  Fix: write one typealias in the head, the bounds and the parents, or re-brand the value with `as`; give the type the
  conformance that the `where` asks, or drop the bound, which no type can meet.
- Two `implements` of a type, its extensions' among them, two bounds of a type parameter or two interfaces that an interface
  extends, that reach one interface and name one part of it by two typealiases are `E3995` at the later, also where the
  conditions of two extensions never both hold: with `interface Near uses E extends Source with E` and `interface Far uses E
  extends Source with E`, `extension Box implements Near with Xs where T implements First` and `extension Box implements Far with
  Ys where T implements Second` are refused together. So is an interface whose `where` bounds a parameter by the interface
  itself at its parameters in another order, which reaches it at two bindings. 0.8.0 accepted each of these.
  Fix: name the part by one typealias in both, or by none in one of them, and re-brand with `as` where the other is wanted.
- Where one extension gives a type an interface, its `where` counts typealiases: after `extension Box implements Source with Ys
  where T implements Source with Ys`, a `Box with XSrc`, whose `XSrc` implements `Source with Xs`, is `E3005` where a `Source` is
  asked for. Two functions given to one call that give one type parameter values of two typealiases are `E3005` at the later.
  0.8.0 accepted both.
  Fix: give the type argument, or the function, of the typealias that is asked for, or re-brand what it gives with `as`.
- A merge of two values that each carry a part's brand that the other does not, as a conditional of `(xs, [1])` and
  `([1], ys)` or the errors of one type that a `try` block catches, carries both, in either order and within a merge that
  holds it, also where one is of a typealias that brands only some arguments of an instance, or none: the merge keeps that
  typealias beside the brands of the parts. A part of it where another typealias is wanted is `E3005`, and so are two
  values whose brands differ at one part. 0.8.0 kept the brands of one side, and accepted the other's anywhere: of `p if c
  else Two.make([1], b: ys)` with `p` of `typealias Bare = Two with (Array with Count, Array with Count)`, `b` went where
  a `Zs` is wanted.
  Fix: re-brand the part with `as`.
- A `var` of no brand given to a `mutates` parameter takes the brand that the parameter has at that call, as an
  assignment to it does: `written(slot, v: ys)` into `mutates slot Ys`, or `exchange(slot, value: ys)`, makes `slot` a
  `Ys`, so a use of it where an `Xs` is wanted, and a later store of an `Xs`, is `E3005`. 0.8.0 accepted both.
  Fix: declare the variable of the typealias that it holds (`var slot = Xs from [1]`), or re-brand the value with `as`.
- A `var` of no brand is of the brand that it takes wherever it is used, before the store that brands it too: with
  `slot = ys` below, `takesXs(slot)` is `E3005`, as it is in a closure made above that store, on an earlier line of the
  loop that holds the store, through a copy of `slot`, or through another `var` that holds it. 0.8.0 accepted these,
  and the `Ys` of a loop's first lap, or of another `var`, was read as an `Xs`.
  Fix: declare a second variable for the other value, or re-brand the use with `as`.
- Each name and part of a `var`, an item of a tuple included, takes the brand of the first value stored there that brands
  it, and a later store of another brand there is `E3005`: after `slot.0 = ys`, `takesXs(slot.0)` is `E3005`. Of `var`s,
  or items of the tuples that they hold, that store one another (`b = a`, `a = b`), the earliest store into any of them
  that brings a brand of its own decides it for them. A `var` that holds one part's brand takes the rest from a later store: after
  `var slot = Two.make([1], b: ys)` and `slot = partX`, `PartX` being a `Two with (Xs, Array with Count)`, `slot` is a
  `PartX`, so `slot` where another typealias of that instance is wanted is `E3005`, and so is a later store that
  conflicts. A type assigned to a `var` of an interface brings the brand that its head writes of it, as one given to a
  `mutates` parameter does. 0.8.0 kept the first brand alone, and accepted both.
  Fix: declare a second variable for the other value, or re-brand the value with `as`.
- A call of a function value has the brands that its function type writes, and the array that `toArray` of a view gives is
  of the brand of the array it views. With `typealias Maker = function() returns Ys` and `typealias Taker = function(Ys)
  returns Count`, `takesXs(maker())` and `taker(xs)` are `E3005` where `maker` and `taker` are parameters, fields, elements
  or returned values of those typealiases, and so is `takesXs(ysView.toArray())`. 0.8.0 accepted these.
  Fix: re-brand the value with `as` (`maker() as Xs`, `taker(xs as Ys)`, `ysView.toArray() as Xs`).
- A test that contradicts what is known of how two values compare makes its branch one that can never run: there the test
  holds, and what it contradicts is no longer known. After `if a > b then return 0`, the code of `if a > b` needs no guard for
  `a - b - 1`, and `b - a` in it is `E3057`. Where more than that one comparison contradicts the test, arithmetic there that
  leaned on an earlier test of `a` or `b` is `E3057` too, and so is arithmetic that leaned on the later declared of two
  compared values that were a constant apart.
  What the branch assigns is not joined with what follows it, so a `try` there that can then not fail is `E3944`. 0.8.0 kept
  what the test contradicts beside it: it compiled `(a - b) + (b - a)` in such a branch with no guard, and refused `a - b - 1`.
  Fix: remove the branch, or test in it what its statements need, and remove a `try` that cannot fail, or run `maxon fix`.
- A `requires` clause tells the body of its function what the same test tells the code after a guard. In 0.8.0 a clause
  that compared two values lost the bound that the comparison gave one of them: under `requires a + 2 <= b` it refused
  `b as From2`, and compiled a `try` around it, which is now `E3944`. It also bounded a value through a third that an
  earlier comparison had bounded, as no guard does: under `requires b <= c and c <= 5 and a <= b` it took `a` to be 5 at
  most, and `a as To5` there is now `E3057`.
  Fix: remove a `try` that cannot fail, or run `maxon fix`; state the comparison that bounds first
  (`requires c <= 5 and b <= c and a <= b`), or test the bound in the body.

#### Closures

- A closure is a function of its own to what asks what leaves the function around it. So a function that writes a closure and
  ends in `panic` never returns, one that states `throws` and ends with a `throw` always throws, and a method returning
  `borrowed` lends its place, as each does without the closure. One program that 0.8.0 compiled is refused: a `try` block
  whose only operations that can fail stand after a call of such a function covers nothing (`E3944`).
  Fix: delete the statements after the call, which never run, and the `try` block around them.

#### Files

- `Directory.entries` refuses the whole listing, with `DirectoryListError.accessDenied` or `listFailed`, where it has to
  look at an entry to tell its kind and the system refuses the look. 0.8.0 left that entry out and returned the others; an
  entry that is gone by then is still left out. It looks at an entry only where the directory does not keep its kind: a
  junction or a folder that a volume is mounted in on Windows, and every entry of a file system that tells no kinds on
  Linux and macOS.
  Fix: say in the `try` what a refused listing means to the program. To go on with the entries that can be read, list the
  names with `Directory.list`, which looks at no entry, ask `File.linkMode(entry)` for each one's kind, and leave out the
  one that it refuses.

#### C libraries

- An exception of C's that would pass a function of the program's that C called is now one that nothing catches. On Linux
  and macOS the terminate handler of C++ or Objective-C writes its text and aborts, so the call that it was thrown in
  fails with `crashed(6)`, or with `exited` where the library has set a handler that exits; code that called
  `_Unwind_RaiseException` itself may go on. On Windows the call fails with the exception's code, `crashed(0xE06D7363)`
  for one of C++. In 0.8.0 that call failed with `protocolBroken`, and no text said why. Where the worker ends, the calls
  around it fail with `ended`, as before.
  Fix: handle `crashed` and `exited` where a program took `protocolBroken` for such an exception.
- `CFloat` is `float32(f32.min to f32.max)`: a value of it is a float32 of four bytes, where 0.8.0 held a `float` of
  eight and rounded it where it crossed to C. A `float` range that implements `CFloat` is refused (`E3178`). A `float`
  that is no constant goes where a `CFloat` is declared only through `as`, and a `CFloat` goes where a `float` type is
  declared only through `as`, a `return` included, which 0.8.0 converted (`E3005`). Arithmetic and `sqrt`, `abs`,
  `floor`, `ceil`, `round`, `min` and `max` of `CFloat` values are calculated in single precision and give a
  `FullRangeFloat32`, where 0.8.0 gave a `FullRangeFloat`; `extension float` adds no method to a `CFloat`; and
  `sizeof(CFloat)` is 4, where it was 8. So results can differ: a literal becomes the nearest float32, and C's `0.1f`
  prints `0.1`, where it printed `0.10000000149011612`. A conversion to `CFloat` cannot fail: a `float` past `f32.max`
  becomes infinity, where 0.8.0 failed with `ArithmeticError.overflow`, and a `try` over the conversion alone is
  `E3944`.
  Fix: write `float32(...)` for a range that implements `CFloat`
  (`typealias Gain = float32(0.0 to 4.0) implements CFloat`), and `as` where the two precisions meet: `x as CFloat` for
  a `float` that goes to C, `y as FullRangeFloat` where a `CFloat` goes to a `float`. Delete the `try` over a conversion
  to `CFloat`; a program that refused a NaN or a value past `f32.max` by it tests for one before the `as`. A `float32`
  range moves its ends inward to values that a float32 has: a range that ended at `0.1`, and took C's `0.1f`, ends at
  `0.100000002`, and the `E3005` of a literal names the end to write. Declare a method of `extension float` that a
  `CFloat` needs in an `extension float32` too.

- On x64 Windows, the `printf` and `scanf` families of a static library of C or C++ do what they do in a program that
  Visual C++ builds. A `%s` of a wide one (`wprintf`, `swprintf`, `swscanf`) is a wide string, where 0.8.0 wrote or read
  a narrow one, and a value half way between two rounds to the even one, so `printf("%.0f", 2.5)` writes `2`, where 0.8.0
  wrote `3`.
  Fix: write `%ls` for a wide string and `%hs` for a narrow one, which mean the same everywhere. A library that was
  changed to suit 0.8.0, with `%s` for a narrow string in a wide format, needs `%hs` there.

- `layoutInC` is a member that the compiler gives every record that C lays out, its layout in C. A field, a method, a
  static function, a static `let` or a typealias of that name on such a `type`, in its body or in an extension, is
  `E3006`, where 0.8.0 took it. A type that does not cross to C keeps its member of the name.
  Fix: give the member another name.

- `workerId` is a member that the compiler gives every foreign type, the id of its worker's process. A C function, a field or
  a method of that name on a foreign type is `E3006`, where 0.8.0 took it.
  Fix: give the member another name, a C function with `has symbol "workerId"`.

#### Debuggee

- `ProcessTrace.readMemory` and `writeCode` move up to 2048 bytes at once. 0.8.0 threw `unreadable` or `unwritable`
  for a transfer of more than 512.
  Fix: nothing, unless a program counted on the refusal: such a one checks the count itself.

#### Commands

- `maxon fix` refuses a spec file, and a directory of them: the compiler's development program fixes them, and `maxon`
  names the command that does. 0.8.0 rewrote the blocks of the file.
  Fix: build the compiler from its checkout and run `maxon-dev fix <path>`.

### Added

#### Language, numbers and text

- **`float32`**: `typealias Sample = float32(0.0 to 1.0)` is a float of IEEE 754 binary32, four bytes, calculated in
  single precision, on every target. It converts to and from `float` with `as`, the built-ins `sqrt`, `abs`, `floor`,
  `ceil`, `trunc`, `round`, `min` and `max` keep its precision, and `FullRangeFloat32` is all of it, as `CFloat` is. A
  range that implements `CFloat` goes where a `CFloat` does and crosses to C as `float`.
- `extension float32` adds methods to it. It is `Hashable`, `Equatable`, `Comparable`, `Stringable` and `Cloneable`, and
  `float32.fromString` reads a text with one rounding.
- `Math.float32BitsOf` and `Math.float32FromBits` give the 32 bits of a float32 and the float32 of 32 bits, as
  `Float32Bits` (`int(0 to u32.max)`).

#### C libraries

- `Rec.layoutInC` is C's layout of a record that crosses to C, for the target the program is compiled for: a
  `ForeignLayout` of its `size`, its `alignment` and the `offsets` of its fields.
- `value.workerId()` of a foreign value is the id of the process in which its C code runs, for a debugger of C to attach to.
- `MAXON_FOREIGN_DEBUGGER=Libc` has each worker of the foreign type `Libc` wait for a debugger of C before it loads a library,
  and the program write the id of the process to attach to.
- A green thread that waits for C is listed with the call that it waits in, `waits for a foreign call of Libc.qsort`, in the
  dump of a program that hangs and by the `threads` of `maxon debug`.

## 0.8.0 — 2026-12-31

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

- A `match` of a frozen value that a call lends binds no payload `mutates`: it is `E3197`, as it is on a variable that holds
  the value. With `view() returns borrowed T` in a generic type and an instance over `frozen with Shape`, 0.8.0 compiled
  `match h.view()` with a `circle(mutates c)` binding, and the arm read and wrote other memory than the payload's.
  Fix: change a copy, `var c = thaw(h.view())`, and put `freeze(c)` in its place.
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

## 0.7.0 — 2026-12-23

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
  Fix: break the cycle with an `Array`, or with a union that has a case with no `Node`.

#### Arithmetic and types

- A closure with no `returns` and no expected function type gives a bare number the unnamed full type of its family, in
  tuples, arrays and maps too. After `let f = function() gives 0.5`, passing `f()` as a `Ratio`, or `f` as a
  `function() returns Ratio`, is `E3005`; `1 if c else 2` likewise loses its narrow range.
  Fix: `function() returns Ratio gives 0.5`, or write the closure where its function type is expected.
- A character literal, an enum value used as a number and a `requires` constant are no longer taken for 0 by the range
  analysis. `'a' + 1` is 98 and must fit where it stands (`E3005`), and it names no alias, `Codepoint` included. An enum
  value counts as any of its raw values, so what may fail is `E3057` (or `E3976` for a `requires`). A `String`, `Character`,
  `bool` or float constant in a `requires` line is `E3975`.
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
- Every key that the owner of a table stores is proven one of its keys: a number written there
  (`t.kids.push(0)`), a key stored through a `try`, a loop's variable or a generic type's method, and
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
  `Promise`'s `cancel` (a raw member such as a `SlotKey`'s `word` is `E3185`).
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

- A method that meets a requirement of an interface has exactly that requirement's preconditions, its `requires` lines and
  table-key ties, and a method that meets several needs the same on each (`E3977`). 0.6.0 let a call through an interface
  skip them.
  Fix: give the requirements the same lines, or test in the body, `let key = try self.t.check(k) otherwise ...`.
- A `requires` line is proven by every call: through an interface value or a bound, by `==` and `<`, an interpolation,
  `Type from`, a `for`, and a case of a service's message union (`E3976`). A line on the cursor that `createIterator` makes for
  a `for` is `E3978`.
  Fix: test the condition with `if`, or add a `requires` line to the caller; for such a cursor, walk it with a `while` that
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
  `Array.findFirstWhere`, `binarySearch` and `binarySearchBy`; `int.fromDigits` (each `E3942` where the name is used).
  Every other new library member of an existing type can collide the same way.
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
- `maxon build` prints `Compiled -> <path>` on standard output, where a success was silent, and compiles nothing, printing
  `Up to date -> <path>`, where nothing the output was made from has changed. A `.staging-<hex>/` directory, which holds the
  output's lock, stays beside the output.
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
  of it can exist: a list or a tree needs no container between, and a list of any length is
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
- **`p.requestCancel()`** asks the coroutine of a promise to end early and keeps the promise, whose `await` still gives what the
  function gave, so work whose result cannot be dropped, such as an open `File`, can be stopped early.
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
- **More `String` and `Array` operations.** `String.cutPrefix`, `cutSuffix` and `lines`; `binarySearch`,
  `binarySearchBy` and `findFirstWhere` on `Array` and `ArrayView`, and `ArrayView.containsWhere`; and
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
  nothing or one heap value is one word with no box of its own. 0.6.0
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

## 0.6.0 — 2026-12-05

This release replaces the compiler. The new compiler is written in Maxon and compiles itself, and it is the compiler of
this repository (`maxon-bin/`) from this release on. It keeps Maxon's syntax, error codes and runtime behaviour except where this
list says otherwise, and it builds a program, and itself, quickly. Every difference below is a change made on purpose; the complete
list, with the reason for each, is [docs/DIFFERENCES.md](https://github.com/maxon-lang/maxon/blob/main/docs/DIFFERENCES.md). The
[blog post](/blog/the-new-compiler/) says what changed and why.

Upgrade with `maxon upgrade`, or with the install script (see [Installation](/docs/getting-started/installation/)). A project
that compiled with 0.5.x may need the changes below; run `maxon check` first, and each error code names what to change. A few
commands of the previous compiler are not in this release and return in a later one (see **Not in this release** below).

### Breaking changes

#### Syntax

- Attributes are written without brackets, on a line of their own above what they apply to: `@workers n`, `@policy Keep`. The operand
  follows after one space and runs to the end of the line; `@workers(n)` is refused.
  Fix: write the attribute as the word and its operand, with no brackets and no call.
- A parameter's convention is a verb before its name: `consumes item T`, `mutates self`, `sets result Ast`, and `destructs self` for a
  destructor.
  Fix: write `mutates` where a parameter was `mutable`.
- A loop that changes its elements says so: `for mutates x in xs`. A plain `for x in xs` lends each element read-only, and changing the
  variable, calling a `mutates` method on it or storing into a field of it is `E2013`.
  Fix: write `mutates` after `for`, where the array is a place the function may write.
- `@heap` before a `let` or `var` is a syntax error; where a value lies is the compiler's choice.
  Fix: delete the attribute.
- `a is b` and `a is not b` are not in the grammar. A value has one owner, so whether two names stand for one object says nothing a
  program can use.
  Fix: compare the values with `==`.
- A single-line `if` exists: `if count == 0 then return`. A `'...'` or `"..."` string ends at its line (`E1002`) and a newline in a string
  is written `\n`.
  Fix: replace a literal that spans lines with `\n`.
- A syntax error is the grammar's own, `Expected X but got Y`, where the previous compiler chose among `E2001`, `E2004`, `E2007`,
  `E2008`, `E2010`, `E2015`, `E2042` and `E2043`.
  Fix: read the message; the code is not the one the previous compiler gave.
- The reserved words are exactly the keywords the grammar uses: `parallel`, `service`, `requires`, `noncopyable`, `destructs`, `mutates`,
  `consumes` and `sets` are reserved, and a word that Maxon reserves for a feature this compiler lacks is an ordinary name.
  Fix: rename a declaration that uses one.
- A directive (`#if`, `#else`, `#endif`) stands at the indent of the code around it, and every branch parses, including the ones the
  target leaves out.
  Fix: indent the directive and make each branch valid.
- Source text follows Zig's rules: malformed UTF-8 in a comment, and control characters, are errors.
  Fix: remove them or write them as escapes.

#### Ownership and borrowing

- A value has one owner. Binding a place (`let b = a`), storing it, returning it, and passing it to a `consumes` parameter move it, and
  using the old name afterwards is `E3102`. Names no longer share one record by a reference count.
  Fix: write `a.clone()` where the program needs two values.
- A `let`, a `let` parameter, a `let` field and a match binding are read-only places: a store into a field of one, a `mutates` method
  on it or passing it as a `mutates` argument is `E2013`. A temporary is not changed either.
  Fix: declare it `var`, or bind a temporary to a `var` first.
- A read of an element (`get`, `first`, `last`, a `Map`'s `get`) lends it: the collection still owns the element. A lend ends at its
  last use, and a change to the lender before a later read is `E3186`.
  Fix: take a copy with `.clone()` where the program keeps the element.
- No two names reach one place in a call: a place passed `mutates`, `consumes` or `sets` overlaps no other argument (`E3186`).
  Fix: copy one of the arguments first.
- A call that stores its argument moves it in: `Array.append(other)` consumes `other`, and so do `Map.insert`, `Map.upsert` and
  `Set.insert` with the key or value they keep.
  Fix: pass `x.clone()` where the argument is used afterwards.
- A closure borrows what it reads. It does not capture a promise (`E3141`), and generic code may not store a function value that
  borrows.
  Fix: pass the value as an argument instead of capturing it.
- A type opts out of copying with `is noncopyable` and out of dropping with a destructor (`destructs self`). A generic body copies or
  drops a value of its type parameter only under `where T implements Copyable` or `Droppable`.
  Fix: add the bound.
- Frozen and fresh data are different types: a value of `frozen with T` joined with a fresh one in a match, a ternary or an
  assignment is `E3005`.
  Fix: freeze or copy one side.
- An open file, a socket and a shared segment are linear values: nothing but their `close()` ends them, and a function that leaves one open
  is `E3919`. A close throws, as Go's does, so it is written with `try`.
  Fix: end the value on every path, and write `try file.close()`.
- A service has one owner, which its scope ends, and its handles own nothing. `spawn` gives a `T.owner`, a linear value that is ended
  with `shutdown()` and `wait()`, where the previous compiler counted handles and ended a service when the last was dropped.
  Fix: end the owner before the end of the function that spawned the service.

#### Arithmetic and types

- Arithmetic that can fail needs a proof or a `try`. `+`, `-`, `*`, `/`, `shl` and unary `-` whose result is past the range of its type
  fail with `overflow` at the full word too, where the previous compiler wrapped, and `7 shl 65` is a failure rather than 0.
  Fix: write `try ... otherwise ...`, or state a condition the compiler can use to prove the range.
- A folded constant that does not fit its type is `E3005` at compile time.
  Fix: use a type that holds the value.
- A type parameter that only bare literals fix is the range they span (`pick(2, b: 1)` gives `T` = `int(1 to 2)`), and a `for` over a
  `let` set or list of bare numbers binds the range they span.
  Fix: state the type, or cast to the type the program means.
- A full-range integer and a `Count` have no common word: their sum is `E3005`.
  Fix: cast one operand.
- `min` and `max` of two integers are an integer, not a float.
  Fix: delete the `trunc` and the cast back.
- A range that names no alias is a type, so a `let` of a number whose range only the analysis gives is accepted without a cast.
  Fix: none; a cast the program writes there still compiles.
- `ParseError` has the case `outOfRange`, for a well-formed number the type cannot hold; `invalidFormat` is for text that is not one.
  Fix: a `match` over `ParseError` names both.
- An explicit `try ... otherwise` covers every throwing call of its expression, and a `throws` names an enum or a union, never the
  `Error` interface (`E3113`).
  Fix: name the error type.
- An interface whose requirement names `Self` or is static is a bound only, never the type of a value (`E3905`).
  Fix: use it as a bound, or declare an interface without such a requirement.
- A generic type is written with its arguments, and two overlapping conditional conformances are refused (`E3941`).
  Fix: write `Box with T`, and make the conditions disjoint.

#### Services and concurrency

- A service is declared with `service`, and a `type` that a `spawn` starts is refused. Its factory is called by a
  `spawn` alone (`E3972`), and `wait`, `shutdown` and `stopNow` are not names a service may declare (`E3973`).
  Fix: change `type` to `service` (`maxon rewrite --services <path>` does it), rename the method, and let `maxon rewrite --owners <path>`
  write the ends of the owners a program leaves unended.
- A mailbox has no capacity: write `spawn T.create()`, not `spawn(capacity: n)`. A send never waits for room and fails only with
  `serviceStopped`; `mailboxFull` and `sendTimeout:` are gone. A message kind names what becomes of its work while the service is behind
  with `@policy`.
  Fix: delete the capacity and the timeout, and choose a policy where the default does not fit.
- There is no `acquire`, no cown and no `default Key` registry. A service is the unit of shared state, and a program passes the
  handles of its services explicitly.
  Fix: send a message to the service that holds the state.
- There is no `SharedValue`: a setting that changes lives in one service, and a reader asks for it.
  Fix: make the setting a service.
- `Scheduler.processorCount()` is a `WorkerCount` (at least 1), and the default count is the processors available to the process, as
  Go's GOMAXPROCS is: the affinity mask and a control group's CPU quota.
  Fix: name the type `WorkerCount` where the program wrote `SchedulerProcessorCount`, and set `MAXON_MAX_PROCS` where a run needs a fixed count.
- An async call lends its coroutine what it passes: the caller may read it but not change, move or pass it `mutates` until the promise
  is awaited (`E3943`). A value bound to its green thread reaches no other. A promise leaves an array only by a door that removes it.
  Fix: await the promise first, or pass a copy.
- `async` may start a function that never waits (`E3073` is not reported).
  Fix: none; a program that compiled still does.
- `Process.exit(code)` ends the process at once, as Go's `os.Exit` does: nothing is dropped and no service finishes.
  Fix: end the services the program owns before calling it.
- `parallel i in a upto b` and `parallel x in xs` are statements that run their body once for each index or element across the
  processors. They are new, and `parallel` is a reserved word.
  Fix: rename a variable, field or function named `parallel`.

#### Modules and projects

- Modules are Go's. Another module's names are always qualified by its path (`net.http.parse()`, and `export.X` for the project root's),
  `export` reaches the tree rooted at the declaring module's parent as Go's `internal/` does, and `public` reaches everyone. A cycle of
  modules is `E2012`, and a second binding of a name in a scope is `E3006`.
  Fix: qualify the names, move what two modules share to a third, and give a second value a new name.
- A project file's build names one source root, and a `.maxproj` target with several `sources` is refused.
  Fix: name the one directory that holds them all.
- A define names a constant of the program's own modules only: `--define=NAME=VALUE` of a library constant is `E3149`.
  Fix: declare the constant in the program's own module, use it there, and define that one.
- The standard library's modules sit in group directories, and a program names the public declarations of every library module bare.
  The names that maxon's `stdlib/helpers/` declared public are library-internal here.
  Fix: use the public API; open a request for one that a program needs.
- A top-level directory named `scriptlib` is refused (`E3182`).
  Fix: rename the directory.
- The compiler reports a member a type lacks as `E2015` for the types it provides and `E4006` otherwise, and it checks only the rules the
  generated code depends on: the style rules (`E3012` unused names, `E3062`, `E3077`, `E2048`, `E3010`, `E3081`, `E3087`, `E3097`) are not
  checked, and nor are the lint rules (`E3064`, `E3065`, `E3092`, `E3219`).
  Fix: none; programs that were clean stay clean.

#### Standard library

- `Slot` is `Cell`.
  Fix: rename `Slot`.
- Strings are built by interpolation: there is no `StringBuilder` and no `String.append`. `s = "{s}{x}"` appends in place. A slice of a
  String (`slice`, `trim`, `sliceBytes`) is a view, and keeping one takes a copy.
  Fix: use interpolation, and `.clone()` a slice that outlives its string.
- An array's `slice` is a view (`ArrayView with T`), and `toArray()` is the copy. Library functions that only read bytes take a view.
  Fix: call `toArray()` where the program changes or keeps the slice.
- `List with T` is a ring buffer over an array: `get(i)` is O(1), and `insert` and `remove` in the middle are O(n). `__ManagedList`, and
  the raw memory surface of maxon, are not provided; `Array` has the counterparts, with `swapRemove(at)` added.
  Fix: use `Array` or `List`, and a `SlotMap` for a linked structure.
- `Timestamp` is `Timestamp{seconds, nanos}`, as Go's `time.Time` holds a moment, and not a count of whole seconds. `FileInfo.createdTime`
  is `time(stamp)` or `notReported`, never the inode change time.
  Fix: use `Timestamp.fromUnixSeconds(x)` and `.unixSeconds()`.
- `Log` has no program-wide default: a program makes a `LogRoot`, a `Logger.console()` or a `Logger.file(path)` and passes `Logger`s.
  Fix: pass a logger.
- `TrustStore.systemRoots()` and the system root pool are gone: a chain under the system's trust is verified through the platform, as
  current Go does. `X509VerifyError` gains `platformRefused`, and an `X509.parse` of a certificate with a signature algorithm that cannot
  be verified succeeds, as in Go.
  Fix: use the platform's verification; a `match` over `X509VerifyError` names the new case.
- The HTTP server is a new design: `HttpServer.bind(host, port:)` gives a linear server that `close()` or `serve(handler, config:)` ends,
  and a handler is `handle(consumes exchange HttpExchange) returns HttpAnswered`. The field names and values are unions.
  Fix: port a handler to the exchange; see the Networking page.
- A `Character` is two words and a `String` is two words in place; `cstring` costs a copy in each row that takes one.
  Fix: none; what a program computes is the same.
- `HeapStats` and `Scheduler.counters()` give only what the runtime counts; the slab, census and raw allocation
  figures and `timerScanSteps` have no counterpart.
  Fix: delete the reads of the figures that have no counterpart.
- `TraceCapture` is not brought over from maxon. `Table with (K, T)`, `TableKey`, `KeyRange with K` and `SideTable with (K, V)` are new.
  Fix: delete the uses of `TraceCapture`.

#### Commands and build

- Debug info is written only with `--debug-info`; maxon wrote it by default and turned it off with `--no-debug-info`.
  Fix: add `--debug-info` to a build that is debugged.
- `test` runs the processes of its files at once, and prints each file's report in the order of the files. A file of tests with a line
  `// runs: alone` runs after the others, one process at a time.
  Fix: add a line `// runs: alone` to a file of tests that needs the machine to itself.
- `maxon build` keeps each module's code in the build cache's `modules` directory, found as before (`MAXON_RUN_CACHE_ROOT`).
  Fix: none; `MAXON_RUN_CACHE_ROOT=off` builds without the cache, and `maxon cache clear` empties it.
- `MAXON_HASH_SEED` and `MAXON_HASH_TIER` are read only by a program built with `--hash-env`.
  Fix: build a program whose runs set them with `--hash-env`.
- A diagnostic with a maxon code has maxon's code and position; its text is the new compiler's own.
  Fix: a script that reads a diagnostic matches its code, not its text.
- `--debugstream` writes the log family of the debug stream only: there is no per-allocation or scheduler trace.
  Fix: none; the allocations and the scheduler have no trace.

#### Rules the previous compiler gained since 0.5.0

- While a `match` arm binds the payload of a union that holds an OS handle (a `TcpClient`, `TcpListener`,
  `HttpServer`, `StreamingSubprocess` or `SharedSegment`, or a type holding one), the arm borrows the union and
  the record whose field is matched (`match self.pending 'p' … ready(c) then …`): writing that record
  (`self.count = 1`) or passing it to a function that writes it is E3197 / E3207, and copying or storing the
  matched union or its holder inside the arm, as a store into a field or a call whose parameter keeps it, is
  E3214. A call that only reads it stays legal.
  Fix: write through the binding, or make the write, copy or store before or after the `match`.

- Inside a `match` arm that binds a payload, each variable the `match` reads stays put, whatever the union
  holds: `s` in `match s`, `h` in `match h.u`, the container `xs` in `match try xs.get(i) otherwise …` and an
  argument `v` of a call subject in `match next(v)`. Reassigning it, rebinding it in a tuple assignment or
  passing it to a `mutable` parameter there is E3203 (`'v' roots what 'm' lends or iterates and cannot be
  reassigned or passed by reference inside it`). An arm that binds nothing may still reassign it, and an
  argument or index of a value type (`i` in `xs.get(i)`) stays free.
  Fix: assign the variable after the `match`, from a value the arm gives; for a call subject, bind the result
  first (`let r = next(v)`) and match `r`.

- Inside a `match` that lends its subject, a value made from a variable the `match` holds is held too, and is
  not sent, handed to a `spawn` factory or replied inside the `match`: a call result the held variable can
  reach (`idSlot(u)` in `match u`), the result of a closure that captured it, an element popped out of a
  matched container (`a.pop()` in `match try a.get(0) otherwise …`), a copy (`w = a`), and a record a held
  value is stored into (`box.item = a.pop()`), also through a field alias made before the `match` (after
  `let inner = crate.b`, `inner.item = a.pop()` holds `crate`). That is E3200 (``'idSlot(u)' crosses to the
  service it is sent to only as the whole of its region, and it may still name 'u', which the `match` 'm'
  holds across its arms; hand it over before or after the `match` ``). The `match` holds the container of an
  element read, each argument of a call subject whose type is not a value type, and every record on a field
  path (`self` in `match self.f`, `crate` in `match inner.u`), and sending one of them there is E3214
  (``cannot hand 'a' to the service it is sent to: 'a' is matched by the arm this call is in, which lends it
  to its bindings; move it before or after the `match` ``).
  Fix: hand the value over before or after the `match`. Binding a field-path subject with `let` before the
  `match` holds the same records, so move the send out of the `match`.

- A variable moved before an `if` and refilled in only some of its branches is moved after the `if`, so a
  read of it there is E3102.
  Fix: refill it in every branch, or leave the moved value unread until the next assignment.

- `module` is not a visibility modifier: it is an ordinary identifier, and written before a declaration it is
  a syntax error (`E2001 … Expected function declaration, got 'module'`; in a type body `E2010 … Expected
  'function' but got 'module'`). An unmarked declaration has the visibility `module` gave.
  Fix: delete the word `module` before each declaration.

- An unmarked declaration is visible to every file in its declaring directory alone: a top-level `function`,
  `let`, `type`, `enum`, `union`, `interface` or `typealias`, a method, a static member, a nested typealias and a
  field alike. A file of another directory that names one is
  E3008 (`function 'helper' is not exported`), and E3014 (`field 'Box.v' is not exported`) for a field;
  another type, a free function or an `extension` in the type's directory reads and writes its unmarked
  fields. E3062 counts a use anywhere in its directory. E3167 calls the unmarked tier `unexported`.
  Fix: nothing for most code. Delete a typealias E3062 reports.

- `maxon build` does not report an unused `export`: E3092 (`exported function 'lib.helper' is never
  referenced outside its declaring directory`) is reported by `maxon lint`, `spec-test` and the MCP `check`
  tool, where `build` reported it for an `export` nothing outside its file named. It counts a use
  outside the declaring directory, so an `export` in a program whose files all sit in one
  directory is reported; `public` stays exempt. E3088 (a `module` declaration used outside its subtree), E3093
  (an `export` that could be `module`) and E3094 (a `module` declaration nothing outside its file uses) are
  retired.
  Fix: drop `export`, or write `public` for API surface; a tool or script that read E3092, E3093 or E3094 from
  `maxon build` runs `maxon lint` and matches E3008, E3092 and E3219.

- An OS handle (`TcpClient`, `TcpListener`, `HttpServer`, `StreamingSubprocess`, `SharedSegment`) and every
  type that holds one has one name that owns it. Binding one with `let b = a`, from a `let` source as from a
  `var`, pushing it into a container, storing it in a field or a payload, or handing it to a `spawn` or to a
  parameter the callee keeps moves it, so reading the old name afterwards is E3102. A parameter of such a type
  is moved by the function that keeps it (`shelf.push(c)`, `let first = c`, a field or payload store), so a
  later read of it on a path that follows is E3102, as is the same move inside a loop that goes round again.
  Binding, returning or storing a handle read out of a field or an element (`let t = items.get(0)`), or
  handing it to a parameter the callee keeps, is E3214: the field or element goes on owning it, and a call
  that only reads it (`show(items.get(0))`) stays legal. `StreamingSubprocess.handle` is private.
  Fix: read what you need from a handle before it moves, or through the name it moved to; move a parameter
  once on each path; let one owner hold a handle and lend it to calls; take it out of a container with
  `removeFirst`, `pop` or `remove`.

- `HttpServerError` has the case `deferralUnavailable`, which `HttpExchange.respondLater` throws for an exchange
  `HttpServer.accept` returned, and `HttpHandlerFault` has the case `threwAfterDeferring`, so a `match` over either
  that names every case no longer covers it.
  Fix: add a `deferralUnavailable` arm to each `match` over `HttpServerError` and a `threwAfterDeferring` arm to
  each `match` over `HttpHandlerFault`.

- A service type's state may not reach a handle to its own type: directly (`var me as Echo.handle`), through other
  service types' handles (`Ping` holds a `Pong.handle` and `Pong` holds a `Ping.handle`), or through an interface
  handle whose conformers include it (`Hub implements Listener` holding a `Listener.handle`). It is E4014, with the
  cycle in the message: a service's handle is counted by its holder, so a cycle of handles is never freed and the
  leak gate exits 101. A handle that a message carries is not state and is not a cycle.
  Fix: pass the handle with each message (`start(oracle Oracle.handle, me Asker.handle)`) instead of keeping it in a
  field, or give the two services distinct types.

- A service type's state may not hold an interface value while a generic builds a conformer of that interface at a
  type parameter. `Wrap with T` that returns a `Gen with T` as a `Sink` makes, for `Wrap with Echo.handle`, a
  `Gen with Echo.handle` that no source text spells, so a state field `var sink as Sink` reaches the handle of every
  service, and a cycle through it is E4014. The rule does not trace which instantiation is stored, so it also refuses
  a program whose interface field and parametric conformer never meet.
  Fix: pass the handle as an argument to the call that needs it, keep the interface value out of the service's state,
  or build the conformer at a concrete type instead of a type parameter.

- A message or a `spawn` factory that may wait on another party while it holds its own service is E3221, and E3139,
  the await-cycle check, is removed. Waiting is an `await` of a message reply or of a promise whose coroutine the
  compiler cannot see, `awaitAny`, the spawn of a throwing factory, and a call to a function that does one of
  these, which includes `HttpServer.serve` and `TraceCapture.stopCapture`, whether or not a cycle of services
  awaits each other. The diagnostic names the chain from the message to the wait.
  Fix: send the request with the service's handle and handle the reply in another message (pass the asker's handle
  with the request, or answer through `reply.later()` and `Reply.answer`), or make the wait from `main`, a test
  body or a coroutine, which hold no service.

- `Subprocess` takes its working directory as a `WorkingDirectory`, not a `FilePath`: a child that starts in the
  parent's directory is `WorkingDirectory.inherit` and one that starts elsewhere is `WorkingDirectory.at(path)`, in
  `Subprocess.run`, `Configuration.create`, `Configuration.workingDirectory`, `StreamingSubprocess.spawnWithCwd`,
  `spawnWithEnvironment` and `spawnTraceable`. An empty path no longer means the parent's directory:
  `at(FilePath.empty())` fails with `SubprocessError.spawnFailed`.
  Fix: replace `workingDirectory: dir` with `workingDirectory: WorkingDirectory.at(dir)`, and an empty path
  (`FilePath.empty()`, `FilePath.from("")`) with `WorkingDirectory.inherit`, or omit the argument where it defaults.

- A type that declares two fields of one name is E3006 (`Duplicate field 'count' in type 'Counter'`), reported
  at the second; the type keeps the first.
  Fix: rename or remove the repeated field.

- A block may not reuse the label of a block that encloses it, and the name of the enclosing function, method,
  `type`, `enum`, `union`, `interface` or `extension` counts as that block's label: `if x 'flipped'` inside
  `function flipped`, a `while … 'scan'` inside another `'scan'`, or a block labelled `'Shade'` in a method of
  `union Shade` is E2081. `end '<label>'` closes the innermost block it names, so a repeated label made the
  closer ambiguous. Two blocks that do not enclose one another may still share a label.
  Fix: rename the inner block's label.

- A `match` binding of a union payload is never reassigned: `full(value) then value = 42` is E2013 whatever
  the scrutinee, a `var` included, and a `var` that is only matched is E3077.
  Fix: give a union a new payload by assigning it a new case (`b = Box.full(42)`); write `let` for a `var`
  that is only matched.

- `+`, `-` and `*` over a full-width unsigned alias (`int(0 to u64.max)`, which `Count`, `ElementIndex` and
  `BytePos` are) are range-checked where they are computed: a carry out of bit 63, a borrow
  (`a.count() - b.count()` with `b` larger) or a product past `u64.max` panics with `Range check failed:
  value outside typealias 'T'`, in a `let`, a loop bound or an argument alike. They used to wrap to a valid
  bit pattern that no later check could tell from a real count. A check is omitted where the compiler proves
  the result fits, and a result it can compute that leaves the range (both operands constants) is E3005
  (`The result of 2 - 3 is outside the range of 'Count' …`).
  Fix: guard the computation (`if a.count() >= b.count()`), or write `for i in 0 to n - 1` as `for i in 0 upto n`; arithmetic that
  is meant to wrap modulo 2^64 (hashes, generators, address distances) is written over a `bits(64)` alias.
- Unary `-` over a value of a full-width unsigned alias (`-n` with `n` a `Count`) is E3218: the negation of any
  value above 0 is outside `int(0 to u64.max)`, and it used to wrap to a different positive number.
  Fix: convert to a signed alias first (`-(n as Delta)` for an `int(-1000 to 1000)` `Delta`), or, where the
  wrap is meant, do the arithmetic over a `bits(64)` alias.
- A cast to an alias that the arithmetic result already has, such as `(at - 1) as ElementIndex` over an
  `ElementIndex`, is E3010: the result of arithmetic on a full-width unsigned alias is already that alias.
  Fix: delete the `as`.
- `SubprocessError` has four more cases and one fewer. `treeNotEnded(elapsedMs, stdout, stderr, osError)` is
  thrown for a deadline whose kill could not fully end the child's process tree, which threw `ioFailed`;
  `detachRefused(osError)` for a `runDetached()` the enclosing Windows job refuses breakaway to, which threw
  `spawnFailed`; `busy`, for a spawn of an executable that is open for writing
  (a sharing violation on Windows, `ETXTBSY` on Linux; macOS starts it), which threw `spawnFailed`; and
  `statusLost(stdout, stderr)`, by `Subprocess.run` and `StreamingSubprocess.wait`, for a child that ended while
  another process took its exit status (on macOS, a program killed while a debugger's stub held it; on Linux,
  a child reaped by another process). `endOfStream` is removed, with the readers that
  threw it: a child's output is read through a `StreamReader`, and `StreamingSubprocess.readStdoutLine`,
  `readStdoutLineCapped`, `readStdoutBytes`, `readStderrLine`, `readStderrLineCapped`, `tryReadStdoutLine`,
  `tryReadStderrLine`, `LinePoll` and `endedTheStream()` are removed. `takeStdout()` and `takeStderr()` each
  hand out the stream once, as an `isolated ChildOutputReader`, whose `readLine()` answers a `LineOrEnd`
  (`line(text)`, `ended`) and throws `StreamError`, and whose `readBytes(n)` answers a `ByteArray`. A `match`
  over `SubprocessError` that lists every case is no longer exhaustive (E2026), and an `endOfStream` arm is
  E3034.
  Fix: add arms for `treeNotEnded`, `detachRefused`, `busy` and `statusLost`, or give the `match` a `default throws`,
  and delete `endOfStream` arms; code that told the first two failures apart by the reason text of `ioFailed`
  or `spawnFailed` matches the cases. Take the reader once (`let out = try child.takeStdout()`) and read from
  it: match `try out.readLine()` for `line(text)`, and treat `ended` where `endOfStream` was caught;
  `String.from(try out.readBytes(n))` for the bytes. A loop that polled with `tryReadStdoutLine` reads each
  stream in a service of its own and `awaitAny`s over the replies beside a timer.
- `let` means the name is never reassigned, so a `var` that is never reassigned is E3077 whatever else is done
  with it: a `var` that is only written through by a field store, a `push` or a call whose callee writes the
  parameter, or only moved into another binding, is reported. A `var` bound from a record, from state something
  else writes (`var node = holder.box`) or from a read-only value is reported alike, and so is a `var` bound to
  a literal array or map that is written through.
  Fix: write `let` (the compiler lists each site); write `let items = [..].clone()` where a `var` held a literal
  container that is written through, since a plain `let` of a literal is constant data (E3207).
- A `var` cannot start from a bare number: `var x = 10` is E2004 (`A var cannot start from a bare number:
  write 'var name = expr as Type'`).
  Fix: write the type the variable counts in, `var x = 10 as T` with a ranged alias `T`.
- A field's default gives the field its type: `var count as Count = 1` and `let count as Count = 1` in a type
  body are E2010 (`Expected newline but got '='`).
  Fix: write the type on the default, `var count = 1 as Count` (`let count = 1 as Count` for a `let` field).
- Constant data is `immutable`: a `let` bound to a literal, a `b"…"` byte string, a constant record or array
  literal or another constant `let` (module, `static`, field or local), and every inline `b"…"` literal. Storing
  one into a plain `ByteArray` field, array element or union payload is E3196 (a module `let` array stored as
  `Holder.nums(defaults)` included), returning one from an unmarked result is E3209, and writing through it
  (`upsert` on a `let` bound to a `Map` literal included) or passing it to a parameter the callee writes is
  E3207; each compiled before. The same holds through a `String` field of a `static` or module `let` (`append`
  on it is E3207), a closure that returns such data (writing its result is E3207, and it converts only to a
  function type that declares `returns immutable`, E3210), and a field default that names it
  (`var names = sharedNames`, E3196).
  Fix: declare the holder `immutable ByteArray` (a field, an `Array with immutable ByteArray` element, a union
  payload `named(name immutable ByteArray)`) and the result `returns immutable ByteArray`; to get a mutable
  array build it with `ByteArray.create` and `push`, or `"text".toByteArray()`, or take `.clone()`, as in
  `let counts = [..].clone()` for a literal that is written; build a field default fresh, or declare the field
  `immutable`.
- A `Map` key and a `Set` element are `immutable` slots: `Map.insert`, `Map.upsert` and `Set.insert` take an
  `immutable` key or element, so a record or array key built at run time is E3207 until it is frozen, and so is
  a key of a `Map` literal that something may still write (`[pick(buf): 1 as Count]`, with `pick` returning its
  argument). Numbers, `String` and other value types need nothing. A generic body that keeps its type parameter
  in such a slot (a `Set` of `T`, a `Map` key `T`) takes frozen arguments at every instantiation, so a
  collection of writable records passed to it is E3207.
  Fix: write `freeze` before the fresh key or element (`counts.upsert(freeze ByteArray.create(3), value: 7)`),
  and freeze a copy of one something else holds (`[freeze pick(buf).clone(): 1 as Count]`); `freeze` or
  `.clone()` the argument of a generic body that keeps its elements frozen.
- The `CharacterSet` presets are `public static let` constants, so `CharacterSet.whitespaces()` is refused.
  Fix: drop the parentheses (`CharacterSet.whitespaces`, `CharacterSet.decimalDigits`, `CharacterSet.letters`, …);
  `CharacterSet.from(chars)` is unchanged.
- An `Array` or `ByteArray` is created with a capacity: `Items.create()` with no argument is E3195.
  Fix: write `create(0)` for an empty array, `create(n)` for `n` zero elements in one allocation, or
  `create(n, zeroed: false)` for an empty array with room for `n`; a collection whose length is fixed after the
  fill is a `FixedArray`.
- `InputSource.delayed(data)` is removed, with the fixed one-second stdin feed it stood for.
  Fix: to feed a child after it prints a marker, run it as a `StreamingSubprocess`, take its reader once
  (`let out = try child.takeStdout()`) and match `try out.readLine()` (`line(text)`, `ended`) until the marker
  line, then call `child.writeStdinLine(...)` and `child.closeStdin()`; where the child only needs to block on
  stdin, use `InputSource.hold`.
- A `with` list names at most 64 type arguments; a longer one is E2015.
  Fix: group the arguments into a smaller number of types, such as a record type passed as one argument.
- `Vector` is renamed `FixedArray`, and its iterator typealias `Vector.VectorIter` is
  `FixedArray.FixedArrayIter`; `Vector with 3 Int` is an unknown type (E2010). A constant `FixedArray` index at
  or past the size is E3005 at compile time. A sum, difference or product of values whose ranges are known
  carries the range those ranges give, and a `FixedArray` `get` or `set` whose index, or a `/` or `mod` whose
  divisor, is proven by a constant, a ranged type, a counted loop's bounds or such arithmetic to land inside the
  size or to exclude 0 cannot throw, so a `try` on it is E3055 (`try (100 / i)` in `for i in 1 upto 10`).
  Fix: rename `Vector` to `FixedArray` and `VectorIter` to `FixedArrayIter`; correct a constant index, or pass
  a deliberate out-of-range index through a value computed at run time; drop the `try … otherwise` from an
  access or a division that cannot throw and write it bare.
- An `export` or `public` top-level `let`, or `static let`
  member, whose type is less visible than the binding is E3167 (`exported constant 'api.BIG' names
  unexported enum 'Status' in its type`). The type is the one the initializer gives it, inferred or
  not, and includes the typealias the initializer was spelled through (`50 as Small`,
  `Tallies.create()`).
  Fix: widen the type to the binding's tier (`export enum Status`, `export typealias Small`, or
  `public` for a `public` binding), or narrow the binding (`let BIG` without `export`).
- Every other surface a declaration exposes is held to E3167 too: an instance field marked
  `export` or `public` (at the narrower of its own and its type's tier), a union case's payloads, a
  typealias's target, an `implements` clause and its `with` arguments, a type's or generic function's
  `where` clause, an interface's `extends` clause, and a struct-backed enum's backing record
  (`exported field 'api.Holder.mode' names unexported enum 'Mode' in its type`).
  Fix: widen the named type to the surface's tier (`export enum Mode`), or narrow the surface (drop the
  `export` from `export var mode as Mode`).
- A declaration whose name contains `unionCases`, such as a method `Holder.unionCasesFor` or an extension
  method `int.unionCasesFor`, is held to E3167 like any other.
  Fix: widen the type its signature names to the declaration's tier, or narrow the declaration.
- `URL.host()` answers an IP literal without its brackets (`::1` for `http://[::1]/`), where it answered
  `[::1]`; the new `URL.authorityHost()` answers the bracketed spelling. An `HttpRequest`'s URL read in a
  handler follows the same rule.
  Fix: call `authorityHost()` where the brackets are wanted, such as building an authority or a `Host`
  header by hand; code that stripped the brackets itself can drop that step.
- An interface requirement returning one typealias of a generic instance is not met by a method returning
  another typealias of that instance (E3016), as a parameter already was not.
  Fix: declare the method's return with the requirement's own typealias.
- A declared type named like a generic instance (`type Array_Byte`) and the instance itself (`ByteArray`)
  no longer meet each other's interface requirements (E3016).
  Fix: declare the method with the type the requirement names, or rename the declared type.
- An argument passed through an interface value or a `where` constraint is checked against the
  requirement's declared type as a direct call's is: a value of another generic instance, of another
  typealias of the same instance, or a non-`Character`/`CString` value for a `Character` or `CString`
  parameter is E3005.
  Fix: pass a value of the requirement's type, re-branding an instance with `as` (`xs as IntArray`).
- A call's result wears the typealias its callee returns as the callee's declaring file resolves it, a
  directory-qualified `returns alpha.Numbers` included, so passing it where another declaration of that
  alias name is expected is E3005.
  Fix: convert the result with `as`, or declare the destination with the typealias the callee returns.
- A `match` payload binding wears the typealias its payload was declared with, as the union's declaring
  file resolves it, so passing it where another typealias of the same instance is expected is E3005.
  Fix: convert the binding with `as`, or declare the parameter with the payload's typealias.
- An element of another enum stored into an array by `push`, `set`, `insert` or `fill` is refused (E3005).
  Fix: store a value of the element's own enum.
- A member of your own type named `pop`, `remove`, `removeFirst` or `removeLast` that hands back a promise is
  judged by its body, and one that returns a borrow (`self.items.last()`) is E3141; so is a generic static
  that hands back a promise one of its arguments still holds.
  Fix: return what a library `pop`/`remove` takes out of the field, or have the declaration the call binds
  take that argument.
- A function value is checked against the declared function type wherever it is stored, as it is where it is
  passed, returned or cast: a function whose parameter is narrower or whose result is wider than the declared
  function type's (a ranged alias, or a bare `int` in the type's declaration, against a function over a
  narrower alias), stored into a field (`h.op = f`, `self.op = f`, a struct literal), a tuple element
  (`t.0 = f`), an array element (`push`, `set`, a typed array literal) or a `let`, is E3005. A closure literal
  bound by `let` or `var`, or written where no function type is declared, has an unranged result, so it does
  not fit a function type declaring a ranged result (E3005); a closure written at a parameter, returned value,
  struct field, field write, variable write or union payload of a function type takes that type's parameter
  and result types.
  Fix: declare the function with the function type's parameter and result types, or change the declared type;
  write a closure where the function type is declared, or end its body in a cast to the result alias
  (`function(n Integer) gives (n + 1) as Byte`).
- A `?`, `;`, `|`, `&`, `$`, `%`, `~`, `^`, backtick, control character or non-ASCII character outside a
  string literal or a comment is E1010 (`Unexpected character`); the lexer skipped it before.
  Fix: delete the character, or move it into a string literal or a comment.
- `HttpError` and `HttpServerError` are unions, each with a new case `tlsFailed(error TlsError)`, so a
  `match` over either that lists every case is no longer exhaustive, and `==` or `!=` on one is E3066.
  Fix: add an arm for `tlsFailed`, and replace a comparison such as `e == HttpError.timedOut` with a `match`
  on `e` that names the case.
- `HttpClient` fetches an `https` URL over TLS, on port 443 unless the URL names one, where it threw
  `HttpError.unsupportedScheme`; the error is now thrown only for a scheme that is neither `http` nor
  `https`.
  Fix: a program that relied on the refusal checks the scheme itself before the call; one that now reaches
  a server over TLS handles `HttpError.tlsFailed`, and passes `tls:` to `HttpClient.send` to trust its own
  roots.
- Two `extension` bodies in a program that declare the same nested `typealias` for one type are E3061 at
  the later declaration, in one file or two, over one instance or two, and for every conformer of an
  interface extension; the compiler kept whichever declaration it reached last and gave the other
  extension's own signatures that instance without a word.
  Fix: rename one of the two members, or declare it in one extension and name it from the other.
- A `type` or `interface` body that declares the same nested `typealias` twice is E3061 at the second
  declaration, for the generic-instance, ranged, function and tuple forms; the compiler kept the last
  declaration and gave the first one's own signatures that meaning without a word.
  Fix: rename one of the two members, or delete the declaration that is not meant.
- An `extension` of a type that declares a nested `typealias` the type's own body declares is E3061 at the
  extension's declaration, in any file and for a standard-library type's members too, as an extension
  method of the type's own method's name is E3006. An interface extension's nested `typealias` yields to a
  conforming type's own declaration of the same name, and the extension's methods compiled for that
  type read the type's; they read the extension's alias while callers saw the type's.
  Fix: rename the extension's member, or delete it and use the type's own.
- A nested `typealias` that a program's `extension` declares under the name of one a library `extension` of
  the same type declares (`ElementArray`, `SortComparator` or `NodePower` on `Array`, `ElementTransform` on
  `Iterable`) is the program's own member: the program's extension bodies and the callers of its methods are
  checked against the program's declaration, where they were checked against the library's, so a body or call
  written for the library's alias is E3005.
  Fix: write the extension bodies and their callers for the alias the program declares, or rename the
  program's alias.
- `HttpServer.serve` moves each connection to a green thread of its own, so a client that stalls and a handler
  that computes delay only their own connection, and it returns once every connection it took has finished.
  The handler is one value every connection reads at once, so it is read-only: a handler whose methods write
  its fields is E3210 where it conforms to `HttpHandler`, and a handler that holds an OS handle, a function
  value or a promise cannot be frozen, so `serve` refuses it at compile time. What the handler wrote in place
  is no longer shared between requests or visible to the caller. `serve` takes `handler immutable HttpHandler`.
  Fix: keep what connections share, or what the caller reads after `serve`, in a service the handler holds a
  handle to (`CountingHandler.create(visits.clone())`), declare the handler's fields `let`, and build the
  handler where `serve` is called. Write `server.serve(freeze MyHandler.create(…))` where the handler holds a
  record or an array built at run time; a handler of plain `let` values needs no change (`freeze` of it is
  E3200). A function that receives a handler for `serve` declares its parameter `immutable`.
- A cast whose operand is itself a cast, `x as A as B` or `(x as A) as B`, is E2079.
  Fix: cast directly to the final type (`x as B`), or, when both steps do work (a range check, then a
  reinterpretation as `bits(n)`), bind the first: `let a = x as A`, then `a as B`.
- A file-scope `let` or `static` initializer is typed as the same expression is in a function body. An
  operator that combines two different typealiases with no common ancestor (`let t = a + b` over a `Small` and
  a `Tally`, a comparison, `and`, `or`, `xor` or `mod`) is E3005, and a constant derived from aliased operands
  carries their typealias: with `let a = 5 as Small`, `let s = a + a` is a `Small`, so passing `s` where a
  `Tally` is required is E3005 and casting it to `Small` again is E3010.
  Fix: cast one side with `as` (`a + (b as Small)`), cast with `as` where the other typealias is required
  (`f(s as Tally)`), and drop a cast to the typealias the constant already carries.
- A bare call to an instance method of the enclosing type from a `static` method or a file-scope
  initializer is E3193, with or without arguments: a first argument there is never the
  receiver (`bump(m)` with `m` a `Maker` no longer fills `self`).
  Fix: call it on a value (`m.bump()`) or pass the receiver explicitly (`Maker.bump(m)`).
- A `union` value is refused as an operand of an arithmetic, bitwise or shift operator, of unary `-` or
  `not`, and as a condition, as a struct is: `n + Shape.empty` is E2004
  (`Cannot operate on int and Shape`).
  Fix: read the union with `match`, or its tag with `.ordinal` or `.rawValue`; declare an `enum` where the
  values are meant to be numbers.
- A message parameter, a message reply or a `spawn` factory argument whose type can hold a promise is
  E3217: a record with a promise in a field, a union with a case carrying one, or an array or list of
  promises, empty or not; so is a bare promise handed to a factory. A coroutine belongs to the strand that
  started it, so a promise that crossed was dropped, awaited or cancelled by a strand that does not own it,
  and these programs compiled and aborted with `fatal error: promise dropped by a machine that does not
  hold its strand`. A service's own state may still hold the promises its handlers start.
  Fix: `await` the promise and send, return or pass the result it yields.
- `spawn Type.factory(args)` runs the factory on the new service's own green thread instead of on the
  spawner's, and its arguments move there the way a message's do, so a coroutine the factory starts belongs to
  the service's strand. A record or container factory parameter is written `isolated` (E3217 until it is, as
  for a message parameter), and a binding passed to it is then moved whether or not the factory keeps it, so
  reading it after the `spawn` is E3102, and an argument read out of a field or a container is not `isolated`
  (E3200) even where the factory does not keep it. A factory argument held at an opaque type parameter (a `T`
  value inside a generic function) is E2015.
  Fix: pass `binding.clone()` to keep reading the binding, and `.clone()` a borrowed argument; keep the value in
  a field of the service and reach it through a message; spawn from a function of a concrete type.
- A generic body the program instantiates with a promise, or a type holding one, is held to a promise's
  rules: a `T` parameter handed to a record literal (`Self{a: x}`) and handed to another in a later statement
  or inside a loop (`s = Self{a: x}`) is E3102.
  Fix: hand the parameter to one record literal, outside any loop.
- Arguments and right-hand sides run before the target or receiver path is resolved, and an assignment
  counts the new value, stores it, then releases the old one. In `x.inner.name = x.dropInner()` and in
  `x.inner.add(x.dropInner())`, where the call rebinds `x.inner`, the write or the call lands in the
  `x.inner` that exists after the call runs.
  Fix: a program that depended on the path being resolved first puts the call on its own line before the
  statement, which makes the order explicit.
- A parameter is a `let` binding, so reassigning one (by assignment, by storing a fresh record in it, or by a
  method that writes its value in place such as `s.append("!")` over a `String` parameter) is E2013. Nothing
  is inferred: a parameter is by reference only where it is marked `mutable` before its type. A `mutable`
  parameter takes a `var`, a field or an element that is writable: a literal or an expression handed to it is
  E2013, and so is a `let`, a module-level `let`, a name a closure captured, and a field of a `let` that is
  another name for a record held elsewhere. A function with a `mutable` parameter fits only a function type
  that spells `mutable` at that position (E3005).
  Fix: write `mutable` on a value-type parameter (a number, `bool`, an enum or `String`) the function must
  reassign, as in `function bump(n mutable Count)`, and pass it a `var` (a captured name or a module `let` goes
  through a local `var` or a `.clone()`); or copy the parameter into a local `var` and reassign the local. A
  record-type parameter is never rebound; copy it into a local `var`. Write the marker in the function type,
  as in `typealias Step = function(mutable Count)`.
- Maxon has no overloading. A function name is declared once per directory, a method name once per type and
  an interface requirement name once per interface, so a second function of one name, a `static` and an
  instance method of one name, a method of a type and one its `extension` adds, and a field and a method of
  one type sharing a name are each E3006. E3007 and E3176 no longer exist.
  Fix: give the second declaration its own name, or fold an optional argument into one declaration with a
  default parameter.
- Standard-library operations that were overloads have one name per form. `Array.contains(sequence)` is
  `containsSequence`, `Array.sort(cmp)` is `sortBy`, `Array.sortUnstable(cmp)` is `sortUnstableBy`,
  `FilePath.join(FilePath)` is `joinPath`, `Hasher.combine(bytes)` is `combineBytes`,
  `String.contains(Character)` is `containsCharacter`, `String.slice(start, length:)` is `sliceLength` and
  `Iterable.contains(predicate)` is `containsWhere`. `Subprocess.run`, `TcpClient.connect`, `String.trim`,
  `String.trimStart` and `String.trimEnd` are one declaration each with default parameters.
  Fix: write the new name at each call; the arguments are unchanged.
- `URL.scheme` and `URL.path` are fields, read without parentheses, and calling one is E4006 (`Type 'URL' has
  no method named 'scheme'`).
  Fix: drop the `()`, as in `url.scheme` and `url.path`.
- A top-level name is declared once per directory, whatever its kind and visibility: a `type`, `enum`,
  `union`, `interface`, `typealias`, top-level `let`, and `function` share one namespace, private or
  exported and generic or not. A second declaration in a directory is E3006 (`duplicate definition of
  'Point' — already declared as `type Point``), including two files of one directory that each declare an
  unmarked `helper` and a `type Point` beside a `function Point`. Directories are separate scopes, and
  locals and parameters may shadow a top-level name.
  Fix: rename one declaration, or declare the name once and use it from both files.
- A bare name resolves the same way for every kind of declaration: the reading file's own directory's
  declaration, else the project root's, else the one declaration the file may name, else it is ambiguous
  (E3063 for a type name, E3095 for a function or a binding). A bare name that the project root declares and
  the reader's own directory also declares now means the reader's own, a reader's own declaration no longer
  competes with another directory's, and a program's own names shadow the standard library's and the runtime
  tier's.
  Fix: write `export.name` for the project root's declaration and `dir.name` for another directory's.
- A bare read of a name that the reader's directory declares as a function means that function, where it
  read another directory's exported `let` of the name.
  Fix: write `dir.name` to read the `let`; another directory's top-level `let` is read as
  `alpha.LIMIT`.
- A `String` or `Character` interpolated with `q` (`"{name:q}"`) prints between quotes with a literal's
  escapes, where the specifier left it plain: `{`/`}` are `\{`/`\}` in a `String`, control characters are
  `\uXXXX`, and a width pads the quoted text (`{name:8q}`).
  Fix: drop `:q` where the plain text is wanted.
- Storing a value of one named integer type into an array whose element type is another, or a value of one
  float alias into an array of another, is E3005. `items.push(n)`, `items.set(i, value: n)` and
  `WideArray from [n]`, with `n` a `Narrow` and the array an `Array with Wide`, name the cast, as a variable,
  field or argument does; a float alias has no cast hint. A program that declares its own `typealias Byte`
  and stores it into a stdlib `ByteArray`, or the reverse, crosses two types.
  Fix: write `n as Wide`, or use the stdlib `Byte`. A plain `int`, a value of the element's own alias and an
  `as Wide` cast are accepted.
- A call that fills array slots with zero is E3106 for an element that is a payload-free enum or union whose
  raw values (tags) include no 0, as it is for a ranged alias that excludes 0: `Array.create(n)` and
  `create(n, zeroed: true)`, `resize` and `FixedArray.create`. Zero named no case, so a `match`
  over such an element was not exhaustive. In a generic body, where the element is a type parameter, the
  instantiations decide: `create(n)` over the parameter and a `FixedArray with N <type parameter>`'s
  `create()` are refused when any instantiation of the type is at a managed type, at such an enum or at a
  ranged alias that excludes 0, and so is `resize` in a body you wrote (a standard library body may still
  `resize` a column it fills before reading, as `Map` and `Set` do).
  Fix: build the array with `create(n, zeroed: false)` and `push` each element, or with `growFilled(n, value:)`
  naming a case, or give the enum a case whose raw value is 0. In a generic body, hold the elements with `push`
  or `growFilled(n, value:)`, or instantiate the type only at elements that admit 0.
- A promise held in a local is must-use. A promise that reaches the end of its scope, is overwritten, is
  discarded with `_ =` (`_ = async work()`), or is left behind by an early `return`, a `throw` or a propagating
  `try` before it is awaited is E3213, and so is a service reply bound to a local and never consumed. A
  service reply discarded with `_ = try h.say("a")` is still accepted.
  Fix: `await` the promise, call `.cancel()` on it, store it or return it on every path; `.cancel()` is how a
  coroutine is abandoned.
- An `async` call given the caller's mutable data (a record, an array, a variable at a `mutable` parameter)
  makes a tied promise. It is held in a local and awaited or cancelled on every exit of the function, and
  returning it, storing it in a field or a container (`walks.push(async walkTree(root))`) or passing it to a
  function is E3212, as is an exit that leaves it neither awaited nor cancelled.
  Fix: `await` it or call `.cancel()` on it before every `return`, `throw` and propagating `try`; pass a
  `.clone()` of the argument to untie the call (`async walkTree(root.clone())`).
- A variable handed to an `async` callee at a parameter it writes (a `mutable` parameter) is lent to the
  coroutine, which writes the caller's own variable, where the coroutine wrote storage of its own and nothing
  reached the caller. Until the promise is awaited or cancelled, reading, writing or passing the variable is
  E3102, and naming it in the statement that starts the coroutine is E3186. Non-local storage at a
  by-reference position of an `async` call is E2015.
  Fix: `await` or `.cancel()` the promise before the variable is used again, and pass a local `var` or a field
  of one.
- A variable of a subtype alias (`typealias Narrow = int(0 to 10) implements Wide`) passed to a parameter of the
  ancestor alias that the callee writes (a `mutable Wide` parameter) is E3005 at the call, in direct calls and
  calls through an interface.
  Fix: declare the variable or field at the parameter's type, or pass a local of that type.
- E3186 follows evaluation order and the callee's writes. A local read by an operand evaluated before a call
  writes it through a `mutable` parameter is refused anywhere in the statement, judged per root binding: the
  other argument or the receiver (`bump(h.n, h: h.copy())`, `self.item.bump(self.level)`), sibling fields of one
  root, a field of `self` beside its own cell, `f(s, s)` through a function value or an interface, a ternary
  condition wrapped around the call, a closure that captures the local, and a receiver call whose by-reference
  write reaches a root an argument reads. A read that runs after the write, and a `mutable` parameter the callee
  never writes, are accepted. The message names the other operand and the cure.
  Fix: copy the local into a `let` in an earlier statement and use the copy for the other operand; for a
  by-reference operand, copy into a `var`, pass the copy and store it back after the call.
- A function type and an interface requirement are read-only and neither wait nor yield. A function value,
  closure or conformer that writes a parameter, its receiver or a capture the boundary does not declare, or
  that may wait or yield, is E3210, and a `mutates captures` value called through frozen or read-only data is
  E3211. A closure that builds a record from its captures counts as writing them. The library's own
  boundaries are declared the same way: `Iterator.advance`, `BidirectionalIterator.retreat` and
  `LogHandler.handle` are `mutable self`, `HttpHandler.handle` takes `exchange mutable HttpExchange`, so a
  conformer that declares `handle(exchange HttpExchange)` is E3016, and `Array.SortComparator` and the other
  library function types do not declare `mutates captures`.
  Fix: declare what the callee does on the boundary: `mutable` on the parameter (`function(mutable Row)`),
  `mutable self` on the requirement (`function grow(mutable self, by Tally)`), `mutates captures` after the
  result of a function type whose closures write what they capture or build a record from it; declare
  `mutable self` on the interface requirement whose conformer's result holds data from its receiver (E3210).
  Spell `mutable` on an `HttpHandler` conformer's `exchange` parameter. A callee that waits on a reply or
  awaits a coroutine cannot stand behind a function type or requirement: start the wait in the caller.
- `sendable` and `isolated` after `is` in a generic type's `where` clause are region bounds, so an interface
  of either name is not a constraint there, and the same words in a function's or an extension's `where`
  clause are E3215.
  Fix: rename an interface called `sendable` or `isolated`; bound a generic function's parameter by an
  interface.
- `maxon test` fails a test that passes but leaves a process running when it ends, naming the process, on
  Windows, Linux and macOS; when no single test of a process leaves it alone, every test of that process
  fails, naming them. `spec-test` fails a case the same way.
  Fix: wait for every process a test starts before it ends: `Subprocess.run`, `wait()` on a
  `StreamingSubprocess`, or a poll of `Process.isAlive` until a detached child has ended.
- `Directory.list` throws `DirectoryListError.accessDenied` for a directory the process may not list and
  `listFailed` for any other failure, where it threw `notFound` for both.
  Fix: handle `accessDenied` and `listFailed` beside `notFound` where a `notFound` arm stood for every
  failure to list.
- A module-level or `static` `var` is removed: `var` at file scope, in an `export` declaration, or
  after `static` is a syntax error, where it declared one word shared by every function. `let` stays, at file
  scope and after `static`.
  Fix: keep a counter or flag a function updates in a local `var` and pass it to the function as a `mutable`
  parameter; keep state a closure writes in a record the closure captures; share state between a service, a
  coroutine and `main` through a `SharedValue`, or keep it in a field of the service and reach it with a
  message; write a value that is never reassigned as a `let`.
- A service type whose state holds a promise — a field of type `Promise`, an array of promises, a record that
  holds one — is E3216, reported at the `spawn`. Each message may run on a different green thread, and a
  coroutine belongs to the strand that started it.
  Fix: `await` the promise, or `.cancel()` it, before the message or factory returns, and keep its result in
  the field.
- A service message parameter, message reply or factory parameter whose type is a record, a union with a
  payload, an array or other container, or an interface value is written `isolated T` or `immutable T`; with
  neither, the `spawn` is E3217. Only the factory the `spawn` names is judged, and a reply is judged at its
  declaration. Numbers, `bool`, `String`, `Character`, enums, unions whose cases carry nothing, service and
  interface handles, `SharedValue` cells, tuples that own no heap, and types that hold an OS handle need no
  word.
  Fix: write `isolated T` and send a fresh value or an `isolated` local, which the sender cannot read
  afterwards, or write `immutable T` and send `freeze x.clone()`.
- Every message send is a throwing call: a send that awaits no reply (`h.note(3)`) is E3057 without `try`
  outside a `test` body, since a send fails `mailboxFull` when the service's mailbox is full and
  `serviceStopped` when it has stopped.
  Fix: write `try h.note(3) otherwise …`, propagate the error from a throwing function, or make the send inside
  a block-form `try`.
- `LogHandler.handle` takes `record immutable LogRecord`, so a handler conforming to
  `LogHandler` declares `handle(record immutable LogRecord)`.
  `LogRecord.create` takes `attrs isolated LogFieldArray`.
  Fix: spell `immutable` on a `LogHandler` conformer's `record` parameter; pass `attrs` as a fresh
  `LogFieldArray.create(0)` call or an `isolated` local, and `freeze` a `LogRecord` before sending it to a
  handler.
- A promise has no zero value, so `resize` on an `Array` of promises is E3106, as it is for a `String`.
  Fix: grow the array with `push`.
- An `extension` whose name is not a declared `type`, `enum`, `union`, `interface` or primitive is refused:
  an unknown name is E3011, and a typealias (`extension WideBox` over `typealias WideBox = Box with Wide`) is
  E2015. Both compiled to an extension that added nothing.
  Fix: extend the declaration the name stands for, or delete the extension.
- An `extension` of an `enum` or a `union` adds its methods, where it added nothing and its body was never
  checked. The body is now compiled, so a method that repeats one the enum declares is E3006, an error in a
  body is reported, a `static function` is E2015 as in the enum's own body, and a nested `typealias` is E2010,
  since an enum body declares none.
  Fix: correct what the extension now reports, declare a `static function` as a free function and a
  `typealias` at the top level, and delete an extension that was meant to add nothing.
- The standard library functions `utf8IsAscii(b Byte)` and `utf8IsValidCodepoint(cp Codepoint)` are removed;
  a call to either is E3004.
  Fix: write `b < 128` for `utf8IsAscii(b)` and `cp < 0xD800 or cp > 0xDFFF` for `utf8IsValidCodepoint(cp)`;
  to test whether a whole `String` is ASCII, call `isAscii()`.
- A character or string literal whose bytes are not well-formed UTF-8 is E1004: `'\uD800'`, `"a\uDFFFb"`, and
  a surrogate or a malformed byte sequence typed into the source. UTF-8 has no spelling for a surrogate
  (U+D800 to U+DFFF), and such a literal used to build a `Character` or `String` holding one.
  Fix: write `\uFFFD` where a placeholder is meant; bytes that are not text are a `b"…"` literal.
- `Directory.delete` throws `deleteFailed`, not `notFound`, for a path that holds a file or a link, a dangling
  link included. `notFound` means nothing is at the path.
  Fix: where a handler treats `notFound` as "already gone" for a path that may hold a file or a link, handle
  `deleteFailed` the same way, or remove a file with `File.delete`.
- `RunProcessError`, the error `__Builtins.runProcess` throws, has a second case, `statusLost`: the child ended
  while another process took its exit status, so there is no exit code to report. It used to answer the
  status the runtime last held, 0. A `match` over `RunProcessError` that lists every case, with no `default`, no
  longer compiles (E2026).
  Fix: add a `statusLost` arm beside `spawnFailed`, or give the `match` a `default throws`.
- A bare generic base means what the reading file means by that name. A file where a `typealias Pair` wins the
  bare name `Pair` (its own, a sibling file's in the same directory, or the project root's) and that writes `Pair with …` named the
  generic type another directory exports as `Pair`; it is now E2055 (`Type 'Pair' has no associated types`), because
  an alias is not a generic type and the alias that wins is the declaration the bare name means.
  Fix: write the directory-qualified base for the generic type (`a.Pair with …`), or rename the alias.
- The read-only value rules that made `let` deep are gone, and with them E3078, E3159, E3135, E3137, E3138,
  E3163 and E3164: binding read-only data to a `var`, to a mutable place or to a keeping parameter compiles,
  and the write is what is refused. A write through frozen, constant or read-only data is E3197 (E3207 where
  the data is handed to a parameter the callee writes), a store into a plain field, element or payload is
  E3196, a `mutable` by-reference argument that is a literal, an expression, a captured name or a module `let`
  is E2013, and a message or factory value that cannot cross is E3217. A send no longer checks sole ownership
  at run time: a value that crosses is `isolated` (E3200, E3102) or `immutable` (E3207), so a program whose
  message arguments were aliased by something else is refused at compile time, and exit code 96 no longer
  reports a send.
  Fix: expect the replacement code wherever a script or test matches the old one; write `.clone()` where a
  mutable copy of read-only data is wanted, and send `isolated` values or `freeze x.clone()`.
- The initializer of a module-level `let` or a `static let` calls nothing: a call in it is E3220 (`let shared =
  Cache.create()`, `let name = "ada".toByteArray()`, `static let set = CharacterSet.from(chars)`), and a call in
  the initializer of a number, `bool` or enum binding is E2045 as before. A module `let` is image data, laid down
  before the program starts and read as one `immutable` copy by every function and thread; a call that built a
  value once before `main` no longer runs there.
  Fix: write a literal; or build the value with a function where it is used, and call `.clone()` on a constant
  where a mutable copy is wanted.
- An OS handle (a `TcpClient`, `TcpListener`, `HttpServer`, `StreamingSubprocess` or `SharedSegment`) that a
  parameter or field holds and an `async` call is handed is lent to the coroutine until its promise is awaited
  or cancelled: `async serve(server)` followed by a read, `close()` or pass of `server` before the await is
  E3102, and a `HttpServer` is stopped with `.cancel()` on its serving promise, not by a concurrent `close()`.
  `serve` on a server already closed returns `closed`.
  Fix: read the value before the `async`, or after the await or cancel; stop a server with `.cancel()` on its
  promise, then call `close()`.
- `StreamingSubprocess.waitWithTimeout` is removed: `wait` takes the deadline, `wait(deadline:
  WaitDeadline.within(ms))`, and with none waits until the child exits. A `WaitDeadlineMs` is at least one.
  Fix: replace `waitWithTimeout(ms)` with `wait(deadline: WaitDeadline.within(ms))`, and `waitWithTimeout(0)`
  with `wait()`.
- `Subprocess.run` takes `deadline WaitDeadline = WaitDeadline.none` where it took `timeoutMs`, and
  `Configuration.timeoutMs` is `Configuration.deadline`, a `WaitDeadline`.
  Fix: write `deadline: WaitDeadline.within(ms)` for `timeoutMs: ms` and `config.deadline =
  WaitDeadline.within(ms)` for `config.timeoutMs = ms`; drop a `timeoutMs` of `0`, which is the default
  `WaitDeadline.none`.
- `ExitPoll` and `TerminationPoll` have the case `reapedElsewhere`: another process took the child's exit
  status, so this process cannot tell whether it still runs. A `match` over either that lists every case no
  longer covers it.
  Fix: add a `reapedElsewhere` arm, or ask `pollExit().childIsKnownGone()` where the question is only whether
  the child has exited.
- `Console.stdin()` returns a `StdinReader`, a `StreamReader` over standard input: `readLine()` answers a
  `LineOrEnd` and throws `StreamError`, and `readBytes(n)` throws `StreamError`. `Stdin`, `Stdin.create()` and
  `ConsoleError` are removed.
  Fix: match `try stdin.readLine()` for `line(text)` and stop at `ended` where `ConsoleError.endOfFile` was
  caught; write `StdinReader` for `Stdin`.
- `TcpClient.recv(bufferSize)` is `readSome(most)`: it answers an `isolated ByteArray`, an empty one once the
  peer has closed, and throws `StreamError` (`timedOut` past the read deadline, `failed(reason)` for an OS
  error). `RecvCapacity` is `ReadCapacity`, declared in `stdlib/Stream.maxon`, and `NetworkError.recvFailed` is
  removed.
  Fix: write `String.from(try conn.readSome(n))` for `try conn.recv(n)`, treat an empty answer as the peer's
  close where `connectionClosed` was caught, and handle `StreamError`; read lines with
  `StreamReader.over(conn)`. Delete `recvFailed` arms.
- A generic type whose methods reach an instance of itself through another generic, at type arguments that
  nest its own parameters deeper, is E2015 at the call that reaches it: inside `type Gen uses T`,
  `Next.create(…)` over `typealias Next = Wrap with (Array with T)`, where `Wrap`'s `asSink` returns a
  `Gen with T` as a `Sink`. In a program with a share door (`SharedValue.create`, `publish`), a conformer that
  binds an associated type an interface holds to an instance nesting its own type parameters deeper
  (`typealias Deeper = Nest with (Nest with T)` inside `type Nest uses T implements A with Deeper`) is E2015,
  since the conformers the door must judge grow without end.
  Fix: give the type argument a concrete type, or pass the value it wraps as a type parameter of its own.
- A share door whose graph holds a value at an interface type is E3171 when a conformer the program converts to
  that interface reaches a function value, an OS handle or a promise. The doors are `SharedValue.create` and
  `publish`, a value key's `register` and a value key's `default`. The message names the interface, the
  conformer and the field, and a note points at the conversion. These programs compiled and stopped with exit
  code 96 at the share walk; exit code 96 reports only a compiler bug. A door is judged for every cause in a program
  that spawns a service, and for a promise in every program. A promise is judged by conversion as well, so a
  conformer holding one that the program never converts to the interface leaves the door legal.
  Fix: hold the part that cannot be shared in a service and keep its handle in the shared value, or give that
  conformer a separate interface the shared value does not hold; expect E3171 and its wording where a script or
  test matched exit code 96 at a share door.
- A tuple `as` cast between tuple types whose element types differ yields a new tuple: a write through the
  source after the cast reaches only the source, and a write through the result reaches only the result,
  where the two shared one record. Each element is checked against its target's range, so an element
  computed at run time outside it panics (`Range check failed: value outside typealias 'MyWord'`).
  Fix: write a value through the name that is read afterwards, or read the tuple the write went to; guard or
  narrow an element that may be out of range before the cast.
- A tuple cast whose constant element is outside its target element's range is E3005 (`(1, 2, big) as
  MyTriple` with `let big = 200000` and `MyWord = int(0 to 100000)`).
  Fix: correct the constant, or cast to a tuple type whose element admits it.
- A tuple cast is refused wherever the cast of one of its elements is: a float element to an integer, a
  `String` element to an integer, an enum element to an integer and an integer element to an enum are
  E3009 (`(Color, Wide) as (Wide, Wide)`, as `Color.green as Wide` is), and a container element whose
  element type differs is E3131.
  Fix: convert the element first (`trunc`, `int.fromString`, `.rawValue`, `Enum.fromRawValue(raw)`, or a
  container built with the element type needed) and build the tuple from the result.
- A tuple cast between tuples of different numbers of elements is E3009 (`a tuple converts only to a tuple
  with the same number of elements`).
  Fix: build a tuple of the target type from the elements (`(t.0, t.1, extra) as Triple`).
- An integer cast to a ranged float alias is checked against the alias's range: a constant outside it is
  E3005 (`5000 as SmallReal` for `float(0.0 to 1000.0)`), and a value computed at run time outside it
  panics.
  Fix: cast to a float alias whose range admits the value, or guard the value before the cast.

- An entry function that declares a parameter, a parameter with a default value included, is E3225
  (`Function 'main' must take no parameters`). In a `.maxproj` or `.maxtasks` every exported or `public`
  function is a target or task, and every build or run of that file checks all of them: one that takes
  parameters (E3225), does not return `ExitCode` (E3002) or throws (E3054) refuses `maxon build <target>`
  or `maxon run <task>` whichever target or task is asked for, so an exported helper beside the targets
  refuses them all.
  Fix: remove `export` (or `public`) from a helper, or give it the entry shape: no parameters, returning
  `ExitCode`, no `throws`. A program's `main` reads its command-line arguments with `CommandLine.args()`.

- A layer above a type's own may not declare a member the compiler supplies to that type. The layers are the
  standard library, the scriptlib packages and the program, lowest first. An `extension` of a library type in a
  package or a program that declares `hash` or `equals` for a payload-free enum, `clone` for a struct or a
  union with payloads (including through `extension T implements Cloneable`), `toString` or `clone` for a
  primitive, or a static such as `int.fromString` is E3006 at the member's name, whatever its signature. It
  was accepted, and the program's own calls read it while the library's did not. An `extension` of an
  interface is not refused; see the next entry.
  Fix: rename the method, or wrap the type in a type of your own that declares it.

- An `extension` of an interface declares defaults, and a default yields to a member the compiler supplies to
  a conformer, as it already yielded to a member the conformer declares. The `clone` a `type` has without
  declaring one is such a member, so an interface extension's `clone` no longer replaces it: the direct call
  and a call through a generic body both reach the compiler's copy, for a library type and for a
  type of your own alike. A program whose interface extension declared `clone` and relied on it for its own
  types ran the extension's body; it now runs the compiler's.
  Fix: declare `clone` on the type itself, in its body or in an `extension` of the type.

- `String.hash()`, `Character.hash()`, `Array.hash()` and every `Hasher` hash are seeded: each process draws a
  random seed at startup, so a hash differs between runs, and so does the iteration order of a `Map` or `Set`
  keyed by those types. The values also differ between hash tiers and hosts. A program that printed, stored or
  compared a hash across processes, or relied on an iteration order, reads different values.
  Fix: compare hashes only within one process; for a digest that is the same everywhere use `sha256`; for a
  reproducible run set `MAXON_HASH_SEED` to 16 hexadecimal digits and `MAXON_HASH_TIER` to the run's tier; sort
  a `Map`'s or `Set`'s contents before printing them.
- `Hasher` is the process's seeded hash, in the shape of Go's `hash/maphash` in place of FNV-1a: `Hasher.create()`
  takes no seed, the hasher has `combine`, `combineBytes` and `finalize`, and `finalize()` returns a 32-bit
  `HashValue`. `Hasher.empty`, `Hasher.combined`, `Hasher.combinedBytes` and `Hasher.resume` are removed: a 64-bit,
  resumable or expression-position fold is a `KeyedHasher`, which takes an explicit `HashSeed`. Each step's state
  seeds the next, so `combineBytes("ab")` then `combineBytes("c")` no longer reaches the hash of
  `combineBytes("abc")`, and no FNV-1a value is reproduced.
  Fix: a type's `hash()` folds its fields with `Hasher`; a digest the program keeps uses `KeyedHasher` with a
  `HashSeed` of its own (`HashSeed.random()`, kept with `toBytes` and read back with `fromBytes`); a digest that
  must be the same everywhere uses `sha256`. Fold one `combineBytes` over the joined bytes where the hash of the
  concatenation is wanted.
- `FileRenameError` has one more case, `alreadyExists`, thrown by `File.renameNew` and by a `File.rename` the
  operating system refuses because the destination exists, which threw `failed`. A `match` over
  `FileRenameError` that lists every case is no longer exhaustive (E2026).
  Fix: add an arm for `alreadyExists`.

- Inside a `type`, a nested typealias shadows a file-scope typealias of the same name in a static call
  (`Items.create(…)`) and a construction (`Items from […]`) as well as in a type position. A program that
  reached the file-scope alias there reads the nested one: it is refused (E3004 `call to undefined function`,
  E2004 `Undefined variable`) or builds the nested alias's type.
  Fix: rename one of the two aliases.

- On `wasm32-wasi`, `.clone()` and `.shutdown()` on a service's handle (`Echo.handle`), and `.shutdown()` on an
  interface handle, are E3104 at the call.
  Fix: guard the code that clones or shuts down such a handle with `#if not os(Wasi)`.
- In a generic body, a `var` of type-parameter type owns its value, as a `var` of `String` or of a record does.
  Binding or assigning it to another name (`var b = a`, `let b = a`, `b = a`) moves it, and reading the old name
  is E3102 at every instantiation. Binding such a value to another name and reading it through that name
  gave wrong bytes, a compiler panic or an `__mm_retain` crash with 0.5.0; it compiles and runs correctly.
  Fix: read the new name, bind from the original value again, or call `.clone()` where both names must stay live.

- A conditional expression's condition runs before its branches, so a local the condition moves (a closure in
  it captures the local, or the condition passes it to `async` or `spawn`) is moved when the true branch reads
  it: E3102. 0.5.0 compiled such a read.
  Fix: hoist the condition into a `let` before the conditional, or read the value before the condition moves it.

- An instance written inside a `typealias`'s arguments is judged against its own base's `where` clause, at its
  own base name: `typealias Tallies = Array with (Map with (Unhashable, Tally))` is E3017 at `Map`. 0.5.0
  judged only the outer instance and compiled it.
  Fix: correct the argument of the nested instance, or give the argument type the interfaces the base requires.

- A `Map` or `Set` rebuilds its table when its entries plus the removals since its last rebuild reach 3/4 of
  the slots, where 0.5.0 counted the tombstones standing, so an insert that took a tombstone back lowered the
  count. After a run of inserts and removes, a table can hold a different capacity (`getCapacity()`) and walk
  its entries in a different order than with 0.5.0.
  Fix: a program that prints or compares a table's capacity or walk order after removals takes the new
  values; collect the keys and sort them where the order matters.

### Added

- **Process management.** `Process.list()`, `Process.entry(pid)` and `Process.open(pid)` list and open any process the user may open, and
  a `ProcessHandle` reads its `details()`, `hasEnded()`, parks a green thread in `waitExit(deadline)`, arms a service message with
  `notifyExit(message)`, and `kill()`, `signal(Signal)` or `killTree()`s it. A figure the host may not give is a `Reading with T`, a
  union that keeps why it is absent. See [Process Management](/docs/stdlib/process-management/).
- **Interrupts.** `InterruptWatch` takes SIGINT, SIGTERM, SIGHUP and the other signals (Ctrl-C and the close of the console on
  Windows) as Go's `os/signal` does, with `next`, `take`, `rearm` and `cancel`, and `InterruptAlarm` is the service that delivers
  one into a program that does other work. See [Interrupts](/docs/stdlib/interrupts/).
- **`parallel` loops**, `Table with (K, T)` and its keys, `ArrayView`, lazy parameters, `requires` preconditions and loop invariants
  that the range analysis proves, and one-line `if`.
- **File locks, `File.sync`, `File.setTimes`, open-file `size()` and `position()`**, `Process.setPriority` and `Process.priority`,
  `Process.hostname()`, SHA-1, in-place AEAD (`sealInPlace`), and hardware SHA-1 and SHA-512 where the processor has them.
- **A faster build and a faster compiler.** The compiler compiles itself in a few seconds on a desktop, and a rebuild after a change in one
  module recompiles that module and what depends on it from the build cache.

### Not in this release

These return in a later release, and a command or option that is not here is refused. See
[Returns in a Later Release](https://github.com/maxon-lang/maxon/blob/v0.6.0/website/src/content/docs/docs/cli/later-releases.md).

- The language server (`maxon lsp-server`), the debug adapter (`maxon dap-server`) and the VS Code features that need them.
- The MCP server (`maxon mcp-server`) and the agent instructions it served.
- The debugger on Linux and macOS (`maxon debug` runs on x64 Windows; `--symbolize` and `--dump-info` work everywhere).
- WebAssembly output, the sanitizer, and coverage (`maxon coverage`, `build --coverage`).
- `maxon lint` and `maxon check-scriptlib`, and scriptlib.
- `maxon profile`. The library's `Sampler` is here, and the compiler repository profiles itself with `sample/`.
- `scale-test`, the report of breaking changes at the first build of a project, the up-to-date build with its locks, and the
  diagnostic and measurement options of `build` that are not listed in the CLI reference.
- A float pattern in a `match`, `if let _ = try f()`, an enum whose cases are written as string or character literals, and the
  other spec-test skips that DIFFERENCES.md lists under "After the cutover".

### Host differences of process management and interrupts

- A `ProcessHandle`'s exit code is a value on Windows only. On Linux and macOS `waitExit` says `unsupported` for the code of every
  process, a child of this program included.
- `killTree` on Linux and macOS ends every process it finds, not every descendant: a grandchild whose parent has exited is found only if
  it is in a process group that the root leads, and a tree whose root has ended is `notFound`. The orphans of an ended root are found on
  Windows only.
- A Linux listing's resident figure is approximate, and can read low or 0 for a small process; the `details()` of an opened process is exact.
- `terminate` on Windows is the close of the console, and a logoff or a shutdown only where the system delivers one to the program,
  which it does to a service and not to an interactive console program.
- Windows signals only `kill` through a `ProcessHandle`, and watches only `interrupt` and `terminate`.
- On macOS a wildcard listen may share its port with another program's 127.0.0.1 listener. This is Go's behaviour, kept.

## 0.5.0 — 2026-10-08

### Breaking changes

- A typealias's identity is its declaration rather than its spelling: two declarations of one name are two
  types even over the same range, and a value crossing between them is refused.
  Fix: declare the alias once and share it, or cast the value across (`x as Name`).
- A bare type name that reaches more than one visible declaration is E3063 in every file, including a
  file that declares one of them.
  Fix: qualify the name as the message lists (`dir.Name`, `export.Name`, `stdlib.Name`), or rename one
  declaration.
- A typealias declared inside a type is private to its file unless it carries its own visibility modifier,
  and naming a file-private one from another file, bare or qualified, is E3008.
  Fix: give the alias a visibility modifier (`module`, `export` or `public`).
- E3167 checks every type a signature names, an interface's requirements and the types a named alias
  reaches included, so a signature that was accepted can be refused.
  Fix: raise the type to the function's visibility, or narrow the function to the type's.
- Discarding the result of a pure function (E3064) is refused in more programs: a function that writes only
  into values it created, one that calls a closure it can name, a search through a container's
  `withIterator()`, and a `Map` or `Set` lookup.
  Fix: use the result, or remove the call.
- A program that declares `BuiltinStringLiteral`, `BuiltinCharLiteral` or `BuiltinArrayLiteral` is
  refused (E2015).
  Fix: rename the declaration.
- Only a `.maxproj` marks a project for the language server; a file with no `.maxproj` above it is checked
  alone against the standard library, and nothing else of its directory is loaded for it.
  Fix: add a `<name>.maxproj` file at the project root (`maxon init` writes one).
- `Utf8ByteCount`, `CodepointCount` and `Utf16UnitCount` are removed.
  Fix: use `Count`.
- `==` on two values of a generic type calls the type's `equals`, and is E3005 when the type declares none.
  Fix: declare `equals` on the type.
- Writing through a module `let`'s record handed back by a function, and copying a `let`'s field into a
  `var`, are refused (E3159, E3078).
  Fix: bind the value with `var`, or write through a `clone()`.
- A copy that reaches a promise (a `List.clone`, or a generic type copying an array of promises) is E3141,
  and a borrowed argument (a parameter, a field, an element) passed as a kept argument to a `spawn` factory
  is E3138.
  Fix: `await` the promise and copy the value it holds; pass a `spawn` factory a fresh value or a `clone()`.
- A generic type nested in itself through its own instances is E3184.
  Fix: declare the field over the type's own parameters (`Nest with T`), or remove the recursion.

### Added

- `maxon build` skips the compile when nothing it read has changed since it last built that output,
  printing `Up to date -> <path>`; a build that does compile logs why. `--rebuild`, and the MCP `build`
  tool's `rebuild`, compile regardless. Two builds of one output take turns.
- The standard library's front-end work is cached on disk and shared between compiles, so a small
  program builds in about half the time. `maxon cache` reports the library cache and `maxon cache clear`
  removes it.
- `maxon test` takes a single `.maxtest` file and runs it alone, as does the MCP `test` tool.
- `Count`, the standard library's type for a number of things: Array, List and Vector `count()`,
  `Json.arrayLength`, `Character.byteLength()` and the string views' counts return it, and
  `Scheduler.processorCount()` compares with any of them with no cast.
- `JsonDoc.hasChild`, which says whether an object holds a key.
- `clone()` on a generic instance — a `Map`, a `Set` or a generic type of your own.
- The language server names itself and its version in its `initialize` reply.

### Changed

- A typealias's identity is its declaration rather than its spelling. Two declarations of one name are
  two types, even over the same range, and a value crossing between them needs a cast.
- A bare type name that reaches more than one visible declaration is E3063 in every file, including a
  file that declares one of them.
- A typealias declared inside a type carries its own visibility modifier, and unmarked it is private to
  its file; one inside an interface takes the interface's. Naming a file-private one from another file,
  bare or qualified, is E3008.
- E3167 checks every type a signature names, including an interface's requirements and the types a
  named alias reaches.
- Discarding a pure function's result (E3064) is caught in more programs: a function that writes only
  into values it created, one that calls a closure it can name, a search through a container's
  `withIterator()`, and a `Map` or `Set` lookup. A discarded call is judged by the overload it reached.
- Diagnostics name types and overloads as source writes them: `Array with int`, `stdlib.Name`,
  `dir.Name`, `pick(String)`.
- A program may not declare `BuiltinStringLiteral`, `BuiltinCharLiteral` or `BuiltinArrayLiteral`
  (E2015).
- Only a `.maxproj` marks a project for the language server. A file with no `.maxproj` above it, up to
  its workspace folder, is checked alone against the standard library, and nothing is loaded for it.
  Opening a `.maxproj` loads its project.
- `maxon test`'s default per-file deadline is two minutes.
- The compiler builds itself about a quarter faster, with about 30% less peak memory, and a
  function with many early exits no longer grows quadratically in code size.

### Fixed

- `Array.sort` could return unsorted output on arrays with many equal elements, and the stable sorts
  could reorder equal elements.
- Array `equals`, `hash` and `==` compared raw bytes, which is wrong for a `String` or any other managed
  element, and could disagree with each other and with `Map` and `Set` keys. They compare element by
  element through the element's own `equals` and `hash`.
- An array of floats compared, searched and hashed the wrong values on x64 and arm64, and trapped on
  `wasm32-wasi`.
- `==` on two values of a generic type compared their addresses. It calls the type's `equals`, and is
  E3005 when the type declares none.
- An array of a declared `enum Byte` with more than 256 cases truncated its values.
- On Linux, a spawned child inherited every file the program had open, so a child reading a pipe the
  program was writing could wait forever for its end.
- A program declaring its own `Comparable`, `Equatable`, `Hashable` or `Error` interface lost the
  library's `sort` and `contains` on built-in types, and its services' reply errors stopped conforming
  to `Error`; the program's own interface could not be implemented.
- A ternary choosing between a parameter typed by a function-type alias and a declared function
  crashed the compiler.
- Two conformers binding an associated type differently crashed the compiler, and an associated type
  bound by a type's second `implements` clause, or by an `extension`'s, was not found.
- A generic type nested in itself through its own instances made the compiler allocate without bound;
  it is E3184.
- Writing through a module `let`'s record handed back by a function, or copying a `let`'s field into a
  `var`, compiled and faulted at run time; they are E3159, E3019 and E3078.
- A copy that reached a promise — a `List.clone`, or a generic type copying an array of promises —
  compiled, then crashed or left a green thread un-awaited. Every copy that reaches a promise is E3141.
- A variable passed as a kept argument to a `spawn` factory aborted the program; it is moved, and a
  borrowed argument — a parameter, a field, an element — is E3138.
- A static factory's result, a static call through an instance alias, and an array literal passed at a
  type-parameter slot were refused or mistyped.
- A service reply that is a freshly interpolated `String` was refused with E3137.
- The language server kept declarations a file no longer had, reporting a false cycle after a union was
  replaced by a type of the same name.
- A `--emit-ir-runtime=` name the program lacks crashed the compiler instead of being refused.

### Removed

- `Utf8ByteCount`, `CodepointCount` and `Utf16UnitCount`, replaced by `Count`.

## 0.4.0 — 2026-10-04

### Breaking changes

- A project is marked by `<name>.maxproj`, which replaces `build.maxon`; tasks live in `<name>.maxtasks`,
  and test files are `<name>.maxtest`, no longer `*.test.maxon`. `build.maxon` and `*.test.maxon` are no
  longer read.
  Fix: rename `build.maxon` to `<name>.maxproj` (its targets are the exported functions of no parameters
  returning `ExitCode`, run with `maxon build <target>`), move task functions into `<name>.maxtasks`, and
  rename each `*.test.maxon` to `*.maxtest`.
- `maxon run <file>` is `maxon execute <file>`; `maxon run <task>` now runs a task from the `.maxtasks`
  file.
  Fix: replace `maxon run <file>` with `maxon execute <file>` in scripts and CI. `maxon <file>.maxon` and
  `#!/usr/bin/env maxon` are unchanged.
- Every command-line option is long-form, and the `-o`, `-t`, `--compiler`, `--version`, `-V`, `--help`
  and `-h` spellings are removed. An option given to a command that does not take it is refused, and so is
  a bad `--log=` value.
  Fix: use `--output=` for `-o` and `--filter=` for `-t`, `maxon version` for `--version`, and
  `maxon help [<command>]` for `--help`, and drop `--compiler=` from `spec-test` command lines (it
  compiles every case in its own process). `maxon help <command>` lists the options a command takes.
- `maxon test --filter=` may be repeated, and a pattern that matches no test ends the run.
  Fix: remove or correct the pattern that matches nothing.
- `Runtime.yield()` and `Runtime.processorCount()` are `Scheduler.yield()` and `Scheduler.processorCount()`.
  Fix: rename the calls.
- The trace-key recorder that was `Log` is `TraceCapture`, and `Log` is now a structured logger.
  Fix: call `TraceCapture.trace`, `startCapture`, `stopCapture` and `fired` where the program called the
  same functions on `Log`.
- Arguments to an `async` call or a service message, and the managed locals a closure captures, are moved;
  reading one afterwards is a compile error (E3102). The `let`-argument freeze and E3160 are gone.
  Fix: send or capture a `clone()` when the program still needs the value, or stop reading it after the
  send.
- A bare type name with more than one visible declaration is an error (E3063) rather than a silent pick.
  Fix: qualify it with its directory, `stdlib.` or `export.`, or rename one declaration.
- A hidden type is hidden at every place a type can be named, along with its fields and methods (E3008).
  Fix: export the declaration, or reach it through an exported function or interface.
- A function's parameter, return and `throws` types must be at least as visible as the function (E3167).
  Fix: raise the type to the function's visibility, or narrow the function to the type's.
- A function that declares `throws` must be able to throw (E3168).
  Fix: remove the `throws` clause, or throw from the body.
- Casting a literal to the type its destination already declares is an error (E3010).
  Fix: remove the cast.
- An array index must be the array's `ElementIndex` (a `String` index is refused), `count()` of an array is
  an `ElementIndex`, and several public stdlib aliases are merged into `ElementIndex`, `EntryCount`,
  `BytePos`, `Byte` and `NetworkPort`.
  Fix: index with an `ElementIndex` (cast with `as ElementIndex`), read a string through its views
  (`bytes()`, `codepoints()`, `utf16()`), and use the merged alias names.
- An or-pattern binding is refused on any case that does not bind it (E3129).
  Fix: give the case that disagrees its own arm, or rename the colliding binding.
- A typealias declared inside a type or extension is a nominal type, and a private ranged alias belongs to
  its file.
  Fix: cast values between the alias and another type (`x as Name`), and give an alias that other files use
  a visibility modifier.
- A path holding a NUL names no file, and a NUL in a subprocess's program, argument, working directory,
  environment or redirect path refuses the spawn with `spawnFailed`; a host holding a NUL, or an empty host,
  is `resolveFailed`.
  Fix: do not pass NUL or empty strings; handle `spawnFailed` and `resolveFailed`.
- E3099, E3105 and E3160 are removed.
  Fix: delete any reference to these codes from scripts, tests and documentation that match on them.

### Added

- A debugger, on x64-windows, x64-linux, arm64-linux and arm64-macos. `maxon debug` runs a program under
  it, interactively or from a batch of commands: breakpoints by line, function or address, with
  conditions; stepping; pausing; locals, expressions and backtraces; every green thread, which can be
  listed, inspected and held; and the program's trace events beside its stops. It attaches from outside
  the program, so nothing is built into a program to make it debuggable beyond its `.mxdbg` sidecar.
- `maxon dap-server`, a Debug Adapter Protocol server over stdio, which the VS Code extension debugs
  programs and individual tests through. `maxon test --list --build` builds a project's tests and names
  each test, so a single test can be debugged.
- Thirteen `debug_*` MCP tools that drive the same debugger, and `maxon mcp-server --http`, an HTTP
  transport on loopback with sessions.
- Generic functions: `function f(x T) uses T where T is Equatable`, with `T` inferred from the arguments.
  Integers, floats, `String` and `bool` are `Equatable` and `Comparable`.
- Subtype aliases: `typealias X = int(range) implements Parent` widens to its ancestors with no cast,
  while siblings are refused and narrowing needs one.
- Program-wide defaults: a top-level `default Key = expression` that any thread reads with
  `Key.current()` and replaces with `Key.register(x)`, for a service reached through an interface or for
  an immutable value. `I.handle` is a handle to any running service whose type implements interface `I`.
- `SharedValue`, a value every thread reads lock-free and a writer replaces whole.
- `Log`, a structured logger modelled on Go's `log/slog`: levels, typed attributes, groups, and text and
  JSON handlers. A program logs with its first call.
- `HttpServer`, an HTTP/1.1 server on the green-thread scheduler. `HttpClient` decodes chunked responses,
  answers a closed set of status codes, and takes a whole-exchange timeout and an optional body cap;
  `TcpClient.connect` takes a deadline.
- `Random`, drawing from the operating system's cryptographic source on every target. `File.createText`,
  which refuses a file that already exists; file errors tell a busy file, a denied access and an existing
  file apart. `WallClock.nowUnixNanos`, RFC 3339 formatting and `CivilDate`.
- An enum or union that declares `implements` widens into that interface wherever a `type` would.
- A record whose fields are all `let` and together fit 64 bits — narrow unsigned ranges, `bits(n)` and
  `bool` — is stored as one machine word, with no allocation.
- Closures may be returned, stored in fields and containers, and passed to `async`; captured interface
  values and nested captures work.
- A union payload may be a float.
- A record holding a value at an interface type can be cloned.
- `maxon init`, which scaffolds a project.
- `__Builtins.scavengeMemory()`, which returns freed memory to the operating system, and builtins that
  attribute the live heap and allocation churn by type.

### Changed

- Projects, task files and tests have their own extensions. A `<name>.maxproj` file marks a project and
  describes its builds, replacing `build.maxon`; `maxon build <target>` runs one of its targets. A
  `<name>.maxtasks` file holds tasks, which `maxon run <task>` runs. Test files are `<name>.maxtest`.
- `maxon run <file>` is now `maxon execute <file>`. `maxon <file>.maxon` and `#!/usr/bin/env maxon` are
  unchanged.
- Every command-line option is long-form: `-o` is `--output=` and `-t` is `--filter=`. An option given to
  a command that does not take it is refused, and so is a bad `--log=` value.
- `maxon test --filter=` may be repeated, and each pattern must match a test.
- `Runtime.yield()` and `Runtime.processorCount()` are `Scheduler.yield()` and
  `Scheduler.processorCount()`.
- The trace-key recorder that was `Log` is `TraceCapture`.
- Arguments to an `async` call or a service message, and the managed locals a closure captures, are
  moved; reading one afterwards is a compile error. The `let`-argument freeze and E3160 are gone.
- A bare type name with more than one visible declaration is an error (E3063) rather than a silent pick;
  qualify it with its directory, `stdlib.` or `export.`. A file's own declaration wins.
- A hidden type is hidden at every place a type can be named, along with its fields and methods.
- A function's parameter, return and `throws` types must be at least as visible as the function (E3167).
- A function that declares `throws` must be able to throw (E3168).
- Inside a `test` body, a throwing call or `await` needs no `try`.
- Casting a literal to the type its destination already declares is an error (E3010).
- An array index must be the array's `ElementIndex`; a `String` index is refused. Array `count()` is an
  `ElementIndex`. Several public stdlib aliases were merged into `ElementIndex`, `EntryCount`, `BytePos`,
  `Byte` and `NetworkPort`.
- An or-pattern binding is refused on any case that does not bind it (E3129).
- A typealias declared inside a type or extension is a nominal type, and a private ranged alias belongs
  to its file.
- A full-range unsigned value such as `u64.max` passes range checks; an unsigned subtraction is refused
  only when it borrows.
- The language server checks a document against its whole project, so it reports what a build would.
  Hover and go-to-definition reach other files and the standard library, a window may hold several
  projects, and the server reports when it is loading one.
- A self-compile's peak memory is roughly halved.
- On Windows, program arguments, environment variables, file and directory names, the working directory,
  the executable's path and shared-memory names are UTF-8 for any Unicode text, and a child's arguments,
  environment and working directory reach it as the characters they spell. A non-ASCII host name resolves
  through its Unicode form.
- A duplicate declaration across files is reported on the same file on every host: the one whose path
  sorts later byte by byte, and a free function rather than the method it collides with.
- A path holding a NUL names no file, a NUL in a subprocess's program, argument, working directory,
  environment or redirect path refuses the spawn with `spawnFailed`, and a host holding a NUL, or an empty
  host, is `resolveFailed`.
- A program started with its standard input, output or error closed has them opened on the null device.

### Fixed

- Bytes written to a subprocess's standard input were cut at the first NUL.
- `Subprocess.run` hung when the child wrote more than a pipe holds before reading its input, and its
  timeout did not fire.
- On Windows, concurrently started children inherited each other's pipe ends, so a child's output did
  not end until an unrelated child exited.
- A subprocess whose pipe could not be created was started without it on macOS, and on Windows the
  failure reported an unrelated error.
- A failed subprocess start could close another file's descriptor, and a released subprocess handle
  could release a process started after it.
- A failed call's error reason could be replaced by another's after the green thread moved to another
  operating-system thread.

- A variable passed to a parameter the callee reassigns — a module-level `var`, a field, or a field
  reached through a chain — was not updated.
- Programs with a `bool` global and green threads crashed at startup on arm64.
- A slot in use could be handed out twice under load on arm64, corrupting memory.
- A record of narrow immutable fields spawned as a service crashed at shutdown.
- A value moved in a match arm that ends `and fallthrough` leaked when the match entered the next arm
  directly.
- A promise read out of a temporary container, or consumed twice from a field, crashed instead of being
  kept alive or refused.
- A generic service could hand its own state to a caller, and a fresh container over `T` returned from
  one was wrongly refused.
- A generic method storing a type-parameter value taken by reference was refused, or miscompiled.
- Managed globals were freed before a green-thread program's last handlers ran.
- A dropped coroutine that went on to wait on a socket hung the program.
- On arm64-linux, signal handlers ran with an undefined mask and signal stacks could overflow; writes and
  waits interrupted by a signal failed; a child killed by a signal was not reported as signalled.
- A timed-out subprocess left its children running.
- On Windows, a subprocess started by name could resolve to a file Windows cannot run, such as the
  extensionless script beside `npm.cmd`.
- A range check on an alias declared inside a type or extension was skipped.
- Every runtime abort now prints its reason, and a `wasm32-wasi` panic prints its trace.
- An undefined function reached through `try`, `await`, a capture or `for … in` reports E3004 at the
  call instead of an unrelated error.

### Removed

- `build.maxon`, `*.test.maxon` as test files, and the `-o`, `-t`, `--compiler`, `--version`, `-V`,
  `--help` and `-h` spellings.
- E3099, E3105 and E3160.

## 0.3.1 — 2026-09-18

### Fixed

- `maxon run` and a path-less `maxon build` refused to run anything on a host whose home directory
  cannot be written, rather than using the next cache directory in the list. A container started with
  a numeric user that has no account entry is the common way to meet this: the home directory is the
  filesystem root, nothing can be created under it, and every program was refused. A run now keeps to
  the same order as before and takes the first directory it can actually create.
- The refusal, when no directory at all can be created, names every variable the host consults
  instead of quoting whichever one it stopped on.
- The Docker images could not run a program as any user without an account entry, which is both
  variants' documented use. They name a writable temporary directory now.

### Changed

- `maxon cache` marks as in use the directory a run will actually fill, and where no directory can be
  created it says so instead of marking nothing. Reporting the cache now creates that directory if it
  is absent, which is what the next run would have done.

## 0.3.0 — 2026-09-17

### Breaking changes

- A `let` argument to a service message is lent rather than moved, and a write reaching a lent graph
  through another path is refused (E3160).
  Fix: write through a `clone()`, or send a `var`, a temporary or a literal, which still move. (0.4.0
  replaces lending with moves for every argument.)
- A callee that writes a field of its parameter is refused at the call when the caller's binding is a
  `let`.
  Fix: declare the caller's binding `var`, or pass a `clone()`.
- A handler over a combined error that carries a boxed member must match the error exactly once (E3161).
  Fix: match the error once and bind in its arms whatever the rest of the handler needs.
- `HttpClient` refuses any scheme but `http` before it connects, with `HttpError.unsupportedScheme`; an
  `https` URL was sent as plaintext to port 80 before.
  Fix: use an `http` URL (the client has no TLS), and handle `unsupportedScheme`.
- A missing executable is `SubprocessError.executableNotFound` on every operating system, and a working
  directory that does not exist now fails the spawn where Linux ignored it.
  Fix: handle `executableNotFound` where the program handled `spawnFailed` for a missing program, and pass
  an existing working directory or none.
- A build manifest's `debug_info` is honoured, a manifest build takes the tree lock and applies the same
  build-option refusals a command-line build does, and a malformed manifest field (a non-string `version`
  or source, a define with no `=`, a non-array `defines`) is refused.
  Fix: correct the field the error names (`sources` and `defines` are lists of strings, a define is
  `name=value`, `version` is a dotted string), and set `debug_info` to what the build should have; see
  Describing a build in the CLI reference.
- `optimize` in a build manifest is removed.
  Fix: delete it.

### Added

- `maxon cache`, which reports what the run cache holds on this host and which root the next run will
  fill, and `maxon cache clear`, which empties it. The cache moved out of the host's scratch area,
  where a temporary-file reaper could sweep it mid-session, into `<home>/.maxon/cache` beside the
  compiler an install puts there.
- `Directory.delete`, which removes an empty directory and tells `notFound`, `notEmpty` and
  `deleteFailed` apart.
- `Runtime.processorCount()`, the number of processors the scheduler runs green threads on.
- `Json.quote`, the JSON string escape three places in the standard library and the tooling each had
  a private copy of.
- Two worked examples — `maxgrep`, a parallel grep, and `msort`, a parallel merge sort — each beside
  a tour that reads it.
- A complete reference on maxon.dev: the language, the standard library, the command line and every
  diagnostic, generated from the sources the compiler itself is checked against.

### Changed

- The compiler lexes and parses over a worker pool rather than one thread. On its own source that
  stage spent 7.3 seconds on one processor of sixteen before the change.
- A `let` argument to a service message is LENT rather than moved. The sender keeps its reference and
  goes on reading the value after the send, where the only way to keep reading one was to clone it;
  `var` arguments, temporaries and literals still move. A lent graph is read-only while the service
  can see it, and a write reaching it through another path is refused (E3160).
- A value held at an interface type crosses a message — as a spawn argument, a message parameter or a
  reply.
- A record a callee builds crosses a service boundary as freshly owned, whether it is returned from a
  local it filled or produced by a qualified, static or `try`-guarded call. The proof followed one hop
  and recognised one spelling before.
- A struct-literal field initializer and a field assignment widen a concrete value into an
  interface-typed field, as a call argument already did.
- A closure written at an argument whose parameter is declared with a function type takes its
  parameter types from that declaration, so a comparator passed to `sort` needs no annotations. That
  offer was made at one position only.
- `match` accepts or-arms over a combined error — an awaited reply's own errors merged with
  `ServiceError.stopped`, or a block try's handler over several error types. A handler that binds a
  combined error carrying a boxed member must match it exactly once (E3161), which the release model
  had left unsound in both directions.
- A callee that writes a FIELD of its parameter earns E3019 at the call. `bump(a)` with `bump` doing
  `b.n = 99` compiled and wrote through a binding the caller had declared immutable; a method writing
  its own receiver stays legal, and so does a callee that only calls such a method.
- A `Vector` held inside an element type no longer makes the containing `Array` uncloneable.
- `HttpClient` refuses any scheme but `http` before it connects, rather than sending an `https` URL as
  plaintext to port 80.
- A missing executable is `executableNotFound` on every operating system, and a failed spawn names
  which step failed — stream setup, working directory or launch. A working directory that does not
  exist was silently ignored on Linux.
- A `build.maxon` manifest's `debug_info` is honoured; it was written and read by nothing. A manifest
  build now takes the tree lock and applies the same build-option refusals a command-line build does,
  and malformed manifest fields — a non-string version or source, a define with no `=`, a non-array
  `defines` — are refused rather than silently dropped.
- `maxon build` with no path reports one line about its build runner instead of that runner's own
  compile chatter.

### Fixed

- A `Map` or `Set` under insert-and-remove churn degraded until every lookup probed the whole table,
  because a removed slot counted toward nothing. A thousand rounds over one map and one set took 8.07
  seconds; four thousand now take 87 milliseconds.
- `FilePath.parent()` of a path directly under a root answered an empty or drive-relative path
  instead of the root, so a walk upwards never stopped at the top — it began asking the filesystem
  about the working directory and getting plausible answers back. The parent of a root now throws
  `noParent`.
- A `spawn` or a send could stop the program reporting a second owner for a value that had one: the
  temporaries its arguments built were released after the ownership walk rather than before, and a
  reply's walk ran before the handler had released what it held.
- Reading a promise through an array cursor crashed the compiler when the reply carried a companion
  error type, and a program awaiting promises read that way stopped before its results were in.
- `SharedSegment.readWord`, `writeWord` and `copyOut` read and wrote past the end of the segment
  instead of throwing `outOfBounds`.
- On Windows, `maxon upgrade` and the one-line installer could fail when the calling shell's module
  path hid the host's own PowerShell modules.

### Removed

- `optimize` in a `build.maxon` manifest, which named optimization levels that do not exist.

## 0.2.2 — 2026-09-16

### Added

- `MAXON_PREEMPT=off`, which stops the scheduler taking a processor back from the green thread
  holding it, for a program whose result depends on a thread running uninterrupted. Unset or `on`
  preempts as before; any other value stops the program before `main` runs.

### Changed

- `maxon build`, and `maxon` with no arguments, open with the version line and a warning that Maxon
  is an early preview whose language, standard library and tools may change incompatibly between
  releases.
- A build reports how long the compile took, and no longer prints a line naming the executable
  format it wrote.
- The one-line installers make `maxon` work in the terminal that ran them rather than only in the
  next one. On macOS and Linux, an install whose `PATH` already holds a writable `~/.local/bin` or
  `~/bin` links the compiler there and edits no shell profile.

### Fixed

- A `StreamingSubprocess` handle kept after its child was released could drive the next child the
  runtime started in the same slot — waiting on it, reading its output, writing to its input. A
  copied `StreamingSubprocess` value reached this on its own, because each copy tracked release
  separately. A released handle is refused now.
- The sixty-fifth `runDetached` in a program's life failed, because a detached child never gave its
  runtime slot back.
- Releasing a `StreamingSubprocess` while another green thread collected it left the collector
  reading a slot holding no child, and could corrupt the poll records of unrelated sockets and
  pipes. Two green threads collecting one handle stopped with the error for two readers on one
  socket. Each of the three is a named stop of its own now.
- A socket closed and reopened while an operation was parked on it could take the previous socket's
  timeout, or wake a green thread that no longer owned it.
- Connecting to, or binding, an address written as a dotted quad parked the green thread for a name
  resolution that never ran.
- On Windows, a socket send or receive cancelled by its deadline after the kernel had already moved
  part of the buffer reported a timeout and no count, so a retried send went out twice and received
  bytes were consumed unseen. It reports what it moved, and the deadline is reported by the next
  call.
- On Windows, opening, connecting to and closing a socket counted as blocking kernel calls, so the
  scheduler could take a processor back during them, and Winsock was started up again on every
  connect.
- `Environment.inheritUpdating` and `Environment.custom` take an `EnvMap`, which the standard
  library did not export, so no caller could build the argument. It is public.
- A compiler rebuilding itself moved the running binary aside before compiling, so a compile error
  left the tree with no compiler to build the fix — and the move failed outright when another
  process, such as a language server, still ran the previous binary. The move happens only once the
  compile has succeeded, and a previous binary still in use is retired aside rather than deleted.
- On Windows, `maxon upgrade` ran the install script in a Windows PowerShell that inherited the
  caller's `PSModulePath`. Started from pwsh, that names another edition's modules ahead of this
  one's, and the script stopped with `The term 'Get-FileHash' is not recognized`. The child is
  handed this PowerShell's own module directory.

## 0.2.1 — 2026-09-15

### Fixed

- The compiler occasionally crashed partway through a build with `Range check failed: value outside
  typealias 'AllocCount'`.
- A green thread that started reading a socket while another was finishing a read of the same socket
  could wait forever, unreported by the deadlock detector. It now stops with the documented error for
  two readers on one socket, every time.
- On Windows, a socket receive or send that had already completed when its deadline passed or the
  socket closed reported a timeout: the bytes received were lost, and a retried send went out twice.

## 0.2.0 — 2026-09-14

### Breaking changes

- Mutating a value that a live `let` can still observe is refused, however the value was reached (through a
  call's result, a closure, an interface method or a union payload as well as a direct field); a write
  through a method or a field that could reach such a record is E3159.
  Fix: bind the value with `var`, or write to a `clone()`.

### Added

- One-line installers for macOS, Linux and Windows, which install the latest release into
  `~/.maxon`.
- `maxon upgrade`, which updates the install the running compiler belongs to.
- Container images at `ghcr.io/maxon-lang/maxon`, in `debian` and `distroless` variants for amd64
  and arm64.
- The Homebrew formula serves x64 and arm64 Linux as well as macOS.
- `maxon mcp-server`, a Model Context Protocol server exposing build, run, test, format, check, IR
  dumps and error-code lookup to AI tools.

### Changed

- A green thread that runs for 10 ms without waiting is preempted, including inside a loop that
  calls nothing, so one busy thread no longer holds up the others.
- Socket reads, accepting a connection, subprocess pipes and waiting for a child process park only
  the green thread that waits; none of them occupies an OS thread any more.
- `main` runs as a green thread whose stack grows as needed, and idle green threads give back stack
  they no longer use.
- Mutating a value that a live `let` can still observe is refused, however the value was reached —
  through a call's result, a closure, an interface method or a union payload as well as a direct
  field. A write through a method or a field that could reach such a record is a new error, E3159.
- Generated code is substantially faster: every function called from one place is inlined, and the
  optimizer gains value-range analysis, bounds-check elimination against loop limits, loop
  unswitching, jump threading and hot/cold code layout. `fannkuch-redux` runs in about 1.2× the time
  of the C reference, down from 5.4×.
- A stack trace names inlined functions as their own frames, and prints up to 100 frames, saying
  when it stops short.
- The compiler runs its per-function optimization passes and instruction selection in parallel.
- On Windows, a compiled program's file description is its own name; the "Built with Maxon" credit
  is in its Comments field.

### Fixed

- `maxon build` intermittently hung on macOS when a build manifest ran subprocesses.
- Deep recursion in `main` overflowed its stack at 1 MB on Windows.
- A function returning a tuple of two records could hand back a freed record.
- Passing a struct that holds a file or socket to an `async` call crashed the compiler.
- A fault on arm64 macOS with a corrupted stack hung instead of printing a trace, and a fault on a
  Windows green thread printed its report twice.
- `maxon run` failed in deeply nested directories on Windows.

## 0.1.1 — 2026-09-10

### Breaking changes

- The `--version` and `-V` flags are withdrawn in favour of `maxon version`, and the `--help` and `-h`
  flags in favour of `maxon help`.
  Fix: run `maxon version` and `maxon help [<command>]`.
- `Build.buildOne` in a build manifest is renamed `Build.build`.
  Fix: call `Build.build` with the same arguments.
- `maxon fmt` separates groups of declarations with one blank line at every nesting depth, so a file
  formatted by 0.1.0 is rewritten.
  Fix: run `maxon fmt` over the project and keep the result.
- On Linux and macOS, starting a program that cannot be found raises `SubprocessError.executableNotFound`
  instead of `spawnFailed`.
  Fix: handle `executableNotFound` where the program handled `spawnFailed` for a missing program.

### Added

- `maxon run`, which compiles a program and runs it in one step. A `.maxon` file may begin with a
  `#!` line and be run directly as a script.
- `maxon help`, and `maxon help <command>` for a single command. Running `maxon` with no arguments
  now lists the commands.
- `--define`, which sets a top-level `String` constant at build time.
- Build manifests can declare several named targets, and state the version of what they build.
- Compiled executables carry version metadata: a version resource on Windows, a source version on
  macOS, and a producer string on Linux.

### Changed

- `maxon version` replaces the `--version` and `-V` flags, and reports the commit and date the
  compiler was built from.
- `maxon help` replaces the `--help` and `-h` flags.
- `Build.buildOne` in a build manifest is renamed `Build.build`.
- `maxon fmt` separates groups of declarations with one blank line at every nesting depth, not only
  at the top level.
- On Linux and macOS, starting a program that cannot be found raises
  `SubprocessError.executableNotFound` instead of `spawnFailed`.

### Fixed

- Non-ASCII text displays correctly in a Windows console.
- A deadlocked program on Linux reports the deadlock instead of occasionally hanging.
- A default parameter value is filled in a global variable's initializer, not only inside a function.
- On Linux, a subprocess started by program name finds the program on `PATH`, and a file of that
  name in the working directory is never run in its place.

## 0.1.0 — 2026-09-08

The first release. One compiler, written in Maxon, that builds itself.

### Added

- Binaries for `x64-windows`, `x64-linux`, `arm64-macos` and `arm64-linux`, each built and tested
  on its own architecture.
- A Homebrew formula for macOS.
- A VS Code extension, on the Marketplace and Open VSX, with a language server providing
  diagnostics, hover, go-to-definition, completion, rename, symbols and formatting.
- `maxon build`, `fmt`, `test`, `spec-test` and `lsp-server`, and a build manifest written as a
  Maxon program rather than a configuration file.
