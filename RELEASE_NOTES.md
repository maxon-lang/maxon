# Release notes

What changed in each release of the Maxon compiler and standard library, newest first.

Maxon breaks compatibility whenever a change makes the language better ([why](https://maxon.dev/docs/getting-started/introduction/)).
The first build of a project with a new release lists the breaking changes since the release that last
built it, and the MCP `breaking_changes` tool answers the same.

A change that can break an existing project, script or workflow is listed under `### Breaking changes`,
one `- ` bullet each: the change, then an indented `Fix:` line saying how to put the project right.
`## Unreleased`, when present, holds the breaking changes of the release being prepared and takes the
release's version as its heading when the release is cut.

## Unreleased

### Breaking changes

- A `#` word is a directive only where the whole word is one: `#ifos(Windows)`, which 0.6.0 read as `#if os(Windows)`, is
  refused as the unknown directive `#ifos`, `E1009`, as is every other word that runs on past `#if`, `#else` or `#endif`,
  in a branch that the target leaves out too.
  Fix: put a space after the directive: `#if os(Windows)`.
- A type's members share one namespace. A `static let` and a field or instance method, a case and an instance
  method, a field and an extension method (static or instance), and a nested typealias and a field, method,
  static function or static let of the same name conflict (`E3006`). The rule includes extensions in another
  module and names the compiler reserves for the type. A case cannot take the name of a `hash` or `equals`
  method the compiler grants to its enum or to a union's companion enum.
  Fix: rename one member and update its uses. For example, keep the case `Listing.entry`, rename the method
  to `entryNumber`, and change its calls to `value.entryNumber()` or `Listing.entryNumber(value)`.
- A closure with neither `returns` nor an expected function type widens a bare number to the unnamed type of its family,
  including inside tuples, arrays and maps. After `let f = function() gives 0.5`, passing `f()` to a parameter of
  type `Ratio` or `f` to one of type `function() returns Ratio` is `E3005`. A result such as `1 if c else 2` also
  loses its narrow integer range.
  Fix: write `function() returns Ratio gives 0.5` or pass the closure directly where its function type is expected,
  as in `runR(function() gives 0.5)`.
- A static let of a generic type whose closure names the type's parameters only by a static call, on a typealias of the type
  at its own parameters (`function() gives Me.name()`, `Me` being `Wrapper with T`), through `Self`, or of one of the type's
  static functions by its bare name, is one value for each instance. Reading it through the type's own name, `Wrapper.v`, is
  `E2056`. 0.6.0 compiled such a program where the call read no parameter.
  Fix: read it through a typealias of an instance: `typealias Names = Wrapper with String`, then `Names.v`.
- A static function and a `static let` of one name in one type are refused: the second is `E3006` at its name, whether
  both are in the type's body or an `extension` adds the static function. Where extensions of two modules add the two, a
  module that uses the name and sees both gets `E3942`. 0.6.0 compiled these programs. Where the type's body declared the
  `static let`, `Type.name`, called or read, found it, and `Self.name(...)` or a bare `name(...)` inside the type called the
  static function. Where extensions of two modules added the two, a read of `Type.name` found the `static let` and a call
  of it the static function.
  Fix: give one of the two another name.
- Only a `service` implements `Ends`. A `type`, `enum` or `union` that implements it, or that implements an interface
  extending it, in its declaration or an extension, is `E3998`. 0.6.0 compiled these programs, and nothing called the
  `finish` of such a value.
  Fix: declare a `service` where the value is the state of one. Else remove `Ends` from `implements`; where the value has
  something to end, make the method that ends it a destructor (`destructs self`, on a `type` or a `union`) and call it on
  each value.
- A closure that a `let`, a `static let`, a default or a raw value holds is held to two rules of a function's body:
  an integer literal above `i64.max` bound to a `let` that no use admits is `E2011`, and a value of another brand stored
  into a `var` that took its brand from another `var` is `E3005`. 0.6.0 compiled some of these programs.
  Fix: give the literal its type, `let big = 18446744073709551615 as <alias>`; re-brand the value with `as`.
- A type written `Owner.member` in the surface of an `export` or `public` declaration, such as
  `export function draw(rows Holder.Rows)`, is `E3167` where the owner, the typealias it names or a type in that typealias's
  target is less visible than the declaration, as a plain name there is. So is the `handle` of a less visible service of
  another module, and so is an `export` or `public` field that only its default types, `export var items = Plain.create(0)`,
  where the default's type or the typealias it is spelled through is less visible than the field, as the same `let` and the
  same field written `as Plain` were already. So are an `export` or `public` typealias that an extension declares over a less
  visible type, `extension Shown` with `export typealias Rows = Array with Plain`, as one in the body of `Shown` was already,
  and a constant whose closure writes such an `Owner.member` or a less visible typealias,
  `export let count = function(p Holder.Rows) gives p.count()`. 0.6.0 compiled these programs. The result of a function stays free.
  Fix: raise the type that the message names to the declaration's visibility, or narrow the declaration.
- A constant or a raw value that depends on itself through code that its value runs is `E2012`: through the literal of a
  literal factory (`static function create(n Integer) returns Self` with `return Self{c: n if n > 0 else m.c}`, called by
  `let m = Meta.create(1)`), an operator or an `init` that a type defines, a function that one of these calls, or a default that
  is left out. Every read in that code counts, one in an arm that no run takes or in the body of a closure too, and so does a
  cycle that nothing reads. In the body of an operator, an `init` and a function they call, every function that is named
  counts, called or not, what a closure calls among them, and a method that generic code calls through a bound. 0.6.0 compiled these programs: they ran where no run met the cycle, and overflowed the stack where
  one did.
  Fix: pass the value as an argument, or write it in a constant that the cycle does not read.
- `Array.awaitAny` and `Slots.awaitAny` take `mutates self`. Each promise has room for one waiter. Two coroutines
  waiting on the same collection could panic in 0.6.0.
  Fix: declare the collection with `var` or mark the parameter or receiver `mutates`. Wait from one coroutine at a time.
- A use that takes a constant (a `let` bound to a literal of bare numbers) at another type, such as `counted(a)` for a
  parameter of `Array with Count`, is `E3005` in a closure that changes the constant it captured, by a `mutates self`
  method, a `mutates` argument or a closure inside it, and in a closure inside that one. 0.6.0 compiled these programs,
  and the use built the literal again, without the change.
  Fix: give the constant its type where it is declared, `let a = [1, 2, 3] as Numbers`; give a use that takes the value
  `a.clone()`, and what the constant is joined or compared with there the type too.
- A method with type parameters of its own (`function stop() uses X returns Code`) meets no requirement of an interface:
  a conformance that names one is `E3016`, whether the type declares the method or an extension of an interface adds it.
  0.6.0 compiled such a conformance where no call reached the method through the interface, and failed to build the
  program where one did.
  Fix: give the method that meets the requirement no type parameter of its own.
- An argument of a call, or its receiver, that takes or changes what the argument of a `lazy` parameter of the same call reads
  is `E3983` however deep it does so: in a call nested in it (`log.debug("{names.count()}", attrs: attrsOf(names))` with a
  `consumes` or `mutates` parameter), a branch, a fallback, an interpolation or a closure that is called there. So is a change
  of what a `let` that the lazy argument reads was lent from, and a lazy argument that itself calls a function value whose
  type `mutates captures`. 0.6.0 compiled these programs, and the lazy argument read what was moved or freed, or the value
  after the change.
  Fix: bind the lazy argument's value with `let` before the call, and pass the name.
- A message of a generic service that throws an error built over the service's type parameter (`throws Failed with T`) is
  judged at each `spawn`, at the instance it starts, as its reply is: an error that cannot cross back to the sender, one
  that holds a promise or a function value, is `E3140` at the spawn. 0.6.0 compiled these programs, and the error carried
  to the sender what belongs to the service's thread.
  Fix: take what cannot cross out of the error, and give the value it is derived from.
- A `spawn` in generic code judges the state of a generic service at the instance it starts, as a `spawn` in code with no
  type parameters does: a state that holds a promise there is `E3216`, and one that cannot be dropped, of a service that
  does not implement `Ends`, is `E3956`. 0.6.0 compiled a state that holds a promise so, one that the service makes from a
  source it is given (`Source with T`) and keeps, and the promise stayed in the service with its coroutine on the thread
  of one message.
  Fix: await the coroutine in the message that starts it, and keep its result.
- A method of a library type that the library does not mark `public` meets no requirement of an interface in a conformance that
  a program declares (`extension StreamReader implements Fills`, where `Fills` requires `fill`): the program cannot name the
  method, which does not exist for it, so the conformance is `E3016`, whose message says that the type has a method of that
  name which its module does not export. 0.6.0 compiled it and ran the library's method.
  Fix: declare the method in the extension. An extension may now give a library type a method of that name.
- An `async` call that passes a `let` parameter a view that a call lends (`async look(shelf.view())`) lends the coroutine
  what the view comes from, the receiver or the argument that holds it, as well as what it borrows: changing it before the
  await is `E3943`. Such a program compiled, and its coroutine read whatever view was there by the time it read.
  Fix: change it after the await, or bind the view to a local first and pass the local.

- A cast out of an interface value (`try h as Box with Halver`) fails with `CastError.otherType` for a value of a generic type
  over another interface of the same name, another instance of one interface (`Source with Count` for `Source with String`),
  another function typealias of the same shape, a function type that mutates its captures for one that does not, or another
  module's float typealias of the same name and range. 0.6.0 took each for the type that the cast names, and read a number as a
  text where the two hold such values.
  Fix: cast to the type the value was made with, in one more `try ... as` where it may be of either.
- A value put in the interfaces of two modules that share a name, the extensions of two such interfaces by one module, and a generic
  function given an integer or a float typealias of one name and range by two modules that each declare the conformance that it
  calls, each run the method of their own. So does a value that two modules put in an interface value that holds a method's result
  at an interface (`Bag with (Integer, Cursor with Integer)`), where each declares the result's conformance to it. In 0.6.0 the
  second of the two ran the first's, or crashed. A generic function that puts a value in such an interface value runs, for a
  result whose type names its type parameter (`Reader with T`), the method of the conformance that its caller gave the
  parameter. 0.6.0 ran the one that the function's own module sees.
  Fix: where a program counted on the first one's method, call that one.
- Generic code that puts a value in an interface value whose associated type is held at an interface (`Maker with T` in a
  `Bag with (Cursor with String)`) is refused at an instance where the result held there does not cross between threads: `E3919`
  where its type holds a promise, `E3217` where it holds an OS handle. The same code written without a type parameter was
  refused already, and 0.6.0 compiled these. What is judged is the type, so a sound program, whose result could hold a promise
  and never does, is refused too.
  Fix: bind the type parameter to a type that holds no promise, or call the method on the value itself, without the interface
  value. The message names the use that binds the type parameter, or says that no type argument helps, where the generic code
  writes the promise itself.
- A closure in generic code gives the right value where its result holds a value of the type parameter in a tuple
  (`function() gives (kept.clone(), n)`) and the parameter is a number or a record of numbers. 0.6.0 compiled these programs, and
  the caller read wrong words.
  Fix: none is needed.
- A static `let` of a generic type whose value reads, through `Self.` or through a typealias over the type's
  parameters, a static that each instance has, is itself one per instance, as one that reads it by its bare name is.
  Reading it through the type itself, as `Box.held`, is `E2056`. 0.6.0 compiled these programs where the value needed no
  type argument.
  Fix: read it through an instance, as `Items.held` after `typealias Items = Box with ...`.
- The await of a function that returns a managed place `borrowed` (`await async pick(tags)`) gives the borrowed place that the
  call without `async` gives, held to the same lenders: a change of `tags` while the place is still read is `E3186`, and moving
  the place into an owner is `E3900` or `E3901`. In 0.6.0 whoever awaited the promise dropped a value that still had its owner, so such
  a program compiled, and read or freed memory that was freed.
  Fix: change `tags` after the last use of the place, or copy the place, as `(await async pick(tags)).clone()`.
- The promise of such a call is tied to its scope whatever the call was given (`E3212`): it is awaited or cancelled in the
  function that started it, never returned, stored or passed on, and its variable is given no other promise. 0.6.0 tied it only
  where the call was lent something.
  Fix: start a function that returns a value of its own, `return tags.clone()` in one that `returns Tags`, and give each
  promise a variable of its own.
- The promise of such a call is not bound where the call lends its result from a value that the statement makes
  (`let p = async pick(makeTags())`): it is `E3927`, as `let got = pick(makeTags())` is. 0.6.0 compiled it.
  Fix: bind the value to a variable first, or read the place in the statement that starts the call, as
  `(await async pick(makeTags())).count()`.
- The variable of a promise whose `async` call was lent anything is not passed to a `mutates` parameter, `exchange` among them
  (`E3212`): what it took out of the variable could leave the scope of what the coroutine reads. 0.6.0 compiled these programs.
  Fix: await or cancel the promise in the variable, and give the other promise a variable of its own.
- A key of a table that is stored, by any door, through a method that lends a place in a value that holds the table's owner inside it
  (`w.keys().push(k)`, where `w` holds the owner whose array `keys()` lends), or through a requirement on a value of a type
  parameter or an interface (`s.lent().push(k)`), is `E3057`, whatever the key: the call does not name the owner, so nothing
  proves that the key is one of its table's. So is a table replaced through such a call where the owner may hold keys of it
  elsewhere, and a table indexed by a key that is read through such a call. These programs compiled, and a key that was not the
  table's read past its end.
  Fix: store the key through the owner by name (`w.owner.kids.push(k)`), in a method of the holder that takes the key
  (`function addKid(mutates self, k NodeKey)`), or by a requirement that takes the key, which the owner meets with
  `try self.nodes.check(k)`. Index the table by a key that is read so with `try t.check(k)`.
- A key of a table that is stored through a method of a value that has a field of an interface type (`c.through().push(k)`, which lends
  what a requirement of `c.held` does) is `E3057`: the interface value may hold the owner of the table.
  Fix: add a requirement that takes the key to the interface, which the owner meets with `try self.nodes.check(k)`, and call it
  (`c.held.addKid(k)`).
- A generic function that stores a value of its type parameter through a requirement's lend (`exchange(s.slot(), value: v)`) is
  `E3057` where a call runs it with a type that holds a key and with an owner of a table of that key. The error is at the store,
  and names the types and the call.
  Fix: call a requirement that takes the value in place of the one that lends, whose method stores only keys it has checked.
- A table indexed by a key that comes from the variable of a `for` over a cursor, where the cursor holds an owner of a table of that key or
  `createIterator()` makes it, is `E3057`: the key may be of the cursor's own table.
  Fix: convert the key with `try t.check(k)` before it indexes the table.
- On Windows, `Directory.list` returns an empty array for an empty drive root even when Windows supplies no dot
  entries. In 0.6.0 it threw `DirectoryListError.notFound` in that case.
  Fix: check `isEmpty()` on the returned array to detect an empty root.
- Where the branches of a conditional, the arms of a `match`, or a call and the `otherwise` value of its `try` are arrays
  of bare numbers of different ranges, only a literal, or a `let` bound to one, is built as the joined array. A variable,
  an element of a tuple or a call's result of another range there is `E2028`, `E3005` or `E3059`. 0.6.0 compiled these
  programs, and gave wrong elements where one array held its elements in a byte and the other in a word, as it did for two
  literals (`[1, 2] if c else [300]` read `513`).
  Fix: give every value one written element type, as `Nums from [300]` does beside a variable made as
  `Nums from [1, 2]`.
- A `try` that covers nothing that can fail is refused (`E3944`) in the value of a constant or of a static `let` too, and in a
  raw value. 0.6.0 compiled `let Two = (try 5 mod 3 otherwise 8) as Tag`.
  Fix: remove the `try` and its handler, as `maxon fix` does.
- A `try` that covers only a cast of a constant to a float alias that holds it, as `try 0.5 as Ratio otherwise 0.0`, is
  `E3944`: such a cast cannot fail, as a cast of an integer constant to an integer alias cannot, and is now written without
  `try`. A constant here is a literal, a `let` of one, arithmetic over them or an integer constant. 0.6.0 compiled these
  programs, and refused the cast with no `try` (`E3057`).
  Fix: remove the `try` and its handler, as `maxon fix` does.
- A service declares no message (an `export` or `public` instance method) named `stopped`, `notifyStopped`, `post`,
  `mostQueued` or `isStopRequested` (`E3973`). Each names a built-in method of every handle, which a call through a handle
  finds in place of the message; `isStopRequested()` is new, and says whether a service was asked to stop. 0.6.0 compiled
  these programs.
  Fix: rename the message, and the interface requirement it meets where it meets one.

- `__DebugStream.nameId("name")` is an `int(0 to 65535)` whose value the check does not know, no longer the constant id: the
  ids number the names of the whole program, so a module's errors changed with the names another module wrote. A program
  that used the id where only some ids fit, as in `id as Small` or a `returns` of a narrower type, is `E3057`. A program of
  more than 65534 names, or a name of more than 65535 bytes, is `E9000`.
  Fix: give the value a type that holds `int(0 to 65535)`, or convert it with `try`.
- A method that returns a borrowed place lends it to be changed only where the place's type is the declared result's,
  as a `mutates` argument's must be. A method with a read-only receiver that returns a place of another type (an `int`
  field as a `float`, a range as another typealias, a subtype as its parent, a byte of an array as a wider `int`) gives
  the converted value, to be read only, and changing it is `E2013`. A `mutates self` method that returns one is `E3926`.
  A method that lends on what a method of the first kind gives is `E3926` where it passes a literal to a parameter that
  method may return (`return self.pick(5)`), since what is returned may then be the literal.
  0.6.0 compiled these programs: a read could give the wrong bits, and a write could put a value outside the field's
  range or type into it.
  Fix: declare the result with the place's type; or, to change a value of the other type, change the field or element
  itself.
- The variable of a `for mutates` is an element of the array it walks. A call that passes it `mutates` beside the array, or
  beside anything that holds the array, is `E3186`; so is a change through it while a `let` bound in the body to an element
  of the array is still used, or in an inner `for` over the same array; and while a coroutine started in the body has what
  holds the array, a change through it is `E3943` or `E3102`. 0.6.0 compiled these programs, and some read freed memory.
  Fix: read what the call needs into a `let` before the loop, or pass a copy with `.clone()`; change the element after the
  last use of the `let`; walk the array in a loop of its own first, keep what it gives in a `var`, and change the elements
  in the `for mutates` after it; await the coroutine before changing the element.
- A function whose result can hold a `Reply` through a type that its file declares after the function, or that another
  file of its module declares, is `E3222`, as one whose type stands before it is. 0.6.0 compiled it.
  Fix: keep the `Reply` in the service's state, a container or a message argument, and answer it where it is held.
- A change through a place that a method or a collection's `get` lends (assigning through it, passing it `mutates`,
  calling a `mutates self` method or a function value that mutates its captures on it, through any chain of such calls) is
  a change of the receiver. While a `let` or `var` bound to what the receiver lends is still used, or a `for`, a `match`,
  an argument, an operand, a part of a string, the target of an assignment or a value that holds a borrow holds the
  receiver, it is `E3186`, and while a coroutine has the receiver it is `E3943` or `E3102`. A lent place passed `mutates`
  to an `async` call lends the coroutine the receiver (using it before the await is `E3102`), and is `E2015` where that
  receiver is not a local `var` or a `mutates` parameter (or a field of one) or the place is an element of a collection.
  The argument of a lazy parameter may not change a place through what it lends (`E3983`). 0.6.0 compiled these programs,
  and many read or wrote freed memory.
  Fix: change after the last use of what is lent, or keep a copy of it with `.clone()`; walk a copy; compute into a variable
  a value that changes the receiver of the place it is assigned to (`let n = exchange(vm.threadAt(t).regs, ...)`, then
  `vm.regs = n`); await the coroutine before using the receiver; give an `async` call a local `var`; bind a lazy argument's
  value with `let` before the call.
- A change through a place that a method or a collection's `get` lends, or through the variable of a `for mutates` or a
  parallel loop, ends what the compiler knows of the receiver or the collection it lies in: an index, a key of a table or an
  arithmetic operation that was proven before the change needs its proof again (`E3057`), also after a call of a function
  that makes such a change to its parameter, or replaces a table of its parameter or its receiver by a tuple assignment. A key stored in a part of a table's owner through a `try`, through such a
  variable or by a method of a generic type is proven as any store is (`E3057`). 0.6.0 compiled these programs, and an access
  could read past the end of its array.
  Fix: test again after the change (`if i < t.xs.count()`), read with `try ... otherwise`, or convert the key with
  `try t.nodes.check(k)`; or read what the change does not touch before it.
- Generic code that puts a value of its type parameter in an interface value is `E3005` at an instance whose type argument
  is an interface value of another interface, one that extends it (`T implements Loud` given a `Loud` value and put in a
  `Named`): an interface value converts to no other interface. 0.6.0 compiled these programs, and a call through the value
  could run another method of what it held.
  The same is `E3005` where 0.6.0 ran the right method: a type parameter bounded by an interface at a binding
  (`T implements Source with Int`), given a value of one that extends it at that binding and put in a bare `Source`.
  Fix: give the generic code the value as its own type, before it is put in an interface value; or, where the interface
  the value is put in declares no type parameter, bound the type parameter by that interface and give it a value of it.
- A method that an extension of an interface adds, called through a bound on a frozen value, is `E3017` where it takes its
  receiver as `mutates` or `consumes`, gives a `Self`, or takes `Self` otherwise than as a `let` parameter. 0.6.0 compiled
  these programs, which crashed where the method read `self`.
  Fix: give the generic code an owned value (`thaw(...)`), or make the method read its receiver and take `Self` only as a
  `let` parameter.
- An interpolation of a value whose `toString` takes `mutates self` is judged as the written call `{x.toString()}` is: it
  is `E2013` on a `let`, a `let` parameter or a temporary, `E3197` on a frozen value, and `E3186` where an earlier part of
  the string, a borrow or a loop holds what it changes. 0.6.0 compiled these programs and changed the value, or read
  freed memory.
  Fix: interpolate a `var`, take the parameter as `mutates`, or declare `toString` with no receiver convention.
- An interpolation of a value whose `toString` takes `consumes self`, or its format as `mutates` or `sets`, is `E3187`,
  and so is a comparison whose `equals` or `compare`, required by an interface of the program's, takes its receiver or
  its operand as anything but `let`. 0.6.0 compiled these programs: they changed a `let`, freed a value twice or read
  freed memory.
  Fix: declare no convention, or write the call, `a.equals(b)`, which is judged as any call is.
- `resize(n)` on an array that holds keys of a table beside it, in the record that owns both, is `E3057`: it fills the array
  with zeros, keys that the table never gave. 0.6.0 compiled these programs, and an access by such a key read past the table.
  Fix: shorten the array with `truncate(n)`, or push keys that the table gave.
- A number written where the owner of a table holds keys of it (`t.kids.push(0)`, `t.kids = [0, 1]`, `t.root = Option.some(9)`)
  is proven to be one of the table's as any stored key is, and is `E3057` where the table is not known to have the element.
  0.6.0 compiled these programs, and an access by such a key read past the table.
  Fix: store the key that the table's `push` gave, or convert the number with `try t.items.check(n)`.
- A table that a method of its owner lends is the owner's table: giving it to `exchange` or to a function that may replace it
  (`exchange(t.table(), value: Nodes.create())`) is `E3057` where the owner holds keys of it elsewhere, as giving `t.nodes` is.
  0.6.0 compiled these programs, and an access by such a key read past the new table.
  Fix: replace the owner whole, with a value made from its parts.
- An element read at an index that a `var` holds (`xs.get(i)`) is another element once `i` changes, also where the same
  expression or a later part of its statement changes it (`let k = xs.get(i).nodes.push(next(i))`, `xs.get(i).n = next(i)`):
  what was known of the element that the code read proves nothing of the one it names afterwards, and an access that rested on
  it is `E3057`. 0.6.0 compiled these programs, and the access could read past the end.
  Fix: change the index in a statement of its own, or check the access with `try`.
- `Type from "text"` where the type's `init` takes a parameter of another type than `String` is `E3005`. 0.6.0 compiled
  these programs, and `init` was given the address of the text as its value.
  Fix: declare `static function init(value String) returns Self`, and make the value from the text there.
- An interpolation of a value whose `toString` returns a borrowed place (`returns borrowed String`) holds the value until
  the string is joined, as the written call `{x.toString()}` does, so a later part that changes, replaces or moves it is
  `E3186`. 0.6.0 compiled these programs, which read freed memory.
  Fix: compute the later part into a variable first, or interpolate a copy, `{x.clone()}`.
- An interpolation of a type parameter's value calls the `toString` that its bound gives where the value is an enum, a union or a
  `Character` too, as the written call `{x.toString()}` does. 0.6.0 wrote the name or the raw value of the case, or the
  character, and never called the method.
  Fix: interpolate `.name` or `.rawValue` in the type's `toString`, or give the generic code the text, where the case's own
  name is wanted.
- A `mutates self` method of a generic type, or one that an extension of an interface adds, that returns a borrowed place and
  returns a String literal (`return "reset"`) is `E3926`, as one of any other type is: it lends a place to be changed, and a
  literal is only read. 0.6.0 compiled the program where nothing called the method, and ended in an internal error where
  something did.
  Fix: declare `returns String`; or keep the text in a field of `self` and return the field; or take no `mutates self`.
- A `for` whose `createIterator()` returns a borrowed cursor moves on the collection's own cursor, so where `advance()`
  or `current()` changes the cursor, a `let`, a `let` parameter or a temporary as the collection is `E2013`, and so is a bound whose
  requirement does not take `mutates self`. 0.6.0 compiled these programs through a bound, which freed memory that was
  still in use where the cursor owned heap memory.
  Fix: declare `returns` the cursor and return a copy, `.clone()`, or walk a `var` or a `mutates` parameter and declare the
  requirement `createIterator(mutates self)`.
- A `for` over a frozen value whose `createIterator()`, or whose own `current()` or `advance()`, takes its receiver as
  anything but `let` is `E3197`, and a `for` over a `let` that is its own cursor is refused where `current()` changes it,
  as it is where `advance()` does. 0.6.0 compiled these programs and changed the frozen value or the `let`.
  Fix: walk a copy (`for x in thaw(f)`, or a `var`).
- A `let` or `var` bound to what a value lends is not read after a loop or a move has changed the value: the change is
  `E3186`. A `for` changes what it walks where its `createIterator()`, `current()` or `advance()` takes `mutates self`
  (before the loop, ahead of each body, past each body) and, over `drain()`, ahead of each body; `for mutates` and
  `parallel` change it where the body changes the variable. So a read in the next pass, in the first statement of the body,
  in another iteration of a parallel loop or after the loop is refused. So is a read in an arm of a `match consumes` of the
  field that lent it, and where the failure of a later argument or element goes, after the value was moved into an earlier
  one. 0.6.0 compiled many of these programs, and some read freed memory.
  Fix: bind it again after the change (`view = h.name()` first in the body), or bind a copy, `.clone()`, before the loop, the
  `match` or the call.
- A `try` that leaves on a failure (`otherwise panic(...)`, `return`, `throw`, or none in a throwing function) and gives an
  enum value where the number behind it is wanted now gives that number, the case's raw value. 0.6.0 gave the case's
  position instead (`show(try colorOf(x) otherwise panic("no"))` printed `1` for a case written `green = 20`).
  Fix: where the position was relied on, write `.ordinal` on the value.
- What a call of a function value gives, where it holds a borrow (an iterator, a view), borrows the function value, whose
  closure may own what it points into. Returning it, storing it or writing it through a `mutates` argument where it may
  outlive the function value is `E3927`, and assigning the function value, or calling one that mutates its captures
  again, while the result lives is `E3186`, where 0.6.0 compiled these programs and read freed memory. A function value in
  a field, an element or a `var` lends its call whatever it holds, so `return ops.pick(items)` over a local `ops` is
  `E3927` though the field holds a named function; a named function, a closure that captured nothing but copies of
  scalars and a `let` bound to one lend nothing. A function value made in the statement, as in `make()()` or
  `f.clone()()`, ends with it, so keeping what its call gives is `E3927`. A closure that stores into a variable it
  captured a value borrowing its parameters or its other captures is `E3927` too.
  Fix: keep the function value in a local that lives as long as what it gives, or take it as a `let` parameter so the
  caller keeps it, or take the record that holds it that way; call a named function by its name; bind the closure of
  `make()()`, or the clone of `f.clone()()`, to a local first; copy a view that must outlive it (`toArray()`); in place of a closure that stores into a
  captured variable, have it return the value and store it where it is called.
- A record, tuple or union that holds a borrow (a view, an iterator) and owns storage as well (an array, a String, a
  record) lends itself to what is made from it, as well as what it borrows. Returning the result or storing it where it
  may outlive that value is `E3927`, and changing the value while the result lives is `E3186`, where 0.6.0 compiled these
  programs, which could read freed memory. So `return keep.shown()` over a local `keep` that owns an array beside its view
  is `E3927`, though `shown()` gives the view.
  Fix: keep the record in a local that lives as long as the result, or take it as a `let` parameter so the caller keeps
  it; return a copy (`toArray()`); or hold the borrowed part and the owned part in two values.
- A variable, a field of it or `self` cannot be given a value that borrows the same variable, as
  `self.shown = self.items.slice(0, endIndex: 1)` or `self.shown = self.look()` over a `look` that reads a function value
  held in `self` do; it is `E3927`, where 0.6.0 compiled these programs, which could read freed memory once the part
  borrowed was changed. The signature does not say what a result lies in, so it is refused too where the call returns the
  view the field already holds, or reads a closure that captured nothing.
  Fix: keep the value in a local beside the variable, or store a copy (`toArray()`).
- An error that holds a borrow (a union with an iterator as a payload) borrows what a result of the failing call would:
  the arguments the call is lent, or what the thrown value borrows. Changing one of those in the handler that names the
  error is `E3186`; an error that its handler names and that borrows a value declared inside the `try`, or the fallback
  that a call in an arm of a `match consumes` or in a handler's block inside the `try` was given, as `numbers()` in
  `gives check(try rows.get(9) otherwise numbers())`, or one passed on to the caller that borrows a local, is `E3927`.
  0.6.0 compiled these programs, which could read freed memory. It is refused too where the case that is thrown holds no
  borrow, where the handler names the error and never uses the name, and where the handler changes a value after its last
  use of the error.
  Fix: leave the error unnamed (`otherwise 'h'` in place of `otherwise (e) 'h'`) where the handler does not read it;
  declare the value, or bind the fallback to a variable, outside the `try`, or take it as a `let` parameter so the
  caller keeps it; change it after the handler; throw an error that holds a copy of what it needs in place of the borrow.
- A part of a tuple, of a record literal or of a case's payload holds what it borrows, or the place it names, while the
  parts after it are evaluated, as an argument of a call does, so a later part that changes or moves it is `E3186`, as
  `(first(items), grow(items))` and `(first(items), items)` are. 0.6.0 compiled these programs, which could read freed
  memory. It is refused too where the later part keeps what it takes alive, as a call that hands the old value of a
  variable back does.
  Fix: compute the later part into a variable first, or use a copy of the earlier one (`.clone()`).
- A `for` over a value that holds a borrow and lies in no variable (`for x in walkOf(items)`) holds what it borrows for
  the whole walk, so changing it in the body is `E3186`. A branch of a conditional, an arm of a `match`, either side of a
  `try` that gives a value and the argument of a lazy parameter give on no value that borrows what they make and drop
  (`walkOf(makeItems()) if c else w`), which is `E3927`, and so is the fallback of a `try` that lends a place
  (`try box.at(0) otherwise Held.full(walkOf(makeItems()))`). 0.6.0 compiled these programs and read freed memory.
  Fix: change the value after the loop, or walk a copy of it; bind what the branch borrows to a local before the branch.
- What the default of an argument makes ends with the statement of the call that leaves the argument out, as an argument
  made there does, and what the default of a field makes with the statement of the record literal. So what a call gives
  out of a default is `E3927` where it is bound, stored, or borrowed by a walk, an error that a handler names, a field
  or a coroutine that outlives the statement (`let x = pick()` of `function pick(items Nums = numbers()) returns
  borrowed Nums`), and `E3926` where a function that returns a borrowed place returns it; so is a literal whose field
  has a default that borrows what it makes (`at = walkOf(numbers())`). 0.6.0 compiled these programs, and they read
  freed memory where the function gave out what the default made. A default that lies in the data of the program, and
  what a fallback of a `try` keeps, are lent as before. A function that returns a borrowed place is taken to give out
  only the parameters that some `return` of it may give a place of, which the compiler reads from its body, so `trim()`,
  `trimStart()` and `trimEnd()`, which leave out their set, need no `.clone()` for it. A function whose body starts to
  return a place in another of its parameters can so break its callers.
  Fix: bind the value to a variable and pass it (`let items = numbers()`, then `pick(items)`), or copy a returned place
  (`pick().clone()`). In a function that `returns borrowed`, pass a place the function was lent, or declare `returns T`
  and give a copy. Give the field no default, and take what it borrows as a parameter of the factory.
- Six shapes that read no freed memory are refused too, where a call leaves the argument out: the first five with the
  same codes, the last with `E3901`. A result that holds a borrow (an iterator), and an error that does, borrow the
  default whether or not the function puts it there, as `let w = walkOf(xs)` of `function walkOf(from Nums, opts Nums =
  numbers()) returns Walk` does. A function that returns an element of a view that it holds in a `var`, or takes from a
  destructuring, a `match` binding or a `for` variable, is taken to give out every parameter. So is a function that
  returns a borrowed tuple with a view in it. A call that could store a borrow of the default through `mutates`, in a
  value whose type holds a borrow, is refused though the function stores none. So is an `async` call that reads the
  default where its promise is passed on to be awaited, as `finish(async readWalk())` is. So is an `async` call given a
  borrowed result that may lie in the default and awaited later, as `let p = async count(either(xs, other: false))` of
  `function either(a Nums, other bool, b Nums = numbers()) returns borrowed Nums` is. 0.6.0 compiled these programs.
  Fix: for the first three and the last, bind the value to a variable and pass it (in a function that `returns
  borrowed`, pass a place the function was lent; for the last, `let held = numbers()`, then
  `async count(either(xs, other: false, b: held))`). Where a call could store it, a variable passed there is refused as
  well: declare the parameter `consumes`, so that the callee owns what it is given, or, where the parameter's own type
  holds a borrow (an iterator), pass it a value that borrows only what the value it could be stored in borrows already.
  For the promise, await the call where it starts (`await async readWalk()`), or bind the value to a variable, pass it,
  and await the promise in the function that starts the call (`let q = async readWalk(at)`, then `await q`).
- Every `HttpHandler` must decide whether to accept a request before the server reads its body.
  Fix: Add `function admit(head RequestHead) returns HttpAdmission` to each handler and return `HttpAdmission.accepted` to keep its existing behavior.
- A send fails with a new case, `SendError.cancelled`, where its sender is a cancelled coroutine of a task (`main`, a test
  body and the coroutines they start) that backpressure would park: a send that was parked for room when the coroutine was
  cancelled, and a later one of it that finds the service behind, which 0.6.0 never failed. The send's error of a message
  that takes a value that cannot be dropped (`Sink.take.sendError`) gains `cancelled` with the arguments, as `serviceStopped` holds them, and `SendBusyError` gains
  `cancelled` before `busy`. A send that nothing slows is still queued. So a `match` that named every case of a send's
  error is `E2026` without a `cancelled` arm: one over `SendError` or a message's own send error that names
  `serviceStopped`, one over `SendBusyError` that names `serviceStopped` and `busy`, and one over the merged error of a
  `try await` that names the reply's cases and the send's. The handler of a `try await` of a message whose reply throws an
  enum with a `cancelled` case of its own binds no merged error (`E3991`), as one with its own `serviceStopped` does.
  Fix: add a `cancelled` arm to each such `match`, ending the arguments it holds as the `serviceStopped` arm does; rename
  a reply's own `cancelled` case, or handle the send and the await apart.
- A service's end (`wait()`, `stopped()`, `notifyStopped`) waits for each service that an owner's `shutdown()` or
  `stopNow()`, or a one-shot, ends in a coroutine or a parallel loop of its message, factory or `finish`, as it waits for
  one that the message's own code ends, so it comes later, and never where such a child never ends. In 0.6.0 it did not
  wait for a child ended in a coroutine, or in an iteration that ran on another green thread than the message's.
  Fix: let the child end (a message of it that loops until a stop tests `self.handle.isStopRequested()`); where the
  service's end is not to wait for it, have `main` spawn and end the child and give the service its `.handle`, since a
  shutdown through a handle makes no service wait.
- A send that a coroutine or a parallel loop of a message, a factory or a `finish` makes to a service that is behind does
  not park the green thread that sends, as the message's own send does not: the message is queued, the code runs on, and
  its service is held after the handler until the receiver catches up, so no cancel fails such a send with
  `SendError.cancelled`. In 0.6.0 it parked there until the receiver caught up, and a coroutine that sent to its own
  service while that service was behind ended the program with a deadlock.
  Fix: where the park was what bounded the queue, send a bounded batch in each message and start the next batch with a
  message that the service sends to `self.handle`, so that the service is held between them, or send from `main` or a
  coroutine it starts, which still parks. Give a loop of sends that a cancel was to end a count of its own.
- `underLoad()` in a coroutine or a parallel loop of a message, a factory or a `finish` gives the service's load, as in
  the message's own code. In 0.6.0 it was `false` in a coroutine, and in an iteration that ran on another green thread
  than the message's, also while the service was behind.
  Fix: code there that took `false` for no load now sees the load; where it is to do the full work whatever the load, do
  not ask `underLoad()` in it.
- `self.stop()` and `self.stopNow()` that run in a coroutine or a parallel loop of a message stop the service, and
  `self.handle` there is its handle, as in the message's own code. In 0.6.0, in a coroutine and in an iteration that ran
  on another green thread than the message's, the two stopped nothing and `self.handle` panicked.
  Fix: where the service is to go on, take the call, or the call of the method that makes it, out of the coroutine or the
  loop.
- A service's state is made only by its factory and stays with its service. Refused are a record literal of a service's type
  outside the body of a factory that returns that type, a `static let` of one among them, a call of a factory through any door
  but `spawn` (`T from "..."` among them), a state that holds a state (`E3972`), a copy of a state (`E3918`, `E3017`), and a
  state passed to a message or a factory, replied, put in an interface value (`E3217`), thrown by a message (`E3140`), thrown
  out of a `parallel` loop (`E3963`), frozen (`E3171`) or owned by a closure (`E3141`). 0.6.0 compiled these, and a method of
  such a state that used `self.handle`, `self.stop()` or `self.stopNow()` answered for whichever service ran it: a wrong
  service stopped, or a send through a handle of the wrong type read wrong memory.
  Fix: build `Self{...}` in the factory, or keep the value in a `type` that the service holds; send a message the fields it
  needs, or the service's handle, not the state.
- A type parameter that an interface passes to one it extends has the bound that the extended interface's `where` states for
  it: `interface Walkable uses E, I extends Iterable with (E, I)` bounds `I` by `Iterator with E`. An instance that binds it to
  a type that breaks the bound is `E3017`, and a `where` of the interface or of an extension of it that binds the bound's
  interface otherwise is `E3995`, where 0.6.0 compiled both. Where the parameter it is passed to may hold a borrow it may too,
  so an extension that puts its values in an `Array`, a `FixedArray` or an `Option`, captures one in a closure or puts one in
  an interface value is `E3927`.
  Fix: bind a type that meets the bound, write the two bounds alike or drop one, and use each value where it is made.
- An instance written in a typealias, a `where` or an `extends` is held to every bound of its generic type or interface, one
  that names a typealias or is declared later included (`E3017`), where 0.6.0 compiled it.
  Fix: give it a type argument that meets the bound.
- A bounded type parameter of an interface may hold a borrow only where an instance requirement returns it by value, alone or
  inside its result type (as `Iterable`'s `createIterator() returns Iter` does), or where the interface passes it to a
  parameter, of an interface it extends, that may borrow. A `returns borrowed` result and a parameter of a requirement do not
  count. A conformance that binds any other such parameter to a type that holds a borrow, such as a cursor or a view, is
  `E3927` at the conformance, where 0.6.0 compiled it. Code over such a parameter may store and return its values.
  Fix: bind an owned type, such as the array that a view's `toArray()` gives; or, where the conformer hands the borrowing value
  out, declare a requirement of the interface that returns the parameter by value.
- A precondition holds only where every caller proves it. A method that meets a requirement of an interface has exactly the
  requirement's preconditions, its 'requires' lines and the ties of its key parameters, where 0.6.0 tied a key parameter to a
  table of the method's receiver or parameters, or kept the lines of a second interface's requirement or of an interface
  extension's method, and let a call through the interface pass any value: the method then read past a table or held a
  number outside its type. A requirement now ties its key parameters to the tables among its parameters, which each call
  through the interface proves, and a message of a service ties no key to a table of the service's state. A method that meets
  several requirements, or one that another module or an extension of an interface declares, needs the same preconditions as
  each requirement (`E3977`).
  Fix: test the key where it is used, `let key = try self.t.check(k) otherwise ...`; prove a requirement's line or tie at the
  call, or with a `requires` line of the calling function; give each requirement of one method the same lines and parameters.
- A `Table`'s or a `SideTable`'s `get` and `set` meet no requirement of an interface (`E3016`): 0.6.0 compiled a
  conformance that a `get` met, and a call through the interface read past the table at a key nothing had proved.
  Fix: wrap the table in a type of your own whose method tests the key, `let key = try self.t.check(k) otherwise ...`.
- A field, a constant or a type named `reply` is what `reply.later()` reads, as a parameter or a local of that name is:
  in a `service` that has one, `reply.later()` calls its `later` and no longer defers the message's reply.
  Fix: give the field, the constant or the type another name.
- A requirement of a `mutates self` method that lends a scalar (`returns borrowed`) is no longer met by a method that
  gives the value (`E3016`), since a value has no place to change: 0.6.0 compiled the conformance, and then a call
  through a type parameter read invalid memory and an interface value of the type stopped the compiler.
  Fix: declare the method `returns borrowed` and lend a place in `self`, or drop `borrowed` from the requirement.
- A requirement that lends a view (`returns borrowed` of an `ArrayView`) is no longer met by a method that gives one by
  value (`E3016`): 0.6.0 compiled the conformance, and a call through an interface value read invalid memory.
  Fix: declare the method `returns borrowed` and lend a view it is given or holds, or drop `borrowed` from the requirement.
- The HTTP server returns `400 Bad Request` before calling the handler for a malformed `Host` field, including
  an invalid IP literal, an incomplete percent escape or a port outside the range 0 to 65535.
  Fix: send a nonempty host, put IPv6 addresses in brackets and use decimal digits for the port, as in `Host: [::1]:8080`.
- A call, a value or a bound that meets a type which the conformances a module sees give two bindings of one interface
  (`Left with String` from one module, `Right with Integer` from another, both reaching `Base`) no longer takes the binding of the
  first module visited. A call that infers an associated type from such an argument alone (`pick(t)` over
  `where T implements Base with X`) is `E3179`, where it silently took one module's binding, unless where its result goes
  (`want(pick(t))`, an assignment to a declared type) or an argument names the binding, which a call that was `E3005` now takes;
  a value put in an interface instance that two bindings both widen to, a bare `t as Base` and a method that an extension of the
  interface adds, called on the concrete type, are `E3941`; a bound that names neither binding is `E3133` naming both; and the
  region bounds of an extension of the interface are judged at each binding the module sees, and at each call of its methods through a bound or an interface value (`E3215`), and a typealias that two bindings give two types is `E3941` at its use.
  Fix: name the binding where the call, the value or the method is written: use the result where its type is declared,
  `(t as Base with Integer).again()`, or an argument whose type names the associated type.
- `X509.parse` accepts a certificate whose public key it does not verify by, as it accepts one whose signature algorithm it does not
  verify by: `X509KeyAlgorithm` gains `unknown`, for an elliptic curve other than P-256 and P-384 (P-521, which some of the system's
  roots hold), DSA and any other key algorithm, where such a certificate failed with `X509Error.unsupportedAlgorithm`. Checking a
  signature by such a key refuses with `X509VerifyError.unsupportedAlgorithm`.
  Fix: a `match` over `X509KeyAlgorithm` names the new case.
- A promise whose result or error cannot be dropped, because it has a destructor, holds a value that has one, or is the
  owner of a service, is not cancelled (`E3017`: `cancel()` bounds both `Droppable`), and not dropped with what holds
  it, assigned over or, as a message's reply, discarded with `_ =` (`E3919`, and `E3017` where a `Droppable` bound meets
  one: `Array.clear`, `Map.upsert`, `Slots.put`), where 0.6.0 compiled them and lost the value with its destructor never
  run. An `async` call takes no such promise, nothing that holds one and no owner of a service (`E2015`), and an owner
  meets no `Droppable` bound (`E3017`). A caught error that holds an owner is not dropped unnamed (`E3919`), and a type
  that holds one does not implement an interface that extends `Droppable` (`E3919`).
  Fix: `await` the promise and end the value it gives; take each promise out of an array or a `Slots`, await it, and end
  the empty collection with `dropEmpty()`; pass a service's `.handle` in place of its owner; name a caught error that
  holds an owner, `otherwise (e)`, and end the owner with `match consumes e`.
- A built-in method meets a requirement of an interface only where every instance could call it directly: one whose row
  bounds the type's parameters (`Promise`'s `cancel`, as `Array`'s `clear`), or that is checked where it is called
  (`awaitAny`, `readWord64` and the other word reads and writes), is `E3016` at the conformance, and a raw member such
  as `requestCancel` is `E3185` there, as its call is. A built-in `equals`, `contains` or `containsSequence` meets one
  only where the conformance's conditions give the elements what the library's method asks (`E3016`). 0.6.0 compiled
  each, and a call through the interface lost a promise's value, or read and wrote an array's pointers as words.
  Fix: wrap the type in one of your own whose method calls the built-in one; declare an elementwise conformance with the
  `where` the message names.
- A type argument that must implement an interface that extends `Copyable` or `Droppable` has that capability itself,
  and every capability in a conformance's `where` is held by the instance that uses it, at a bound, an interface value
  or a widened one (`E3017`), where 0.6.0 took it from a conditional conformance and copied or dropped a value that has
  a destructor, holds an owner or is `noncopyable`. A method added under a capability bound meets a requirement only
  where the conformance's conditions give that capability (`E3016`).
  Fix: end the value instead of passing it where it would be copied or dropped, or declare the conformance with the
  `where` the method needs.
- An extension of `Promise` may not add a method named `requestCancel`, nor one of `Slots` a method named `dropEmpty`:
  the library declares both (`E3006`).
  Fix: rename the method.
- The state of a generic service at an instance whose type argument is the owner of a service, as a `Cell with Quiet.owner`
  that holds an `Array with T`, is not dropped when the service stops (`E3956`), where 0.6.0 compiled it and dropped the
  owners it held unended.
  Fix: declare the service `implements Ends` and end each owner in its `finish`.
- A program built with `--count-allocations`, as `maxon test` builds every program, waits for the blocking calls that its green threads
  are in as `main` returns (a read of standard input, a file operation, a wait for a file's lock): each green thread goes on from its call
  until it finishes or parks, where the program exited with 99 and cut it off. A call that never returns keeps the program from ending.
  While such a call lasts, events and timers still wake the other green threads, and what they start goes on (a coroutine, a parallel
  loop, the end of a service's state). A message still queued as `main` returns never starts, also one queued behind a running message,
  which could still run, and the program exits with 99. A program built without `--count-allocations` exits as `main` returns, as before.
  Fix: before `main` returns, end what the call waits for (close the child's input, release the lock) and await the green thread, and
  call `wait()` on a service whose messages are to run.
- A cancel of a coroutine reaches the iterations of a `parallel` loop it runs on every processor, as it reaches the coroutine's
  own code, where 0.6.0 reached only the iterations that ran on the coroutine's own green thread and let the others wait to their
  end. In such an iteration a `sleep` or a wait on the event queue ends early; an `await` or an `awaitAny` cancels the coroutines
  it waits on, which end their own waits early; a send that would park for backpressure, in a task's loop, fails with
  `SendError.cancelled`; and `Scheduler.quiesce()` returns at once with the count as it stands. The cancel skips no
  iteration, and the loop returns, or throws what an iteration throws, as any loop does.
  Fix: run a loop whose iterations must wait whatever happens outside the coroutine that may be cancelled, where nothing cancels
  it: a coroutine that the cancelled one awaits, or one that an iteration awaits, is cancelled with it.
- A failure that leaves an iteration of a `parallel` loop with an error of a type that may hold a promise or an OS handle is
  `E3963` where a handler that names the error, or the function's caller, takes it: the iteration's green thread, which such a
  promise's coroutine belongs to, ends before the loop throws the error, and 0.6.0 ended such a program with a panic. The body of a loop in a method may read no field of the receiver that is or holds
  one by its bare name, as it may not by `self`; and in generic code what the body reads, the elements that the loop walks
  and the errors it throws are held to the rule at each instance, where 0.6.0 checked none of them.
  Fix: handle the failure in the loop's body, or throw an error that holds only what crosses between threads; `await` in the
  iteration what it started; name no error in the handler of the `try` block around the loop, for which each iteration drops its
  own; walk values that hold a promise with a plain `for`.
- A `parallel` loop whose body fails with an error that cannot be dropped, such as one that holds a value with a destructor,
  is `E3919` at the loop where a handler that names the error, or the function's caller, takes it. The loop throws the error of
  one iteration and drops those of the others: 0.6.0 compiled such a program, and never ended what the other errors held. In
  generic code an error over a type parameter needs a `Droppable` bound there.
  Fix: end the error in the loop's body with a handler of its own, or throw an error that can be dropped; in generic code,
  bound the type parameter `where T implements Droppable`.
- A cancel of a coroutine that waits in a run of a child process (`MxSubprocess.run`, `Configuration.run`, `Subprocess.run`,
  `Subprocess.runInDirectory`), and the drop of its promise, ends the wait, where 0.6.0 waited until the child had exited
  or the deadline had ended it. The run fails with `ioFailed`, the output it had read is dropped, and the cancel ends no process: the
  child and what it started run on, also past the run's deadline, which nothing waits for any more, and with `endsTreeAtExit`.
  `runChildFedAfterLine` does the same, where 0.6.0 ended the child's tree and reported a failed wait, or went on to the deadline
  while the child wrote; and a cancelled `StreamingSubprocess.wait`, which left the child running in 0.6.0 too, fails with an
  `ioFailed` whose reason names the cancel, where it named an invalid handle.
  Fix: `await` the promise where the child must have ended before the program goes on; to stop a child early, end the run with a
  `RunEnd` in place of the cancel and await it, or call `Process.endDescendants()` after the cancel, which leaves the child to
  neither its deadline nor its `RunEnd`.
- A value assigned to the element that a `for mutates` or a `parallel` loop lends is held to the element's type, as one assigned
  to a `var` is, where 0.6.0 stored the word of any value: `x = 98` over an `Array with int(0 to 3)` stored 98, and an index it
  proved read out of bounds; a record of another type was stored as the element, and a value of a type that implements the
  element's interface crashed the program. A value that the type does not hold is `E3005`, and a float for an integer `E3009`.
  Fix: cast the value (`x = try w as Index otherwise 0`), or give the array an element type that holds it.
- An enum or a union whose integer raw values are both negative and above `i64.max`, or count up past `u64.max`, is `E3032` at
  the case that makes them so. 0.6.0 accepted both: `.rawValue` gave the same number for -1 and `u64.max`, and 0 for the case
  after `u64.max`.
  Fix: give every case a value within `i64.min` to `i64.max`, or every one a value within 0 to `u64.max`.
- `[-1] if c else [u64.max]`, its form as the arms of a `match`, and a counted `for` of which one bound may be negative and the
  other above `i64.max` are `E3005`, where 0.6.0 read both elements as -1 and ran the loop no time.
  Fix: cast the elements or the bounds to one alias.
- A counted `for` whose bound is above `i64.max` when it runs counts as its numbers say: `for i in 0 upto v` runs where `v` is
  2^63, where 0.6.0 ran it no time, and `for i in v to 3` does not run, where 0.6.0 ran it from -1 and read before the first element
  of an array that `i` indexed.
  Fix: none is needed; a loop that relied on the wrong count states the bounds it means.
- An element of a frozen collection is never lent to change: a `for mutates` over a frozen array is `E3197` at the array,
  and so is a change through the variable of a loop over one, a `mutates` argument or method of that variable, and a
  change of what `get` lends from a frozen array or map. 0.6.0 compiled them, and the program wrote through data that
  other owners share.
  Fix: change a copy, `var c = thaw(frozen)`, or keep the collection unfrozen while it changes.
- A constant past `i64.max` is written as the number it is: `"{0 - i64.min}"` is `9223372036854775808` and `"{u64.max}"` is
  `18446744073709551615`, where 0.6.0 wrote `-9223372036854775808` and `-1`. An enum value whose raw value is past `i64.max`
  is written, and converted to a float, as that number too, and `fromRawValue` of a number finds a case by the number and not
  by the 64 bits: -1 is no longer the case whose raw value is `u64.max`. Boxed as an interface value, such a constant is
  the number too: `show(u64.max)` of a `Stringable` parameter gives `18446744073709551615`, where 0.6.0 gave `-1`.
  Fix: write `as` a signed alias of a `bits(64)` value where the signed reading of the bits is wanted.
- A comparison of a `bits(64)` value with a negative constant, which reads the bits as a signed word, no longer narrows the
  value for the range analysis where it holds that the value is below the constant or equal to it, so a cast it was taken to
  prove is `E3057`: after `if x >= 0 and x <= -1`, `x as Index` passed the pattern with only bit 63 set, as
  -9223372036854775808, into an `int(0 to 3)`.
  Fix: write `try x as Index otherwise ...`, or bound the value with non-negative constants (`if x <= 3`).
- A bound of a range arm of `match` that the subject's type does not hold is `E3005`, as a value arm of that number is, where
  0.6.0 compiled it: over a `bits(64)` value or an `int(0 to u64.max)`, `-3 to -1` matched the patterns from `u64.max - 2`
  to `u64.max` and gave them to the arm as negative numbers, and `-1 to 2` matched neither 0 nor 1.
  Fix: write the bounds within the subject's type (`0 to 2`); match the patterns of a `bits(64)` value by their own numbers.
- A constant below `i64.min` is refused, where 0.6.0 kept its low 64 bits: `-18446744073709551615` was 1. A literal, a bound of
  a range among them, is `E2011`, and the negation of a constant past 2^63 is `E3005` (`the constant expression overflows 64
  bits`).
  Fix: write the value that was meant; a negation that wraps is written over a `bits(64)` alias.
- Arithmetic over a character literal is an integer constant, fitted to each place it stands as any other constant is, where 0.6.0
  read the literal as 0 when it checked the fit: with `typealias Index = int(0 to 3)`, `'a' + 1` (98) passed for an `Index`
  as an argument, a result, a field, an element or a cast, and an index it proved read out of bounds. A value that the type does
  not hold is `E3005`. The literal names no alias either, so `'a' + n` of two operands of no alias is the range it computes, not a
  `Codepoint`.
  Fix: give the place a type that holds the code point, or subtract the base that was meant (`c - 'a'`); write `as Codepoint`
  where that alias is wanted.
- A value of an enum used as a number is any raw value of the enum to the range analysis, and a `let` outside a function whose
  value is a case is that case's raw value, where 0.6.0 took both for 0: with a case of 98, `v + 1` passed for an
  `int(0 to 3)`, and an index or a divisor it proved read out of bounds or divided by zero. What may fail for one of the raw
  values is `E3057`, what a `requires` line asks of the constant is `E3976`, and a constant that does not fit is `E3005`.
  Fix: write `try ... otherwise`, or test the value first (`if v < 4`).
- A constant named in a `requires` line is an integer, or of an enum whose cases are integers, where 0.6.0 took any other for
  0: `requires i <= name` with `let name = "abc"` let 0 through. It is `E3975`.
  Fix: compare with an integer constant, or test the condition in the body.
- The value of `try ... otherwise panic(...)` is only what the `try` gives, where 0.6.0 counted a 0 for the panic, so more
  arithmetic on it is known not to fail, and a `try` around such arithmetic is `E3944`.
  Fix: remove the `try` and its `otherwise`.
- A send to a generic service of a message that takes a value that cannot be dropped gives the arguments back when it fails,
  as a send to a service with no type parameters does, where it failed with `SendError` and dropped them unended: its error
  is the message's own, whose case `serviceStopped` holds them, and a `try` that drops it (`otherwise ignore`, a value) or a
  handler that leaves it holding them is `E3919`.
  Fix: name the error, `otherwise (e)`, and end what it holds with `match consumes e`, as in
  `serviceStopped(token) then token.close()`.
- The `wait()` of a `StreamingSubprocess`, and a `pollExit()` or `pollTermination()` that sees the child's exit, let go of the
  child on every host, as Go's `Process.Wait` does: from then on `details()` throws `notFound` on every host, where a host
  that had not reaped the child answered its details, and on Windows every handle the run held to the child is closed at once,
  where `release()` closed them, so its id is free for another process once no process holds a handle of it (`Process.open` of
  it opens the ended child until then, never another process). `hasEnded()` answers true, `waitExit()` and another
  `wait()` give the exit again, and a `notifyExit` armed then is posted at once.
  Fix: read `details()` before the wait, or take `notFound` after it as the child having ended; on Windows open a
  `ProcessHandle` of the child (`openProcess()`) before its wait where its id is to stay its own after.
- `runDetached()` gives its child the standard streams its `Configuration` names, where it discarded all three: an input of
  `none`, `inherit` or a file and an output of `discard`, `inherit` or a file are the child's, an output set to `collect` (the
  default) is discarded, and an input of `bytes` or `hold` throws `spawnFailed`, since nothing of the program writes a detached
  child's input.
  Fix: set a stream that the detached child is not to share to `none` or `discard`; give its input as a file where it was
  bytes.
- Only the compiler's own corpus has the tiers of a test of the runtime and of the library. `maxon test`, `check`, `build`,
  `interp`, `fix`, `corpus` and the language server gave a source file below `tests/runtime/` or `tests/library/` of any
  directory called `tests` the runtime tier (`__Raw`, any load or store) or the library tier (`__Builtins`, `.managed`), where
  0.6.0 decided it by that spelling; now the file is one only when it lies below the `tests/runtime/` or `tests/library/` of the
  checkout that holds the running compiler, and any other is an ordinary program, refused `E3152` or `E3185` where it names the
  raw surface. A compiler that is installed, or was built from a release's runtime and library, has no corpus of its own, so no
  directory above it called `tests` is one.
  Fix: keep a test that calls the raw surface in the checkout's `runtime/` or `stdlib/`, or in its `tests/runtime/` or
  `tests/library/`.
- `maxon spec-test` and `maxon fix` stage a case in the library or runtime (a `tier:` directive, a `// --- stdlib-overlay:` or
  a `// --- runtime-file:` section) only for a spec file below the `specs/` of the compiler's home, where 0.6.0 staged it for any
  `.md` file; in any other, each is a fault of the file, refused at its line.
  Fix: a spec case that stages itself belongs in the checkout's `specs/`.
- The compiler's own tier, whose programs may call the raw surface, is the `maxon-bin/` of the checkout the running compiler
  belongs to: one built in that checkout, whose runtime and library are the checkout's, or the seed the checkout pins, whose
  record `<executable>.tag` names the release `tools/scripts/seed-tag` pins. 0.6.0 gave it to the nearest directory called
  `maxon-bin` above the compiler, so a program of a `maxon-bin/` above an installed compiler, or below which a compiler was
  copied, could call `__Builtins`; now it is an ordinary program, refused `E3185`.
  Fix: build a checkout's `maxon-bin/` with a compiler built in that checkout or with the seed it pins; any other program uses
  the public API that `E3185` names.
- An array whose size overflows a word panics with `panic: array size overflows`, as an index out of range does, where 0.6.0
  wrote `panic at arrays.maxon:<line>: array size overflows`. An allocation past 2^48 bytes (the largest user address space of
  the targets) ends `fatal error: runtime: out of memory`, exit 2, on every target, where 0.6.0 left it to the system, which
  could hand back a short block for a size near 2^64.
  Fix: a test or script that matches the old panic text matches `panic: array size overflows`.
- `ExitCode` is `int(0 to 255)` on Linux and macOS, where 0.6.0 gave every system `int(0 to u32.max)`; Windows keeps it.
  On Linux and macOS a larger constant is `E3005`, and a computed value not proven within 0 to 255 is `E3057`. A `try`
  around that conversion builds on every target, and `maxon fix` writes it. A value of `ExitCode` is taken to lie anywhere
  in 0 to `u32.max` on every target, so narrowing one to a narrower type takes a `try` or a guard there too.
  Fix: `return try code as ExitCode otherwise panic("…")`, or run `maxon fix`.
- A run whose deadline comes after its child has exited, while a process the child started (or one outside its tree that it
  handed the pipe) still holds its output open, throws `MxSubprocessError.outputHeld(streams, status, stdout, stderr,
  exitTreeEnd)` (the built-in `SubprocessError.outputHeld`, which carries nothing, for `Subprocess.run` and
  `runInDirectory`), which names the held streams (`HeldStreams`: `stdout`, `stderr` or `both`) and carries the child's status,
  every byte read and the end of its tree at the exit, where 0.6.0 threw `timeout`. The run waits for its output's end, as Go's
  `exec.Cmd.Wait` does, until its deadline. A streaming child's read of such a stream throws the new
  `StreamError.outputHeld(reason)` once `StreamingSubprocess.endAtDeadline()` has ended the run, and the pump gives it as
  `PumpEvent.held(stream)`. The run closes the child's input at its exit, dropping what it had not written. A `match` over `SubprocessError`, `MxSubprocessError`, `StreamError` or `PumpEvent` that
  names every case no longer compiles.
  Fix: add an `outputHeld` (or `held`) arm to each such `match`; wait for the process that holds the pipe before the child
  exits, or redirect the output of a process that is meant to outlive it.
- A run that collects a child's output takes a deadline, and the library has one type for a deadline. `Subprocess.run(executable,
  arguments)` takes `deadline` (a `WaitDeadlineMs`, at least 1 millisecond), `Subprocess.runWithDeadline` is gone,
  `Subprocess.runInDirectory`'s `deadline` is a `WaitDeadlineMs`, `Configuration.create(executable, workingDirectory)` takes
  `deadline` before its working directory, `Configuration.deadline` is a `WaitDeadlineMs`, and `MxSubprocess.run`'s `deadline`
  is a `WaitDeadlineMs` with no default, where 0.6.0 ran with no deadline unless one was given and a run whose child's
  output a process held waited for ever. `MxWaitDeadline` is removed: `StreamingSubprocess.wait` and `waitExit` take the
  built-in `WaitDeadline` (`none` or `within`), and `WaitDeadline.within` takes a `WaitDeadlineMs`, now a built-in type, where it
  took a `Count`, so a deadline of 0 is refused where `ProcessHandle.waitExit`, `InterruptWatch.next` and `Directory.removeTree`
  read it as 1 millisecond. `runChildFedAfterLine`'s `deadlineMs` is a `WaitDeadlineMs`. A program that runs a child without a
  bound starts a `StreamingSubprocess` and reads and waits as it likes.
  Fix: pass a deadline, or run detached (`Configuration.runDetached`); write `WaitDeadline` where `MxWaitDeadline` was, and
  `Subprocess.run(executable, arguments, deadline: ms)` where `runWithDeadline` was; give `within` a number of at least 1 (a
  `Count` takes `as WaitDeadlineMs`).
- `PumpTail`, `TailEnd`, `SurvivorEnd`, `RunEndsWhen` and `runChildFedAfterLine`'s `endsWhen`, `tailSilenceMs` and
  `tailCapMs` are removed: a child's output is read to its end or to the run's deadline, and a process that still holds it at a
  deadline after the exit is `PumpEvent.held` and `FedChildOutcome.outputHeld`, with no timer of its own. `ChildEnd.deadline` carries the end of the child's tree
  (`ChildEnd.deadline(tree)`), where `ChildRunReport.survivors` said it, and `ChildRunReport` no longer has `survivors`.
  `ChildLineSink` has a `held(stream)` method.
  Fix: delete the `endsWhen:`, `tailSilenceMs:` and `tailCapMs:` arguments; replace
  `PumpTail.begin(..).drainAndRelease(pump, child:, into:)` with `pump.drainAndRelease(child, into:)`; add a `held` arm to each
  `PumpEvent` match and a `held(stream)` method to each `ChildLineSink`; read `ChildEnd.deadline(tree)` where
  `report.survivors` was read, and handle `FedChildOutcome.outputHeld`.
- On Windows, `FilePath.from` throws `FilePathError` for a file URL whose escape spells a character Windows does not allow in
  a path (`file:///C:/a%7Cb`, `|`), as it throws for the plain text `C:\a|b`, where 0.6.0 gave a path that every file
  operation then refused.
  Fix: handle the `FilePathError`, or escape only characters a Windows path may hold.
- On Windows a device path, `\\?\C:\a`, `\\.\C:\a` or `\\?\UNC\server\share\a` (a `/` for any `\` too), is read like any other:
  `FilePath.from` takes the `?` of its prefix, where 0.6.0 threw `FilePathError.invalidCharacter` for it (`maxon check
  \\?\C:\a\main.maxon` ended `E1904`), and `rootLengthOf` gives the prefix and its volume (`\\?\C:\`, `\\?\UNC\server\share\`)
  as the root, so `parent`, `join`, `relativeTo` and `normalize` stop at it. A `FilePath.join` or `joinedSpelling` onto a
  root that is a network share or a device volume and ends in no separator (`\\server\share`) writes the separator, where
  0.6.0 wrote `\\server\sharex`.
  Fix: a program that refused a device path on `FilePathError` takes it now; one that joined a name onto such a root and
  added the separator itself writes it once.
- `maxon fix` leaves three more repairs to the author, as it leaves a copy: `mutates` on a `let` parameter whose type does
  not change in place (a number, a `String`), or that the body replaces whole, which 0.6.0 wrote although it makes the change
  reach the caller; the end of a value before an exit where its type has more than one destructor that takes nothing, where
  0.6.0 wrote its `close`; and a cast to a type that does not hold every value of the value's type (`as ExitCode` of an
  `int(-1000 to 1000)`, an integer past 2^53 as a float), which fails or converts a value outside it, where 0.6.0 wrote it.
  The diagnostic stands, naming the choices (`E3005` now adds "does not hold every value of ...: cast it with 'as T', which
  fails or converts a value outside 'T', or give it a type that 'T' holds"), and the language server no longer marks its
  quick fix preferred.
  Fix: write the change the program means (`mutates`, or a copy into a `var`; the destructor the value needs; the cast, or a
  type the place holds), or run `maxon fix --choices` to make the change the diagnostic names.
- A directory is built one way, whoever names it. `maxon build <directory>` of a directory that holds a `.maxproj` file builds
  that project's target, as `maxon build` run inside it does (its one target, or several listed and refused), where 0.6.0
  compiled the directory's sources directly and left its project file unrun. `Build.delegate` to a directory that holds no
  `.maxproj` file builds that directory as its own root, as `maxon build <directory>` does, where 0.6.0 refused it; a delegation
  there that names a `target:` is refused, since such a directory has no targets.
  Fix: a build that wants the sources compiled directly names a source file, or a directory with no project file; a delegation
  that named a `target:` of a directory with no project file drops it.
- `Directory.removeTree` and `Directory.removeContents` remove the entries under a directory refused as `busy` (on Windows,
  another process's working directory) and answer the directory, where they left its entries in place; a call that waits for
  busy entries then removes the directory once the process lets it go, where it gave up on finding it not empty.
  Fix: move what must outlast the removal out of a directory another process runs in before removing the tree around it.
- The library's `SampledProcess` no longer copies a thread's stack: it holds a thread, reads its registers at the stop, reads
  the process's memory while the thread is held, and resumes it, and `cycles` reads a thread's CPU without stopping it.
  Removed: `SampledProcess.capture`, `SampleCapture`, `SampledStack`, `StackWindow`, `StackWindowOffset`,
  `StackReservation`, `SampledProcess.trackSavedFrames`, `SavedFrame`, `SavedFrameLocation`,
  `SampledProcess.signalTrampoline`, `SignalTrampoline`, `LinkRegister.isWithin`, `SampledProcess.cyclesAreNanoseconds()`,
  `SamplerError.signalTrampolineUnavailable` and `SamplerError.callingThread`. `cycles` is CPU nanoseconds on every target,
  where Windows answered the thread's cycle counter, and `open` on Windows can throw `threadNotPinned` and
  `cycleCounterStood`. A thread of the caller's own process can no longer be stopped: `hold` throws `ownProcess`.
  `cycles` answers a `SampleReading` where it answered `SampleCycles`: `settled`, or `running` with the least the thread has
  run where Linux or macOS reports it running, whose reading those systems leave behind until it leaves its processor.
  Fix: walk a held thread through its memory (`hold`, then `read` from its `registers`, then `resume`), or use `maxon profile run`;
  take a reading's nanoseconds with `leastCycles()`, and read a thread that reads `running` while it is held, which reads `settled`.
- `SamplerError.accessDenied` is `SamplerError.notAttachable`, and `SamplerError` has `message()`, which for it is the host's
  refusal as the debuggee library's `notAttachable()` words it (on macOS the `get-task-allow` entitlement and the developer
  tools, on Linux Yama's `ptrace_scope`). `SampledProcess.open` on Windows throws `notAttachable` for a process the system
  will not give it a handle to, where it threw `noSuchProcess`, and on Linux throws `ownProcess` for the caller's own process,
  where it threw `accessDenied`.
  Fix: match `notAttachable` where a program matched `accessDenied`, print `e.message()` where it printed the case's name,
  and match `ownProcess` from a Linux `open` of the program's own id.
- A `DebugPort` holds each thread its `suspend` suspends until `resume`, `close()` or its drop, which resumes every thread it
  still holds, where a suspension outlived the port. A thread is held once: a `suspend` of a thread the port holds keeps it
  held as it is, where each suspend counted and needed its own resume, and `resume` of a thread the port does not hold answers
  false and resumes nothing, where it resumed a thread another had suspended.
  Fix: resume a thread once however often the port suspended it, and resume a thread another suspended through what
  suspended it.
- `DebugPortEvent.processCreated` and `threadCreated` carry the address of the thread's environment block (its TEB) as a
  last payload, `threadBase`, so a pattern that binds each payload of either case is one binding short.
  Fix: add a binding for `threadBase`, `_` where it is not used, at the end of each `processCreated(...)` and
  `threadCreated(...)` pattern.
- `DebugPort.readMemory` and `DebugPort.writeCode` move any number of bytes, 512 at a time, where a transfer of more than 512
  bytes threw `unreadable` or `unwritable` before the debuggee was touched.
  Fix: make a transfer that was cut into pieces of 512 bytes in one call, and check the count before the call where a longer
  one must be refused.
- The built-in static functions `Debuggee.waitEvent`, `continueEvent`, `readMemory`, `writeCode`, `readContext`,
  `writeContext`, `suspend`, `resume`, `breakIn`, `detach`, `closeHandle` and `terminate` are removed: the library's
  `DebugPort` is the one way to drive a debuggee. `Debuggee.launch` stays.
  Fix: create a `DebugPort` after `Debuggee.launch` and call its method of the same name, which takes the `DebugHandle` a
  `DebugPortEvent` gives where the function took a raw handle, decodes the event into a `DebugPortEvent` and the registers into
  a `RegisterBlock`, and answers the event that `waitEvent` gave with `continueEvent(disposition)`; drop the `closeHandle`
  calls, since the system closes the handles an event gives.
- A compiled program that panics, faults (a nil read, a stack overflow, a divide fault) or meets a fatal error of the runtime
  exits with 2, as a Go program does, where a panic and a fault exited with 1 and a fatal error with 70; after its line it lists
  the stack of every green thread. A program whose green threads can never run again before `main` returns writes
  `fatal error: all green threads are asleep - deadlock!` and exits with 2, where it wrote `fatal error: runtime abort 92
  (schedulerDeadlock)` and exited with 92, and the scheduler's and `Scheduler.quiesce()`'s aborts (116, 123) exit with 2. When
  two threads fail at once only the first writes, and a `main` that returns while another thread fails waits for its exit.
  A program that receives SIGILL, SIGTRAP, SIGABRT or SIGSYS (SIGSTKFLT on Linux, SIGEMT on macOS), or SIGQUIT where it runs no
  scheduler to write the dump, from a fault or from `kill`, ends the same way, with `fatal error: <words> at rip=0x… diag_base=0x…`
  (`illegal instruction`, `trace trap`, `abort`, `bad system call`, `quit`) and the listing, exit 2, where it died by the signal.
  On Windows a fault outside the program's own code (an `IsBadReadPtr` probe, a library that handles its own exceptions) is
  left to the code that handles it, where the program ended with `panic: nil pointer or invalid memory access`; an exception
  that no handler takes ends with `fatal error: exception 0x<code> at rip=0x… diag_base=0x…`, exit 2, where the system ended it,
  and no Windows Error Reporting dialog is shown. A program started with any of these signals ignored, SIGQUIT among them,
  handles it all the same, as a Go program does (SIGQUIT writes the dump where the program runs the scheduler), where it kept
  it ignored; only an ignored SIGHUP or SIGINT stays ignored.
  Fix: a caller or a test that checks for exit code 1, 70, 92, 116 or 123 from a failed program checks for 2, one that
  checks for death by SIGILL, SIGTRAP, SIGABRT or SIGSYS, or for a Windows exception code as the exit code, checks for exit 2
  and the `fatal error:` line, and one that matches the deadlock's text matches the new line. A program that must live through
  a SIGQUIT it was started ignoring watches `quit` (`InterruptWatch`).
- A raw newline inside a byte string `b"..."` ends it unterminated (`E1002`), as in a string, where it was a byte of the
  literal and the literal spanned source lines.
  Fix: write `\n` where the literal held a line break, and join the literal's lines into one.
- `sendable` and `isolated` after `implements` in a `where` clause are region bounds, whatever the program declares: an
  interface named `sendable` or `isolated` no longer bounds a type parameter. `where T implements sendable` judges each
  argument by what may cross between threads (`E3215`), so a type that implements the interface is refused where it is
  shared with the caller, and the interface's requirements are no longer callable on `T` (`E2015`); a function's or an
  extension's `where` that writes the word is `E3215`.
  Fix: rename the interface, with its `implements` clauses and the bounds that name it.
- `Process.endDescendants()` throws `DescendantsEndError` where it panicked: `unlisted` when the host could not list every
  descendant, `unfinished` when its five seconds passed before it was done with none it found still running, and `survived(pid)`
  with the id of the first descendant still running five seconds after its kill.
  Fix: call it with `try`, as `let left = try Process.endDescendants() otherwise panic("the descendants did not end")`, or
  handle the error.
- `T.Message` of a type declared with `type` names nothing, as any other name `T` lacks does (`E3011` where a type is
  written, `E2073` where a value is): only a service has messages. 0.6.0 compiled these programs, and gave the type a union
  with a case for each of its exported methods.
  Fix: declare it `service T` if a `spawn` is to start it, or declare a `union` with a case for each value the code makes.
- A name written after an enum's or a union's name reads one member, so what the compiler reads there takes its name from
  cases and declarations alike. These are `E3006`: a case named `fromName`, `fromRawValue`, `allCases` or `allCaseNames`, and
  a union's case named `unionCases`; a method or a static let named `fromName`, `fromRawValue`, `allCases` or
  `allCaseNames` in an enum, or `fromName` or `allCaseNames` in a union, in its body or in an extension; a `static let` or a
  `static function` that takes the name of one of the type's cases; a message of one of those case names, in a service that
  has a `Message` union (code writes it, or a message names a policy) or where its `request` union is written; and a static
  let or a field named `clone` on any type, as a `clone` method is. 0.6.0 compiled
  the declaration, and one of the two members of the name was then never the one that the name read.
  Fix: rename the case, the member or the message. A `static` requirement of `fromName` or `fromRawValue` is met by the
  built-in lookup when the requirement declares its signature,
  `static function fromName(name String) returns Self throws __EnumLookupError`; a `static` requirement named `allCases` or
  `allCaseNames` takes another name.
- On Windows `File.info`, and `FileStamp.of` with it, reads the file or directory itself and follows a symbolic link or a
  junction, as on Linux and macOS: a link gives the size and times of what it names where it gave its own, a dangling link
  throws `notFound` where it answered, and a system paging file throws `busy`. A directory's modified time moves as soon as an
  entry is added or removed, and a file still being written has the size written, where both lagged until the directory was
  next listed or the file closed.
  Fix: a program that wanted the link itself reads its kind with `File.linkMode` and its text with `File.readLink`.
- `Configuration.runDetached()` returns the child's `ProcessHandle`, where it returned its `Pid` (and `MxSubprocess.runDetachedConfiguration`
  with it). The runtime opens the child before it lets go of it, so the handle names the child however soon it ends, and every
  later question and kill goes to it: `hasEnded()`, `waitExit`, `kill()`, `killTree()`. The handle is the program's to `close()`;
  the child outlives it. `handle.identity()` is the child's `ProcessIdentity`, its id and the start that the open kept, which
  prints as `<pid>@<start>` and which another process opens by (`ProcessIdentity.fromString`, then `open()`; `notFound` there
  means that the process has ended). The id of a started process is `handle.identity().pid`, for display.
  Fix: `let child = try config.runDetached() otherwise ...` and ask `child` where the program asked `Process.open(pid)`;
  `child.close()` where it only started the process.
- `Process.isAlive` is removed: another process can take an id once its process has ended, so no answer about a bare id is
  exact. Whether a process has ended is asked of its handle, whose `hasEnded` and `waitExit` answer an end after which the process
  holds none of its handles, file descriptors, locks or its working directory that no other process shares. On Linux
  `Process.endDescendants` ends and answers a process whose main thread has left while another of its threads runs, where it left
  it running.
  Fix: ask the handle of the spawn (`Configuration.runDetached()` and `StreamingSubprocess.openProcess()` give one, opened while
  the child is certainly its own): `hasEnded()` or `waitExit`. A process that arrives only as an id in text is named by its
  `ProcessIdentity`, which the process that holds it prints (`handle.identity()`); its `hasEnded()` and `waitExit` answer an end,
  and `Process.open(pid)` on a bare id cannot.
- `Process.namespace()` on Linux names the machine as well as the pid space, so that equal answers mean two processes may
  probe each other's ids. It answers the machine's identity (`/etc/machine-id`, else `/var/lib/dbus/machine-id`, else the
  kernel's boot id), `/` and the `/proc/self/ns/pid` link target, such as `73a649d35a3e0963c06ad1c963dca5c5/pid:[4026531836]`,
  where it answered the link alone, which is the same on every machine's initial namespace.
  Fix: a program that wants the pid namespace's link reads `/proc/self/ns/pid` itself.
- `Process.namespace()` on macOS answers the machine's platform UUID (`gethostuuid`), such as
  `C5F6D0B2-6A3E-4F0C-9D1B-2E7A8B4C1D3F`, which a reboot keeps, where it answered the boot session's UUID
  (`kern.bootsessionuuid`), which each boot changes. It answers `""` where the system refuses the call, as a sandbox does.
  Fix: a program that wants the boot session's UUID reads `kern.bootsessionuuid` itself, with `sysctl -n kern.bootsessionuuid`.
- A project's walk claims each directory and file once, by its physical path through every symbolic link and junction. A
  link inside the project to a directory the walk reaches anyway (a sibling, or a directory above the link) is refused with
  `E1907` at the link, where its modules compiled twice or, for a link above it, the walk did not end. A directory that cannot
  be listed, and a link whose target is gone, are refused with `E1908`, naming the reason, where the walk read them as empty
  and compiled without them; a dangling link with a `.maxon` name, which was `E1904` when its file was read, is `E1908` at the
  walk. `fmt`, `rewrite`, `fix` and `corpus` of a directory walk the same way.
  Fix: remove the link, or repoint it outside the project; make the directory readable; or move it under a name the walk
  leaves out (one starting with `.`, `bin` or `obj`).
- `Iface.handle with X` is the handle at `Iface with X`, its `with` judged as every written `with` is, and so is the `with`
  after a send's error, `Sink.take.sendError with X`. On an interface that declares no `uses`, and after a send's error, the
  argument compiled and was ignored; it is now `E2055`. A count other than the interface's associated types is `E2056`, and the
  handle of a generic interface is at the binding its `with` writes, so a handle of a service that implements the interface
  at another binding is refused (`E3005`) where it was taken.
  Fix: delete the `with` and its argument where the interface declares no `uses`, or after a send's error; write the binding
  the service implements.
- On Windows every open of a file shares reading, writing and deleting with every other open of it, as on Linux and macOS: to
  read, write, create or append, a `FileLock`'s and a `Logger.file` sink's. `File.readText` of a file another handle is writing,
  and `File.writeText` or `File.delete` of one another handle is reading, appending to, locking or logging to, succeed where
  they threw `busy`.
  Fix: a program that kept other processes out of a file by holding it open takes a `FileLock.acquire` on it instead.
- On Windows `File.delete` of a file that a process maps as its image, a program that runs or one that ended a moment ago,
  throws `busy` where it threw `accessDenied`. Windows can keep an ended program's image mapped a moment after the wait for
  its process has returned, so `Directory.removeTree(path, waitForBusy:)` now waits for an executable that has just run, as it
  documents.
  Fix: match `busy` where a program matched `accessDenied` for an executable it ran, or delete it with
  `Directory.removeTree(path, waitForBusy: WaitDeadline.within(ms))`.
- On Windows `Directory.list` of a directory that the system stops reading part of the way (a network share that drops, a device
  that fails) throws a `DirectoryListError`, `listFailed` for most causes, as on Linux and macOS, where it gave the entries read
  by then as the whole listing.
  Fix: handle the error of `Directory.list` as a directory whose entries are not known: list it again, or report it.
- A directory given to `maxon test`, and a `.maxtest` file given to `test`, `check`, `fix`, `qualify` or `rename`, is compiled
  from the first source root that a target of the outermost `.maxproj` file above it describes and that holds it (a project
  file below another is no project's), so its tests name the project's modules as its build does. `test src/lib`, in a
  project whose `app.maxproj` builds `src` and whose directory holds source beside `src`, was compiled from the project file's
  directory, where the module is `src.lib`; it is now compiled from `src`, where it is `lib`. A path that no target's root
  holds is refused with `E1905`, which names the roots, and a project file that does not compile refuses the run. A run of a
  directory below which other projects hold files of tests compiled them all from the directory's root; it is now refused
  (exit 2), naming those projects' roots.
  Fix: qualify names from the root the target builds, and run `maxon test` on each root the refusal names
  (`maxon test <dir> --list --json` lists them as `roots`).
- With no `.maxproj` file above it, a directory given to `maxon test`, and a `.maxtest` file given to `test`, `check`, `fix`,
  `qualify` or `rename`, is its own root (for a file, the directory that holds it), as `build` and `check` of a directory take
  it. 0.6.0 climbed through the directories above that hold source and compiled from the highest of them: `maxon test src/lib`
  and `maxon check src/lib/x.maxtest` with no project file compiled from the highest ancestor of `src/lib` that holds source,
  where `lib` was a module of that root; they now compile from `src/lib`. A path in the `stdlib/` or `runtime/` found above
  the running compiler is rooted at that tier.
  Fix: put a `.maxproj` file in the directory meant as the root; one that declares no target roots the project at its own
  directory.
- `SampleTimer.wait()` parks the calling green thread until its deadline, as `sleep` does, where it blocked the thread, so
  the other coroutines of its strand run between the samples (a drain of the sampled child's output started with `async`,
  which a child that writes more than a pipe holds needs to end). Its deadlines are on the clock of `Clock.nowNanos()` on
  every system, the first one interval after `create` where it was two. The deadlines a late caller missed collapse into one:
  a `wait()` called an interval or more late returns at once a single time and the next is on the grid again, where each
  missed deadline returned at once. `SampleTimer.ready()`, always true now, is removed, and so is `__ManagedHandle.timer()`,
  the Windows waitable timer the sampler waited on.
  Fix: delete the calls of `ready()` and the branch for a timer that was not ready; wait with a `SampleTimer` or `sleep`
  where a library-tier program waited on `__ManagedHandle.timer()`; count the periods that passed with `Clock.nowNanos()`
  where a program counted the ticks of a `SampleTimer` as time.
- A `ChildPump` reads a line longer than its reader's cap in pieces: each piece, at most the cap and cut at a character
  boundary, arrives as `said` and the stream is read on. A line past the cap used to arrive as
  `broke(stream, reason: "a line ran past the reader's cap")`, after which the stream was not read, so a sink that treated that
  event as the stream's end now receives the pieces through `heard`, and the end of the stream through `closed`.
  Fix: a sink that must refuse a long line adds up the bytes of the pieces `heard` brings and refuses there; delete the
  handling of this `broke` reason.
- A tuple literal under `as` checks each element as `element as T` does. Four element kinds that compiled in a literal under
  `as` are refused as the same element is under `as` alone: a character literal into an integer column (`('a', 1) as Pair`),
  a case of an enum with integer raw values into an integer column, a case of an enum with float raw values into a
  full-range float column, and a constant collection `let` refit into a container column (`let xs = [1, 2, 3]`, then
  `(xs, 1) as (Smalls, Wide)`). Each is `E3009` or `E3131`, as the element cast alone is.
  Fix: convert the element first (an enum case through `.rawValue`, a character as its code point, a collection built at the
  column's type), or write the literal where the tuple type is declared (a parameter, a field or a `return`) instead of casting it.
- A tuple cast takes its operand, as `let` does. The source cannot be used after a cast that converts an element (`E3102`,
  use after move), and a borrowed tuple cannot be cast (`E3900`). The cast no longer copies the operand: it converts the
  elements it took, so a tuple holding a non-copyable value is cast where it trapped or crashed the compiler.
  Fix: cast a copy, `t.clone() as T`.
- A `with` on an interface that declares no `uses` is `E2055` in an `implements` or `extends` clause, as it already was in a
  bound or a type. The clause compiled and ignored the argument.
  Fix: delete the `with` and its argument, or declare the `uses` it binds.
- `BidirectionalIterator` and `CoalescingPolicy` pass their parameter on (`BidirectionalIterator uses Element extends Iterator
  with Element`, `CoalescingPolicy uses Message extends OverloadPolicy with Message`), and implementing either implies its
  parent at the same argument. `implements Iterator with X, BidirectionalIterator` is `E2056`, and a bound `where T implements
  BidirectionalIterator` is `E2056`.
  Fix: write `implements BidirectionalIterator with X` in place of both conformances, `where T implements
  BidirectionalIterator with E` in a bound, and `CoalescingPolicy with M` in place of `OverloadPolicy with M, CoalescingPolicy`.
- A call through an interface proves the `requires` lines of the requirement it calls, as a call of the method does: through a
  value of the interface, through a type parameter it bounds, and by name in a method an extension of the interface adds. Such
  a call proved nothing, so one whose arguments the range analysis does not know to meet the lines, as an `Aead`'s
  `sealInPlace(buffer, from:, until:, ...)` on a range nothing tested, compiled; it is `E3976`, which names the line.
  Fix: establish each line before the call, with an `if` that tests it (`if from > until or until > buffer.count() or
  buffer.count() - until < 16 then ...` for a seal) or a `requires` line of the calling function.
- A call the code makes with no call syntax proves the `requires` lines of the method it calls, as a written call does: a
  comparison's `equals` or `compare`, an interpolation's `toString`, the `init` of `Type from` a literal, and a `for`'s
  `createIterator`, `current` and `advance`. Such a call proved nothing, so `a == b` compiled where `a.equals(b)` was `E3976`;
  it is `E3976` too, at the operator, the interpolated value, the literal or the `for`. A line of `current` or `advance` on the
  cursor that `createIterator` makes for a `for`, which no code names, is `E3978` at the `for`.
  Fix: establish each line before the comparison, the interpolation, the literal or the loop, with an `if` that tests it or a
  `requires` line of the calling function. For a line on a cursor that `createIterator` makes, walk it with a `while` that
  calls `createIterator`, `current` and `advance` by name, so that the line can be proved, or drop the line and test the
  condition in `advance`, which throws `IterationError.exhausted` where it fails.
- What a call made with no call syntax changes is forgotten, as for a written call: a `for` over a cursor moves the cursor on
  at every pass, and an interpolation of a value whose `toString` takes `mutates self` changes the value. What a test learned of
  such a place before the loop or the interpolation proved a `requires` line, an access or arithmetic after it, which it may
  no longer hold; each is now refused as it would be with no test (`E3976`, `E3057`).
  Fix: test the place again after the loop or the interpolation.
- A case of a service's message union proves the `requires` lines of its message, as a send of the message does: the lines a
  message inherits from the requirement of an interface it meets. `Board.Message.take(slot)`, which a post delivers later,
  proved nothing, so it compiled with a `slot` the range analysis does not know to meet the lines; it is `E3976`, which names
  "this case of the message 'take'" and the line.
  Fix: establish each line before making the case, with an `if` that tests it or a `requires` line of the calling function.
- `TlsEndpoint` requires `dispatch(mutates self, consumes message ByteArray) throws TlsHandshakeError`, which is given each
  whole handshake message of a record, and no longer requires `receive` and `receiveIn`. An extension of the interface
  supplies those to every endpoint: it opens the record, hands its messages to `dispatch` and aborts the session on a failure.
  A type that implemented `TlsEndpoint` no longer meets it, and its own `receive` or `receiveIn` is `E3006`.
  Fix: declare `dispatch` with the body of the type's per-message step, and delete `receive` and `receiveIn`.
- `TraceThreadState.isIn(state TraceProcessState)` replaces `isRunning()`, `isUninterruptible()` and `isTraceStopped()`, the
  states being the cases `running`, `uninterruptible` and `traceStopped` of the public enum `TraceProcessState`.
  Fix: write `state.isIn(TraceProcessState.running)` for `state.isRunning()`, and so on for the other two.
- `ProcessTrace.wait` takes the debuggee it waits on as `target TraceWaitTarget`, a union of `process(id)`, any thread of the
  process, and `thread(id)`, that thread alone, in place of `process DebuggeeProcessId`.
  Fix: write `trace.wait(budgetMs, target: TraceWaitTarget.process(id))` for `trace.wait(budgetMs, process: id)`.
- On Windows `ProcessHandle.killTree()` no longer ends a process the tree started with `runDetached()`, nor what that process
  starts, as on Linux and macOS. A detached start leads a job object of its own, named `Local\maxon-tree-<pid>`, which every
  walk of a tree by parent leaves. A deadline and `StreamingSubprocess.endTree()` of a child still end such a process, as
  0.6.0's did: it stays in the job object that holds the child's tree, which nothing of the tree leaves. A detach leaves every
  run of the program that starts it, and outlives that program.
  Fix: end it through the handle that `runDetached()` returned (`kill()` or `killTree()`), or through the `ProcessIdentity` of a
  process that another process holds and names (`identity.open()`, then `kill()` or `killTree()`); start a process that is to
  outlive a run's deadline from a program outside that run.
- On Windows `ProcessHandle.kill()` and `signal(Signal.kill)` of a process whose exit is under way (a job's end or another
  process's kill reached it, and its handle is not signalled yet) throw `notFound`, as for a process that has ended, where
  they threw `notPermitted`: Windows refuses the kill to such a process with ACCESS_DENIED.
  Fix: handle `notFound` where the process may be ending, and keep `notPermitted` for a process the user may not end.
- `parseRequestHead` takes the `HeadFields` it reads the field lines into, `mutates fields HeadFields`, after `maxFields`, so a
  caller that parses one request after another reuses their room, as the server's connection does.
  Fix: make one with `var fields = HeadFields.create()` and pass it to each call, `parseRequestHead(bytes, from: 0,
  maxHead: 32768, maxLine: 8192, maxFields: 100, fields: fields)`.
- `JsonDoc.get(id)` lends the node in place (`returns borrowed JsonNode`) where it returned a copy, and `JsonDoc.add`,
  `JsonNode.stringNode`, `JsonNode.arrayNode` and `JsonNode.objectNode` take their arguments `consumes`, moving them into
  the document where they copied them. A program that changed the node `get` gave it, passed a borrowed value to one of
  them, or used a value after passing it is refused (`E3900` or a use after a move).
  Fix: write `doc.get(id).clone()` where the copy is changed or kept, and pass `.clone()` of a value the caller borrows
  or uses again.
- `FileReadError`, `FileDeleteError` and `FileInfoError`, which had the same four cases, are one enum, `FileAccessError`
  (`notFound`, `accessDenied`, `busy`, `failed`), as Go has one `*PathError` for every operation on a path. `File.readText`,
  `readBinary`, `openRead`, `delete`, `info`, `mode`, `linkMode` and `setTimes`, `FileSource.open` and `close`, and
  `FileStamp.of` throw it, and its `failure()` gives the `FileFailure` theirs did. A program that names one of the three
  is refused.
  Fix: rename `FileReadError`, `FileDeleteError` and `FileInfoError` to `FileAccessError`; a `match` over two of them merges
  into one.
- A `try … otherwise` or `if try` whose expression can fail with two error types (a call's error and a cast's or an
  operation's range, or the errors of two calls) is refused with `E3991`, which names both. Its one handler answered both, so
  `try parse(s) as Byte otherwise panic("out of range")` panicked on `parse`'s own error. A `try` block whose handler names
  no error still takes every error.
  Fix: bind the call first, `let n = try parse(s)`, then `try n as Byte otherwise …`; or handle it on its own,
  `try (try parse(s) otherwise 0) as Byte otherwise …`.
- `Math.sin`, `Math.cos` and `Math.tan` compute as Go's `math` does: an argument past π/4 is reduced modulo π/4, by
  Cody–Waite below 2^29 and Payne–Hanek above, and the remainder takes Go's polynomial kernels, where they subtracted 2π
  once per turn and summed a Taylor series over [-π, π]. Their results differ in the last bits, most past π/4 (sin(π) is
  1.2246467991473515e-16 where it was -1.7e-13), and come back in constant time at any magnitude. ±inf, and a finite
  argument past about 2^55, never returned; ±inf and NaN now give NaN. `tan` gives the tangent of the double nearest an
  odd multiple of π/2 where it gave ±1e9 for a cosine of 0.
  Fix: update an expected output or a test that pinned the digits of a sine, cosine or tangent, and a test of `tan` that
  expected ±1e9.
- The free function `countGraphemes(s)` is gone: `s.count()` is the number of grapheme clusters in `s`.
  Fix: write `s.count()` for `countGraphemes(s)`.
- Library declarations that were public only so that other library packages could reach them are no longer visible to
  programs (`E3008`, `E3014` for a field): collections: `Array.ElementKeep`, `Array.ElementMemory`, `Array.SortComparator`,
  `List.ListIter`, `Map.Entry`, `MapIterator.Entry`, `Set.SetIter`, `SlotMap.Key`, `SlotMap.SlotMapIter`, `Slots.Values`; core:
  `Array.ArrayIter`, `ArrayIterator.ElementMemory`, `Iterable.ElementPredicate`, `Iterable.ElementTransform`; crypto/aead:
  `AeadSealedParts`; net/http: `HttpConnectTarget`, `HttpConnectionSecurity`, `HttpResponseStatus`, `HttpUrlScheme`,
  `httpBuildRequest`, `httpConnectTargetOf`, `httpResponseStatusOf`; net/net:
  `TcpStreamReader`; net/tls: `Tls12CertificateRequest`, `Tls12KeyBlock`, `Tls12Prf`,
  `Tls12PrfError`, `Tls12PrfLength`, `Tls12RecordProtection`, `Tls12Sender`, `Tls12ServerKeyExchange`, `Tls13KeySchedule`,
  `Tls13KeyScheduleError`, `Tls13Secrets`, `Tls13TrafficKeys`, `TlsAlpnChoice`, `TlsAuthorityNameArray`,
  `TlsBuiltClientHello`, `TlsCertificateEntry`, `TlsCertificateEntryArray`, `TlsCipherSuiteCode`, `TlsCipherSuiteCodeArray`,
  `TlsClientAuthentication`, `TlsClientConfig`, `TlsClientEntropy`, `TlsClientHandshake`, `TlsClientHello`,
  `TlsClientHelloSource`, `TlsClientIdentity`, `TlsCodecError`, `TlsCompressionMethod`, `TlsEncodeError`, `TlsEndpoint`,
  `TlsExtension`, `TlsExtensionArray`, `TlsExtensionBlock`, `TlsExtensionType`, `TlsGroupCode`, `TlsGroupCodeArray`,
  `TlsHandshakeCodec`, `TlsHandshakeError`, `TlsHandshakeMessage`, `TlsKeyShare`, `TlsKeyShareArray`, `TlsKeyUpdateRequest`,
  `TlsNewSessionTicket`, `TlsPeerAuthenticator`, `TlsPeerRefusal`, `TlsPrivateKey`, `TlsProtocolNameArray`,
  `TlsReceivedAlert`, `TlsRecordInput`, `TlsServerConfig`, `TlsServerEntropy`, `TlsServerHandshake`, `TlsServerHello`,
  `TlsSession`, `TlsSignatureSchemeCode`, `TlsSignatureSchemeCodeArray`, `TlsStreamReader`, `TlsTicketAgeAdd`,
  `TlsTicketLifetime`, `TlsVerificationTime`, `TlsVersionCodeArray`, `TlsX509Peer`, `tlsCertificates`,
  `tlsCheckedProtocolNames`, `tlsCheckedProtocols`, `tlsEnabledSuites`, `tlsMaxCiphertext12Bytes`, `tlsRecordByte`,
  `tlsRecordFieldBytes`, `tlsRecordHeaderBytes`, `tlsRecordLengthOffset`, `tlsRecordPart`, `tlsRecordTypeOffset`,
  `tlsRecordVersionOffset`, `TlsIdentity.chain`, `TlsIdentity.key`; services: `PostedMessage.registered`; system/clock:
  `WallClock.appendRfc3339Millis`, `WallClock.appendRfc3339Nanos`; system/debuggee: `DebugTransferBytes`, `NoTraceSignal`,
  `TransferSize`, `transferSizeOf`; system/subprocess: `ChildProbeMs`, `DefaultPumpWaitMs`, `OutputHealth`,
  `SpawnEnvironment`, `SpawnPreparation`, `StdinFeed`, `StdioRuntimeTriple`, `StreamCapture`, `awaitChildEnd`,
  `concludeChild`, `ChildPump.pollWithoutRearming`, `PumpTail.drainAndEndHolders`; text/unicode: `BreakProperty`,
  `byteIndexToGraphemeIndex`, `findGraphemeEnd`, `findGraphemeStart`, `graphemeBreakProperty`, `graphemeOffsetToBytePos`,
  `isExtendedPictographic`.
  Fix: use the documented API that wraps them: `TlsClient`, `TlsListener`, `TlsStream`, `TlsClientOptions`,
  `TlsServerOptions` and `TlsIdentity.fromDer`/`fromPem` for net/tls; `HttpClient` and `HttpServer` for net/http; `TcpClient`
  for net/net; `Subprocess`, `StreamingSubprocess`, `ChildPump` and `runChildFedAfterLine` for the child pumps; an `Aead`'s
  `seal` and `open` for `AeadSealedParts`; `String`'s own grapheme operations (`count()`, `indexAfter`, `indexBefore`,
  iteration) for the grapheme functions; and the type an alias names, spelled out (`ArrayIterator with T` for
  `Array.ArrayIter`, `StreamReader with TcpClient` for `TcpStreamReader`, `StreamReader with TlsStream` for
  `TlsStreamReader`).
- On Windows a program that starts a child and waits for it (`MxSubprocess`, `StreamingSubprocess`) learns the
  child's exit from a wait completion packet tied to the child's process handle, which needs ntdll's
  `NtCreateWaitCompletionPacket`, `NtAssociateWaitCompletionPacket` and `NtCancelWaitCompletionPacket` (Windows 8 and later).
  A build of Wine that does not implement them, where 0.6.0 ran children through the messages of their job object, now stops
  the program with a message that names the three calls when it starts such a child.
  Fix: run the program on a Wine that implements `NtCreateWaitCompletionPacket` and its two siblings, or on Windows.
- On Linux and macOS `\` is a byte of a file's name, as the system reads it, where `FilePath.from` and `FilePath from "…"`
  turned it into `/`: a `FilePath` keeps it, and `filename`, `parent`, `stem`, `join`, `normalize`, `relativeTo`,
  `startsWith` and `isInside` read it as part of a name, so `C:\Users\a.txt` is one name there, with no parent. A file URL's
  `%5C` decodes to `\`. `FilePath.join` of a base that ends in several separators writes one, where it kept them all and wrote
  none. Windows reads both separators and writes `\`, as before. The compiler reads paths so too: on Linux and macOS a `\`
  in a path it is given, in a project file or in the name of a source file or a directory is a byte of the name (a module
  directory so named is refused with `E3182`, as any name that is no qualifier), and `X:` starts no drive, so `c:x` is a
  relative path. Under the interpreter (`maxon interp`, the runners' `--interpret`) a program run by a name that holds a
  `\` or a colon there, and no `/`, is searched for as the system searches. A program's executable is named after its
  last name, and an extension is never read from a name's leading dot.
  Fix: write a portable path with `/`, or pass it through `FilePath.fromSlash`; rename a file or a directory whose name holds
  a `\` meant as a separator.
- On Linux a deadline and `StreamingSubprocess.endTree()` end a process that a process of the run's tree started with
  `runDetached()`, and what that process starts, where they left it, also once its parent has exited. A Linux run's tree is
  every process its child starts, and theirs, at any depth, whatever became of their parents, and a detach made inside it
  belongs to it, as on Windows. A program's own `runDetached()` belongs to none of its runs, and a deadline and `endTree()`
  still leave it.
  Fix: start a process that is to outlive a run's deadline from a program outside that run, not from a process of its tree.
- On Linux a deadline and `StreamingSubprocess.endTree()` end a process of the run's tree whose parent had ended, where they
  left it: a grandchild that leads a group of its own, and the child of a nested run that the run's child made. Each Linux run
  has a reaper that every process of its tree descends from, so none escapes by losing its parent; macOS leaves every process
  outside the process groups the run holds.
  Fix: start a process that is to outlive a run's deadline from a program outside that run, not from a process of its tree.
- On Linux a run's child is a child of the run's reaper, not of the program: its `getppid`, its `/proc/<pid>/stat` and
  `status`, `ps`, and the `parent` of its `Process.list()` entry name a process of the runtime called `maxon-reaper`, one more
  process for each run until the run is released and its tree has ended. The child's `PR_SET_PDEATHSIG` fires when the
  program ends, since the reaper ends with it. A start also needs `/proc` mounted, which the reaper's start reads, and fails
  with `spawnFailed` naming `/proc/self/exe` where it is not.
  Fix: hand the child the program's id explicitly (an argument or a variable of its environment) where it read its parent's;
  mount `/proc`.
- On Windows a child of a program that has no console (a service, a GUI program, an agent's tool), started by `Subprocess.run`,
  `Configuration.run`, `StreamingSubprocess` or `runDetached()`, gets a console of its own that has no window to show, which the
  console programs it starts share, where it got a new console whose window the system opened. A detached child gets such a
  console whether or not the program has one, where it had none (`DETACHED_PROCESS`), so each console program it started
  opened a window. A child of a program that has a console shares it, as before, unless `windowsHideWindow` is set.
  `Process.endDescendants()` ends the console host (`conhost.exe`) of such a console with its client and no longer answers it.
  Fix: none needed; no option starts a child with a window of its own.
- `Directory.create` is gone: a call of it is `E3004`, where it made the directory and the parents it was missing and answered
  whether the directory was there afterwards. The one exclusive `mkdir` of Go's `os.Mkdir` that the library makes
  directories of is the library tiers' alone (`__Builtins.directoryCreate`: anywhere else it is `E3185`, naming
  `Directory.createAll()` and `Directory.createTemporary()`). `File.modeWord` and `Directory.systemTemporaryPath`, which the
  library read and no document names, are gone the same way (`E3004`).
  Fix: call `try Directory.createAll(path) otherwise ...`, which makes the parents and accepts a directory that is there
  (Go's `os.MkdirAll`) and throws `DirectoryCreateError`; or `Directory.createTemporary(pattern)` for a new directory with a
  unique name (Go's `os.MkdirTemp`); `File.mode(path)` and `File.linkMode(path)` for a file's mode; `Directory.temporary()` for
  the directory of temporary files.
- On macOS a deadline, `StreamingSubprocess.endTree()`, `ProcessHandle.killTree()` and `Process.endDescendants()`, and so the
  exit gate of `maxon test` and `spec-test`, reach only the live members of the process groups the run, the root or the
  program holds: each child a run starts leads a group of its own, which the run holds while the child is unreaped and, once a
  wait has reaped it, through an anchor, a process of the runtime (`maxon-anchor`) that the wait puts into the group. A process that leaves its group is left running and
  no end reports it: a grandchild that a child's own Maxon program starts, which leads a group of its own, and a process that
  calls `setpgid`, which 0.6.0's deadline, `endTree()` and `killTree()` reached by its parent while that parent lived; and a
  detach, or a process whose parent ended outside the groups, which 0.6.0's `endDescendants()` found by its parent
  unique id or by the `D<pid>` mark of `MAXON_TRACK_DESCENDANTS` in its environment. Linux and Windows are unchanged.
  Fix: keep a process that an end must reach in the child's group (start it from a shell as a background job, not detached
  and not through a nested Maxon run), or end it yourself by its id (`Process.open(pid)`, then `kill()`).
- `MxSubprocessError.treeNotEnded(elapsedMs, stdout, stderr, osError)` is `treeNotEnded(cause, stdout, stderr, osError)`, its
  `cause` a `TreeEndCause`: `deadline(elapsedMs)`, or `start`. On macOS a start (`MxSubprocess.run`, `Configuration.run()`,
  a spawn of `StreamingSubprocess`) whose child ran but whose exit could not be watched, and whose end of the child's tree did
  not finish, throws it with `TreeEndCause.start` where it threw `spawnFailed`; its `deadlineFired()` is false.
  `RunProcessError`, which `__Builtins.runProcess` throws, has a third case, `treeNotEnded`, for the same start, which threw
  `spawnFailed`; a `match` over `RunProcessError` that lists every case, with no `default`, no longer compiles (E2026).
  Fix: match `treeNotEnded(cause, ...)` and read `deadline(elapsedMs)` from the cause; build one with
  `TreeEndCause.deadline(ms)`; add a `treeNotEnded` arm to a `match` over `RunProcessError`.
- `DirectoryDeleteError` has a fourth case, `busy`: `Directory.delete` of a directory that another process holds (on Windows,
  its working directory or an open handle that does not share deletion; on Linux and macOS, `EBUSY`) throws it where it threw
  `deleteFailed`. A `match` over `DirectoryDeleteError` that lists every case, with no `default`, no longer compiles (E2026).
  Fix: add a `busy` arm, which may wait and ask again, as `Directory.removeTree(path, waitForBusy:)` does.
- The targets of a `.maxproj` file and the tasks of a `.maxtasks` file are those its own compile for this host declares: an
  exported function in a branch of an `#if` that the compile keeps is a target or a task, and `maxon build`, `maxon run` and
  `maxon test` offer it beside the others, so a bare `maxon build` of a project file with one such target beside another lists
  both and is refused where it built the other. A file whose directives do not resolve is refused with the directive's
  diagnostic before anything is listed.
  Fix: name the target (`maxon build <target>`), or remove `export` from a function in a kept branch that is no target.
- `Process.enterBackgroundPriority()` and the `BackgroundPriority` type are removed: `Process.setPriority` sets the process's
  priority to any of four levels, and `Process.priority()` reads it back.
  Fix: call `Process.setPriority(ProcessPriority.background)` with `try`, handling `ProcessPriorityError`, and read the
  priority with `Process.priority()`.
- `ProcessPriorityError` has a fourth case, `unexplained`, which `Process.setPriority` throws when the runtime gives an answer
  that is none of the others; a `match` that names every case of `ProcessPriorityError` no longer covers it.
  Fix: add an arm for `ProcessPriorityError.unexplained`.
- On Linux and Windows `maxon test`, `corpus`, `spec-test`, `fuzz --native` and the build cases no longer set
  `MAXON_TRACK_DESCENDANTS` for the programs they run, so a program they run gets no end of what it left running from its own
  runtime: each runner ends the program's whole process tree once it exits, however it ended, and names each process it ended.
  On macOS they still set it. A program of one's own that relied on being run with it gets no such end on those hosts, and
  `MxCollectedOutput.create` takes a seventh argument, `exitTreeEnd`.
  Fix: run the program with `Configuration.endsTreeAtExit` set and read `exitTreeEnd` from its result, or have the program call
  `Process.endDescendantsForExit()` before `main` returns; pass `exitTreeEnd: ExitTreeEnd.notAsked` to `MxCollectedOutput.create`.
- A blank line beside a conditional-compilation directive where the layout allows none is `E2010`: after an `#if` or an
  `#else`, before an `#else` or an `#endif`, and before an `#if` or after an `#endif` where the line the `#if` stands for takes
  none (inside a function body, among the fields of a type). 0.6.0 read any blank line there.
  Fix: delete the blank line, or run `maxon fmt` over the project, which does.
- An `async` call of a built-in (`async File.readText(path)`, `async File.writeBinary(path, content: bytes)`) starts its
  coroutine as it starts a function of the library: a local or a field it passes to a parameter is lent until the promise is
  awaited or cancelled, where 0.6.0 moved it into the coroutine. The caller may read it but not change it, move it or pass it
  `mutates` before the await (`E3943`), and the promise stays in the scope of the local (`E3212`), so a promise returned,
  stored or sent on while it holds a lent local is refused. What a view argument borrows is lent the same way, and a view of a
  value the statement makes (`makeBytes().slice(0, endIndex: 4)`) is `E3927` where the statement does not await the call. A temporary or a managed default the
  statement makes for a `let` parameter, of a built-in or of a function, belongs to the coroutine, which drops it once the call
  has ended or the promise is cancelled before it started, where the parameter of a function refused it (`E2015`).
  Fix: pass `x.clone()` where the promise leaves the scope of the local or the local changes before the await, and bind what a
  view borrows to a local first.
- `MxExecutable` is `Executable`.
  Fix: write `Executable`.
- `FilePath` has no `toString()` and is not interpolated: `"{p}"` is `E3016` and `p.toString()` is `E4006`. It is no longer
  `Stringable`, so a generic bound `where T implements Stringable` refuses it, and an `Array with FilePath` has no
  `joined(separator:)`.
  Fix: write `p.path`, `"{p.path}"`.
- `HeapStats.allocationsTagged`, `HeapStats.bytesTagged` and `HeapBucketIndex` are removed: they answered 0 in every build.
  Fix: delete the reads.
- On Windows a console is read and written as UTF-8 whatever its code page: `Console.stdin()`, a `File` on `CONIN$` and
  standard input give the typed text as UTF-8, where they gave the bytes of the console's input code page, and `print`,
  `printError`, a logger and a `File` on `CONOUT$` show UTF-8 text as written, where the console showed its bytes in its
  output (OEM) code page. A byte that starts no well-formed UTF-8 sequence shows as U+FFFD. A pipe or a file still gets the
  bytes as written.
  Fix: a program that converted the console's code page itself drops that conversion and reads and writes UTF-8.
- `maxon test` starts each test process in the source directory of its `.maxtest` file (the module's directory), as Go's
  `go test` runs a test binary in its package's directory, where 0.6.0 started it in the directory `maxon test` was run from.
  A test that opens a file or lists a directory by a relative path now meets that path from the module's directory.
  Fix: spell the path from the directory of the `.maxtest` file.
- An attached child, and every process it starts, ends when the program that started it ends, however the program ends (a
  hard kill included), on every host, where in 0.6.0 a child outlived its parent. That holds for a run the program has finished
  or released while its tree still runs: the tree ends with the program, or earlier when it is empty. Only a `runDetached` that
  the program itself makes outlives it; a detach that a member of a run makes stays in the run's tree on Windows and Linux. On
  Windows a program that runs a child needs Windows 10 or later, where 0.6.0 needed Windows 8. `__Builtins.endChildrenWithProcess()`
  is removed, since every attached run now has what it asked for.
  Fix: start a child that must outlive the program with `runDetached`; delete a call of `__Builtins.endChildrenWithProcess()`;
  run a program that starts children on Windows 10 or later.
- A host name resolves to every address it has, IPv4 and IPv6, and `TcpClient.connect` dials them as Go's `Dialer` does: the
  first address's family first, the other family's 300 ms later or as soon as the first has failed, so a name with an `AAAA`
  record is reached over IPv6 where 0.6.0 gave it one IPv4 address. `TcpListener.bind` takes a name's first IPv4 address, else
  its first. On Linux the library's resolver is a copy of Go's: a name that holds fewer dots than `ndots` (1, so a name with no dot)
  is asked with each `search` suffix of `/etc/resolv.conf` before it is asked as written, where 0.6.0 asked it as written only, so
  a dotless name that a search suffix completes reaches that host and not the one a bare lookup gave; it asks A and AAAA over
  UDP, and over TCP where an answer is truncated or `options use-vc` says so, of up to 3 nameservers, where 0.6.0 asked A over TCP.
  Fix: write a fully qualified name with a trailing dot (`"host.example.com."`) to have it asked as written, or an address
  literal (`"192.0.2.1"`, `"::1"`) to choose the family; a program that needs IPv4 only dials the literal.
- A cancel reaches the coroutines the cancelled coroutine waits on: when it is parked in an `await` or an `awaitAny`, or
  enters one after its cancel, each coroutine it waits on there is cancelled too, and so on down the chain, so their sleeps
  and event-queue waits end early, where under 0.6.0 they ran to their natural end. The `await` still returns the coroutine's
  result, and the `awaitAny` the index of one that finished: a coroutine that had not started when the cancel reached it
  runs its function too.
  Fix: start and await a coroutine that must finish outside the coroutine that may be cancelled, or send its work to a
  service, whose message runs on whatever cancels the awaiter of its reply.
- A message, a finish or a `spawn` factory that waits on another party through a call it does not write as one is E3221, as
  one that writes the call is: a `for` over a value whose `createIterator`, `current` or `advance` awaits a reply (or
  `awaitAny` over a coroutine that does), an interpolation `"{x}"` whose `toString` does, a comparison (`==`, `!=`, `<`,
  ...) whose `equals` or `compare` does, or a `Type from value` whose init does. 0.6.0 compiled these, and the message held
  its service while it waited.
  Fix: send the request with the service's handle and handle the reply in another message, or make the wait from `main`,
  a test body or a coroutine, which hold no service; or take the wait out of the method the loop, the interpolation or the
  comparison calls.
- A generic function, or a method of a generic type, is judged at each set of type arguments a call gives it, each
  instance apart, where 0.6.0 judged it once, at the first instance the check met, and took that verdict for every other.
  A message, a finish or a `spawn` factory that calls `relay(Quiet.make())` and then `relay(Loud.make(...))`, where
  `Loud`'s method that `relay` calls through its bound waits on another party, is E3221 at the message; and the handler of
  a posted kind that reaches that way a send of a kind that names no policy is E3957 at the send.
  Fix: take the reply in another message, or name a policy on the kind the type argument's method sends (`@policy Keep`
  among them); or leave the wait or the send out of that method.
- Stored code runs at its reader: the default of a parameter that a call, a send or a `spawn` leaves out, the default of a
  field that a record literal leaves out, the value of a constant, and the raw value of a case that is a record or a
  function, the last two of which are built where they are read, wait and send in the frame of the code that reads them,
  in its module or another. A message, a finish or a `spawn` factory that runs such a default, or reads such a constant or
  raw value, whose code awaits a reply is E3221 at the message, and a method that meets a requirement of an interface that
  `requires service` (a policy's `admit` among them) and does so is E3210. The handler of a posted kind, or such a method,
  that reaches that way a send of a kind that names no policy is E3957 at the send. 0.6.0 judged the default and the
  constant where they were declared, which is no message, and no check looked for a wait or a send in a raw value, so it
  compiled these, and the message held its service while it waited.
  Fix: pass the argument, or write the field, where the message calls, sends or builds; read the constant or the raw value
  outside the message and pass the message what it holds; or take the wait or the send out of the default or the value.
- A function value passed to a call through a bound of a type parameter (`x.apply(stall)` in a generic whose `T` implements
  `Applier`) is judged as one passed to any call: a function named there is one the caller calls, and a value of a field, a
  variable or a parameter is given to the type argument's method, which may call it. A message, a finish or a `spawn` factory
  that passes, that way, a function that awaits a reply, or a field's function value to a method that calls it, is E3221, also where
  the function that passes it on has it as a value of a type parameter, and
  the handler of a posted kind that passes a function that sends a kind that names no policy is E3957 at the send. 0.6.0 never
  judged the values a call through a bound passes, so it compiled these, and the message held its service while it waited.
  Fix: take the wait or the send out of the function passed, or call it outside the message; pass a closure that does the
  message's own work, or a value the method does not call.
- A parameter's default that is a function value is the argument a call that leaves it out passes, judged as one written
  there: a function named as the default (`f Step = stall`) is one the caller calls, a closure is code of the caller, and any
  other value (a call's result, a constant) is one the check cannot see, which the function may call. A message, a finish or
  a `spawn` factory that leaves out such an argument whose function awaits a reply, or whose unseen value the function
  calls, is E3221 at the message, as is a policy's `admit` or `shed` that does (E3210); and the handler of a posted kind that
  leaves out one whose function sends a kind that names no policy is E3957 at the send. 0.6.0 judged only the code the
  default runs, not the function it gives, so it compiled these, and the message held its service while it waited.
  Fix: pass the argument where the message calls, naming a function that does not wait or send; or take the wait or the
  send out of the function the default names.
- `awaitAny` of an array that holds no promise to wait for, one that is empty or whose every slot a take has emptied,
  panics at once. Under 0.6.0 it parked for good, ending only in the scheduler's deadlock (exit 2), which a service or a
  pending timer hid, so the program hung.
  Fix: do not `awaitAny` an array with no promise left: check `count()`, or keep a promise in the array.
- A view lends and holds as a place does, so the ownership check refuses programs 0.6.0 compiled and then ran into freed
  memory. A place a call lends from a view argument (`firstOf(names.slice(0, endIndex: 1))`, where `firstOf` returns
  `borrowed String`) holds the array the view sees, so changing the array while the result is used is `E3186`, and
  returning it past a local array is `E3926`. A view argument is held while later arguments run, so
  `show(names.slice(0, endIndex: 2), w: wipe(names))`, where `wipe` replaces `names`, is `E3186`. A place lent from `self`
  (`self.firstName()`) is held as that place, not as `self` whole, so a later argument that changes `self` is `E3186`.
  A view stored through a place a call lends (`setView(holder.view(), to: short.slice(0, endIndex: 1))`, or
  `outer.inner().v = ...`) must not outlive what it borrows, as a store through the place itself must not (`E3927`).
  A `try` with a value on a failure holds what its fallback holds as well as what its call does: the view
  `try a.slice(0, endIndex: 5) otherwise (try fb.slice(0, endIndex: 2) otherwise panic("short"))` borrows `fb` as well
  as `a` (`E3186`, `E3927`, `E3943`), and a function that returns a borrowed place
  (`return try h.find(key) otherwise local`) returns its fallback on a failure, so a local fallback is `E3926`. A field
  of what such a `try` gives lies in either as well: `(try box.holder(k) otherwise g).names` passed beside `mutates g` is
  `E3186`, and returned from a function whose `g` is a local, or a value it makes, is `E3926`.
  A binding to a borrowed result keeps a value its fallback makes only until its block ends or, for a `var`, until the
  statement gives it another value (`x = try h.find(i) otherwise (try Holder.make("z").find(1) otherwise panic("z"))` in a
  loop). A var declared in a block outside the binding's that is given a borrow lent from it (`y = firstName(x)`) is
  `E3927`; one declared in that block or inside it may hold it, and a use of it after the statement runs again is `E3186`
  at that statement. The statement's new value may not lie in the value it kept the time before, which it ends:
  `x = pickAlt(try h.find(i) otherwise (...), other: x)`, where `pickAlt` may return `other`, is `E3927`.
  Fix: end the view, or await, before the call or the change; or copy instead of borrowing (`.clone()`, `toArray()`).
- An `extension` of a service adds no message (an `export` or `public` instance method with no type parameters of its own), no
  static function that returns the service and no method named `finish`; and an extension of any type says no conformance
  to an interface of the library's `services` module (`Ends`, `StopsNow`, `OverloadPolicy`, `CoalescingPolicy`,
  `SheddingPolicy`) or to one that extends one, and adds no method that meets a requirement of such an interface that the
  type's declaration implements (a policy's `admit` or `shed`), nor does an extension of such an interface add a method that
  meets one of its requirements (`extension Ends` with a `finish`): each is `E3994` at the extension's member or its
  `implements`. A type whose declaration lacks a method that meets a requirement of such an interface is `E3016`, whatever an
  extension of it or of another of its interfaces adds. Under 0.6.0 the rules that hold a service's messages, factories and
  finish read its declaration alone, so a message of an extension was never held to them (it could await its own service,
  or take a `mutates` array), and a `finish` an extension gave was never the one that ran, since a service ends by its
  body's. Whether a service stops at once and how a policy treats a message were read from the declaration too: an
  extension's `StopsNow` let an interface handle stop a service whose senders awaited their replies as if they always came,
  and an extension's `SheddingPolicy` never shed.
  Fix: declare the message, the factory, the `finish`, the `admit` or the `shed` in the type itself (for an extension of an
  interface, in each type that implements it), and write its `implements` there.
- `OverloadPolicy` and `SheddingPolicy` (and so `CoalescingPolicy`) require `service`, so a policy's `admit` and `shed` are
  held as a message of a service is: one that awaits a reply, keeps a reply, or calls a function that may wait on another
  party is `E3210` at the hook, where 0.6.0 accepted it and the hook stalled the sender (`admit`) or the receiver (`shed`)
  on another party's reply; one that calls what the check cannot see is `E3221`, and one that sends a kind that
  names no policy is `E3957`. `PerClientFair` takes a key that implements the new `ClientKey` interface (`clientOf(message
  Message) returns Count`, which requires `service`), a second type parameter `PerClientFair with (Api.Message, ByClient)`, in
  place of a function, and `PerClientFair.Key` is gone: a function value is a call the check cannot see.
  Fix: take the wait out of the hook, answer from the message and the arrival alone, and put the reply in another message;
  declare a type that implements `ClientKey with Api.Message` whose `clientOf` has the body of the key function, write
  `var fair as PerClientFair with (Api.Message, ByClient)` and `PerClientFair.create(ByClient.make())`.
- A conformance of a generic type, and a call of a method on an instance of one, carry the conformances the type's methods
  need of its type arguments, and the check holds each where it is decided: where the conformance is, and at the call. A
  generic whose `T` meets a conditional conformance's condition by no bound of its own (`shown(Wrapper.make(x))` for a
  `Wrapper` that implements `Stringable` where its parameter does, with `T` not bounded by `Stringable`) is `E3017` in its
  body, called or not, where 0.6.0 compiled it and refused only a call that bound `T` to a type that does not meet the
  condition. A generic that calls a method on an instance another module made (`maker.made().label()` for a `Box with
  Meter`, whose `Item` must implement `Namer`, where only `maker` sees that `Meter` does) is `E3017` at the call, called or
  not, where 0.6.0 compiled it while nothing called it. A method that an extension adds under a `where` the conditions of a
  conditional conformance do not give meets none of its requirements, `E3016` at the conformance, where 0.6.0 accepted it.
  Fix: add the bound to the generic's `where`; declare the conformance in the module of the call (`extension Meter
  implements Namer`), or in the module that declares the type or the interface; declare the conformance with the method's
  `where`, or add the method in the extension that declares the conformance.
- Two cases of an enum or a union that write the same character (`first = 'n'` and `second = 'n'`) are `E3031`, as two that
  write the same string are, where 0.6.0 accepted them as two values of a `Character` constant.
  Fix: give each case its own character.
- An enum value whose cases write characters interpolates as the character its case writes (`"{Direction.north}"` is `n` for
  `north = 'n'`), as one whose cases write strings does, where 0.6.0 wrote the name of the case.
  Fix: interpolate `.name` where the name of the case is wanted.
- `SampledProcess.modules` takes the deadline of its wait for the loader, `modules(started, deadlineMs:)` with `started` a
  reading of `Clock.nowMs()`, and waits until the loader has listed the modules, the process has ended or the deadline has
  passed, where 0.6.0's `modules()` gave up after 200 ms on macOS and 1.5 s on Windows, whatever the process's loader was
  doing. A process that ended first throws `noSuchProcess`, on Linux too, where 0.6.0 threw `moduleListUnavailable`, which
  is now the deadline's alone.
  Fix: call `modules(Clock.nowMs(), deadlineMs: <ms>)` with the longest the caller will wait, and take `noSuchProcess` from
  it as the process having ended.
- A raw value of an enum or a union that is a named constant of an integer, float, String or Character type is a raw value as
  a literal is, judged on the constant's value, where 0.6.0 took any constant for a value that nothing compared: two cases whose
  constants hold equal values (`a = x` and `b = y` where `x` and `y` are both `"s"`, or a constant and an equal literal) are
  now `E3031`, `fromRawValue` finds a case by the constant's value, and an enum value whose cases write such constants
  interpolates its raw value (`"{Mark.bullet}"` is `*` for `bullet = star`, `let star = '*'`), where 0.6.0 wrote the name of
  the case. The `.rawValue` of a value that runs, of a type whose integer raw values are constants, is a `Count` or a `FullRangeInt`, not the constant's alias.
  Fix: give each case its own value; interpolate `.name` where the name of the case is wanted; where `.rawValue` was used as the
  constant's alias, cast it (`as <alias>`).
- The raw value of a case of an enum the compiler makes (a built-in enum such as `ArrayError`, and a service's compiler-made
  errors and request cases) is its place among the cases, as a value read at run time already gave: `ArrayError.emptySlot.rawValue`
  written as a constant is `1`, where 0.6.0 folded every such case to `0`, and `fromRawValue` with a constant finds the case.
  Fix: where a program relied on the folded `0`, compare with the case itself, or with its `.ordinal`.
- Every digest the compiler makes that outlives a process is the first 16 bytes of a SHA-256: the build cache's keys and the names of
  its records, the checksums of its files, and the compiler's build ID, which is the first 16 bytes of the SHA-256 of the compiler's
  executable with the digits of its build ID made zeros, so that `sha256sum` of it checks it. The names of a project's record of the
  release that last built it and of an output's build record are such digests, so the first build after an upgrade finds neither:
  it reports no breaking changes since the release the project was built with, and rebuilds an output whose build record it did not find
  (the old records are left to the cache's trim).
  Fix: `maxon breaking-changes --since=<the release you upgraded from>` lists what the first build did not report.
- An interface's `extends`, the conformances of a type that a module sees (its declaration's `implements` and the extensions that
  module sees) and the bounds of one type parameter reach each interface at one binding of its associated types: two reaches that
  can differ, `extends Base with W, Right with V`, `implements Left with String, Right with Integer`, or
  `where T implements Base with String, T implements Base with Integer`, are `E3995` at the second. A type implements an
  interface once, and a program that wrote two reaches read through one of them (or met `E3016` at a method, where a requirement
  named the associated type) and now fails at the declaration. The bounds that a parameter gets from the `where` of an interface
  that its bound extends count too, and a type that implements an interface whose parent's `where` it breaks is `E3133` at its
  `implements`, where it was refused at each use.
  Fix: bind the interface alike on both paths, or reach it by one of them: extend or implement only one of the two, or drop one of
  the bounds; bind the associated types a conformance gives as the parent's `where` says.
- A generic interface named bare after `extends` or `implements` is `E2056` (`'Walker' declares 1 type parameter(s) and is
  given 0: write 'Walker with Item'`). An interface no longer takes its parent's arguments from its own `uses` of the same
  name, nor from a conformance to the parent written beside it: `interface Sub uses Item extends Walker` and `implements
  Walker with X, Sub` compiled.
  Fix: declare `uses Item` on the extending interface and pass it on, `interface Sub uses Item extends Walker with Item`; a
  type that wrote `implements Walker with X, Sub` writes `implements Sub with X`.
- The library's `SheddingPolicy` passes its parameter on, as `CoalescingPolicy` does: `interface SheddingPolicy uses Message
  extends OverloadPolicy with Message requires service`. A type that wrote `implements OverloadPolicy with X, SheddingPolicy`
  is `E2056`.
  Fix: write `implements SheddingPolicy with X`.
- `E2066` is retired: a parenthesized `with` list longer than the interface's associated types is `E2056`.
  Fix: write one argument for each name of the interface's `uses`.
- `Self` in an extension of `int` is the type of the receiver, where it was the one integer type, and arithmetic, a bitwise
  operator, a shift or a negation on `self` or on another `Self` there is `E2004` (`Cannot operate on Self and int`), as it is
  on the `Self` of a static function. The body is checked once for every integer type, so what depends on the receiver's range
  is refused; a comparison with another `Self` or an integer constant, a `match` on it, a bound of a counted range, a string
  interpolation, passing it on and converting it with `as` are accepted. A receiver of an alias that goes past i64.max (`typealias Wide = int(0 to u64.max)`) is read as
  unsigned by such a body, by `toString`, `compare`, `equals` and `hash` of the library and by a sort, where they read it as
  the signed word of its bits: a `Wide` holding `u64.max` prints `18446744073709551615`, where it printed `-1`. `hash` of every
  integer is the one it was, so the order of a `Map`'s keys does not move.
  Fix: convert `self` first, with `try self as FullRangeInt otherwise ...` (or the integer type the body does its arithmetic
  in), or take its bits with `self as Word64`; a function that does arithmetic on a byte takes it as a parameter of the type
  it needs (`function asciiLowered(byte Byte) returns Byte`).
- An `extension` names `int` or a type by its name, and a `with`, a tuple, a function type, `Self` or an `int(...)` range after
  `extension` is the parser's syntax error (`E2010`), where `extension Array with Integer` compiled and the arguments were
  ignored. An extension of a generic type extends every one of its instances: `extension Array`, with a `where` to limit
  its methods to the instances whose type arguments meet it.
  Fix: extend the generic type by its name (`extension Array`).
- An interpreted run (`maxon interp`, the runners' `--interpret`) of a program that reads a `HeapStats` count halts at the
  reading with the reason `heapCounts` (exit 6), where 0.6.0's interpreter answered a count of its own objects, which differed
  from every executable's: the native counts follow the optimizer's placement and the runtime's representation, which the
  interpreter does not run, and the bytes and a release pass it answered with 0. A program of the corpus that reads one and is
  not marked fails, naming the line to write.
  Fix: run the program as an executable (`maxon execute`); a corpus program says `// native-only: heapCounts`.
- A move in a `while` loop's condition is checked as a move in its body is: the condition runs again at the top of every
  pass, so a value it moves, a `String` or a promise given to a `consumes` parameter, is used after its move on the second
  pass (`E3102`), where 0.6.0 compiled it and the second pass read a freed value or gave away a promise already given (a
  deadlock, then a nil-pointer panic). A `for` over a cursor whose `current()` or `advance()` takes its receiver
  (`consumes self` or `destructs self`) is `E3996`, and a `createIterator()` that takes its receiver moves the collection,
  so a use of the collection after the loop is `E3102`, where 0.6.0 compiled both and read a cursor or a collection that
  had moved.
  Fix: make the value the condition moves inside the loop, or move it once before the loop and test what that gives; declare
  `current()` with no receiver convention and `advance(mutates self)`; walk a `.clone()` of a collection that is used after
  the loop.
- Every spelling of a member of an extended type is refused by that member's visibility, as its explicit spelling is. An
  extension written outside the type's directory that names an unmarked field of the type by its bare name, in a closure
  inside the extension, as `self.field = value` of a static function, or as a field of a `Self{...}` literal is `E3014`,
  where 0.6.0 compiled it and read or wrote a field the type does not export. A bare name that is a static let or typealias
  of the type, declared in its body or in another extension in its directory, names that member, which outranks a
  declaration of the extension's own module of that name: an unmarked one is `E3008`, and its message names the
  declaration it outranks, and an exported one is read, where 0.6.0 skipped the member (an exported static let of another
  extension was `E2004`, and the module's own declaration of the name was read where it had one; an unmarked one was
  `E2004` or `E3011` where nothing else had the name).
  Fix: export the field, or give the type a method or a static function in its own directory that the extension calls;
  rename the declaration of the module's own that the extension meant, or write it with its module's name.
- A `for` over a collection whose `createIterator()` takes `mutates self` is held to what the written `c.createIterator()` is:
  the collection is a place the function may change, so a `let`, a `let` parameter or a field of one is `E2013`, through an
  interface value as through a concrete type, where 0.6.0 compiled it and the loop changed a value the program declared
  unchangeable.
  Fix: declare the collection `var`, or the parameter `mutates`; where the loop must not change it, walk a `.clone()` of it
  or make `createIterator()` take `self` unchanged.
- A bare `float` or `int` binds no associated type: `implements Taker with float`, a bound `where T implements Taker with
  float` of a type, a function or an interface, an `extends Taker with float` and an extension's `implements` of it are
  `E2062` (`E2061` for `int`), as the same argument is where an instance is written as a type, where 0.6.0 took it as the
  full range of its kind, and refused widening the conformer at `Taker with FullRangeFloat` with an `E3127` that named
  `FullRangeFloat` for both bindings. A method meets a requirement over an associated type only by the type the binding
  names.
  Fix: bind the associated type to a ranged alias, `FullRangeFloat` and `FullRangeInt` for the whole of the kind, and
  spell it in the methods that meet it.
- A program for `wasm32-wasi` is refused with `E3104`, at the call, wherever it calls what has no implementation there: a
  file, a directory, a socket, standard input, a process or its id, the processors, the thread clock, the scheduler, an `async`
  start, a `spawn` or a message send, or a library function that reaches one. A subprocess is refused so, where 0.5.0 refused it
  with `E3074`, which no longer exists. The message names the runtime entry by its symbol in the runtime
  (`'Process.id' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation`), where 0.5.0 named an
  internal name of its own (`__proc_pid`).
  Fix: guard the call with `#if not os(Wasi)`; a script that matched `E3074` matches `E3104` and the words `which has no
  wasm32-wasi implementation`, and one that matched an internal name matches the symbol the message now gives.
- A closure that would own a value that holds a promise, at any depth, is `E3141`, as one that captures the promise itself is,
  and so is a closure of generic code at an instance whose type argument is or holds one. 0.6.0 compiled these programs, and one
  that carried the closure to a service or put it in an interface value could end the coroutine on another green thread, which
  crashed or hung.
  Fix: copy the fields the closure reads into locals before it (`let n = holder.n`), or pass the holder to the closure's call
  as an argument.
- A type no value of which can exist, since making one needs another first, is `E4014` in these forms too: a generic
  record or union that holds itself at another argument (`next as Node with Small` in `type Node uses T`), a type that
  holds itself through `frozen`, `FixedArray with N T` or `SideTable`, and a service message that takes the error of its
  own send. Reading a field by its bare name through a record that has no value because of a union with no case is
  `E2015`. 0.6.0 compiled these programs.
  Fix: hold it in a union that has a case without it, such as `Option`, or in an `Array`; give the message the parts of
  the error, or a union of your own with a case that holds none of it.
- A parameter's default that drops a value of a type parameter needs the bound `Droppable` where its own function or its
  type states it: `function count(n Count = Self.size(Array.create(0)))` compiled in 0.6.0 when a method written before it
  had `where T implements Droppable`, and not when that method came after it. It is now `E3919` in either order.
  Fix: state the bound where the default is: `function count(n Count = Self.size(Array.create(0))) returns Count where T
  implements Droppable`, or `type Wrapper uses T where T implements Droppable`.
- A static let of a generic type whose value writes a literal of the type through a typealias of it at its own parameters
  (`static let v = Me{}.held == "w"`, `Me` being `Wrapper with T`) is one value for each instance, as one that writes
  `Self{}` is. Reading it through the type's own name, `Wrapper.v`, is `E2056`.
  Fix: read it through an instance: `typealias Names = Wrapper with String`, then `Names.v`.
- The executable of tests that `maxon test --list --build` writes stops at its first failed test when it is run directly: a
  failed test is the last that its process runs. 0.6.0 ran every selected test in one process.
  Fix: run it once for each test, with the `select` that `maxon test --list --json` gives it.
- A failure in the body of a `parallel` loop of a test is refused where it would drop what the iteration began: a bare
  failing call that would drop a value that must be ended (`E3919`) or a promise left live (`E3212`, `E3213`), as in a
  function, and a failure whose error cannot be dropped (`E3919` at the loop), since the iteration drops the error it fails
  with: a `throw`, a call or a send whose error type has a case that holds a `FileLock`, whichever case is thrown. The
  failure ends its iteration alone, so the iterations below it could wait for good on what it dropped. 0.6.0 compiled these
  programs.
  Fix: end the value in a handler of the call, `try reserve(order) otherwise (e) 'refused'` with `throw e` after the end,
  or make the call where the iteration holds nothing, or hold the value in the test around the loop. Where the error itself
  cannot be dropped, end it in the loop's body, `try reserve(order) otherwise (e) 'refused'` with `match consumes e`, and
  throw an error of a type that can be dropped, such as an `enum Refused implements Error`.
- The message union of a generic service a message of which names the type parameter, as `took(x Tag with T)` does, is a type
  of its own at each instance where a type is written: a value declared `WordBox.Message`, by a parameter, a result or a
  field, no longer goes where `TallyBox.Message` is declared, or into a variable that a case made and no type names. Nor does
  a collection made of such cases go where one of an instance's messages is declared. Each is `E3005`; 0.6.0 compiled them.
  Fix: declare both places by one name.
- A `mutates self` method or requirement whose result is `borrowed` and a tuple is `E9000`, at the method, or at the
  instance of generic code that makes the result a tuple. 0.6.0 refused it only where a `return` wrote the tuple out;
  everywhere else it compiled, and a value assigned to an element through the lend (`h.lend().1 = 5`) was lost.
  Fix: lend each place of the tuple from a method of its own, or drop `mutates` where callers only read the tuple.

### Added

- `--target=wasm32-wasi` returns: `maxon build --target=wasm32-wasi` writes a `.wasm` WebAssembly component of WASI 0.2.6, which the compiler
  makes whole, with no external `wasm-tools` and no tool to fetch at build time. A program of one thread builds and runs: it prints to standard
  output and standard error, reads its arguments and environment, the clocks and random numbers, sleeps (the whole program waits), panics as on
  every target (`panic at <file>:<line>: <message>`, exit code 2, no frame trace) and ends with its exit code. What the target has no function
  for is refused at compile time with `E3104` at the call that reaches it, naming the runtime entry: files and directories, standard input,
  processes and `Subprocess`, sockets, shared memory, threads, `async`, `spawn` and services. A build for it takes no build cache and
  writes no debug info, and `--coverage`, `--heap-profile`, `--debugstream`, `--emit-map` and `--fast-preemption` are refused for it.
  `tools/scripts/fetch-vendor.sh` places the wasmtime that runs a component in `vendor/wasmtime`, and `test`, `corpus` and `spec-test` with
  `--target=wasm32-wasi` use it; `spec-test` holds the target to its own list, `specs/passed.wasm32-wasi.txt`. `os(Wasi)` and `arch(wasm32)` hold in a build for it.

- The debugger runs on x64 and arm64 Linux, through `ptrace`: `maxon debug`, `maxon dap` and the MCP `debug_*` tools start a
  program under it, as they do on x64 Windows and arm64 macOS, and `StreamingSubprocess.spawnTraceable` with `traced` starts a
  child that stops at its `execve` under the calling thread's trace, where it threw `spawnFailed` on Linux.
- A type may contain itself, directly or through other types, whenever a value of it can exist. A union with a case
  that holds none of it (`var next as Option with Node`) needs no container between, so a list or a tree is written as a
  record or a union that names itself. A list of any length is freed and cloned in constant stack. A tree takes a stack
  frame for each level along its other children, so one millions of levels deep on another side ends in a stack
  overflow. A WebAssembly program that drops or clones such a type needs an engine with tail calls.

### Fixed

- A comparison whose `equals` or `compare` returns a borrowed value (`returns borrowed bool`) reads the value: it tested the
  address of the place, so `a == b` was true whatever the method said.
- A `for` over a collection whose `createIterator()` takes `consumes self` gives the collection up to it: a failure that left
  the loop through a `try` freed the collection a second time.
- A comparison whose `equals` or `compare` throws, and a `Type from` a literal whose `init` throws, need a `try` as the written
  call does (`E3057`), and an `init` with no parameter or several is `E3004` at a `Type from "text"`: each crashed the
  compiler, as did a `Type from` a literal whose `init` takes a `lazy` parameter, which runs now.
- `for x in value` finds a `createIterator()`, and a cursor's `current()` and `advance()`, that an extension of the type adds;
  it was `E2015`.
- Two values of one `frozen with T` type compare by their contents, as `a.equals(b)` does; `a == b` was `E3005`.
- `Type from` a literal finds an `init` that an extension of the type declares, and a conformance that one states; they were
  `E3004` and `E3005`. `Alias from "text"` of a generic
  type's instance links; it was `E3104`.
- `"{x:format}"` calls the `toString(format)` that a type parameter's bound or an interface value requires; it was `E3016`.
- A `for` over a value of a type parameter with no `Droppable` bound, whose `createIterator()` takes `consumes self`, may fail
  in its body; it was `E3919`, though the factory had taken the value.
- On Linux, `File.writeText` and `File.writeBinary` of a FIFO whose reader is a child the program starts meanwhile no longer
  hang: the write held the lock that every start of a child waits for across its open, its write and its close, so a reader
  that opens the FIFO once started, or one whose standard input is the FIFO (`InputSource.file`) and which is written more
  than a pipe holds, never started. No hold of that lock spans a wait on another process now: a whole file's write, a file
  opened for writing and a child's output file are each held for their open and their close alone, and each is on the list
  of files that a starting child closes before it runs its program. That list grows with the files open for writing, so an
  open for writing no longer fails as too many open files once 256 are open (#805).
- `File.writeText` and `File.writeBinary` throw when the close of the file fails (an `EIO` of NFS on its flush), as Go's
  `os.WriteFile` does, where they reported success on every system.
- `HeapStats.threadAllocations()`, `threadFrees()`, `threadBytes()` and `thread()` count the calling green thread's
  allocations, frees and bytes, as the reference says. 0.6.0 read the heap of the system thread that ran the green thread,
  so a figure counted whatever another green thread allocated on that thread meanwhile, as a service that ran while the
  reader waited for its reply, and depended on which thread the scheduler chose.

- A call of another module's generic with `Box with Meter`, or `Array with Meter`, whose conformance holds where `Meter`
  implements an interface, compiles where only the caller sees `Meter`'s conformance, which 0.6.0 refused (`E3017` in the
  callee's module), and a send of a message whose policy is a generic type, which the service's module binds by a
  conformance that only it sees, compiles in any module that sends it, which was refused (`E3017` at the send): the module
  that binds an instance decides its conformance (#638).

- A `try` over a call that lends a place, with a value on a failure, in the condition of a `while`
  (`while (try names.get(i) otherwise "none {i}").byteLength() > 0`) leaked the fallback it made on every pass but the last:
  the fallback is now dropped where each evaluation of the condition ends.
- A service's handle made the handle of an interface whose requirement a method of an extension of the service meets
  (`h.handle as Logger.handle`, with `level` declared in `extension Holder` and not exported) stopped the compiler with an
  internal error, "has no message 'level' after the verify stage held it to 'Logger'". It is `E3136` at the conversion: a
  requirement that an interface handle sends is a message of the service's declaration.
- `maxon lint` of a program with an error stopped with an internal error where a call left an argument to a default that
  reaches what the error refused (`function f(n Amount = bad(1))`, with `bad`'s signature refused, called as `f()`: "no type
  was recorded for the expression"; a default that spawns a service whose state lacks its `finish`). The caller is not
  lowered, as a body that names the refused declaration itself is not.
- A policy or a service whose `shed`, `admit` or `finish` only an extension of another interface it implements gave was
  accepted by `check`, and `lint`, `execute` and `interp` stopped with an internal error ("an overload policy without
  shed", "a service state that implements Ends has no finish"). It is `E3016` at the type's declaration.
- `stopNow()` through the handle of an interface that is or extends `StopsNow` (`h.handle as StopsNow.handle`) handed the
  interface handle to the runtime as the service's own handle: the program crashed with a nil pointer access, or under
  `maxon interp` ran the queued messages and deadlocked at the owner's `wait()`. The handle's table has a stub that stops the
  service at once, as it has one that shuts it down, and the call goes through it. The editor offers `stopNow` through such a
  handle.
- On Windows a wait for a child's exit could wait to its deadline, or after a deadline's kill forever, when the system did not
  deliver the message of the child's job object that said the child had ended, which Windows does not promise to deliver. The
  exit is now read from the child's process handle, which nothing can lose.
- On Windows a deadline and `StreamingSubprocess.endTree()` could leave running, and still answer that the tree had ended, a
  process that broke away from the child's job object (a fork of msys's `sh`) through a parent that had ended by then: the end
  found it only through the job's messages, which Windows does not promise to deliver and which it kept for the job's first 512
  processes. The child's tree is now what a job object holds that nothing of the tree leaves, and the end ends every process of
  it.
- On Windows a tree's end could end a process outside the tree: a deadline or `StreamingSubprocess.endTree()` one whose
  parent's id had been taken by an unrelated process before the job's message about the tree's process of that id was read,
  and any of them and `ProcessHandle.killTree()` the child of a process that took the id of a process of the tree that refused
  to be opened. A child's tree is now its job object's members, and `killTree()` links a child to a process of the tree by its
  id only while the end holds that id or its list of the processes names that process there.

- A DER length whose octets run out throws `DerError`, an X.509 name whose hex digit is malformed throws
  `X509Malformation`, and the resolver passes on the error of reading an answer's name, where each panicked with an
  overflow message, since one handler covered the call and the arithmetic around it.
- A call that asks the system about a path or an open file keeps its scratch (the system's status record, a C or UTF-16
  copy of the path, a link's target, a signal's action) out of `HeapStats`' counts, as every record of the runtime's that the
  program never owns is kept out: `File.exists`, `File.info`, `File.modeWord`, `File.readLink`, `File.setTimes`,
  `Directory.isDirectory`, `Directory.exists`, a file's size, and on Windows every call that takes a path. Each counted
  an allocation or two, on Linux and macOS a status record and on Windows its path, and since the call can resume on another
  thread, the thread that freed the scratch was not always the one that counted it. The calls on a process keep theirs out
  too: `ProcessHandle.details()`, `hasEnded()`, a signal, an open, a listing of the processes, the end of a tree, the search
  for a program on the path, an `InterruptWatch`, and on Windows the program's arguments and every call that passes or reads a
  UTF-16 text (an environment variable, shared memory, a child's command line, a directory's resolved path). On Linux the
  details freed the C copy of each `/proc` path they read through the counted free, so `HeapStats.allocationsLive()` fell by
  three at every call, and on Linux and macOS a search for a program on the path (`Subprocess.run` of a bare name) freed the
  path it found the same way, so the count fell by one. The rest of the runtime's scratch is kept out the same way, so every
  total `HeapStats` gives (`allocationsMade()`, `allocationsLive()`, `bytesAllocated()`, the thread's and the process's
  allocations, frees and bytes, `thread()` and `process()`) counts only the program's own boxes: formatting a float, hashing,
  spawning a process or running one, a socket's calls, the TLS trust store's verification, logging, debugging a process and
  reading the control group's CPU quota each counted scratch of their own.
- A program that keeps more services live at once than the service table holds (about 67 million) ends with `fatal error:
  more services live at once than the service table holds` and exit code 70, as one with more log sinks than their table holds
  does. It ended with that text as a `panic:` and exit code 1.
- A test whose body awaits a promise whose function throws reports the error and the line of the await, and fails, as it
  does for a call that throws. It crashed with "raised an error that it does not handle".
- A map literal whose key or value expression throws, after an earlier key or value of its column made a fresh `String`,
  frees that `String` once. It freed it twice, once with the column and once as the element's own pending drop.
- `Process.environmentVariable` of a name that holds a NUL finds no variable on every system, as Go's `Getenv` does, and on
  Linux and macOS neither does one that holds an `=`. On Windows a name with a NUL found the variable named by its bytes
  before the NUL. On Linux and macOS a name with an `=` found the variable before it when its value started with the rest
  (`A=1` gave `2` where `A` is `1=2`), and the name of an entry, a NUL and the name of the entry after it in memory gave that
  entry's value, after reading past the end of the first.
- `Json.parse` of a string whose `\u` escape, or the low half of its surrogate pair, holds a byte that is not a hex digit
  throws `JsonError.invalidEscape`, and one whose text ends inside such an escape throws `JsonError.unexpectedEof`. Both
  ended the program with `panic: out of range`.
- A line break inside brackets straight after `otherwise` and a character literal opens a block handler: `f(try g() otherwise 'a'`
  with the rest of the call on the next line gave the character as the handler's value in 0.6.0, and now takes the lines after
  the break as the handler's block, as it does for the label of any `otherwise` written inside brackets. Only a label straight
  after `otherwise` or `otherwise (e)` does: a character literal that ends a line anywhere else, as in `[try g() otherwise 'a',`
  with `'b'` on the next line, is still a value, and so is the handler's.
  Fix: put what follows the character literal on its line, or write the literal in parentheses: `otherwise ('a')`.
- Dropping a value that held promises below another holder let coroutines run that had not started: 0.6.0 cancelled only the
  promises an array or a record held itself, and waited for each of the others, those of a record in a record, of a union's
  payload, or of the elements a `clear()` or a `truncate(n)` gave up, before it cancelled the next.
  The drop now cancels every promise the value holds, at any depth, before it waits for any, so none of their coroutines that
  has not started starts.
  Fix: `await` a promise whose coroutine must run before what holds it is dropped.
- A message of a generic service that holds a value built from its type parameter compiles under `Latest`, `DropOldest` or
  a program's own `CoalescingPolicy`, and where `stopNow()` can end the service with it waiting: the compiler crashed.
- A message posted to a generic service, by a timer, a ticker or a watch of another service's end, is handled: every such
  program crashed the compiler, or was refused with `E3005` where the message held a value built from the type parameter.
- A generic service that implements `Ends` runs its `finish`, where the compiler crashed.
- `Box.Message` can be written inside a generic service `Box`, where it was `E2015`, so a field of the service can hold a
  program's own shedding policy or `PerClientFair`.
- A case of a generic service's message union that nothing types, `let m = Box.Message.told("x")`, compiles where the union
  has a case that holds a value of the type parameter: the compiler crashed.
- A service's message union, the error of a send and the built-in `WaitDeadline` and `FileCreatedTime` have `unionCases`,
  as a written union with a payload does, and a union's `unionCases` can be written as a type after a service's `Message`
  or `request` union, after a send's error and after a generic union: `Box.Message.unionCases`.

### Removed

- `httpDeclaredBodyLength`, `httpParseRequestHead` and its `HttpRequestHead` (net/http), which nothing in the library
  called: `HttpServer` reads a request's head and frames its body with `parseRequestHead`.
- `__Builtins.endChildrenWithProcess()`, which ended the processes a program started when it ended: the tree of every attached
  run ends with the program without it.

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

- `Slot` is `Cell`, and `Option with T` (`some`, `none`, `isSome()`, `unwrap()`) is in the library.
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
