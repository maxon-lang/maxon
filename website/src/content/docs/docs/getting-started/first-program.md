---
title: Your first program
description: Write, compile, and run a small Maxon program — and meet the language's core ideas along the way.
sidebar:
  order: 3
---

This page walks through a small program that touches Maxon's defining features: ranged types,
`try … otherwise`, labeled blocks, and string interpolation.

## Hello, exit code

The smallest valid program is a `main()` that returns an `ExitCode`:

```maxon
function main() returns ExitCode
	return 0
end 'main'
```

The return value becomes the process exit code. Compile and run it:

```bash
maxon build hello.maxon
./hello
echo $?
```

## Adding a ranged type

In Maxon, numeric types used in type positions are declared with a `typealias` that states
their range. The bound is enforced by the compiler:

```maxon
typealias Port = int(0 to 65535)

function main() returns ExitCode
	let port = 8080 as Port
	print("listening on {port}\n")
	return 0
end 'main'
```

`8080 as Port` is fine; `70000 as Port` is a compile error. The constraint lives in the type, so a
function that takes a `Port` can never receive an invalid one.

## Fallible operations: `try … otherwise`

There is no null in Maxon. Operations that can fail — like reading an element that might be out
of bounds — must be resolved explicitly: every call that can fail is written with `try`, and
leaving it off is a compile error. The most common form supplies a fallback:

```maxon
typealias Guests = Array with String

typealias Seat = int(0 to 9) implements ElementIndex

function guestAt(guests Guests, seat Seat) returns String
	return (try guests.get(seat) otherwise "empty").clone()
end 'guestAt'

function main() returns ExitCode
	var guests = Guests.create(0)
	guests.push("Ada")
	guests.push("Grace")
	print("seat 1: {guestAt(guests, seat: 1)}\n")
	print("seat 5: {guestAt(guests, seat: 5)}\n")
	return 0
end 'main'
```

Every `typealias` is its own type, and an array is indexed by the standard library's `ElementIndex`, so
`Seat` says `implements ElementIndex` to be accepted as an index. Seat 5 is past the end of the list, so the read fails and `otherwise` supplies `"empty"`. The
program prints:

```stdout
seat 1: Grace
seat 5: empty
```

Because the fallible result has no "null" to leak, there is no missed-null-check bug to write.

## Labeled blocks

Every block in Maxon names what it opens and closes. Loops, `if`, and other constructs take a
quoted label, and the matching `end` repeats it:

```maxon
typealias Iteration = int(0 to 10)

function main() returns ExitCode
	var iteration = 0 as Iteration
	while iteration < 10 'iterate'
		print("iteration {iteration}\n")
		iteration = (iteration + 1) as Iteration
	end 'iterate'
	return 0
end 'main'
```

This makes nesting unambiguous to read back — for a human reviewer or a model regenerating the
surrounding code.

## Ownership in one example

Every string, record and collection has one owner. A function **borrows** what it is passed, so the value
stays the caller's, unless the parameter says `consumes`, which **moves** the value in. `clone()` makes a
copy with an owner of its own:

```maxon
typealias Names = Array with String

type Party
	let guests as Names

	static function create(consumes guests Names) returns Self
		return Self{guests: guests}
	end 'create'

	function size() returns Count
		return self.guests.count()
	end 'size'
end 'Party'

function announce(names Names)
	print("{names.count()} on the list\n")
end 'announce'

function main() returns ExitCode
	var names = Names.create(0)
	names.push("Ada")
	announce(names) // lends names, which is still here
	let early = Party.create(names.clone()) // the party gets a copy
	names.push("Grace")
	let late = Party.create(names) // names moves into the party
	print("{early.size()} and {late.size()} guests\n")
	return 0
end 'main'
```

```stdout
1 on the list
1 and 2 guests
```

Reading `names` after it has moved is a compile error (`E3102`). Ownership is also why `guestAt` above ends
in `.clone()`: `get` lends the string, which the array still owns, so a function that returns it returns a
copy. Nothing is freed by hand: a value is freed where its owner ends. See
[Ownership and borrowing](/docs/language/ownership-and-borrowing/).

## Where to go next

- [A tour: building wc](/docs/getting-started/tour/) — the same ideas at full size, in a working
  parallel word count: closures as values and a pool of spawned services.
- [Language Reference](/docs/language/overview/) — the complete language, section by section.
- [Examples](/examples/) — full, real programs you can compile.
