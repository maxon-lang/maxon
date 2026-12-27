# Memory model: owned values, runtime primitives and services

How Maxon keeps a program memory safe and free of data races, for people changing the compiler. What a program
writes is in [LANGUAGE_REFERENCE.md](LANGUAGE_REFERENCE.md#ownership-and-borrowing), what it means for memory in
[MEMORY_MANAGEMENT.md](MEMORY_MANAGEMENT.md), the exact rules in [SUBSET.md](SUBSET.md), and the IR and the backend
in [COMPILER.md](COMPILER.md).

## Goals

- **Sound.** An accepted program has no data race, uses no freed memory and writes through no reference that promises
  immutability.
- **Ownership is proved at compile time.** A compiled program checks no owner and no borrow. It does check values,
  such as an index or a slot key, where the compiler has no proof of them.
- **Cheap inside a thread.** No collector, no locks and no count on ordinary values. Counts exist where a value has
  more than one owner: a frozen value, a function value and a service's record.
- **Little trusted code.** The compiler takes on trust the runtime and the built-in buffer operations. Collections
  are Maxon over those buffers.
- **Local.** A check reads one function, the signatures it calls and what the check of each callee published of it.

## Layers

| Layer | Model | Freed |
|---|---|---|
| Inside a green thread | each value has one owner; other access is a borrow, as in Hylo's mutable value semantics | where its owner dies |
| Linked and keyed structures | collections own their elements; slot keys name them, as in Rust's `slotmap` | an element when it is removed |
| Between threads | owned values move; frozen values are shared; services run as Verona's behaviours | a frozen value at its last owner |

The designs are Racordon et al., "Implementation Strategies for Mutable Value Semantics" (JOT 2022), the
[Hylo specification](https://github.com/hylo-lang/specification), and Cheeseman et al., "When Concurrency Matters:
Behaviour-Oriented Concurrency" (OOPSLA 2023).

## Owned Values

**One owner.** A local, a field or a collection's element owns a value. Binding it, passing it to `consumes`,
returning it and storing it move it, and the old name cannot be used (`E3102`). A scalar is copied. A field of an
owned value may move out, and the rest is dropped where the value ends. A copy is written `x.clone()`; it is deep, and
a type that cannot be copied has none (`E3918`).

**Conventions.** A parameter says how it takes its argument. A method says the same of `self`.

| Written | Meaning |
|---|---|
| none | an immutable borrow |
| `mutates` | a mutable borrow, which the caller sees change |
| `consumes` | ownership moves to the callee |
| `sets` | the callee initializes a value that has none |
| `destructs self` | the method ends its receiver |

**Borrows are second-class.** A borrow is a parameter, a match binding, a call argument, a borrowed result or a `let`
bound to one. It is never moved into an owner (`E3900`, `E3901`). A function that `returns borrowed T` gives a place
in what its caller lent it, and the compiler reads its body to learn which arguments the result borrows. A lend ends
at its last use, and the lender is not changed before that (`E3186`). A value that holds a borrow, such as a view or
an iterator, stays within the scope of what it borrows (`E3927`), and so does a closure that borrows (`E3925`). No
type carries a lifetime.

**Exclusivity.** A place is a local or a parameter followed by fields and elements. Two places overlap when one is a
prefix of the other, and two elements of one collection always overlap, since their indexes are unknown before the
program runs. An argument passed `mutates`, `consumes` or `sets` overlaps no other argument of its call. A place that
one part of a statement borrows is not changed while the rest of it is evaluated. Both are `E3186`.

**Destructors.** A type with a destructor is never dropped. A value of it is ended by calling a destructor or moved
on (`E3919`), so a file or the owner of a service cannot be forgotten.

The ownership pass runs after typing, in `maxon-bin/check` (`ownership*.maxon`, `borrows.maxon`, `paths.maxon`,
`parts.maxon`).

## Primitives and Slot Keys

An array is a box that only runtime entries touch. Its operations are generic methods that no source declares, with
conventions on the receiver and the parameters, so a call is typed, borrowed and moved as any method call is. Adding
takes a `consumes` element, removing returns an owned one, and `get` lends one in place. An operation that changes the
array takes `mutates self`, so it cannot run while an element is borrowed. An operation that can miss throws.

`List`, `Map`, `Set` and `SlotMap` are library types over arrays and raw buffers. Only the library may name the raw
buffers (`E3185`).

No owned value points back at its owner, so a graph, a tree with parent links or a linked structure is a `SlotMap` of
nodes that name each other by key. A `SlotKey with T` is a word that owns nothing, so it can be stored anywhere. Using
one is a lookup: each slot has a generation, the key carries it, and `remove` makes every key of the element stale, so
a key never reaches a later element of the slot. A key is typed by its element, not by its map: on another map of the
same element type it misses or names one of that map's elements.

Each element is freed when it is removed, so a structure that adds and removes for a long time does not grow.

## Between Threads

A value reaches another thread in one of these ways.

- **It moves**, as an argument or the reply of a service's message.
- **A `parallel` loop lends it.** The iterations read what is around the loop until the loop ends, and an iteration
  over an array may change its own element.
- **It is frozen.** `freeze(x)` takes an owned value and gives a `frozen with T`. `share` makes another owner and
  steps one atomic count, `thaw` copies the contents out, and every write through it is refused (`E3197`). A frozen
  value refers only to values frozen before it, so the counts make no cycle.
- **It is a handle** of a service, a word that owns nothing.

`maxon-bin/ast/crossing.maxon` decides what crosses. A borrow, a promise, the state or the owner of a service, an OS
handle and a type parameter that is not `sendable` do not cross, though a parallel loop, which only borrows, may read
some of them. A function value crosses as a frozen value does, but in a message only inside an interface value.

**Coroutines** of one green thread never run at once. `async` lends its coroutine what it passes until the promise
is awaited.

**Services** hold the state that threads share. Only a service's messages touch it, one at a time. Each message is a
behaviour on that one service, and the messages one thread sends run in the order sent. A program writes no
behaviour, one message holds one service, and no message waits on another party (`E3221`), so none waits holding a
service. The runtime under them is in [internals/service-runtime.md](internals/service-runtime.md).

## Generics

A generic body is checked once against its bounds, never per instance. A value of a type parameter is owned, movable
and not a scalar, whatever the parameter is bound to, so every rule above applies to it as to a record. Copying it
needs `where T implements Copyable`, letting it die needs `Droppable`, and sending it needs `sendable`. What crosses
threads at a type built from the parameters is judged at each instance as well.

Lowering monomorphizes: each instance is the checked body lowered with the parameters bound. Type arguments that nest
too deep are `E3906`.

## Freeing

Lowering emits a drop wherever a value dies: a local at the end of its block on every way out, a temporary at the end
of its statement, an overwritten value at the assignment, and a removed value that nothing takes. The ownership pass
marks each expression whose value changes owner, and lowering reads that mark and nothing else, so the check and the
code agree on what moved.

A move leaves its place empty, and a drop of an empty place does nothing. So one drop at the end of a scope serves
every path to it, with no drop flags. A native frame zeroes its managed slots when it starts.

The backend makes a drop routine and a copy routine for each concrete type that needs one. A type that leads back to
itself loops on its last such part, so a long chain of records or unions is freed without more stack.

Owned values cannot form a cycle ([Cycles](MEMORY_MANAGEMENT.md#cycles)), so nothing traces them. A drop of a promise
cancels its coroutine, and the code that dropped it waits once the whole value is dropped. A string literal is in the
executable and is never freed. See [Drops](COMPILER.md#drops) and [Native freeing](COMPILER.md#native-freeing).

## Checking

- **The checker** (`maxon-bin/check`) decides ownership, conventions, borrows and exclusivity.
- **The interpreter** (`maxon-bin/interp`) runs the IR and records the owner of every value and every borrow that a
  call holds. It reports a use of a freed or moved value, a second owner, a broken exclusivity, a wrong count and a
  race between threads, which it schedules from a seed. It is never part of a compiled program. A report on a program
  that the compiler accepted is a hole in the checker.
- **The corpus** runs its programs natively and under the interpreter.
- **`maxon fuzz`** writes programs that break these rules and programs that keep them. `--ownership` knows which of
  its cases break a rule, and holds the checker and the interpreter to that.
- **A build with `--count-allocations`** exits with 99 when a box is live after `main`, and one with `--sanitize` with
  66 when a check of the sanitizer fails.
